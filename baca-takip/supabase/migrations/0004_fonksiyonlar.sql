-- =====================================================================
-- 0004_fonksiyonlar.sql  |  Yardımcı fonksiyonlar (normalizasyon, yetki, numara)
-- Hata kodları (SQLSTATE):
--   VT001 süreç sırası/değiştirilemez alan   VT002 tarih tutarsızlığı
--   VT003 sonuç/açıklama tutarsızlığı        VT004 onaylı kayıt değiştirilemez
--   VT005 rapor tipi–kontrol türü uyumsuz    VT006 yetki / MYK / onay yetkisi
--   VT007 kalibrasyon geçersiz               VT008 detay–kontrol türü uyumsuz
--   VT009 son yönetici korunur               VT010 bina birleştirme hatası
--   VT011 eksik veri (rapor için)            VT012 revizyon kuralı
--   VT013 sürüm çakışması                    VT014 onaylanmamış kullanıcı
-- =====================================================================

-- ---------- metin sadeleştirme ----------
create or replace function fn_tr_sade(p text) returns text
language sql stable set search_path = public, extensions as $$
  select btrim(regexp_replace(
           regexp_replace(
             lower(extensions.unaccent(translate(coalesce(p, ''), 'İIıÇçĞğÖöŞşÜüÂâÎîÛû', 'iiiccggoossuuaaiiuu'))),
             '[^a-z0-9]+', ' ', 'g'),
           '\s+', ' ', 'g'))
$$;

create or replace function fn_ad_normalize(p text) returns text
language sql stable set search_path = public, extensions as $$ select fn_tr_sade(p) $$;

-- adres kısaltmalarını açar: "gül sk. no:5" -> "gul sokak no 5"
create or replace function fn_adres_normalize(p text) returns text
language sql stable set search_path = public, extensions as $$
  select coalesce(string_agg(coalesce(k.acik_hali, t.tok), ' ' order by t.ord), '')
    from regexp_split_to_table(fn_tr_sade(p), ' ') with ordinality as t(tok, ord)
    left join adres_kisaltma k on k.kisaltma = t.tok and k.aktif_mi
   where t.tok <> '' and coalesce(k.acik_hali, t.tok) <> ''      -- boş karşılık: gürültü sözcüğü (ör. "mah.") atılır
$$;

-- bina karşılaştırma anahtarı (ilçe dışında kalan kısım)
create or replace function fn_bina_anahtar(p_mahalle text, p_cadde text, p_dis text, p_ic text) returns text
language sql stable set search_path = public, extensions as $$
  select fn_adres_normalize(concat_ws(' ', p_mahalle, p_cadde,
                                      case when p_dis is not null then 'no ' || p_dis end,
                                      case when p_ic  is not null then 'daire ' || p_ic end))
$$;

-- anahtardaki sayıları sırayla döndürür; "no 5" ile "no 15" aynı bina sayılmasın diye
create or replace function fn_sayilar(p text) returns text
language sql immutable as $$
  select coalesce(string_agg(m[1], ',' order by ord), '')
    from regexp_matches(coalesce(p, ''), '[0-9]+', 'g') with ordinality as t(m, ord)
$$;

create or replace function fn_telefon_duzelt(p text) returns text
language plpgsql immutable as $$
declare v text := regexp_replace(coalesce(p, ''), '[^0-9]', '', 'g');
begin
  if v = '' then return null; end if;
  if v like '90%' and length(v) = 12 then v := '0' || substr(v, 3); end if;
  if length(v) = 10 and left(v, 1) <> '0' then v := '0' || v; end if;
  return v;
end $$;

-- ---------- birim dönüşümü (VG-09, VG-25) ----------
create or replace function fn_kw_kcal(p numeric) returns numeric language sql immutable as $$ select round(p * 859.845, 2) $$;
create or replace function fn_kcal_kw(p numeric) returns numeric language sql immutable as $$ select round(p / 859.845, 3) $$;

-- ---------- sistem parametreleri ----------
create or replace function fn_param(p_ad text) returns text
language sql stable set search_path = public as $$ select deger from sistem_parametresi where parametre_adi = p_ad $$;

create or replace function fn_param_sayi(p_ad text, p_varsayilan numeric default null) returns numeric
language sql stable set search_path = public as $$
  select coalesce((select deger::numeric from sistem_parametresi where parametre_adi = p_ad), p_varsayilan) $$;

-- ---------- oturumdaki kullanıcı ve rol ----------
create or replace function fn_kullanici_id() returns bigint
language sql stable security definer set search_path = public as $$
  select kullanici_id from kullanici where auth_kullanici_id = auth.uid() $$;

create or replace function fn_aktif_mi() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from kullanici where auth_kullanici_id = auth.uid() and durum = 'AKTIF' and aktif_mi) $$;

create or replace function fn_rol() returns kullanici_rol
language sql stable security definer set search_path = public as $$
  select rol from kullanici where auth_kullanici_id = auth.uid() and durum = 'AKTIF' and aktif_mi $$;

create or replace function fn_rol_var(variadic p_roller kullanici_rol[]) returns boolean
language sql stable set search_path = public as $$ select coalesce(fn_rol() = any (p_roller), false) $$;

create or replace function fn_yonetici_mi() returns boolean
language sql stable set search_path = public as $$ select coalesce(fn_rol() = 'YONETICI', false) $$;

create or replace function fn_personel_id() returns bigint
language sql stable security definer set search_path = public as $$
  select personel_id from kullanici where auth_kullanici_id = auth.uid() and durum = 'AKTIF' and aktif_mi $$;

-- yordamlarda kullanılan: yetkisiz çağrıyı erken keser
create or replace function fn_yetki_zorunlu(variadic p_roller kullanici_rol[]) returns bigint
language plpgsql stable security definer set search_path = public as $$
declare v_id bigint; v_durum kullanici_durum; v_rol kullanici_rol; v_aktif boolean;
begin
  select kullanici_id, durum, rol, aktif_mi into v_id, v_durum, v_rol, v_aktif
    from kullanici where auth_kullanici_id = auth.uid();
  if v_id is null or v_durum <> 'AKTIF' or not v_aktif then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not (v_rol = any (p_roller)) then
    raise exception 'Bu işlem için yetkiniz yok (rol: %).', v_rol using errcode = 'VT006';
  end if;
  return v_id;
end $$;

-- ---------- numara üretimi (VG-30): tip + yıl başına kesintisiz sayaç ----------
create or replace function sp_rapor_no_uret(p_tip rapor_tipi, p_yil int) returns varchar
language plpgsql security definer set search_path = public as $$
declare v_sira int; v_onek text;
begin
  insert into rapor_numara_sayaci as s (rapor_tipi, yil, son_sira) values (p_tip, p_yil, 1)
  on conflict (rapor_tipi, yil) do update set son_sira = s.son_sira + 1
  returning s.son_sira into v_sira;
  v_onek := case p_tip when 'RPR001' then 'B-PR-' when 'RPR002' then 'B-M-' when 'RPR003' then 'B-PE-' else 'B-S-' end;
  return v_onek || p_yil::text || lpad(v_sira::text, 5, '0');
end $$;

create or replace function fn_dogrulama_kodu() returns varchar
language sql volatile as $$ select upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 16)) $$;

create or replace function fn_rapor_tipi_of(p_tur kontrol_turu) returns rapor_tipi
language sql immutable as $$
  select case p_tur when 'PROJE' then 'RPR001'::rapor_tipi when 'MONTAJ' then 'RPR002'
                    when 'PERIYODIK' then 'RPR003' else 'RPR004' end $$;
