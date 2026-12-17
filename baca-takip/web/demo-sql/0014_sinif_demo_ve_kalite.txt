-- =====================================================================
-- 0014_sinif_demo_ve_kalite.sql  |  Sınıf sunumu araçları ve kalite eksikleri (17.12.2026)
--  1) sp_test_verisi_yukle / sp_tum_verileri_sifirla  — GEÇİCİ, sınıf sunumu için (aşağıdaki büyük uyarıya bakın)
--  2) NFR-11 / VG-38: reddedilen (hata verip geri alınan) denemeler hata_kaydi tablosuna yazılır (sp_hata_kaydet)
--  3) VG-33: adres kısaltması eklenince/değişince var olan binaların adres anahtarı yeniden hesaplanır
--  4) NFR-14: ad/adres sütunlarında Türkçe sıralama (ICU "tr-TR" harmanlaması; ICU yoksa atlanır)
-- Yeni hata kodu: VT015 — sınıf sunumu aracı koşulu sağlanmadı (test verisi zaten yüklü / sıfırlama onay metni hatalı).
-- Migrasyon tekrar çalıştırılabilir (canlı yamada da aynı metin kullanılır).
-- =====================================================================

-- =====================================================================
-- 2) Reddedilen denemelerin günlüğü (NFR-11, VG-38)
-- İşlem günlüğü (islem_logu) tetikleyicilerle yazılır; hata veren işlem geri alındığı için orada iz kalmaz.
-- İstemci, veri tabanı iş kuralı hatası aldığında (VT0xx, kısıt ihlali, 42501 yetki) ayrı bir çağrıyla
-- sp_hata_kaydet'i çağırır; kayıt kullanıcının kendi kimliğiyle yazılır, yalnız yönetici okur, kimse değiştiremez.
-- =====================================================================
create table if not exists hata_kaydi (
  hata_id      bigint       generated always as identity primary key,
  kullanici_id bigint       not null references kullanici (kullanici_id) on delete restrict,
  islem        varchar(120) not null,             -- ör. rpc:sp_raporu_onayla, ekle:bina, guncelle:baca
  sqlstate     varchar(5),                        -- VT004, 23505, 42501 …
  ileti        text         not null,
  ayrinti      jsonb,                             -- PostgreSQL ayrıntısı/ipucu ve kısaltılmış parametre özeti
  hata_zamani  timestamptz  not null default now()
);
create index if not exists ix_hata_kaydi_zaman on hata_kaydi (hata_zamani desc);
create index if not exists ix_hata_kaydi_kullanici on hata_kaydi (kullanici_id, hata_zamani desc);

alter table hata_kaydi enable row level security;
revoke all on hata_kaydi from anon, authenticated;
grant select on hata_kaydi to authenticated;       -- yazma yalnız sp_hata_kaydet ile
grant all on hata_kaydi to service_role;
drop policy if exists hata_kaydi_oku on hata_kaydi;
create policy hata_kaydi_oku on hata_kaydi for select to authenticated using ((select fn_yonetici_mi()));
drop trigger if exists tg_01_degistirilemez on hata_kaydi;
create trigger tg_01_degistirilemez before update or delete on hata_kaydi for each row execute function tg_log_degistirilemez();

create or replace function sp_hata_kaydet(p_islem text, p_sqlstate text, p_ileti text, p_ayrinti jsonb default null)
returns bigint
language plpgsql security definer set search_path = public as $$
declare v_kul bigint; v_id bigint; v_ayr jsonb := p_ayrinti;
begin
  select kullanici_id into v_kul from kullanici where auth_kullanici_id = auth.uid() and durum = 'AKTIF' and aktif_mi;
  if v_kul is null then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if coalesce(btrim(p_islem), '') = '' or coalesce(btrim(p_ileti), '') = '' then
    raise exception 'İşlem adı ve hata iletisi zorunludur.' using errcode = 'VT011';
  end if;
  -- taşkın koruması: bir kullanıcı dakikada en çok 60 kayıt yazar (fazlası sessizce atlanır)
  if (select count(*) from hata_kaydi where kullanici_id = v_kul and hata_zamani > now() - interval '1 minute') >= 60 then
    return null;
  end if;
  if v_ayr is not null and length(v_ayr::text) > 4000 then
    v_ayr := jsonb_build_object('kirpildi', true, 'ozet', left(v_ayr::text, 3900));
  end if;
  insert into hata_kaydi (kullanici_id, islem, sqlstate, ileti, ayrinti)
  values (v_kul, left(btrim(p_islem), 120),
          case when upper(btrim(coalesce(p_sqlstate, ''))) ~ '^[0-9A-Z]{5}$' then upper(btrim(p_sqlstate)) end,
          left(p_ileti, 2000), v_ayr)
  returning hata_id into v_id;
  return v_id;
end $$;

-- =====================================================================
-- 3) VG-33: kısaltma tablosu değişince adres anahtarlarının yeniden hesaplanması
-- adres_kisaltma'ya ekleme/güncelleme (silme yok) deyim düzeyinde AFTER tetikleyicisini çalıştırır. Anahtarı
-- değişen her bina güncellenir (tg_bina_normalize anahtarı yeniden kurar, tg_99_log günlüğe yazar). Yeni anahtar
-- aynı ilçedeki başka binanınkiyle çakışırsa o bina atlanır ve "cakisan" listesine girer (birleştirme adayı).
-- =====================================================================
create or replace function fn_adres_anahtarlarini_yenile_ic() returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare b record; v_say int := 0; v_cakisan jsonb := '[]'::jsonb; v_hedef bigint;
begin
  for b in select x.bina_id, x.ilce_id, x.adres_ham, x.yeni from (
             select bina_id, ilce_id, adres_ham, adres_normalize,
                    fn_bina_anahtar(mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no) as yeni from bina) x
            where x.yeni is distinct from x.adres_normalize order by x.bina_id loop
    begin
      update bina set adres_normalize = b.yeni where bina_id = b.bina_id;
      v_say := v_say + 1;
    exception when unique_violation then
      select bina_id into v_hedef from bina where ilce_id = b.ilce_id and adres_normalize = b.yeni and bina_id <> b.bina_id limit 1;
      v_cakisan := v_cakisan || jsonb_build_object('bina_id', b.bina_id, 'adres', b.adres_ham, 'ayni_anahtarli_bina_id', v_hedef);
    end;
  end loop;
  return jsonb_build_object('guncellenen', v_say, 'cakisan', v_cakisan);
end $$;

create or replace function tg_kisaltma_degisti() returns trigger
language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := fn_adres_anahtarlarini_yenile_ic();
  if jsonb_array_length(v -> 'cakisan') > 0 then
    raise notice 'Adres anahtarı yenilenirken % bina başka bir binayla çakıştı (birleştirme adayı).', jsonb_array_length(v -> 'cakisan');
  end if;
  return null;
