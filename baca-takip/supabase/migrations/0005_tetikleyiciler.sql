-- =====================================================================
-- 0005_tetikleyiciler.sql  |  Veri bütünlüğünü sunucuda zorlayan tetikleyiciler
-- BEFORE tetikleyiciler ada göre sıralı çalışır: tg_01 kilit, tg_02 sürüm,
-- tg_03 iş kuralı denetimi, tg_04 normalizasyon. AFTER tetikleyiciler tg_9x.
-- =====================================================================

-- ---------- genel ----------
create or replace function tg_guncelleme_zamani() returns trigger language plpgsql as $$
begin new.guncelleme_zamani := now(); return new; end $$;

create or replace function tg_surum_denetimi() returns trigger language plpgsql as $$
begin
  -- istemci, okuduğu sürümü gönderir; sunucudaki sürümle farklıysa başkası araya girmiştir (VG-109)
  if new.surum is distinct from old.surum then
    raise exception 'Kayıt siz düzenlerken başka biri tarafından değiştirildi (sürüm % ≠ %). Sayfayı yenileyin.', new.surum, old.surum
      using errcode = 'VT013';
  end if;
  new.surum := old.surum + 1;
  return new;
end $$;

-- ---------- normalizasyon ----------
create or replace function tg_bina_normalize() returns trigger language plpgsql
set search_path = public, extensions as $$
begin
  new.mahalle         := btrim(new.mahalle);
  new.cadde_sokak     := nullif(btrim(coalesce(new.cadde_sokak, '')), '');
  new.dis_kapi_no     := nullif(btrim(coalesce(new.dis_kapi_no, '')), '');
  new.ic_kapi_no      := nullif(btrim(coalesce(new.ic_kapi_no, '')), '');
  new.adres_normalize := fn_bina_anahtar(new.mahalle, new.cadde_sokak, new.dis_kapi_no, new.ic_kapi_no);
  -- adres parçaları düzenlenip özgün metin elle değiştirilmediyse, ekranda eski adres kalmasın diye metin yeniden kurulur
  if tg_op = 'UPDATE' and new.adres_ham is not distinct from old.adres_ham
     and (new.mahalle, new.cadde_sokak, new.dis_kapi_no, new.ic_kapi_no) is distinct from (old.mahalle, old.cadde_sokak, old.dis_kapi_no, old.ic_kapi_no) then
    new.adres_ham := '';
  end if;
  if coalesce(new.adres_ham, '') = '' then
    new.adres_ham := concat_ws(' ', new.mahalle, new.cadde_sokak,
                               case when new.dis_kapi_no is not null then 'No:' || new.dis_kapi_no end,
                               case when new.ic_kapi_no  is not null then 'D:'  || new.ic_kapi_no end);
  end if;
  return new;
end $$;

create or replace function tg_musteri_normalize() returns trigger language plpgsql
set search_path = public, extensions as $$
begin
  new.ad_unvan     := btrim(new.ad_unvan);
  new.ad_normalize := fn_ad_normalize(new.ad_unvan);
  new.telefon      := fn_telefon_duzelt(new.telefon);
  new.eposta       := nullif(lower(btrim(coalesce(new.eposta, ''))), '');
  return new;
end $$;

create or replace function tg_firma_normalize() returns trigger language plpgsql
set search_path = public, extensions as $$
begin
  new.unvan           := btrim(new.unvan);
  new.unvan_normalize := fn_ad_normalize(new.unvan);
  new.telefon         := fn_telefon_duzelt(new.telefon);
  new.eposta          := nullif(lower(btrim(coalesce(new.eposta, ''))), '');
  return new;
end $$;

create or replace function tg_personel_normalize() returns trigger language plpgsql as $$
begin
  new.ad      := btrim(new.ad);
  new.soyad   := btrim(new.soyad);
  new.telefon := fn_telefon_duzelt(new.telefon);
  new.eposta  := nullif(lower(btrim(coalesce(new.eposta, ''))), '');
  return new;
end $$;

