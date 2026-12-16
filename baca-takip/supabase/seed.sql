-- =====================================================================
-- seed.sql  |  Demo / geliştirme verisi (üretimde ÇALIŞTIRMAYIN)
-- Tarihler çalıştırıldığı güne göre göreli üretilir; böylece hatırlatma
-- ekranı her zaman örnek "yaklaşan" ve "geciken" kayıt içerir.
-- Kullanıcılar sahte e-postalıdır; gerçek kurulumda Google ile giriş yapılır.
-- =====================================================================

-- ---------- firmalar, kullanıcılar, personel ----------
insert into firma (unvan, firma_turu, vergi_no, telefon, eposta, adres) values
 ('Adil Muayene Kontrol ve Eğitim Hizmetleri', 'MUAYENE', '1234567890', '02220000000', 'bilgi@adilmuayene.example', 'Eskişehir'),
 ('Anadolu Baca Sistemleri Ltd. Şti.',         'IMALAT_MONTAJ', '9876543210', '02221234567', 'info@anadolubaca.example', 'Eskişehir OSB'),
 ('Eskişehir Doğal Gaz Dağıtım A.Ş.',          'GAZ_DAGITIM', '5554443332', '02223334455', 'destek@esgaz.example', 'Eskişehir');

insert into auth.users (id, email, raw_user_meta_data) values
 ('00000000-0000-4000-8000-000000000001', 'selim.aydin@demo.test',  '{"full_name":"Selim Aydın"}'),
 ('00000000-0000-4000-8000-000000000002', 'mehmet.yilmaz@demo.test','{"full_name":"Mehmet Yılmaz"}'),
 ('00000000-0000-4000-8000-000000000003', 'ayse.demir@demo.test',  '{"full_name":"Ayşe Demir"}'),
 ('00000000-0000-4000-8000-000000000004', 'can.kaya@demo.test',    '{"full_name":"Can Kaya"}'),
 ('00000000-0000-4000-8000-000000000005', 'yeni.kullanici@demo.test','{"full_name":"Deniz Aksoy"}');

select sp_ilk_yonetici_ata('selim.aydin@demo.test', 'Selim', 'Aydın', (select min(firma_id) from firma));
update personel set unvan = 'Proje Yetkilisi / Makine Mühendisi', myk_seviye = 'SEVIYE_4', myk_belge_no = 'MYK-4-0001',
       myk_belge_gecerlilik = current_date + 900 where ad = 'Selim';

insert into personel (firma_id, ad, soyad, unvan, myk_seviye, myk_belge_no, myk_belge_gecerlilik, onay_yetkisi) values
 ((select min(firma_id) from firma), 'Mehmet', 'Yılmaz', 'Muayene Mühendisi', 'SEVIYE_4', 'MYK-4-0102', current_date + 700, false),
 ((select min(firma_id) from firma), 'Ayşe',   'Demir',  'Baş Muayene Mühendisi', 'SEVIYE_4', 'MYK-4-0103', current_date + 500, true),
 ((select min(firma_id) from firma), 'Can',    'Kaya',   'Büro Sorumlusu', 'YOK', null, null, false),
 ((select max(firma_id) from firma where firma_turu = 'IMALAT_MONTAJ'), 'Selim', 'Öztürk', 'Montaj Ustası', 'SEVIYE_3', 'MYK-3-0555', current_date + 300, false);

update personel set eposta = v.e from (values ('Mehmet', 'mehmet.yilmaz@adilmuayene.example'), ('Ayşe', 'ayse.demir@adilmuayene.example'),
  ('Can', 'can.kaya@adilmuayene.example')) v(ad, e) where personel.ad = v.ad;

update kullanici k set personel_id = p.personel_id, rol = v.rol, durum = 'AKTIF', onay_zamani = now(),
       onaylayan_id = (select kullanici_id from kullanici where eposta = 'selim.aydin@demo.test')
  from (values ('mehmet.yilmaz@demo.test','Mehmet','MUAYENE_MUHENDISI'::kullanici_rol),
               ('ayse.demir@demo.test','Ayşe','ONAY_MUHENDISI'),
               ('can.kaya@demo.test','Can','BURO')) v(eposta, ad, rol)
  join personel p on p.ad = v.ad
 where k.eposta = v.eposta;

