-- =====================================================================
-- 0012_tamamlama.sql  |  Final öncesi eksiklerin tamamlanması (17.12.2026)
-- VG-86–VG-90 sorguları, imzalı PDF bağlama, kullanıcı adı, kontrol araması, RLS başarımı.
-- =====================================================================

-- ---------- FR-19 / VG-16: kullanıcının Google hesabındaki adı ----------
alter table kullanici add column if not exists ad_soyad varchar(120);
create or replace function tg_auth_yeni_kullanici() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into kullanici (auth_kullanici_id, eposta, ad_soyad)
  values (new.id, lower(new.email),
          nullif(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', '')), ''))
  on conflict do nothing;
  return new;
end $$;
update kullanici u set ad_soyad = nullif(btrim(coalesce(a.raw_user_meta_data ->> 'full_name', a.raw_user_meta_data ->> 'name', '')), '')
  from auth.users a where a.id = u.auth_kullanici_id and u.ad_soyad is null;

create or replace view v_kullanici_liste with (security_invoker = true) as
select u.kullanici_id, u.eposta, u.durum, u.rol, u.aktif_mi, u.olusturma_zamani, u.onay_zamani, u.son_giris_zamani,
       p.personel_id, p.ad || ' ' || p.soyad as personel, f.unvan as firma, a.eposta as onaylayan_eposta, u.ad_soyad
  from kullanici u left join personel p on p.personel_id = u.personel_id
  left join firma f on f.firma_id = p.firma_id left join kullanici a on a.kullanici_id = u.onaylayan_id;

-- ---------- VG-83: kontroller ekranında personel ve firma adıyla arama ----------
create or replace view v_kontrol_liste with (security_invoker = true) as
select k.kontrol_id, k.kontrol_turu, k.durum, k.sonuc, k.muayene_tarihi, k.revizyon_mu, k.surum, k.baca_id,
       bi.bina_id, bi.adres_ham, ic.ilce_adi, m.musteri_id, m.ad_unvan as musteri_adi,
       yp.ad || ' ' || yp.soyad as yapan, op.ad || ' ' || op.soyad as onaylayan,
       r.rapor_id, r.rapor_no, r.rapor_tipi, r.durum as rapor_durumu, r.revizyon_no,
       bi.adres_normalize || ' ' || m.ad_normalize || ' ' || lower(coalesce(r.rapor_no, '')) || ' '
         || fn_ad_normalize(yp.ad || ' ' || yp.soyad) || ' ' || fn_ad_normalize(coalesce(op.ad || ' ' || op.soyad, '')) || ' '
         || fn_ad_normalize(coalesce(tf.unvan, '')) as ara
  from kontrol k
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id
  left join firma tf on tf.firma_id = k.talep_eden_firma_id
  left join rapor r on r.kontrol_id = k.kontrol_id;

-- ---------- FR-44 / VG-30: imzalı PDF onaylı rapora bağlanır ----------
-- Kontrole "imzalı rapor" türünde dosya yüklendiğinde, kontrolün geçerli onaylı raporuna otomatik bağlanır
-- (rapor kilidi yalnız bu sütunun değişmesine izin verir). Rapor onayından önce yüklenmişse onayda bağlanır.
create or replace function tg_imzali_pdf_bagla() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_table_name = 'ek_dosya' then
    if new.dosya_turu = 'IMZALI_RAPOR' then
      update rapor set imzali_pdf_dosya_id = new.dosya_id where kontrol_id = new.kontrol_id and durum = 'ONAYLANDI';
    end if;
  elsif new.durum = 'ONAYLANDI' and new.imzali_pdf_dosya_id is null then
    new.imzali_pdf_dosya_id := (select max(dosya_id) from ek_dosya where kontrol_id = new.kontrol_id and dosya_turu = 'IMZALI_RAPOR');
  end if;
  return new;
end $$;
drop trigger if exists tg_93_imzali_pdf on ek_dosya;
create trigger tg_93_imzali_pdf after insert on ek_dosya for each row execute function tg_imzali_pdf_bagla();
drop trigger if exists tg_06_imzali_pdf on rapor;
create trigger tg_06_imzali_pdf before update of durum on rapor for each row execute function tg_imzali_pdf_bagla();

-- ---------- VG-88: tamamlanmamış yeni baca süreçleri ----------
insert into sistem_parametresi (parametre_adi, deger, veri_tipi, aciklama)
select 'yeni_baca_bekleme_gun', '90', 'TAMSAYI', 'Yeni bacada onaylı adımdan sonra bir sonraki kontrol için beklenen en uzun süre (gün)'
 where not exists (select 1 from sistem_parametresi where parametre_adi = 'yeni_baca_bekleme_gun');

create or replace function fn_tamamlanmamis_yeni_baca() returns table (
  baca_id bigint, bina_id bigint, adres text, ilce_adi varchar, baca_tanimi varchar, son_adim kontrol_turu,
  son_onay_tarihi date, bekleyen_adim kontrol_turu, gecen_gun int)
language sql stable set search_path = public as $$
  with son as (
    select distinct on (k.baca_id) k.baca_id, k.kontrol_turu, r.onay_zamani::date as onay
      from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
     where k.sonuc = 'UYGUN' and k.kontrol_turu in ('PROJE', 'MONTAJ')
     order by k.baca_id, case k.kontrol_turu when 'MONTAJ' then 2 else 1 end desc, r.onay_zamani desc)
  select b.baca_id, bi.bina_id, bi.adres_ham, ic.ilce_adi, b.baca_tanimi, s.kontrol_turu, s.onay,
         case s.kontrol_turu when 'PROJE' then 'MONTAJ'::kontrol_turu else 'SIZDIRMAZLIK'::kontrol_turu end,
         (current_date - s.onay)::int
    from son s join baca b on b.baca_id = s.baca_id and b.aktif_mi and b.baca_statusu = 'YENI'
    join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id
   where current_date - s.onay > fn_param_sayi('yeni_baca_bekleme_gun', 90)
     and not exists (select 1 from kontrol k2 where k2.baca_id = b.baca_id and k2.durum = 'ACIK'
                      and k2.kontrol_turu = case s.kontrol_turu when 'PROJE' then 'MONTAJ'::kontrol_turu else 'SIZDIRMAZLIK'::kontrol_turu end)
   order by 9 desc;
$$;

-- ---------- VG-90: olası mükerrer bina ve müşteri kayıtları ----------
create or replace function fn_olasi_mukerrer(p_limit int default 100) returns jsonb
language sql stable set search_path = public, extensions as $$
  select jsonb_build_object(
    'bina', coalesce((select jsonb_agg(x) from (
        select a.bina_id as bina1, a.adres_ham as adres1, b.bina_id as bina2, b.adres_ham as adres2, ic.ilce_adi,
               round(extensions.similarity(a.adres_normalize, b.adres_normalize)::numeric, 2) as skor
          from bina a join bina b on b.ilce_id = a.ilce_id and b.bina_id > a.bina_id and b.aktif_mi
                                 and a.adres_normalize operator(extensions.%) b.adres_normalize
          join ilce ic on ic.ilce_id = a.ilce_id
         where a.aktif_mi and extensions.similarity(a.adres_normalize, b.adres_normalize) >= fn_param_sayi('benzerlik_uyari_esigi', 0.60)
         order by skor desc, a.bina_id limit p_limit) x), '[]'),
    'musteri', coalesce((select jsonb_agg(x) from (
        select a.musteri_id as musteri1, a.ad_unvan as ad1, b.musteri_id as musteri2, b.ad_unvan as ad2,
               case when a.ad_normalize = b.ad_normalize then 'Aynı ad' else 'Aynı telefon' end as neden,
               coalesce(a.telefon, b.telefon) as telefon
          from musteri a join musteri b on b.musteri_id > a.musteri_id
                                      and (b.ad_normalize = a.ad_normalize or (a.telefon is not null and b.telefon = a.telefon))
         order by a.musteri_id limit p_limit) x), '[]'));
$$;

revoke all on function fn_tamamlanmamis_yeni_baca(), fn_olasi_mukerrer(int), fn_kontrol_detay_ozeti(bigint),
                       tg_imzali_pdf_bagla(), tg_baca_statu_kilit(), tg_kontrol_butunluk(), tg_rapor_tarih() from public, anon;
grant execute on function fn_tamamlanmamis_yeni_baca(), fn_olasi_mukerrer(int) to authenticated;

-- ---------- NFR-01/NFR-03: RLS işlevleri satır başına değil sorgu başına bir kez çalışsın ----------
-- fn_aktif_mi() / fn_rol_var(...) çağrıları (select ...) içine alınır; PostgreSQL bunu tek seferlik alt sorgu
-- (InitPlan) olarak hesaplar. Denetim ölçümünde filtresiz sayım 13 s → 1 s'ye indi.
do $$
declare p record; v_using text; v_check text;
begin
  for p in select * from pg_policies where schemaname = 'public' loop
    v_using := p.qual; v_check := p.with_check;
    if v_using is not null and v_using !~* 'select fn_(aktif_mi|rol_var)' then
      v_using := regexp_replace(v_using, '(fn_aktif_mi\(\)|fn_rol_var\([^()]*\))', '(select \1)', 'g');
    end if;
    if v_check is not null and v_check !~* 'select fn_(aktif_mi|rol_var)' then
      v_check := regexp_replace(v_check, '(fn_aktif_mi\(\)|fn_rol_var\([^()]*\))', '(select \1)', 'g');
    end if;
    if v_using is distinct from p.qual then
      execute format('alter policy %I on %I.%I using (%s)', p.policyname, p.schemaname, p.tablename, v_using);
    end if;
    if v_check is distinct from p.with_check then
      execute format('alter policy %I on %I.%I with check (%s)', p.policyname, p.schemaname, p.tablename, v_check);
    end if;
  end loop;
end $$;