-- ---------- baca: MYK yetkinliği (VG-52) ----------
create or replace function tg_baca_denetim() returns trigger language plpgsql set search_path = public as $$
declare p personel%rowtype;
begin
  if new.montaj_tarihi is not null and new.montaj_tarihi > current_date then
    raise exception 'Montaj tarihi gelecekte olamaz.' using errcode = 'VT002';
  end if;
  if new.myk3_personel_id is not null then
    select * into p from personel where personel_id = new.myk3_personel_id;
    if p.myk_seviye not in ('SEVIYE_3', 'SEVIYE_4') then
      raise exception '% % için MYK Seviye 3 belgesi kayıtlı değil.', p.ad, p.soyad using errcode = 'VT006';
    end if;
    if new.montaj_tarihi is not null and p.myk_belge_gecerlilik is not null and p.myk_belge_gecerlilik < new.montaj_tarihi then
      raise exception '% % MYK belgesi montaj tarihinde geçerli değildi.', p.ad, p.soyad using errcode = 'VT006';
    end if;
  end if;
  if new.myk4_personel_id is not null then
    select * into p from personel where personel_id = new.myk4_personel_id;
    if p.myk_seviye <> 'SEVIYE_4' then
      raise exception '% % için MYK Seviye 4 belgesi kayıtlı değil.', p.ad, p.soyad using errcode = 'VT006';
    end if;
    if new.montaj_tarihi is not null and p.myk_belge_gecerlilik is not null and p.myk_belge_gecerlilik < new.montaj_tarihi then
      raise exception '% % MYK belgesi montaj tarihinde geçerli değildi.', p.ad, p.soyad using errcode = 'VT006';
    end if;
  end if;
  return new;
end $$;

-- ---------- kontrol: süreç sırası, tarih, yetki ----------
create or replace function tg_kontrol_denetim() returns trigger language plpgsql set search_path = public as $$
declare
  v_statu baca_statusu; v_baca_aktif boolean; v_onceki_id bigint; v_onceki kontrol%rowtype; v_p personel%rowtype;
  v_arsiv boolean := coalesce(current_setting('vt.arsiv', true), '') = 'on';
begin
  if tg_op = 'UPDATE' then
    if new.baca_id <> old.baca_id or new.kontrol_turu <> old.kontrol_turu then
      raise exception 'Kontrolün bacası ve türü sonradan değiştirilemez.' using errcode = 'VT001';
    end if;
    if old.durum = 'TAMAMLANDI' and new.durum = 'ACIK' then
      raise exception 'Tamamlanan kontrol yeniden açılamaz; revizyon açın.' using errcode = 'VT004';
    end if;
  end if;

  if new.muayene_tarihi > current_date and not v_arsiv then
    raise exception 'Muayene tarihi gelecekte olamaz.' using errcode = 'VT002';
  end if;

  select * into v_p from personel where personel_id = new.yapan_personel_id;
  if not v_p.aktif_mi and (tg_op = 'INSERT' or new.yapan_personel_id <> old.yapan_personel_id) then
    raise exception 'Kontrolü yapan personel pasif durumda.' using errcode = 'VT006';
  end if;
  if new.onaylayan_personel_id is not null then
    select * into v_p from personel where personel_id = new.onaylayan_personel_id;
    if not v_p.onay_yetkisi then
      raise exception '% % için onay yetkisi tanımlı değil.', v_p.ad, v_p.soyad using errcode = 'VT006';
    end if;
  end if;

  -- süreç sırası (FR-22, FR-23, FR-25): yeni bacada proje -> montaj -> sızdırmazlık; periyodik yalnız mevcut bacada.
  -- Zincirdeki her kontrol, bir önceki adımın onaylı ve UYGUN kontrolüne onceki_kontrol_id ile bağlanır.
  if tg_op = 'INSERT' and not v_arsiv and not new.revizyon_mu then
    select baca_statusu, aktif_mi into v_statu, v_baca_aktif from baca where baca_id = new.baca_id;
    if not v_baca_aktif then
      raise exception 'Pasif bacaya kontrol açılamaz.' using errcode = 'VT001';
    end if;
    if v_statu = 'YENI' then
      if new.kontrol_turu = 'PERIYODIK' then
        raise exception 'Periyodik kontrol yalnızca mevcut bacalarda yapılır; yeni bacada önce proje, montaj ve sızdırmazlık tamamlanmalıdır.' using errcode = 'VT001';
      elsif new.kontrol_turu in ('MONTAJ', 'SIZDIRMAZLIK') then
        select k.kontrol_id into v_onceki_id
          from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
         where k.baca_id = new.baca_id and k.sonuc = 'UYGUN'
           and k.kontrol_turu = case new.kontrol_turu when 'MONTAJ' then 'PROJE'::kontrol_turu else 'MONTAJ'::kontrol_turu end
         order by k.muayene_tarihi desc, k.kontrol_id desc limit 1;
        if v_onceki_id is null then
          raise exception 'Yeni bacada % kontrolünden önce onaylı ve uygun bir % kontrolü bulunmalıdır.',
            case new.kontrol_turu when 'MONTAJ' then 'montaj' else 'sızdırmazlık' end,
            case new.kontrol_turu when 'MONTAJ' then 'proje' else 'montaj' end using errcode = 'VT001';
        end if;
        new.onceki_kontrol_id := coalesce(new.onceki_kontrol_id, v_onceki_id);
      end if;
    elsif new.kontrol_turu in ('PROJE', 'MONTAJ') then
      raise exception 'Mevcut bacada % kontrolü açılamaz; yalnızca periyodik kontrol ve sızdırmazlık testi yapılır.',
        case new.kontrol_turu when 'PROJE' then 'proje' else 'montaj' end using errcode = 'VT001';
    end if;
  end if;

  -- önceki kontrol bağı: revizyonda aynı tür, süreç zincirinde bir önceki adım (VT012)
  if new.onceki_kontrol_id is not null then
    select * into v_onceki from kontrol where kontrol_id = new.onceki_kontrol_id;
    if v_onceki.baca_id <> new.baca_id then
      raise exception 'Önceki kontrol aynı bacaya ait olmalıdır.' using errcode = 'VT012';
    end if;
    if new.revizyon_mu and v_onceki.kontrol_turu <> new.kontrol_turu then
      raise exception 'Revizyon, önceki kontrolle aynı türde olmalıdır.' using errcode = 'VT012';
    end if;
    if not new.revizyon_mu and not (
         (new.kontrol_turu = 'MONTAJ' and v_onceki.kontrol_turu = 'PROJE')
      or (new.kontrol_turu = 'SIZDIRMAZLIK' and v_onceki.kontrol_turu = 'MONTAJ')) then
      raise exception 'Önceki kontrol bağı yalnızca revizyonda veya proje → montaj → sızdırmazlık zincirinde kurulabilir.' using errcode = 'VT012';
    end if;
  end if;
  return new;