-- ---------- müşteri, bina, baca, cihaz, hat ----------
insert into musteri (musteri_tipi, ad_unvan, telefon, eposta) values
 ('SAHIS', 'Ali Veli',               '05321234567', 'ali.veli@example.com'),
 ('SAHIS', 'Zeynep Arslan',          '05337654321', 'zeynep.arslan@example.com'),
 ('KURUM', 'Park Sitesi Yönetimi',   '02225551122', 'yonetim@parksitesi.example'),
 ('KURUM', 'Çınar İnşaat A.Ş.',      '02224443344', 'proje@cinarinsaat.example'),
 ('SAHIS', 'Hasan Çelik',            '05301112233', null);

insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, bina_adi, adres_ham, adres_normalize, rakim) values
 ((select ilce_id from ilce where ilce_adi = 'Tepebaşı'),   'Yenibağlar',  'Zeytin Sk.',  '12',  'Zeytin Apartmanı',   '', '', 790),
 ((select ilce_id from ilce where ilce_adi = 'Odunpazarı'), 'Büyükdere',   'Atatürk Cd.', '45',  'Park Sitesi A Blok', '', '', 800),
 ((select ilce_id from ilce where ilce_adi = 'Tepebaşı'),   'Hoşnudiye',   'Gül Sk.',     '7',   null,                 '', '', 785),
 ((select ilce_id from ilce where ilce_adi = 'Tepebaşı'),   'Yenikent',    'Çınar Cd.',   '101', 'Çınar Residence',    '', '', 795),
 ((select ilce_id from ilce where ilce_adi = 'Sivrihisar'), 'Kurtuluş',    'Cumhuriyet Cd.', '3', null,                '', '', 1015);

insert into baca (bina_id, baca_tanimi, tesisat_no, yakma_tertibati, baca_konumu, baca_statusu, montajci_firma_id, imalatci_firma_id, montaj_tarihi, myk3_personel_id, myk4_personel_id) values
 (1, 'Kombi bacası',      '100234', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null, null, null),
 (2, 'A Blok kazan bacası','100877', 'B_TIPI', 'BINA_ICI',  'MEVCUT', null, null, null, null, null),
 (3, 'Daire bacası',      '100912', 'C_TIPI', 'SAFT_ICI',  'MEVCUT', null, null, null, null, null),
 (4, 'Ana baca',          '200456', 'B_TIPI', 'BINA_DISI', 'YENI',
    (select firma_id from firma where firma_turu = 'IMALAT_MONTAJ'), (select firma_id from firma where firma_turu = 'IMALAT_MONTAJ'),
    current_date - 25, (select personel_id from personel where soyad = 'Öztürk'), (select personel_id from personel where soyad = 'Yılmaz')),
 (4, 'B Blok baca',       '200457', 'B_TIPI', 'BINA_DISI', 'YENI',
    (select firma_id from firma where firma_turu = 'IMALAT_MONTAJ'), null, null, null, null),
 (5, 'Kombi bacası',      '300111', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null, null, null);

insert into yakici_cihaz (baca_id, marka, model, yakit_turu, isil_guc_deger, isil_guc_birim, atik_gaz_sicakligi, cikis_capi, brulor_tipi) values
 (1, 'Bosch',    'Condens 2500 W',  'DOGALGAZ', 24,    'KW',     110, 80,  'ATMOSFERIK'),
 (2, 'Viessmann','Vitoplex 100',    'DOGALGAZ', 120,   'KW',     160, 200, 'YOGUSMALI'),
 (3, 'Vaillant', 'ecoTEC plus',     'DOGALGAZ', 20640, 'KCAL_H', 105, 60,  'ATMOSFERIK'),
 (4, 'Buderus',  'Logano G234',     'DOGALGAZ', 300,   'KW',     170, 250, 'YOGUSMALI'),
 (5, 'Baymak',   'Duotec',          'DOGALGAZ', 28,    'KW',     115, 80,  'ATMOSFERIK'),
 (6, 'ECA',      'Proteus Premix',  'DOGALGAZ', 24,    'KW',     108, 80,  'ATMOSFERIK');