end $$;
drop trigger if exists tg_95_anahtar_yenile on adres_kisaltma;
create trigger tg_95_anahtar_yenile after insert or update on adres_kisaltma
  for each statement execute function tg_kisaltma_degisti();

-- Tanımlar ekranı kısaltma kaydından sonra çağırır: tetikleyiciden kalan işi tamamlar ve çakışan binaları bildirir.
create or replace function sp_adres_anahtarlarini_yenile() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v jsonb; v_cak jsonb;
begin
  if not fn_rol_var('YONETICI') then
    raise exception 'Bu işlem için yönetici yetkisi gerekir.' using errcode = 'VT006';
  end if;
  v := fn_adres_anahtarlarini_yenile_ic();
  -- tetikleyicide atlanmış çakışmalar da raporlansın: anahtarı hâlâ hesaplanandan farklı olan binalar
  select coalesce(jsonb_agg(jsonb_build_object('bina_id', x.bina_id, 'adres', x.adres_ham,
           'ayni_anahtarli_bina_id', (select y.bina_id from bina y where y.ilce_id = x.ilce_id and y.adres_normalize = x.yeni and y.bina_id <> x.bina_id limit 1))
           order by x.bina_id), '[]'::jsonb)
    into v_cak
    from (select bina_id, ilce_id, adres_ham, adres_normalize, fn_bina_anahtar(mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no) as yeni from bina) x
   where x.yeni is distinct from x.adres_normalize;
  return jsonb_build_object('guncellenen', (v ->> 'guncellenen')::int, 'cakisan', v_cak);
end $$;

-- =====================================================================
-- 4) NFR-14: Türkçe sıralama
-- PostgREST/supabase-js listeyi sunucuda sıralar (order=adres_ham). Veri tabanının varsayılan harmanlaması
-- Türkçe harf sırasını bilmez (C'de Ç/Ş/Ö/Ü/İ sona düşer). ICU varsa "tr-TR" yerel ayarlı tr_siralama harmanlaması
-- açılır ve ekranlarda sıralanan ad/adres sütunlarına atanır. Bu sütunları kullanan görünümler (v_bina_ozet,
-- v_rapor_liste …) ALTER için geçici olarak kaldırılıp aynı tanım, seçenek (security_invoker) ve yetkilerle
-- yeniden kurulur; görünüm sütunları harmanlamayı tablodan devralır. Görünüm satır tipine bağlı başka nesne
-- varsa adım atlanır (hiçbir şey kaybolmaz). ICU yoksa (bazı yerel ortamlar) adım sessizce atlanır.
-- PGlite'ın ICU'sunda yalnız kök (root) veri vardır: Ç C'nin, Ş S'nin hemen ardından gelir ama O/Ö, I/İ ayrımı
-- Türkçe kuraldan farklı olabilir; Supabase'in ICU'su tam Türkçe kuralı uygular.
-- =====================================================================
do $$
declare
  v_hedef text[] := array['bina.adres_ham', 'bina.mahalle', 'bina.cadde_sokak', 'bina.bina_adi', 'musteri.ad_unvan',
                          'firma.unvan', 'personel.ad', 'personel.soyad', 'ilce.ilce_adi', 'il.il_adi', 'adres_kisaltma.acik_hali'];
  v_coll oid; v_sutun record; v_gorunum record; v_kalan int; v_tur int; v_hata text; v_acl record;
  v_degisecek int;
begin
  begin
    execute 'create collation if not exists tr_siralama (provider = icu, locale = ''tr-TR'')';
  exception when others then
    raise notice 'ICU harmanlaması oluşturulamadı, Türkçe sıralama atlandı: %', sqlerrm;
    return;
  end;
  select oid into v_coll from pg_collation where collname = 'tr_siralama' and collnamespace = 'public'::regnamespace;
  if v_coll is null then raise notice 'tr_siralama bulunamadı, atlandı.'; return; end if;

  create temporary table if not exists _tr_sutun (tablo text, sutun text, tip text) on commit drop;
  truncate _tr_sutun;
  insert into _tr_sutun
  select c.relname, a.attname, format_type(a.atttypid, a.atttypmod)
    from unnest(v_hedef) h
    join pg_class c on c.relname = split_part(h, '.', 1) and c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
    join pg_attribute a on a.attrelid = c.oid and a.attname = split_part(h, '.', 2) and not a.attisdropped
   where a.attcollation <> v_coll;
  select count(*) into v_degisecek from _tr_sutun;
  if v_degisecek = 0 then return; end if;   -- zaten uygulanmış

  -- bu tablolara (doğrudan veya görünüm üzerinden) bağlı bütün görünümler
  create temporary table if not exists _tr_gorunum (oid oid, sema text, ad text, tanim text, secenek text[], acl aclitem[], aciklama text, kuruldu boolean) on commit drop;
  truncate _tr_gorunum;
  insert into _tr_gorunum
  with recursive bag(oid) as (
    select distinct r.ev_class from pg_depend d join pg_rewrite r on r.oid = d.objid
     where d.classid = 'pg_rewrite'::regclass and d.refclassid = 'pg_class'::regclass
       and d.refobjid in (select ('public.' || quote_ident(tablo))::regclass::oid from _tr_sutun)
       and r.ev_class <> d.refobjid
    union
    select r.ev_class from bag join pg_depend d on d.refobjid = bag.oid and d.refclassid = 'pg_class'::regclass and d.classid = 'pg_rewrite'::regclass
      join pg_rewrite r on r.oid = d.objid where r.ev_class <> bag.oid)
  select c.oid, n.nspname, c.relname, pg_get_viewdef(c.oid, true), c.reloptions, c.relacl, obj_description(c.oid, 'pg_class'), false
    from bag join pg_class c on c.oid = bag.oid and c.relkind = 'v' join pg_namespace n on n.oid = c.relnamespace;

  -- güvenlik: görünüm satır tipine bağlı fonksiyon vb. varsa (DROP CASCADE onları da silerdi) adım atlanır
  if exists (select 1 from pg_depend d join pg_class c on c.reltype = d.refobjid
              where d.refclassid = 'pg_type'::regclass and c.oid in (select oid from _tr_gorunum) and d.deptype = 'n') then
    raise notice 'Görünüm satır tipine bağlı nesne var; Türkçe sıralama atlandı.';
    return;
  end if;

  for v_gorunum in select * from _tr_gorunum loop
    execute format('drop view if exists %I.%I cascade', v_gorunum.sema, v_gorunum.ad);
  end loop;
  for v_sutun in select * from _tr_sutun loop
    execute format('alter table public.%I alter column %I type %s collate public.tr_siralama', v_sutun.tablo, v_sutun.sutun, v_sutun.tip);
  end loop;

  -- yeniden kurulum: bağımlılık sırası bilinmediği için kurulamayan görünüm bir sonraki turda denenir
  for v_tur in 1..10 loop
    for v_gorunum in select * from _tr_gorunum where not kuruldu loop
      begin
        execute format('create view %I.%I %s as %s', v_gorunum.sema, v_gorunum.ad,
                       case when v_gorunum.secenek is null then '' else 'with (' || array_to_string(v_gorunum.secenek, ', ') || ')' end,
                       v_gorunum.tanim);
        update _tr_gorunum set kuruldu = true where oid = v_gorunum.oid;
      exception when others then v_hata := sqlerrm;
      end;
    end loop;
    select count(*) into v_kalan from _tr_gorunum where not kuruldu;
    exit when v_kalan = 0;
  end loop;
  if v_kalan > 0 then
    raise exception 'Türkçe sıralama: % görünüm yeniden kurulamadı (%).', v_kalan, v_hata;
  end if;

  -- yetkiler ve açıklamalar eski hâline getirilir (varsayılan yetkiler kaldırılıp eskiler verilir)
  for v_gorunum in select g.*, c.relacl as yeni_acl, c.relowner from _tr_gorunum g
                     join pg_class c on c.relname = g.ad and c.relnamespace = g.sema::regnamespace and c.relkind = 'v' loop
    for v_acl in select distinct grantee from aclexplode(v_gorunum.yeni_acl) where grantee <> v_gorunum.relowner loop
      execute format('revoke all on %I.%I from %s', v_gorunum.sema, v_gorunum.ad,
                     case when v_acl.grantee = 0 then 'public' else quote_ident(pg_get_userbyid(v_acl.grantee)) end);
    end loop;
    for v_acl in select grantee, privilege_type from aclexplode(v_gorunum.acl) where grantee <> v_gorunum.relowner loop
      execute format('grant %s on %I.%I to %s', v_acl.privilege_type, v_gorunum.sema, v_gorunum.ad,
                     case when v_acl.grantee = 0 then 'public' else quote_ident(pg_get_userbyid(v_acl.grantee)) end);
    end loop;
    if v_gorunum.aciklama is not null then
      execute format('comment on view %I.%I is %L', v_gorunum.sema, v_gorunum.ad, v_gorunum.aciklama);
    end if;
  end loop;
  raise notice 'Türkçe sıralama: % sütun, % görünüm yeniden kuruldu.', v_degisecek, (select count(*) from _tr_gorunum);
end $$;

-- =====================================================================
-- 1) SINIF SUNUMU ARAÇLARI
-- #####################################################################
-- ##  GEÇİCİDİR — FİRMAYA TESLİMDEN ÖNCE KALDIRILACAKTIR.                                          ##
-- ##  Projenin "hiçbir tabloda DELETE yok, onaylı kayıt değişmez" kuralına bilinçli bir istisnadır:  ##
-- ##  sınıfta uydurma veriyle anlatıp aynı veri tabanını firmaya boş teslim etmek için yazıldı.      ##
-- ##  Kaldırma: supabase/guncellemeler/teslim_oncesi_sifirlamayi_kaldir.sql (+ tanimlar.js'te        ##
-- ##  SINIF_SUNUMU = false). İş kuralları kalıcı olarak gevşetilmez: tetikleyiciler çalışır; onay     ##
-- ##  yalnız onay yordamının kullandığı işlem içi vt.onay bayrağıyla yapılır.                         ##
-- #####################################################################
-- Test verisi auth.users'a kullanıcı EKLEMEZ. Kontrolü yapan: varsa aktif bir muayene mühendisinin personeli,
-- yoksa "(test)" unvanlı uydurma personel; onaylayan: onay yetkili, yapandan FARKLI personel (ikinci göz, VG-60).
-- Bütün adlar, telefonlar (0555 000 00 xx) ve e-postalar (@ornek.test) uydurmadır.
-- =====================================================================