end $$;

-- ---------- kontrol detayları: tür uyumu ----------
create or replace function tg_detay_tur_denetim() returns trigger language plpgsql set search_path = public as $$
declare v_tur kontrol_turu; v_kid bigint; v_tarih date; v_gun numeric;
begin
  if tg_table_name = 'cekis_hesabi' then v_kid := new.kontrol_id;
  elsif tg_table_name = 'kontrol_madde_sonucu' then v_kid := new.kontrol_id;
  elsif tg_table_name = 'sizdirmazlik_testi' then v_kid := new.kontrol_id;
  end if;
  select kontrol_turu, muayene_tarihi into v_tur, v_tarih from kontrol where kontrol_id = v_kid;

  if tg_table_name = 'cekis_hesabi' and v_tur = 'SIZDIRMAZLIK' then
    raise exception 'Sızdırmazlık kontrolüne çekiş hesabı eklenemez.' using errcode = 'VT008';
  elsif tg_table_name = 'kontrol_madde_sonucu' and v_tur not in ('MONTAJ', 'PERIYODIK') then
    raise exception 'Kontrol maddeleri yalnızca montaj ve periyodik kontrolde doldurulur.' using errcode = 'VT008';
  elsif tg_table_name = 'sizdirmazlik_testi' then
    if v_tur <> 'SIZDIRMAZLIK' then
      raise exception 'Sızdırmazlık testi yalnızca sızdırmazlık kontrolüne eklenebilir.' using errcode = 'VT008';
    end if;
    v_gun := fn_param_sayi('kalibrasyon_gecerlilik_gun', 365);
    if new.kalibrasyon_tarihi > v_tarih then
      raise exception 'Kalibrasyon tarihi muayene tarihinden sonra olamaz.' using errcode = 'VT007';
    end if;
    if v_tarih - new.kalibrasyon_tarihi > v_gun then
      raise exception 'Ölçüm cihazının kalibrasyonu % günden eskidir (%).', v_gun::int, new.kalibrasyon_tarihi using errcode = 'VT007';
    end if;
  end if;
  return new;
end $$;

create or replace function tg_madde_aktif_denetim() returns trigger language plpgsql set search_path = public as $$
begin
  if not (select aktif_mi from kontrol_maddesi where madde_id = new.madde_id) then
    raise exception 'Kullanımdan kalkmış kontrol maddesi seçilemez.' using errcode = 'VT008';
  end if;
  return new;