insert into baca_hatti (baca_id, hat_tipi, model, cap, etkili_yukseklik, toplam_uzunluk, malzeme, et_kalinligi, puruzluluk) values
 (1, 'DIKEY', 'Çift cidarlı çelik', 80, 6.5, 7.0, 'Paslanmaz çelik 316L', 0.6, 0.001),
 (4, 'YATAY', 'Bağlantı borusu',   250, 0,   1.2, 'Paslanmaz çelik 316L', 0.8, 0.001),
 (4, 'DIKEY', 'Çift cidarlı çelik', 250, 14.5, 15.2, 'Paslanmaz çelik 316L', 0.8, 0.001);
insert into hat_direnc_unsuru (hat_id, unsur_tipi, adet) values (2, 'DIRSEK_90', 1), (3, 'DIRSEK_45', 2), (3, 'T_PARCASI_87', 1);

-- kontrol ile bağlı standart/not şablonları yönetici ekranından da değiştirilir.

-- ---------- kontrol ve raporlar (yordamlarla, gerçek iş akışı) ----------
-- Seed raporları geçmiş tarihli olduğundan rapor tarihi muayene tarihinin ertesi gününe çekilir. Rapor numarasının yılı
-- (VG-51/52: önek + rapor tarihinin yılı + sıra) bu tarihle tutarlı olsun diye, tarih başka bir yıla düşüyorsa numara
-- o yılın sayacından yeniden alınır ve bu yılın sayacından harcanan sıra geri verilir. Yalnız demo verisi içindir.
create or replace function pg_temp.seed_rapor_tarihi(p_rid bigint) returns void language plpgsql as $f$
declare r rapor%rowtype; v_tarih date; v_yil int; v_bu int := extract(year from current_date)::int;
begin
  select * into r from rapor where rapor_id = p_rid;
  select muayene_tarihi + 1 into v_tarih from kontrol where kontrol_id = r.kontrol_id;
  v_yil := extract(year from v_tarih)::int;
  if v_yil <> v_bu then
    update rapor_numara_sayaci set son_sira = son_sira - 1 where rapor_tipi = r.rapor_tipi and yil = v_bu;
    update rapor set rapor_tarihi = v_tarih, rapor_no = sp_rapor_no_uret(r.rapor_tipi, v_yil) where rapor_id = p_rid;
  else
    update rapor set rapor_tarihi = v_tarih where rapor_id = p_rid;
  end if;
end $f$;

do $$
declare
  u_muh text := '00000000-0000-4000-8000-000000000002';
  u_onay text := '00000000-0000-4000-8000-000000000003';
  p_muh bigint := (select personel_id from personel where soyad = 'Yılmaz');
  m_ali bigint := (select musteri_id from musteri where ad_unvan = 'Ali Veli');
  m_zey bigint := (select musteri_id from musteri where ad_unvan = 'Zeynep Arslan');
  m_site bigint := (select musteri_id from musteri where ad_unvan like 'Park Sitesi%');
  m_cinar bigint := (select musteri_id from musteri where ad_unvan like 'Çınar%');
  m_hasan bigint := (select musteri_id from musteri where ad_unvan = 'Hasan Çelik');
  f_mont bigint := (select firma_id from firma where firma_turu = 'IMALAT_MONTAJ');
  maddeler jsonb := (select jsonb_agg(jsonb_build_object('madde_id', madde_id, 'sonuc', 'U') order by sira_no) from kontrol_maddesi);
  maddeler_ud jsonb;
  -- periyodik kontrolde çekiş hesabı zorunlu (FR-29, VG-61): sahadan alınan değerlerle yapılmış kombi bacası simülasyonu
  cekis_per jsonb := jsonb_build_object('yazilim_surumu', '3.4', 'rakim', 795,
      'yukler', jsonb_build_array(
        jsonb_build_object('yuk_durumu', 'TAM_YUK', 'nominal_guc_kw', 24, 'co2_orani', 9.0, 'atik_gaz_sicakligi', 140,
                           'basinc_sarti', 8.4, 'negatif_basinc', 4.6, 'sicaklik_farki', 15),
        jsonb_build_object('yuk_durumu', 'KISMI_YUK', 'nominal_guc_kw', 8, 'co2_orani', 8.2, 'atik_gaz_sicakligi', 95,
                           'basinc_sarti', 3.9, 'negatif_basinc', 1.8, 'sicaklik_farki', 7)));
  r jsonb; rid bigint;