-- iç yardımcı: bir kontrolü ayrıntılarıyla açar; hedefe göre taslak rapor üretir ve/veya onaylar
create or replace function fn_test_kontrol(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_tarih date := current_date - (p ->> 'gun')::int;
  v_tur kontrol_turu := (p ->> 'tur')::kontrol_turu;
  v_hedef text := coalesce(p ->> 'hedef', 'ONAYLI');
  v_kid bigint; v_rid bigint; v_hesap bigint; v_guc numeric; v_rakim numeric; v_tip rapor_tipi; v_rapor_tarihi date;
  v_ud boolean := coalesce((p ->> 'ud')::boolean, false);
  v_cekis_ud boolean := coalesce((p ->> 'cekis_ud')::boolean, false);
begin
  insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, talep_eden_firma_id, talep_tarihi, muayene_tarihi,
                       yapan_personel_id, sonuc_aciklamasi, olusturan_kullanici_id)
  values ((p ->> 'baca')::bigint, (p ->> 'musteri')::bigint, v_tur, coalesce(p ->> 'talep', 'SAHSI')::talep_kaynagi,
          nullif(p ->> 'firma', '')::bigint, v_tarih - 7, v_tarih, (p ->> 'yapan')::bigint, p ->> 'aciklama', (p ->> 'kul')::bigint)
  returning kontrol_id into v_kid;

  -- varsayılan standartlar (FR-27) ve varsayılan notlar
  insert into kontrol_standart (kontrol_id, standart_id)
  select v_kid, s.standart_id from standart s
   where s.aktif_mi and case v_tur when 'PROJE' then s.proje_varsayilan when 'MONTAJ' then s.montaj_varsayilan
                                   when 'PERIYODIK' then s.periyodik_varsayilan else s.sizdirmazlik_varsayilan end;
  insert into kontrol_notu (kontrol_id, not_id, sira_no)
  select v_kid, n.not_id, (row_number() over (order by n.not_id))::smallint from not_sablonu n where n.aktif_mi and n.varsayilan_mi;

  -- kontrol listesi (montaj, periyodik): açık taslakta yalnız ilk 6 madde işaretli
  if v_tur in ('MONTAJ', 'PERIYODIK') then
    insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_kid, m.madde_id,
           case when v_ud and m.sira_no = (select min(sira_no) from kontrol_maddesi where aktif_mi and sira_no >= 6) then 'UD'::madde_sonucu
                else 'U'::madde_sonucu end,
           case when v_ud and m.sira_no = (select min(sira_no) from kontrol_maddesi where aktif_mi and sira_no >= 6)
                then 'Birleşim yerinde is izi ve gaz kaçağı belirtisi görüldü.' end
      from kontrol_maddesi m
     where m.aktif_mi and (v_hedef <> 'ACIK' or m.sira_no <= (select min(sira_no) + 5 from kontrol_maddesi where aktif_mi));
  end if;

  -- çekiş hesabı (proje ve periyodik zorunlu): baca cihazlarının toplam gücüyle
  if v_tur in ('PROJE', 'PERIYODIK') then
    select coalesce(sum(c.isil_guc_kcal_h * c.cihaz_sayisi) / 859.845, 24), max(bi.rakim)
      into v_guc, v_rakim
      from baca b join bina bi on bi.bina_id = b.bina_id left join yakici_cihaz c on c.baca_id = b.baca_id and c.aktif_mi
     where b.baca_id = (p ->> 'baca')::bigint;
    insert into cekis_hesabi (kontrol_id, yazilim_surumu, hesap_tarihi, guzergah, hava_temini, mekan, rakim, guvenlik_se, duzeltme_sh,
                              t_baca_agzi, t_disarida, isletme_turu)
    values (v_kid, '3.4', v_tarih - case when v_tur = 'PROJE' then 2 else 0 end, 'BINA_DISINDA', 'Dışarıdan', 'Kazan dairesi',
            coalesce(v_rakim, 790), 1.2, 1.0, 4, -3, 'Kesintili')
    returning hesap_id into v_hesap;
    insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, co2_orani, atik_gaz_sicakligi, basinc_sarti, basinc_uygun,
                                  negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
    values (v_hesap, 'TAM_YUK', round(v_guc, 2), 9.1, 150, 9.6, true, 5.4, true, 14.5, true, 3.2),
           (v_hesap, 'KISMI_YUK', round(v_guc * 0.35, 2), 8.2, 104, 4.1, true, 1.9, true,
            case when v_cekis_ud then -3.5 else 6.5 end, not v_cekis_ud, 1.4);
  end if;

  if v_tur = 'SIZDIRMAZLIK' then
    insert into sizdirmazlik_testi (kontrol_id, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi,
                                    test_basinci, baca_capi, test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak)
    values (v_kid, 'Örnek Ölçüm', 'SZ-200', 'TEST-0001', v_tarih - 60, 'Basınç düşümü', 200, 200, 14.5, 'M3_H', 0.500, 0.210);
  end if;

  if v_hedef = 'ACIK' then return jsonb_build_object('kontrol_id', v_kid); end if;

  -- taslak rapor (sp_rapor_olustur ile aynı adımlar; numara rapor tarihinin yılından)
  update kontrol set sonuc = fn_kontrol_sonuc_hesapla(v_kid) where kontrol_id = v_kid;
  v_tip := fn_rapor_tipi_of(v_tur);
  v_rapor_tarihi := least(v_tarih + 1, current_date);
  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, dogrulama_kodu)
  values (v_kid, sp_rapor_no_uret(v_tip, extract(year from v_rapor_tarihi)::int), v_tip, v_rapor_tarihi, fn_dogrulama_kodu())
  returning rapor_id into v_rid;

  if v_hedef = 'ONAYLI' then
    perform fn_test_rapor_onayla(v_rid, (p ->> 'onaylayan')::bigint);
  end if;
  return jsonb_build_object('kontrol_id', v_kid, 'rapor_id', v_rid);