end $$;

-- çekiş hesabının genel sonucu yük satırlarından türetilir; elle girilemez
create or replace function tg_cekis_genel_sonuc() returns trigger language plpgsql set search_path = public as $$
declare v_h bigint := coalesce(new.hesap_id, old.hesap_id);
begin
  update cekis_hesabi set genel_sonuc = (
    select case when count(*) = 0 then null
                when bool_and(basinc_uygun and negatif_basinc_uygun and sicaklik_uygun) then 'UYGUN'::kontrol_sonucu
                else 'UYGUN_DEGIL'::kontrol_sonucu end
      from cekis_yuk_degeri where hesap_id = v_h)
   where hesap_id = v_h;
  return null;
end $$;

-- ---------- onaylı kayıt kilidi (VG-31, VG-33) ----------
create or replace function tg_kontrol_kilit() returns trigger language plpgsql set search_path = public as $$
begin
  if exists (select 1 from rapor where kontrol_id = old.kontrol_id and durum in ('ONAYLANDI', 'GECERSIZ')) then
    if tg_op = 'DELETE' then
      raise exception 'Onaylanmış raporun kontrol kaydı silinemez.' using errcode = 'VT004';
    end if;
    if (to_jsonb(new) - 'surum' - 'guncelleme_zamani') is distinct from (to_jsonb(old) - 'surum' - 'guncelleme_zamani') then
      raise exception 'Onaylanmış raporun kontrol kaydı değiştirilemez; revizyon açın.' using errcode = 'VT004';
    end if;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;

-- argüman: 'kontrol' (kontrol_id sütunu var) veya 'hesap' (hesap_id üzerinden)
create or replace function tg_detay_kilit() returns trigger language plpgsql set search_path = public as $$
declare v_row jsonb; v_kid bigint;
begin
  v_row := to_jsonb(case when tg_op = 'DELETE' then old else new end);
  if tg_argv[0] = 'hesap' then
    select kontrol_id into v_kid from cekis_hesabi where hesap_id = (v_row ->> 'hesap_id')::bigint;
  else
    v_kid := (v_row ->> 'kontrol_id')::bigint;
  end if;
  if v_kid is not null and exists (select 1 from rapor where kontrol_id = v_kid and durum in ('ONAYLANDI', 'GECERSIZ')) then
    raise exception 'Onaylanmış raporun ayrıntıları değiştirilemez; revizyon açın.' using errcode = 'VT004';
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;

create or replace function tg_rapor_kilit() returns trigger language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if old.durum <> 'TASLAK' then
      raise exception 'Onaylanmış veya geçersiz rapor silinemez.' using errcode = 'VT004';
    end if;
    return old;
  end if;
  if old.durum = 'GECERSIZ' then
    raise exception 'Geçersiz kılınmış rapor değiştirilemez.' using errcode = 'VT004';
  end if;
  if old.durum = 'ONAYLANDI' then
    if new.durum not in ('ONAYLANDI', 'GECERSIZ') then
      raise exception 'Onaylanmış rapor taslağa döndürülemez.' using errcode = 'VT004';
    end if;
    if (to_jsonb(new) - 'durum' - 'imzali_pdf_dosya_id' - 'surum' - 'guncelleme_zamani')
       is distinct from (to_jsonb(old) - 'durum' - 'imzali_pdf_dosya_id' - 'surum' - 'guncelleme_zamani') then
      raise exception 'Onaylanmış raporun içeriği değiştirilemez; revizyon açın.' using errcode = 'VT004';
    end if;
  end if;
  return new;
end $$;

create or replace function tg_rapor_denetim() returns trigger language plpgsql set search_path = public as $$
declare v_tur kontrol_turu; v_onceki rapor%rowtype;
  v_onay boolean := coalesce(current_setting('vt.onay', true), '') = 'on';
  v_arsiv boolean := coalesce(current_setting('vt.arsiv', true), '') = 'on';