begin
  maddeler_ud := (select jsonb_agg(case when (e ->> 'madde_id')::int = 6     -- 6: baca bağlantı, birleşim ve test manşonu
      then jsonb_build_object('madde_id', 6, 'sonuc', 'UD', 'aciklama', 'Birleşim yerinde gaz kaçağı belirtisi (is izi) görüldü.')
      else e end) from jsonb_array_elements(maddeler) e);

  -- 1) Park Sitesi periyodik, 410 gün önce → vadesi geçmiş
  perform set_config('request.jwt.claim.sub', u_muh, false);
  r := sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id', 2, 'musteri_id', m_site, 'kontrol_turu', 'PERIYODIK',
        'talep_kaynagi', 'SAHSI', 'muayene_tarihi', current_date - 410, 'yapan_personel_id', p_muh),
        'madde_sonuclari', maddeler, 'cekis', cekis_per || jsonb_build_object('hesap_tarihi', current_date - 410), 'standartlar', jsonb_build_array(1, 2, 3, 4, 5)));
  rid := sp_rapor_olustur((r ->> 'kontrol_id')::bigint);
  perform pg_temp.seed_rapor_tarihi(rid);
  perform set_config('request.jwt.claim.sub', u_onay, false);
  perform sp_raporu_onayla(rid);

  -- 2) Zeytin Apt. periyodik, 340 gün önce, UYGUN → vadesi yaklaşıyor
  perform set_config('request.jwt.claim.sub', u_muh, false);
  r := sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id', 1, 'musteri_id', m_ali, 'kontrol_turu', 'PERIYODIK',
        'talep_kaynagi', 'SAHSI', 'muayene_tarihi', current_date - 340, 'yapan_personel_id', p_muh),
        'madde_sonuclari', maddeler, 'cekis', cekis_per || jsonb_build_object('hesap_tarihi', current_date - 340), 'standartlar', jsonb_build_array(1, 2, 3, 4, 5), 'notlar', jsonb_build_array(jsonb_build_object('not_id', 1))));
  rid := sp_rapor_olustur((r ->> 'kontrol_id')::bigint);
  perform pg_temp.seed_rapor_tarihi(rid);
  perform set_config('request.jwt.claim.sub', u_onay, false);
  perform sp_raporu_onayla(rid);

  -- 3) Gül Sk. periyodik, 90 gün önce, UYGUN DEĞİL
  perform set_config('request.jwt.claim.sub', u_muh, false);
  r := sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id', 3, 'musteri_id', m_zey, 'kontrol_turu', 'PERIYODIK',
        'talep_kaynagi', 'SAHSI', 'muayene_tarihi', current_date - 90, 'yapan_personel_id', p_muh,
        'sonuc_aciklamasi', 'Birleşim yerlerinde sızdırmazlık sorunu; onarım sonrası yeniden muayene gerekir.'),
        'madde_sonuclari', maddeler_ud, 'cekis', cekis_per || jsonb_build_object('hesap_tarihi', current_date - 90), 'standartlar', jsonb_build_array(1, 2, 3, 4, 5)));
  rid := sp_rapor_olustur((r ->> 'kontrol_id')::bigint);
  perform pg_temp.seed_rapor_tarihi(rid);
  perform set_config('request.jwt.claim.sub', u_onay, false);
  perform sp_raporu_onayla(rid);

  -- 4) Çınar Residence yeni baca: proje (onaylı) → montaj (onaylı); sızdırmazlık henüz yapılmadı
  perform set_config('request.jwt.claim.sub', u_muh, false);
  r := sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id', 4, 'musteri_id', m_cinar, 'kontrol_turu', 'PROJE',
        'talep_kaynagi', 'MONTAJ_FIRMASI', 'talep_eden_firma_id', f_mont, 'talep_tarihi', current_date - 70,
        'muayene_tarihi', current_date - 60, 'yapan_personel_id', p_muh),
        'cekis', jsonb_build_object('hesap_tarihi', current_date - 62, 'yazilim_surumu', '3.4', 'rakim', 795, 'guvenlik_se', 1.2, 'duzeltme_sh', 1.0,
            'hava_temini', 'Bacadan dışarıdan', 'mekan', 'Kazan dairesi', 't_baca_agzi', 4, 't_disarida', -3,
            'yukler', jsonb_build_array(
              jsonb_build_object('yuk_durumu', 'TAM_YUK', 'nominal_guc_kw', 300, 'co2_orani', 9.4, 'atik_gaz_debisi', 0.163, 'atik_gaz_sicakligi', 170,
                                 'basinc_sarti', 14.2, 'negatif_basinc', 9.8, 'sicaklik_farki', 22, 'atik_gaz_hizi', 4.1),
              jsonb_build_object('yuk_durumu', 'KISMI_YUK', 'nominal_guc_kw', 90, 'co2_orani', 8.1, 'atik_gaz_debisi', 0.052, 'atik_gaz_sicakligi', 120,
                                 'basinc_sarti', 6.4, 'negatif_basinc', 3.9, 'sicaklik_farki', 12, 'atik_gaz_hizi', 1.9))),
        'standartlar', jsonb_build_array(1, 2)));
  rid := sp_rapor_olustur((r ->> 'kontrol_id')::bigint);
  perform pg_temp.seed_rapor_tarihi(rid);
  perform set_config('request.jwt.claim.sub', u_onay, false);
  perform sp_raporu_onayla(rid);

  perform set_config('request.jwt.claim.sub', u_muh, false);
  r := sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id', 4, 'musteri_id', m_cinar, 'kontrol_turu', 'MONTAJ',
        'talep_kaynagi', 'MONTAJ_FIRMASI', 'talep_eden_firma_id', f_mont, 'muayene_tarihi', current_date - 20, 'yapan_personel_id', p_muh),
        'madde_sonuclari', maddeler, 'standartlar', jsonb_build_array(3, 4, 5)));
  rid := sp_rapor_olustur((r ->> 'kontrol_id')::bigint);
  perform pg_temp.seed_rapor_tarihi(rid);
  perform set_config('request.jwt.claim.sub', u_onay, false);
  perform sp_raporu_onayla(rid);

  -- 5) B Blok: proje kontrolü taslak rapor aşamasında (onay bekliyor)
  perform set_config('request.jwt.claim.sub', u_muh, false);
  r := sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id', 5, 'musteri_id', m_cinar, 'kontrol_turu', 'PROJE',
        'talep_kaynagi', 'MONTAJ_FIRMASI', 'talep_eden_firma_id', f_mont, 'muayene_tarihi', current_date - 2, 'yapan_personel_id', p_muh),
        'cekis', jsonb_build_object('hesap_tarihi', current_date - 3, 'rakim', 795,
            'yukler', jsonb_build_array(
              jsonb_build_object('yuk_durumu', 'TAM_YUK', 'nominal_guc_kw', 120, 'basinc_sarti', 11.2, 'negatif_basinc', 6.8, 'sicaklik_farki', 18),
              jsonb_build_object('yuk_durumu', 'KISMI_YUK', 'nominal_guc_kw', 40, 'basinc_sarti', 5.1, 'negatif_basinc', 2.2, 'sicaklik_farki', 9))),
        'standartlar', jsonb_build_array(1, 2)));
  perform sp_rapor_olustur((r ->> 'kontrol_id')::bigint);

  -- 6) Sivrihisar: açık periyodik kontrol (form doldurulmaya başlanmış)
  r := sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id', 6, 'musteri_id', m_hasan, 'kontrol_turu', 'PERIYODIK',
        'talep_kaynagi', 'SAHSI', 'muayene_tarihi', current_date, 'yapan_personel_id', p_muh),
        'madde_sonuclari', (select jsonb_agg(e) from (select e from jsonb_array_elements(maddeler) e limit 6) s),
        'cekis', cekis_per || jsonb_build_object('hesap_tarihi', current_date)));

  perform set_config('request.jwt.claim.sub', '', false);