end $$;

-- iç yardımcı: sp_raporu_onayla'nın adımları (sonuç, onaylayan, değişmez kopya); onay zamanı rapor tarihinin öğleden sonrası
create or replace function fn_test_rapor_onayla(p_rapor_id bigint, p_onaylayan bigint) returns void
language plpgsql security definer set search_path = public as $$
declare r rapor%rowtype;
begin
  select * into r from rapor where rapor_id = p_rapor_id for update;
  update kontrol set sonuc = fn_kontrol_sonuc_hesapla(r.kontrol_id), onaylayan_personel_id = p_onaylayan, durum = 'TAMAMLANDI'
   where kontrol_id = r.kontrol_id;
  if r.onceki_rapor_id is not null then
    update rapor set durum = 'GECERSIZ' where rapor_id = r.onceki_rapor_id and durum = 'ONAYLANDI';
  end if;
  perform set_config('vt.onay', 'on', true);
  update rapor set durum = 'ONAYLANDI', onay_zamani = (r.rapor_tarihi + time '15:30')::timestamptz,
                   veri_goruntusu = fn_rapor_goruntusu(r.kontrol_id)
   where rapor_id = p_rapor_id;
  perform set_config('vt.onay', 'off', true);
end $$;

-- iç yardımcı: sp_revizyon_ac'ın adımları (kontrol ve ayrıntılar kopyalanır, aynı numaranın sonraki revizyonu)
create or replace function fn_test_revizyon(p_rapor_id bigint, p_gerekce text, p_kul bigint, p_gun_sonra int) returns bigint
language plpgsql security definer set search_path = public as $$
declare r rapor%rowtype; k kontrol%rowtype; v_yk bigint; v_yr bigint; v_eh bigint; v_yh bigint;
begin
  select * into r from rapor where rapor_id = p_rapor_id;
  select * into k from kontrol where kontrol_id = r.kontrol_id;
  insert into kontrol (baca_id, musteri_id, kontrol_turu, onceki_kontrol_id, talep_kaynagi, talep_eden_firma_id, talep_tarihi,
                       muayene_tarihi, yapan_personel_id, sonuc_aciklamasi, revizyon_mu, olusturan_kullanici_id)
  values (k.baca_id, k.musteri_id, k.kontrol_turu, k.kontrol_id, k.talep_kaynagi, k.talep_eden_firma_id, k.talep_tarihi,
          k.muayene_tarihi, k.yapan_personel_id, k.sonuc_aciklamasi, true, p_kul)
  returning kontrol_id into v_yk;
  insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_yk, madde_id, sonuc, aciklama from kontrol_madde_sonucu where kontrol_id = k.kontrol_id;
  insert into kontrol_standart (kontrol_id, standart_id) select v_yk, standart_id from kontrol_standart where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, not_id, serbest_metin, sira_no)
    select v_yk, not_id, serbest_metin, sira_no from kontrol_notu where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, serbest_metin, sira_no)
    values (v_yk, 'Revizyon gerekçesi: ' || p_gerekce, coalesce((select max(sira_no) from kontrol_notu where kontrol_id = v_yk), 0) + 1);
  select hesap_id into v_eh from cekis_hesabi where kontrol_id = k.kontrol_id;
  if v_eh is not null then
    insert into cekis_hesabi (kontrol_id, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, guzergah, hava_temini, mekan,
                              rakim, guvenlik_se, duzeltme_sh, t_baca_agzi, t_disarida, isletme_turu)
      select v_yk, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, guzergah, hava_temini, mekan,
             rakim, guvenlik_se, duzeltme_sh, t_baca_agzi, t_disarida, isletme_turu from cekis_hesabi where hesap_id = v_eh
      returning hesap_id into v_yh;
    insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, co2_orani, atik_gaz_sicakligi, basinc_sarti, basinc_uygun,
                                  negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
      select v_yh, yuk_durumu, nominal_guc_kw, co2_orani, atik_gaz_sicakligi, basinc_sarti, basinc_uygun,
             negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi from cekis_yuk_degeri where hesap_id = v_eh;
  end if;
  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, revizyon_no, onceki_rapor_id, dogrulama_kodu)
  values (v_yk, r.rapor_no, r.rapor_tipi, least(r.rapor_tarihi + p_gun_sonra, current_date), r.revizyon_no + 1, r.rapor_id, fn_dogrulama_kodu())
  returning rapor_id into v_yr;
  return v_yr;