begin
  select kontrol_turu into v_tur from kontrol where kontrol_id = new.kontrol_id;
  if fn_rapor_tipi_of(v_tur) <> new.rapor_tipi then
    raise exception 'Rapor tipi (%) kontrol türüyle (%) uyuşmuyor.', new.rapor_tipi, v_tur using errcode = 'VT005';
  end if;

  if tg_op = 'INSERT' then
    if new.durum = 'ONAYLANDI' and not v_arsiv then
      raise exception 'Rapor doğrudan onaylı eklenemez; onay yordamını kullanın.' using errcode = 'VT004';
    end if;
    if new.onceki_rapor_id is null then
      if new.revizyon_no <> 0 then
        raise exception 'İlk raporun revizyon numarası 0 olmalıdır.' using errcode = 'VT012';
      end if;
    else
      select * into v_onceki from rapor where rapor_id = new.onceki_rapor_id;
      if v_onceki.durum <> 'ONAYLANDI' then
        raise exception 'Yalnızca onaylı rapora revizyon açılabilir.' using errcode = 'VT012';
      end if;
      if v_onceki.rapor_no <> new.rapor_no or new.revizyon_no <> v_onceki.revizyon_no + 1 then
        raise exception 'Revizyon aynı rapor numarasını ve bir sonraki revizyon numarasını taşımalıdır.' using errcode = 'VT012';
      end if;
    end if;
  elsif new.durum = 'ONAYLANDI' and old.durum = 'TASLAK' and not v_onay then
    raise exception 'Rapor yalnızca onay yordamıyla onaylanabilir.' using errcode = 'VT004';
  end if;
  return new;
end $$;

-- rapor onaylanınca: önceki sürüm geçersiz, yeni bacada süreç tamamlandıysa statü MEVCUT
create or replace function tg_rapor_onay_sonrasi() returns trigger language plpgsql security definer set search_path = public as $$
declare v_baca bigint; v_sonuc kontrol_sonucu;
begin
  if new.durum <> 'ONAYLANDI' or (tg_op = 'UPDATE' and old.durum = 'ONAYLANDI') then return null; end if;
  if new.onceki_rapor_id is not null then
    update rapor set durum = 'GECERSIZ' where rapor_id = new.onceki_rapor_id and durum = 'ONAYLANDI';
  end if;
  if new.rapor_tipi = 'RPR004' then
    select baca_id, sonuc into v_baca, v_sonuc from kontrol where kontrol_id = new.kontrol_id;
    if v_sonuc = 'UYGUN' then
      update baca set baca_statusu = 'MEVCUT' where baca_id = v_baca and baca_statusu = 'YENI';
    end if;
  end if;
  return null;
end $$;

-- ---------- kullanıcı ----------
create or replace function tg_kullanici_denetim() returns trigger language plpgsql set search_path = public as $$
begin
  if old.rol = 'YONETICI' and old.durum = 'AKTIF' and old.aktif_mi
     and (new.durum <> 'AKTIF' or new.rol is distinct from 'YONETICI' or not new.aktif_mi)
     and not exists (select 1 from kullanici where kullanici_id <> old.kullanici_id and rol = 'YONETICI' and durum = 'AKTIF' and aktif_mi) then
    raise exception 'Sistemdeki son aktif yönetici pasife alınamaz veya rolü değiştirilemez.' using errcode = 'VT009';
  end if;
  return new;
end $$;

-- Supabase Auth'ta ilk girişte kullanıcı satırı "bekliyor" durumunda açılır (VG-105)
create or replace function tg_auth_yeni_kullanici() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into kullanici (auth_kullanici_id, eposta) values (new.id, lower(new.email))
  on conflict do nothing;
  return new;
end $$;

-- ---------- işlem günlüğü (VG-100) ----------
create or replace function tg_islem_logu() returns trigger language plpgsql security definer set search_path = public as $$
declare v_eski jsonb; v_yeni jsonb; v_pk text;
begin
  if tg_op <> 'INSERT' then v_eski := to_jsonb(old) - 'veri_goruntusu'; end if;
  if tg_op <> 'DELETE' then v_yeni := to_jsonb(new) - 'veri_goruntusu'; end if;
  if tg_op = 'UPDATE' and (v_eski - 'surum' - 'guncelleme_zamani') = (v_yeni - 'surum' - 'guncelleme_zamani') then
    return null;
  end if;
  v_pk := coalesce(v_yeni, v_eski) ->> tg_argv[0];
  insert into islem_logu (tablo_adi, kayit_anahtari, islem_turu, eski_deger, yeni_deger, kullanici_id)
  values (tg_table_name, v_pk, tg_op::islem_turu, v_eski, v_yeni, fn_kullanici_id());
  return null;
end $$;

create or replace function tg_log_degistirilemez() returns trigger language plpgsql as $$
begin
  raise exception 'İşlem günlüğü değiştirilemez ve silinemez.' using errcode = 'VT004';
end $$;