end $$;

-- geçmiş rapor aktarımı örneği (büro kullanıcısı; eski numaralar korunur)
do $$
declare v_ak bigint;
begin
  perform set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000004', false);
  insert into aktarim_kaydi (kullanici_id, kaynak_dosya_adi) values (fn_kullanici_id(), 'eski_raporlar_2024.xlsx') returning aktarim_id into v_ak;
  perform sp_arsiv_satiri_aktar(v_ak, 2, '{"il":"Eskişehir","ilce":"Tepebaşı","mahalle":"Yenibağlar Mah.","cadde_sokak":"Zeytin Sokağı","dis_kapi_no":"12","musteri_adi":"Ali Veli","telefon":"0532 123 45 67","rapor_tipi":"PERIYODIK","rapor_tarihi":"2024-11-20","sonuc":"UYGUN","eski_rapor_no":"B-PE-202499001"}'::jsonb);
  perform sp_arsiv_satiri_aktar(v_ak, 3, '{"il":"Eskişehir","ilce":"Odunpazarı","mahalle":"Büyükdere","cadde_sokak":"Atatürk Cad.","dis_kapi_no":"45","musteri_adi":"Park Sitesi Yönetimi","telefon":"02225551122","rapor_tipi":"PERIYODIK","rapor_tarihi":"2024-08-02","sonuc":"UYGUN_DEGIL","aciklama":"Baca başlığı hasarlı","eski_rapor_no":"B-PE-202407812"}'::jsonb);
  perform sp_arsiv_satiri_aktar(v_ak, 4, '{"il":"Eskişehir","ilce":"Tepebaşı","mahalle":"Hoşnudiye","cadde_sokak":"Gül Sk.","dis_kapi_no":"7","musteri_adi":"Zeynep Arslan","telefon":"05337654321","rapor_tipi":"SIZDIRMAZLIK","rapor_tarihi":"2023-05-15","sonuc":"UYGUN","eski_rapor_no":"B-S-202300214"}'::jsonb);
  perform set_config('request.jwt.claim.sub', '', false);
end $$;

-- hatırlatma kuyruğu örneği
select set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-000000000001', false);
select sp_hatirlatma_planla(30);
select set_config('request.jwt.claim.sub', '', false);
update eposta_kaydi set durum = 'GONDERILDI', gonderim_zamani = now(), deneme_sayisi = 1
 where eposta_id = (select min(eposta_id) from eposta_kaydi);

-- Demo: geçmiş tarihli raporların onay zamanı, rapor tarihinin öğleden sonrasına çekilir (yoksa "bugün onaylandı"
-- görünür ve onay süresi istatistiği yanıltıcı olur). Onaylı rapor kilidi yalnız bu güncelleme için kapatılır.
alter table rapor disable trigger tg_01_kilit;
alter table rapor disable trigger tg_03_denetim;
update rapor set onay_zamani = rapor_tarihi + time '15:30'
 where kaynak = 'SISTEM' and onay_zamani is not null and onay_zamani::date > rapor_tarihi;
alter table rapor enable trigger tg_03_denetim;
alter table rapor enable trigger tg_01_kilit;