end $$;

create or replace function sp_test_verisi_yukle() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint; v_muh bigint; v_onay bigint; v_olusturan bigint; v_firma bigint;
  f_gaz bigint; f_mont1 bigint; f_mont2 bigint; f_imal bigint;
  m bigint[]; bi bigint[]; ba bigint[]; o int; t int; s int;
  r jsonb; v_rev bigint; v_hat bigint;
begin
  if not fn_rol_var('YONETICI') then
    raise exception 'Test verisini yalnız aktif yönetici yükleyebilir.' using errcode = 'VT006';
  end if;
  perform pg_advisory_xact_lock(hashtext('sp_test_verisi_yukle'));
  if exists (select 1 from musteri where eposta like '%@ornek.test') or exists (select 1 from firma where eposta like '%@ornek.test') then
    raise exception 'Test verisi zaten yüklü. Yeniden yüklemek için önce "Tüm verileri sıfırla" kullanın.' using errcode = 'VT015';
  end if;
  v_kul := fn_kullanici_id();
  select ilce_id into o from ilce where il_id = 26 and ilce_adi = 'Odunpazarı';
  select ilce_id into t from ilce where il_id = 26 and ilce_adi = 'Tepebaşı';
  select ilce_id into s from ilce where il_id = 26 and ilce_adi = 'Sivrihisar';
  if o is null or t is null or s is null then
    raise exception 'Eskişehir ilçe tanımları (Odunpazarı, Tepebaşı, Sivrihisar) bulunamadı.' using errcode = 'VT011';
  end if;

  -- ---------- personel: yapan ve onaylayan (ikisi farklı kişi) ----------
  v_firma := coalesce((select firma_id from firma where firma_turu = 'MUAYENE' and aktif_mi order by firma_id limit 1),
                      (select p.firma_id from kullanici k join personel p on p.personel_id = k.personel_id where k.kullanici_id = v_kul));
  select p.personel_id, k.kullanici_id into v_muh, v_olusturan
    from kullanici k join personel p on p.personel_id = k.personel_id
   where k.durum = 'AKTIF' and k.aktif_mi and p.aktif_mi and k.rol = 'MUAYENE_MUHENDISI' order by k.kullanici_id limit 1;
  if v_muh is null then
    insert into personel (firma_id, ad, soyad, unvan, myk_seviye, myk_belge_no, myk_belge_gecerlilik)
    values (v_firma, 'Deniz', 'Örnekçi', 'Muayene Mühendisi (test)', 'SEVIYE_4', 'MYK-TEST-01', current_date + 700)
    returning personel_id into v_muh;
  end if;
  select p.personel_id into v_onay
    from kullanici k join personel p on p.personel_id = k.personel_id
   where k.durum = 'AKTIF' and k.aktif_mi and p.aktif_mi and p.onay_yetkisi and k.rol = 'ONAY_MUHENDISI' and p.personel_id <> v_muh
   order by k.kullanici_id limit 1;
  if v_onay is null then
    select personel_id into v_onay from personel where aktif_mi and onay_yetkisi and personel_id <> v_muh order by personel_id limit 1;
  end if;
  if v_onay is null then
    insert into personel (firma_id, ad, soyad, unvan, myk_seviye, myk_belge_no, myk_belge_gecerlilik, onay_yetkisi)
    values (v_firma, 'Ece', 'Denemeci', 'Onay Mühendisi (test)', 'SEVIYE_4', 'MYK-TEST-02', current_date + 700, true)
    returning personel_id into v_onay;
  end if;
  v_olusturan := coalesce(v_olusturan, v_kul);

  -- ---------- firmalar ----------
  insert into firma (unvan, firma_turu, vergi_no, telefon, eposta, adres) values
    ('Porsuk Doğal Gaz Dağıtım A.Ş. (Örnek)', 'GAZ_DAGITIM', null, '02220000101', 'talep@porsukgaz.ornek.test', 'Odunpazarı / Eskişehir')
    returning firma_id into f_gaz;
  insert into firma (unvan, firma_turu, telefon, eposta, adres) values
    ('Kalaba Baca Montaj Ltd. Şti. (Örnek)', 'MONTAJ', '02220000102', 'bilgi@kalababaca.ornek.test', 'Tepebaşı / Eskişehir')
    returning firma_id into f_mont1;
  insert into firma (unvan, firma_turu, telefon, eposta, adres) values
    ('Kuzey Isı Baca İmalat ve Montaj (Örnek)', 'IMALAT_MONTAJ', '02220000103', 'iletisim@kuzeyisi.ornek.test', 'OSB / Eskişehir')
    returning firma_id into f_mont2;
  insert into firma (unvan, firma_turu, telefon, eposta, adres) values
    ('Atlas Paslanmaz Baca Sanayi (Örnek)', 'IMALAT', '02220000104', 'satis@atlasbaca.ornek.test', 'OSB / Eskişehir')
    returning firma_id into f_imal;

  -- ---------- müşteriler (6 ve 7 aynı ad: olası mükerrer müşteri örneği) ----------
  with x as (
    insert into musteri (musteri_tipi, ad_unvan, telefon, eposta) values
      ('KURUM', 'Kartal Apartmanı Yönetimi',        '05550000001', 'kartal.apt@ornek.test'),
      ('KURUM', 'Defne Sitesi Yönetimi',            '05550000002', 'defne.site@ornek.test'),
      ('KURUM', 'Mavi Yapı İnşaat Ltd. Şti. (Örnek)', '05550000003', 'proje@maviyapi.ornek.test'),
      ('SAHIS', 'Cem Örnek',                        '05550000004', 'cem.ornek@ornek.test'),
      ('SAHIS', 'Ömer Deneme',                      '05550000009', 'omer.deneme@ornek.test'),
      ('SAHIS', 'Elif Deneme',                      '05550000005', 'elif.deneme@ornek.test'),
      ('SAHIS', 'ELİF DENEME',                      '05550000006', 'elif.d@ornek.test'),
      ('SAHIS', 'Şule Örnekoğlu',                   '05550000007', 'sule.ornekoglu@ornek.test'),
      ('KURUM', 'Ilgaz Konutları Yönetimi',         '05550000008', 'ilgaz.konut@ornek.test')
    returning musteri_id)
  select array_agg(musteri_id order by musteri_id) into m from x;

  -- ---------- binalar (2↔1 ve 4↔3 aynı adresin farklı yazımı: benzer bina / mükerrer örneği) ----------
  with x as (
    insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no, bina_adi, adres_ham, adres_normalize, rakim) values
      (o, 'Emek Mah.',        'Lale Sk.',        '14',  null, 'Kartal Apartmanı',        '', '', 800),
      (o, 'Emek Mahallesi',   'Lale Sokağı',     '14A', null, null,                      '', '', 800),
      (t, 'Batıkent Mah.',    'Çamlık Cd.',      '7',   null, 'Defne Sitesi A Blok',     '', '', 790),
      (t, 'Batikent Mh.',     'Camlik Caddesi',  '7',   '2',  null,                      '', '', 790),
      (t, 'Şirintepe Mah.',   'Papatya Sk.',     '22',  null, null,                      '', '', 785),
      (o, 'Vişnelik Mah.',    'Kızılcık Sk.',    '3',   null, null,                      '', '', 805),
      (o, 'Akarbaşı Mah.',    'Menekşe Sk.',     '9',   null, 'Ilgaz Konutları A Blok',  '', '', 795),
      (t, 'Yenidoğan Mah.',   'Ihlamur Sk.',     '5',   null, null,                      '', '', 790),
      (o, 'Gökmeydan Mah.',   'Sedir Cd.',       '31',  null, 'Ilgaz Konutları B Blok',  '', '', 800),
      (t, 'Çamlıca Mah.',     'Atlas Cd.',       '120', null, 'Mavi Yapı Rezidans',      '', '', 795),
      (t, 'Çamlıca Mah.',     'Atlas Cd.',       '122', null, 'Mavi Yapı Rezidans 2',    '', '', 795),
      (s, 'Yunus Emre Mah.',  'Pınar Sk.',       '4',   null, null,                      '', '', 1015)
    returning bina_id)
  select array_agg(bina_id order by bina_id) into bi from x;

  -- ---------- bacalar: 1–10 mevcut, 11–15 yeni (proje → montaj → sızdırmazlık süreci) ----------
  with x as (
    insert into baca (bina_id, baca_tanimi, tesisat_no, abone_no, yakma_tertibati, baca_konumu, baca_statusu,
                      montajci_firma_id, imalatci_firma_id, montaj_tarihi) values
      (bi[1],  'Kombi bacası',         '400101', 'A-90101', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[3],  'Kazan dairesi bacası', '400102', 'A-90102', 'B_TIPI', 'BINA_ICI',  'MEVCUT', null, null, null),
      (bi[5],  'Kombi bacası',         '400103', 'A-90103', 'C_TIPI', 'SAFT_ICI',  'MEVCUT', null, null, null),
      (bi[6],  'Kombi bacası',         '400104', 'A-90104', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[7],  'Ortak baca',           '400105', 'A-90105', 'B_TIPI', 'SAFT_ICI',  'MEVCUT', null, null, null),
      (bi[8],  'Kombi bacası',         '400106', 'A-90106', 'C_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[2],  'Daire bacası',         '400107', 'A-90107', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[4],  'Daire bacası',         '400108', 'A-90108', 'C_TIPI', 'SAFT_ICI',  'MEVCUT', null, null, null),
      (bi[9],  'Kazan bacası 1',       '400109', 'A-90109', 'B_TIPI', 'BINA_ICI',  'MEVCUT', null, null, null),
      (bi[9],  'Kazan bacası 2',       '400110', 'A-90110', 'B_TIPI', 'BINA_ICI',  'MEVCUT', null, null, null),
      (bi[10], 'A Blok ana baca',      '400111', null,      'B_TIPI', 'BINA_DISI', 'YENI',   f_mont1, f_imal,  current_date - 160),
      (bi[10], 'B Blok ana baca',      '400112', null,      'B_TIPI', 'BINA_DISI', 'YENI',   f_mont1, f_imal,  current_date - 70),
      (bi[11], 'Ana baca',             '400113', null,      'B_TIPI', 'BINA_DISI', 'YENI',   f_mont2, f_mont2, current_date - 210),
      (bi[12], 'Kombi bacası',         '400114', null,      'C_TIPI', 'BINA_DISI', 'YENI',   f_mont2, f_mont2, null),
      (bi[11], 'Ek baca',              '400115', null,      'B_TIPI', 'SAFT_ICI',  'YENI',   f_mont1, f_imal,  current_date - 140)
    returning baca_id)
  select array_agg(baca_id order by baca_id) into ba from x;

  insert into yakici_cihaz (baca_id, marka, model, yakit_turu, isil_guc_deger, isil_guc_birim, atik_gaz_sicakligi, cikis_capi, cihaz_sayisi, brulor_tipi, seri_no)
  values (ba[1],  'Bosch',     'Condens 2500 W',  'DOGALGAZ', 24,    'KW',     110, 80,  1, 'YOGUSMALI',  'TST-0001'),
         (ba[2],  'Viessmann', 'Vitoplex 100',    'DOGALGAZ', 120,   'KW',     160, 200, 1, 'UFLEMELI',   'TST-0002'),
         (ba[3],  'Vaillant',  'ecoTEC plus',     'DOGALGAZ', 20640, 'KCAL_H', 105, 60,  1, 'YOGUSMALI',  'TST-0003'),
         (ba[4],  'Baymak',    'Duotec',          'DOGALGAZ', 28,    'KW',     115, 80,  1, 'ATMOSFERIK', 'TST-0004'),
         (ba[5],  'Buderus',   'Logamax plus',    'DOGALGAZ', 45,    'KW',     120, 100, 2, 'YOGUSMALI',  'TST-0005'),
         (ba[6],  'ECA',       'Proteus Premix',  'DOGALGAZ', 24,    'KW',     108, 80,  1, 'YOGUSMALI',  'TST-0006'),
         (ba[7],  'Demirdöküm','Atromix',         'DOGALGAZ', 24,    'KW',     112, 80,  1, 'ATMOSFERIK', 'TST-0007'),
         (ba[8],  'Ariston',   'Clas One',        'LPG',      30,    'KW',     115, 80,  1, 'YOGUSMALI',  'TST-0008'),
         (ba[9],  'Viessmann', 'Vitocrossal 200', 'DOGALGAZ', 250,   'KW',     150, 250, 1, 'UFLEMELI',   'TST-0009'),
         (ba[10], 'Viessmann', 'Vitocrossal 200', 'DOGALGAZ', 250,   'KW',     150, 250, 1, 'UFLEMELI',   'TST-0010'),
         (ba[11], 'Buderus',   'Logano G234',     'DOGALGAZ', 300,   'KW',     170, 250, 1, 'UFLEMELI',   'TST-0011'),
         (ba[12], 'Buderus',   'Logano G234',     'DOGALGAZ', 150,   'KW',     165, 200, 1, 'UFLEMELI',   'TST-0012'),
         (ba[13], 'Bosch',     'Condens 7000 F',  'DOGALGAZ', 75,    'KW',     130, 150, 1, 'YOGUSMALI',  'TST-0013'),
         (ba[14], 'Vaillant',  'ecoTEC pro',      'DOGALGAZ', 24,    'KW',     105, 60,  1, 'YOGUSMALI',  'TST-0014'),
         (ba[15], 'Baymak',    'Lambert',         'SIVI_YAKIT', 60,  'KW',     190, 150, 1, 'UFLEMELI',   'TST-0015');

  -- baca hatları ve direnç unsurları
  insert into baca_hatti (baca_id, hat_tipi, model, cap, etkili_yukseklik, toplam_uzunluk, malzeme, et_kalinligi, puruzluluk)
  values (ba[2],  'DIKEY', 'Çift cidarlı çelik', 200, 18.0, 18.6, 'Paslanmaz çelik 316L', 0.8, 0.001),
         (ba[9],  'DIKEY', 'Çift cidarlı çelik', 250, 21.5, 22.4, 'Paslanmaz çelik 316L', 0.8, 0.001),
         (ba[11], 'DIKEY', 'Çift cidarlı çelik', 250, 14.5, 15.2, 'Paslanmaz çelik 316L', 0.8, 0.001),
         (ba[13], 'DIKEY', 'Çift cidarlı çelik', 150, 12.0, 12.8, 'Paslanmaz çelik 316L', 0.6, 0.001);
  insert into baca_hatti (baca_id, hat_tipi, model, cap, etkili_yukseklik, toplam_uzunluk, malzeme, et_kalinligi, puruzluluk)
  values (ba[11], 'YATAY', 'Bağlantı borusu', 250, 0, 1.2, 'Paslanmaz çelik 316L', 0.8, 0.001) returning hat_id into v_hat;
  insert into hat_direnc_unsuru (hat_id, unsur_tipi, adet) values (v_hat, 'DIRSEK_90', 1), (v_hat, 'T_PARCASI_87', 1);

  -- ---------- kontroller ve raporlar ----------
  -- periyodik: vadesi yaklaşan (350 gün önce), vadesi geçmiş (400), uygun değil (120), revizyonlu (300), onay bekleyen (3), açık taslak (1)
  perform fn_test_kontrol(jsonb_build_object('baca', ba[1], 'musteri', m[1], 'tur', 'PERIYODIK', 'gun', 350, 'talep', 'GAZ_DAGITIM', 'firma', f_gaz,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[2], 'musteri', m[2], 'tur', 'PERIYODIK', 'gun', 400, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[3], 'musteri', m[8], 'tur', 'PERIYODIK', 'gun', 120, 'ud', true,
                                             'aciklama', 'Baca birleşim yerinde sızdırmazlık sorunu; onarım sonrası yeniden muayene gerekir.',
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  r := fn_test_kontrol(jsonb_build_object('baca', ba[4], 'musteri', m[4], 'tur', 'PERIYODIK', 'gun', 300, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  v_rev := fn_test_revizyon((r ->> 'rapor_id')::bigint, 'Müşteri adı rapora eksik yazılmıştı; düzeltildi.', v_olusturan, 6);
  perform fn_test_rapor_onayla(v_rev, v_onay);
  perform fn_test_kontrol(jsonb_build_object('baca', ba[5], 'musteri', m[9], 'tur', 'PERIYODIK', 'gun', 3, 'hedef', 'TASLAK', 'yapan', v_muh, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[6], 'musteri', m[5], 'tur', 'PERIYODIK', 'gun', 1, 'hedef', 'ACIK', 'yapan', v_muh, 'kul', v_olusturan));
  -- çekiş hesabı uygun değil (kısmi yükte sıcaklık şartı) → kontrol uygun değil
  perform fn_test_kontrol(jsonb_build_object('baca', ba[7], 'musteri', m[6], 'tur', 'PERIYODIK', 'gun', 200, 'cekis_ud', true,
                                             'aciklama', 'Kısmi yükte atık gaz sıcaklığı yoğuşma sınırının altında kalıyor; baca yalıtımı yenilenmeli.',
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[8], 'musteri', m[7], 'tur', 'SIZDIRMAZLIK', 'gun', 45, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[9], 'musteri', m[9], 'tur', 'PERIYODIK', 'gun', 370, 'talep', 'GAZ_DAGITIM', 'firma', f_gaz,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[10], 'musteri', m[9], 'tur', 'PERIYODIK', 'gun', 340, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));

  -- yeni bacalar: proje onaylı ama 150 gündür montaj yok (VG-88); proje+montaj onaylı (sızdırmazlık bekliyor);
  -- tam süreç (sızdırmazlık onayıyla baca MEVCUT olur); proje raporu onay bekliyor; montajdan 110 gün sonra hâlâ sızdırmazlık yok (VG-88)
  perform fn_test_kontrol(jsonb_build_object('baca', ba[11], 'musteri', m[3], 'tur', 'PROJE', 'gun', 150, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[12], 'musteri', m[3], 'tur', 'PROJE', 'gun', 60, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[12], 'musteri', m[3], 'tur', 'MONTAJ', 'gun', 20, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[13], 'musteri', m[3], 'tur', 'PROJE', 'gun', 200, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[13], 'musteri', m[3], 'tur', 'MONTAJ', 'gun', 120, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[13], 'musteri', m[3], 'tur', 'SIZDIRMAZLIK', 'gun', 100, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[14], 'musteri', m[4], 'tur', 'PROJE', 'gun', 2, 'hedef', 'TASLAK', 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[15], 'musteri', m[3], 'tur', 'PROJE', 'gun', 130, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[15], 'musteri', m[3], 'tur', 'MONTAJ', 'gun', 110, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));

  return jsonb_build_object(
    'firma', 4, 'musteri', array_length(m, 1), 'bina', array_length(bi, 1), 'baca', array_length(ba, 1),
    'cihaz', (select count(*) from yakici_cihaz where baca_id = any (ba)),
    'hat', (select count(*) from baca_hatti where baca_id = any (ba)),
    'kontrol', (select count(*) from kontrol where baca_id = any (ba)),
    'acik_kontrol', (select count(*) from kontrol where baca_id = any (ba) and durum = 'ACIK'),
    'onayli_rapor', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id where k.baca_id = any (ba) and r.durum = 'ONAYLANDI'),
    'taslak_rapor', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id where k.baca_id = any (ba) and r.durum = 'TASLAK'),
    'gecersiz_rapor', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id where k.baca_id = any (ba) and r.durum = 'GECERSIZ'),
    'yapan_personel_id', v_muh, 'onaylayan_personel_id', v_onay);
end $$;

-- ---------------------------------------------------------------------
-- Tüm iş verilerini sıfırlama (GEÇİCİ — teslimden önce kaldırılacak; bkz. yukarıdaki uyarı)
-- İş tabloları TRUNCATE … RESTART IDENTITY CASCADE ile boşaltılır (satır tetikleyicileri çalışmaz; işlem günlüğü
-- de iş verisidir). Kullanıcılar, roller ve tanımlar (il, ilçe, kısaltma, standart, kontrol maddesi, not şablonu,
-- sistem parametresi) KORUNUR. Firma/personel: kullanıcı hesabına bağlı personel, onların firmaları ve muayene
-- firması kalır; diğer firma ve personel (montajcı, gaz dağıtım, test personeli) silinir. Sıfırlama, boşalan
-- işlem günlüğüne kim ve ne zaman yaptığıyla tek satır olarak yazılır. Depodaki (Storage) dosyalar silinmez.
-- ---------------------------------------------------------------------
create or replace function sp_tum_verileri_sifirla(p_onay text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint;
  v_is text[] := array['bina', 'musteri', 'baca', 'yakici_cihaz', 'baca_hatti', 'hat_direnc_unsuru',
                       'kontrol', 'cekis_hesabi', 'cekis_yuk_degeri', 'kontrol_madde_sonucu', 'sizdirmazlik_testi',
                       'kontrol_standart', 'kontrol_notu', 'ek_dosya', 'rapor', 'rapor_numara_sayaci',
                       'aktarim_kaydi', 'aktarim_satiri', 'eposta_kaydi', 'esitleme_kaydi', 'hata_kaydi', 'islem_logu'];
  v_koru text[] := array['kullanici', 'personel', 'firma', 'il', 'ilce', 'adres_kisaltma', 'standart',
                         'kontrol_maddesi', 'not_sablonu', 'sistem_parametresi'];
  v_var text[]; v_hepsi text[]; v_diger text[]; v_sayim jsonb := '{}'::jsonb; t text; n bigint; v_per int; v_fir int;
begin
  if not fn_rol_var('YONETICI') then
    raise exception 'Verileri yalnız aktif yönetici sıfırlayabilir.' using errcode = 'VT006';
  end if;
  if p_onay is distinct from 'TÜM VERİLERİ SİL' then
    raise exception 'Onay metni hatalı: sıfırlamak için tam olarak "TÜM VERİLERİ SİL" yazın.' using errcode = 'VT015';
  end if;
  v_kul := fn_kullanici_id();
  select array_agg(x order by x) into v_var from unnest(v_is) x where to_regclass('public.' || x) is not null;

  -- CASCADE'in ulaşacağı bütün tablolar (iş tablolarına yabancı anahtarla bağlı olanlar); korunan tabloya ulaşırsa dur
  with recursive c(oid) as (
    select ('public.' || x)::regclass::oid from unnest(v_var) x
    union
    select con.conrelid from pg_constraint con join c on con.confrelid = c.oid where con.contype = 'f')
  select array_agg(distinct cl.relname::text) into v_hepsi from c join pg_class cl on cl.oid = c.oid;
  if v_hepsi && v_koru then
    raise exception 'Sıfırlama durduruldu: korunan bir tablo iş tablolarına bağlı (%).', array(select unnest(v_hepsi) intersect select unnest(v_koru));
  end if;

  foreach t in array v_hepsi loop
    execute format('select count(*) from public.%I', t) into n;
    v_sayim := v_sayim || jsonb_build_object(t, n);
  end loop;
  execute 'truncate table ' || (select string_agg(format('public.%I', x), ', ') from unnest(v_var) x) || ' restart identity cascade';

  delete from personel p where not exists (select 1 from kullanici k where k.personel_id = p.personel_id);
  get diagnostics v_per = row_count;
  delete from firma f where f.firma_turu <> 'MUAYENE' and not exists (select 1 from personel p where p.firma_id = f.firma_id);
  get diagnostics v_fir = row_count;
  -- firma/personel silmeleri günlüğe satır yazdı; günlük de iş verisidir: boşaltılıp tek özet satırı yazılır
  truncate table islem_logu restart identity;

  select array_agg(c.relname::text order by c.relname) into v_diger from pg_class c
   where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
     and c.relname <> all (v_hepsi) and c.relname <> all (v_koru);
  insert into islem_logu (tablo_adi, kayit_anahtari, islem_turu, eski_deger, yeni_deger, kullanici_id)
  values ('tum_veriler', 'sifirlama', 'DELETE', v_sayim || jsonb_build_object('personel', v_per, 'firma', v_fir),
          jsonb_build_object('not', 'Sınıf sunumu sonrası tüm iş verileri sıfırlandı.', 'dokunulmayan_tablolar', to_jsonb(v_diger)), v_kul);

  return jsonb_build_object('silinen', v_sayim || jsonb_build_object('personel', v_per, 'firma', v_fir),
                            'korunan', to_jsonb(v_koru), 'dokunulmayan', to_jsonb(coalesce(v_diger, '{}'::text[])));
end $$;

-- ---------- yetkiler ----------
revoke all on function sp_hata_kaydet(text, text, text, jsonb), fn_adres_anahtarlarini_yenile_ic(), tg_kisaltma_degisti(),
                       sp_adres_anahtarlarini_yenile(), fn_test_kontrol(jsonb), fn_test_rapor_onayla(bigint, bigint),
                       fn_test_revizyon(bigint, text, bigint, int), sp_test_verisi_yukle(),
                       sp_tum_verileri_sifirla(text) from public, anon, authenticated;
grant execute on function sp_hata_kaydet(text, text, text, jsonb), sp_adres_anahtarlarini_yenile(),
                          sp_test_verisi_yukle(), sp_tum_verileri_sifirla(text) to authenticated;

-- ---------- açıklamalar (0015'in sözlüğünde olmayan yeni nesneler) ----------
comment on table hata_kaydi is 'Reddedilen (hata verip geri alınan) işlem denemeleri: kim, ne zaman, hangi işlem, hangi hata kodu. Yalnız yönetici okur; güncellenemez, silinemez. Kullanıldığı yer: İşlem günlüğü → Reddedilen denemeler. Gereksinim: NFR-11, VG-38.';
comment on function fn_adres_anahtarlarini_yenile_ic() is 'Bütün binaların adres anahtarını güncel kısaltma tablosuna göre yeniden hesaplar; aynı ilçede çakışan anahtarları atlayıp listeler. Kullanıldığı yer: tg_kisaltma_degisti ve sp_adres_anahtarlarini_yenile içinden. Gereksinim: VG-33, VG-05.';
comment on function tg_kisaltma_degisti() is 'Adres kısaltması eklenince veya değişince (deyim düzeyinde AFTER) var olan binaların adres anahtarlarını yeniler. Kullanıldığı yer: Tanımlar → Adres kısaltmaları → Kaydet. Gereksinim: VG-33.';
comment on function fn_test_kontrol(jsonb) is 'GEÇİCİ (sınıf sunumu): test verisi için kontrolü ayrıntılarıyla açar, taslak rapor üretir, istenirse onaylar. Kullanıldığı yer: sp_test_verisi_yukle içinden.';
comment on function fn_test_rapor_onayla(bigint, bigint) is 'GEÇİCİ (sınıf sunumu): sp_raporu_onayla adımlarıyla test raporunu onaylar (vt.onay bayrağı). Kullanıldığı yer: sp_test_verisi_yukle içinden.';
comment on function fn_test_revizyon(bigint, text, bigint, int) is 'GEÇİCİ (sınıf sunumu): sp_revizyon_ac adımlarıyla test raporuna revizyon açar. Kullanıldığı yer: sp_test_verisi_yukle içinden.';