-- =====================================================================
-- Tetikleyicilerin bağlanması
-- =====================================================================
-- guncelleme_zamani
do $$ declare t text; begin
  foreach t in array array['bina','musteri','firma','personel','kullanici','baca','yakici_cihaz','baca_hatti','kontrol','rapor','sistem_parametresi'] loop
    execute format('create trigger tg_05_guncelleme before update on %I for each row execute function tg_guncelleme_zamani()', t);
  end loop;
end $$;

-- sürüm denetimi
create trigger tg_02_surum before update on kontrol for each row execute function tg_surum_denetimi();
create trigger tg_02_surum before update on rapor   for each row execute function tg_surum_denetimi();

-- normalizasyon
create trigger tg_04_normalize before insert or update on bina    for each row execute function tg_bina_normalize();
create trigger tg_04_normalize before insert or update on musteri for each row execute function tg_musteri_normalize();
create trigger tg_04_normalize before insert or update on firma   for each row execute function tg_firma_normalize();
create trigger tg_04_normalize before insert or update on personel for each row execute function tg_personel_normalize();

-- iş kuralları
create trigger tg_03_denetim before insert or update on baca    for each row execute function tg_baca_denetim();
create trigger tg_03_denetim before insert or update on kontrol for each row execute function tg_kontrol_denetim();
create trigger tg_03_denetim before insert or update on rapor   for each row execute function tg_rapor_denetim();
create trigger tg_03_tur_uyumu before insert or update on cekis_hesabi         for each row execute function tg_detay_tur_denetim();
create trigger tg_03_tur_uyumu before insert or update on kontrol_madde_sonucu for each row execute function tg_detay_tur_denetim();
create trigger tg_03_tur_uyumu before insert or update on sizdirmazlik_testi   for each row execute function tg_detay_tur_denetim();
create trigger tg_03_madde_aktif before insert or update of madde_id on kontrol_madde_sonucu for each row execute function tg_madde_aktif_denetim();
create trigger tg_03_denetim before update on kullanici for each row execute function tg_kullanici_denetim();
create trigger tg_93_genel_sonuc after insert or update or delete on cekis_yuk_degeri for each row execute function tg_cekis_genel_sonuc();

-- onaylı kayıt kilitleri
create trigger tg_01_kilit before update or delete on kontrol for each row execute function tg_kontrol_kilit();
create trigger tg_01_kilit before insert or update or delete on cekis_hesabi         for each row execute function tg_detay_kilit('kontrol');
create trigger tg_01_kilit before insert or update or delete on cekis_yuk_degeri      for each row execute function tg_detay_kilit('hesap');
create trigger tg_01_kilit before insert or update or delete on kontrol_madde_sonucu  for each row execute function tg_detay_kilit('kontrol');
create trigger tg_01_kilit before insert or update or delete on sizdirmazlik_testi    for each row execute function tg_detay_kilit('kontrol');
create trigger tg_01_kilit before insert or update or delete on kontrol_standart      for each row execute function tg_detay_kilit('kontrol');
create trigger tg_01_kilit before insert or update or delete on kontrol_notu          for each row execute function tg_detay_kilit('kontrol');
create trigger tg_01_kilit before update or delete on rapor for each row execute function tg_rapor_kilit();
create trigger tg_92_onay_sonrasi after insert or update of durum on rapor for each row execute function tg_rapor_onay_sonrasi();

-- Supabase Auth bağlantısı
create trigger tg_auth_yeni_kullanici after insert on auth.users for each row execute function tg_auth_yeni_kullanici();

-- işlem günlüğü
do $$ declare r record; begin
  for r in select * from (values
      ('bina','bina_id'),('musteri','musteri_id'),('firma','firma_id'),('personel','personel_id'),
      ('kullanici','kullanici_id'),('baca','baca_id'),('yakici_cihaz','cihaz_id'),('baca_hatti','hat_id'),
      ('hat_direnc_unsuru','direnc_id'),('kontrol','kontrol_id'),('rapor','rapor_id'),
      ('standart','standart_id'),('kontrol_maddesi','madde_id'),('not_sablonu','not_id'),
      ('sistem_parametresi','parametre_adi'),('ek_dosya','dosya_id')) as v(t, pk) loop
    execute format('create trigger tg_99_log after insert or update or delete on %I for each row execute function tg_islem_logu(%L)', r.t, r.pk);
  end loop;
end $$;
create trigger tg_01_degistirilemez before update or delete on islem_logu for each row execute function tg_log_degistirilemez();
