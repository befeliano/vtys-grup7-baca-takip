-- Baca Takip: canlı Supabase kurulumu (0001…0016 + ilk firma). OTOMATİK ÜRETİLİR (npm run build); elle düzenlemeyin.
-- Supabase > SQL Editor > New query: bu dosyanın tamamını yapıştırıp Run. Hata olursa hiçbir değişiklik kalmaz (tek işlem).
-- seed.sql ve demo_taklit.sql canlıda ÇALIŞTIRILMAZ.
begin;

-- ===== 0001_temel.sql =====
-- =====================================================================
-- 0001_temel.sql  |  Eklentiler ve sabit değer kümeleri (ENUM)
-- Baca Takip ve Kontrol Sistemi  |  VTYS A Şubesi, Grup 7
-- =====================================================================

create schema if not exists extensions;
-- Supabase'de bu izin zaten vardır; yerel/demo ortamda da aynı davranış için açıkça verilir.
grant usage on schema extensions to anon, authenticated, service_role;
create extension if not exists pg_trgm  with schema extensions;   -- adres/isim benzerliği (VG-03, VG-72)
create extension if not exists unaccent with schema extensions;   -- Türkçe karakter sadeleştirme

-- ---------- kapalı değer kümeleri (VG-69) ----------
create type musteri_tipi      as enum ('SAHIS', 'KURUM');
create type firma_turu        as enum ('MUAYENE', 'IMALAT', 'MONTAJ', 'IMALAT_MONTAJ', 'GAZ_DAGITIM', 'DIGER');
create type myk_seviye        as enum ('YOK', 'SEVIYE_3', 'SEVIYE_4');
create type kullanici_rol     as enum ('YONETICI', 'MUAYENE_MUHENDISI', 'ONAY_MUHENDISI', 'BURO');
create type kullanici_durum   as enum ('BEKLIYOR', 'AKTIF', 'RED');
create type yakma_tertibati   as enum ('B_TIPI', 'C_TIPI');
create type baca_konumu       as enum ('BINA_ICI', 'BINA_DISI', 'SAFT_ICI');
create type baca_statusu      as enum ('YENI', 'MEVCUT');
create type yakit_turu        as enum ('DOGALGAZ', 'LPG', 'SIVI_YAKIT', 'KATI_YAKIT');
create type isil_guc_birim    as enum ('KW', 'KCAL_H');
create type brulor_tipi       as enum ('YOGUSMALI', 'ATMOSFERIK', 'UFLEMELI', 'DIGER');
create type hat_tipi          as enum ('YATAY', 'DIKEY');
create type direnc_tipi       as enum ('DIRSEK_90', 'DIRSEK_45', 'DIRSEK_30', 'DIRSEK_15', 'T_PARCASI_87', 'T_PARCASI_90', 'REDUKSIYON', 'DIGER');
create type kontrol_turu      as enum ('PROJE', 'MONTAJ', 'PERIYODIK', 'SIZDIRMAZLIK');
create type talep_kaynagi     as enum ('GAZ_DAGITIM', 'SAHSI', 'MONTAJ_FIRMASI');
create type kontrol_sonucu    as enum ('UYGUN', 'UYGUN_DEGIL');
create type kontrol_durumu    as enum ('ACIK', 'TAMAMLANDI', 'IPTAL');
create type hesap_standardi   as enum ('EN_13384_1', 'EN_13384_2');
create type guzergah          as enum ('BINA_ICINDE', 'BINA_DISINDA');
create type yuk_durumu        as enum ('TAM_YUK', 'KISMI_YUK');
create type madde_sonucu      as enum ('U', 'UD', 'NU');
create type madde_grubu       as enum ('MONTAJ_UYGUNLUK', 'TEST_OLCUM');
create type kacak_birimi      as enum ('M3_H', 'L_S_M2');
create type rapor_tipi        as enum ('RPR001', 'RPR002', 'RPR003', 'RPR004');
create type rapor_durumu      as enum ('TASLAK', 'ONAYLANDI', 'GECERSIZ');
create type rapor_kaynagi     as enum ('SISTEM', 'ARSIV');
create type dosya_turu        as enum ('HESAP_DOKUMU', 'IMZALI_RAPOR', 'FOTOGRAF', 'PROJE_CIZIMI', 'DIGER');
create type aktarim_durumu    as enum ('BASARILI', 'HATALI', 'ELLE_ESLESTIRME_BEKLIYOR');
create type islem_turu        as enum ('INSERT', 'UPDATE', 'DELETE');
create type parametre_tipi    as enum ('TAMSAYI', 'ONDALIK', 'METIN', 'TARIH');
create type eposta_durumu     as enum ('BEKLIYOR', 'GONDERILDI', 'HATA');
create type esitleme_sonucu   as enum ('BASARILI', 'CAKISMA', 'HATA');


-- ===== 0002_tablolar.sql =====
-- =====================================================================
-- 0002_tablolar.sql  |  31 tablo (Rapor 1 - Altıncı Bölüm tasarımı)
-- Adlandırma: tablolar ve sütunlar snake_case (PostgreSQL'de büyük/küçük
-- harf duyarsız kalması için); raporda camelCase gösterilen alanların karşılığıdır.
-- =====================================================================

-- ---------- adres ----------
create table il (
  il_id   smallint    primary key check (il_id between 1 and 81),
  il_adi  varchar(30) not null unique
);

create table ilce (
  ilce_id  integer     generated always as identity primary key,
  il_id    smallint    not null references il (il_id) on delete restrict,
  ilce_adi varchar(50) not null,
  unique (il_id, ilce_adi)
);

create table adres_kisaltma (
  kisaltma_id smallint    generated always as identity primary key,
  kisaltma    varchar(15) not null unique,             -- sadeleştirilmiş küçük harf biçim (ör. cad, cd, caddesi)
  acik_hali   varchar(30) not null,                    -- kanonik biçim (ör. cadde)
  aktif_mi    boolean     not null default true
);

create table bina (
  bina_id           bigint        generated always as identity primary key,
  ilce_id           integer       not null references ilce (ilce_id) on delete restrict,
  mahalle           varchar(100)  not null,
  cadde_sokak       varchar(150),
  dis_kapi_no       varchar(10),
  ic_kapi_no        varchar(10),
  bina_adi          varchar(150),
  adres_ham         text          not null,            -- girilen özgün metin (VG-04)
  adres_normalize   text          not null,            -- kısaltmaları açılmış karşılaştırma anahtarı (VG-05)
  rakim             numeric(6,1)  check (rakim between 0 and 5200),
  aktif_mi          boolean       not null default true,
  olusturma_zamani  timestamptz   not null default now(),
  guncelleme_zamani timestamptz   not null default now(),
  constraint uq_bina_ilce_adres unique (ilce_id, adres_normalize)
);

-- ---------- kişi ve kurum ----------
create table musteri (
  musteri_id        bigint       generated always as identity primary key,
  musteri_tipi      musteri_tipi not null,
  ad_unvan          varchar(200) not null,
  ad_normalize      varchar(200) not null,
  telefon           varchar(20)  check (telefon ~ '^0[0-9]{10}$'),
  eposta            varchar(120) check (eposta ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'),
  aktif_mi          boolean      not null default true,
  olusturma_zamani  timestamptz  not null default now(),
  guncelleme_zamani timestamptz  not null default now()
);

create table firma (
  firma_id          bigint       generated always as identity primary key,
  unvan             varchar(200) not null,
  unvan_normalize   varchar(200) not null,
  firma_turu        firma_turu   not null,
  vergi_no          varchar(10)  check (vergi_no ~ '^[0-9]{10}$'),
  telefon           varchar(20)  check (telefon ~ '^0[0-9]{10}$'),
  eposta            varchar(120) check (eposta ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'),
  adres             text,
  aktif_mi          boolean      not null default true,
  olusturma_zamani  timestamptz  not null default now(),
  guncelleme_zamani timestamptz  not null default now(),
  constraint uq_firma_unvan_normalize unique (unvan_normalize),
  constraint uq_firma_vergi_no unique (vergi_no)
);

create table personel (
  personel_id          bigint       generated always as identity primary key,
  firma_id             bigint       not null references firma (firma_id) on delete restrict,
  ad                   varchar(50)  not null,
  soyad                varchar(50)  not null,
  unvan                varchar(80),
  telefon              varchar(20)  check (telefon ~ '^0[0-9]{10}$'),
  eposta               varchar(120) check (eposta ~* '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'),
  myk_seviye           myk_seviye   not null default 'YOK',
  myk_belge_no         varchar(30),
  myk_belge_gecerlilik date,
  onay_yetkisi         boolean      not null default false,
  aktif_mi             boolean      not null default true,
  olusturma_zamani     timestamptz  not null default now(),
  guncelleme_zamani    timestamptz  not null default now(),
  constraint ck_personel_myk_belge check (myk_seviye = 'YOK' or myk_belge_no is not null)
);

create table kullanici (
  kullanici_id         bigint          generated always as identity primary key,
  auth_kullanici_id    uuid            not null,         -- Supabase Auth kullanıcı kimliği (VG-105)
  eposta               varchar(120)    not null,
  personel_id          bigint          references personel (personel_id) on delete restrict,
  rol                  kullanici_rol,
  durum                kullanici_durum not null default 'BEKLIYOR',
  onaylayan_id         bigint          references kullanici (kullanici_id) on delete restrict,
  onay_zamani          timestamptz,
  son_giris_zamani     timestamptz,
  aktif_mi             boolean         not null default true,
  olusturma_zamani     timestamptz     not null default now(),
  guncelleme_zamani    timestamptz     not null default now(),
  constraint uq_kullanici_auth unique (auth_kullanici_id),
  constraint uq_kullanici_eposta unique (eposta),
  constraint uq_kullanici_personel unique (personel_id),
  constraint ck_kullanici_aktif_alanlar check (durum <> 'AKTIF' or (personel_id is not null and rol is not null))
);

-- ---------- baca ve bileşenleri ----------
create table baca (
  baca_id             bigint          generated always as identity primary key,
  bina_id             bigint          not null references bina (bina_id) on delete restrict,
  baca_tanimi         varchar(100),
  tesisat_no          varchar(20),
  abone_no            varchar(20),
  yakma_tertibati     yakma_tertibati not null,
  baca_konumu         baca_konumu     not null,
  baca_statusu        baca_statusu    not null default 'YENI',
  imalatci_firma_id   bigint          references firma (firma_id) on delete restrict,
  montajci_firma_id   bigint          references firma (firma_id) on delete restrict,
  myk3_personel_id    bigint          references personel (personel_id) on delete restrict,
  myk4_personel_id    bigint          references personel (personel_id) on delete restrict,
  montaj_tarihi       date,
  ek_bilgi            text,
  aktif_mi            boolean         not null default true,
  olusturma_zamani    timestamptz     not null default now(),
  guncelleme_zamani   timestamptz     not null default now()
);

create table yakici_cihaz (
  cihaz_id             bigint         generated always as identity primary key,
  baca_id              bigint         not null references baca (baca_id) on delete restrict,
  marka                varchar(80)    not null,
  model                varchar(80)    not null,
  yakit_turu           yakit_turu     not null,
  isil_guc_deger       numeric(10,2)  not null check (isil_guc_deger > 0),
  isil_guc_birim       isil_guc_birim not null,
  -- kW girildiyse 1 kW = 859.845 kcal/h (VG-09, VG-25); elle yazılamaz
  isil_guc_kcal_h      numeric(12,2)  generated always as (
                         case when isil_guc_birim = 'KW' then round(isil_guc_deger * 859.845, 2) else isil_guc_deger end
                       ) stored,
  atik_gaz_sicakligi   numeric(5,1)   check (atik_gaz_sicakligi between 0 and 600),
  cikis_capi           smallint       check (cikis_capi between 50 and 1000),
  cihaz_sayisi         smallint       not null default 1 check (cihaz_sayisi >= 1),
  brulor_tipi          brulor_tipi    not null default 'DIGER',
  seri_no              varchar(50),
  ilave_bilgi          text,
  saft_olculeri        varchar(50),
  aktif_mi             boolean        not null default true,
  olusturma_zamani     timestamptz    not null default now(),
  guncelleme_zamani    timestamptz    not null default now()
);

create table baca_hatti (
  hat_id              bigint        generated always as identity primary key,
  baca_id             bigint        not null references baca (baca_id) on delete restrict,
  hat_tipi            hat_tipi      not null,
  uretici_firma_id    bigint        references firma (firma_id) on delete restrict,
  model               varchar(80),
  bolum_sayisi        smallint      not null default 1 check (bolum_sayisi >= 1),
  cap                 smallint      not null check (cap between 50 and 2000),
  etkili_yukseklik    numeric(6,2)  not null check (etkili_yukseklik >= 0),
  toplam_uzunluk      numeric(6,2)  not null check (toplam_uzunluk > 0),
  sistem_tanimi       varchar(100),
  malzeme             varchar(80),
  et_kalinligi        numeric(4,2)  check (et_kalinligi > 0),
  puruzluluk          numeric(4,2)  check (puruzluluk >= 0),
  aktif_mi            boolean       not null default true,
  olusturma_zamani    timestamptz   not null default now(),
  guncelleme_zamani   timestamptz   not null default now(),
  constraint ck_hat_uzunluk check (toplam_uzunluk >= etkili_yukseklik)   -- VG-64
);

create table hat_direnc_unsuru (
  direnc_id  bigint       generated always as identity primary key,
  hat_id     bigint       not null references baca_hatti (hat_id) on delete restrict,
  unsur_tipi direnc_tipi  not null,
  adet       smallint     not null default 1 check (adet >= 1),
  aciklama   varchar(100),
  constraint ck_direnc_aciklama check (unsur_tipi <> 'DIGER' or aciklama is not null),
  constraint uq_direnc_hat_tip unique (hat_id, unsur_tipi)
);

-- ---------- tanımlar ----------
create table standart (
  standart_id             smallint     generated always as identity primary key,
  standart_kodu           varchar(40)  not null unique,
  standart_adi            varchar(250),
  proje_varsayilan        boolean      not null default false,
  montaj_varsayilan       boolean      not null default false,
  periyodik_varsayilan    boolean      not null default false,
  sizdirmazlik_varsayilan boolean      not null default false,
  aktif_mi                boolean      not null default true
);

create table kontrol_maddesi (
  madde_id              smallint     generated always as identity primary key,
  sira_no               smallint     not null,
  madde_metni           varchar(250) not null,
  madde_grubu           madde_grubu  not null,
  gecerlilik_baslangic  date         not null default current_date,
  aktif_mi              boolean      not null default true
);

create table not_sablonu (
  not_id       smallint generated always as identity primary key,
  not_metni    text     not null unique,
  varsayilan_mi boolean not null default false,
  aktif_mi     boolean  not null default true
);

-- ---------- kontrol ve detayları ----------
create table kontrol (
  kontrol_id             bigint          generated always as identity primary key,
  baca_id                bigint          not null references baca (baca_id) on delete restrict,
  musteri_id             bigint          not null references musteri (musteri_id) on delete restrict,
  kontrol_turu           kontrol_turu    not null,
  onceki_kontrol_id      bigint          references kontrol (kontrol_id) on delete restrict,
  talep_kaynagi          talep_kaynagi   not null,
  talep_eden_firma_id    bigint          references firma (firma_id) on delete restrict,
  talep_tarihi           date,
  muayene_tarihi         date            not null,
  yapan_personel_id      bigint          not null references personel (personel_id) on delete restrict,
  onaylayan_personel_id  bigint          references personel (personel_id) on delete restrict,
  sonuc                  kontrol_sonucu,
  sonuc_aciklamasi       text,
  durum                  kontrol_durumu  not null default 'ACIK',
  revizyon_mu            boolean         not null default false,
  istemci_kimligi        uuid,                                  -- çevrimdışı taslak tekilliği (VG-108)
  surum                  integer         not null default 1,    -- eşzamanlılık denetimi (VG-109)
  olusturan_kullanici_id bigint          references kullanici (kullanici_id) on delete restrict,
  olusturma_zamani       timestamptz     not null default now(),
  guncelleme_zamani      timestamptz     not null default now(),
  constraint uq_kontrol_istemci unique (istemci_kimligi),
  constraint ck_kontrol_talep_tarihi check (talep_tarihi is null or talep_tarihi <= muayene_tarihi),
  constraint ck_kontrol_talep_firma check (talep_kaynagi = 'SAHSI' or talep_eden_firma_id is not null),   -- VG-67
  constraint ck_kontrol_farkli_kisi check (onaylayan_personel_id is null or onaylayan_personel_id <> yapan_personel_id)  -- VG-60
);

create table cekis_hesabi (
  hesap_id               bigint          generated always as identity primary key,
  kontrol_id             bigint          not null references kontrol (kontrol_id) on delete restrict,
  hesap_yazilimi         varchar(50)     not null default 'kesa-aladin',
  yazilim_surumu         varchar(20),
  hesap_standardi        hesap_standardi not null default 'EN_13384_1',
  hesap_tarihi           date            not null default current_date,
  atik_gaz_tesisati_turu varchar(80),
  guzergah               guzergah        not null default 'BINA_DISINDA',
  hava_temini            varchar(100),
  kurulum_odasi          varchar(100),
  agiz_tipi              varchar(80),
  agiz_zeta              numeric(5,2)    check (agiz_zeta >= 0),
  mekan                  varchar(50),
  rakim                  numeric(6,1)    check (rakim between 0 and 5200),
  guvenlik_se            numeric(3,2)    check (guvenlik_se > 0),
  duzeltme_sh            numeric(3,2)    check (duzeltme_sh > 0),
  t_baca_agzi            numeric(4,1),
  t_disarida             numeric(4,1),
  t_isitilmayan          numeric(4,1),
  t_sicak_alan           numeric(4,1),
  t_cevre_havasi         numeric(4,1),
  isletme_turu           varchar(80),
  genel_sonuc            kontrol_sonucu,
  uyarilar               text,
  constraint uq_cekis_kontrol unique (kontrol_id)
);

create table cekis_yuk_degeri (
  hesap_id                bigint        not null references cekis_hesabi (hesap_id) on delete restrict,
  yuk_durumu              yuk_durumu    not null,
  nominal_guc_kw          numeric(8,2)  not null check (nominal_guc_kw > 0),
  nominal_guc_kcal_h      numeric(12,2) generated always as (round(nominal_guc_kw * 859.845, 2)) stored,
  atesleme_guc_kw         numeric(8,2)  check (atesleme_guc_kw > 0),
  co2_orani               numeric(4,2)  check (co2_orani between 0 and 25),
  atik_gaz_debisi         numeric(8,2)  check (atik_gaz_debisi > 0),
  yanma_havasi_debisi     numeric(8,2)  check (yanma_havasi_debisi > 0),
  hava_ihtiyaci           numeric(8,2)  check (hava_ihtiyaci > 0),
  atik_gaz_sicakligi      numeric(5,1)  check (atik_gaz_sicakligi between 0 and 600),
  azami_sevk_basinci      numeric(6,1)  check (azami_sevk_basinci >= 0),
  gercek_sevk_basinci     numeric(6,1)  check (gercek_sevk_basinci >= 0),
  basinc_sarti            numeric(6,2)  not null,         -- PZ - PZe (Pa)
  basinc_uygun            boolean       not null,
  negatif_basinc          numeric(6,2)  not null,         -- PZ - PLU (Pa)
  negatif_basinc_uygun    boolean       not null,
  sicaklik_farki          numeric(5,1)  not null,         -- tiob - tg (°C)
  sicaklik_uygun          boolean       not null,
  atik_gaz_hizi           numeric(5,2)  check (atik_gaz_hizi >= 0),
  primary key (hesap_id, yuk_durumu)
);

create table kontrol_madde_sonucu (
  kontrol_id bigint       not null references kontrol (kontrol_id) on delete restrict,
  madde_id   smallint     not null references kontrol_maddesi (madde_id) on delete restrict,
  sonuc      madde_sonucu not null,
  aciklama   varchar(250),
  primary key (kontrol_id, madde_id),
  constraint ck_madde_aciklama check (sonuc <> 'UD' or aciklama is not null)      -- VG-59
);

create table sizdirmazlik_testi (
  test_id            bigint        generated always as identity primary key,
  kontrol_id         bigint        not null references kontrol (kontrol_id) on delete restrict,
  cihaz_marka        varchar(80)   not null,
  cihaz_model        varchar(80)   not null,
  cihaz_seri_no      varchar(50)   not null,
  kalibrasyon_tarihi date          not null,
  test_yontemi       varchar(80),
  test_basinci       numeric(7,1)  not null check (test_basinci > 0),
  baca_capi          smallint      not null check (baca_capi between 50 and 2000),
  test_uzunlugu      numeric(6,2)  not null check (test_uzunlugu > 0),
  kacak_birimi       kacak_birimi  not null default 'M3_H',
  izin_verilen_kacak numeric(8,3)  not null check (izin_verilen_kacak > 0),
  olculen_kacak      numeric(8,3)  not null check (olculen_kacak >= 0),
  -- sonuç elle girilemez, ölçümden hesaplanır (VG-58)
  sonuc              varchar(10)   generated always as (
                       case when olculen_kacak <= izin_verilen_kacak then 'SAGLADI' else 'SAGLAMADI' end
                     ) stored,
  constraint uq_sizdirmazlik_kontrol unique (kontrol_id)
);

create table kontrol_standart (
  kontrol_id  bigint   not null references kontrol (kontrol_id) on delete restrict,
  standart_id smallint not null references standart (standart_id) on delete restrict,
  primary key (kontrol_id, standart_id)
);

create table kontrol_notu (
  kayit_id      bigint   generated always as identity primary key,
  kontrol_id    bigint   not null references kontrol (kontrol_id) on delete restrict,
  not_id        smallint references not_sablonu (not_id) on delete restrict,
  serbest_metin text,
  sira_no       smallint not null,
  constraint ck_not_dolu check (not_id is not null or serbest_metin is not null),
  constraint uq_not_sira unique (kontrol_id, sira_no)
);

create table ek_dosya (
  dosya_id         bigint       generated always as identity primary key,
  kontrol_id       bigint       not null references kontrol (kontrol_id) on delete restrict,
  dosya_turu       dosya_turu   not null,
  dosya_adi        varchar(255) not null,
  dosya_yolu       varchar(500) not null,
  boyut_bayt       bigint       not null check (boyut_bayt between 1 and 20971520),   -- VG-112 (20 MB)
  sha256_ozeti     char(64),
  yukleyen_id      bigint       not null references kullanici (kullanici_id) on delete restrict,
  yuklenme_zamani  timestamptz  not null default now(),
  constraint uq_ek_dosya_yol unique (dosya_yolu)
);

-- ---------- rapor ----------
create table rapor (
  rapor_id           bigint         generated always as identity primary key,
  kontrol_id         bigint         not null references kontrol (kontrol_id) on delete restrict,
  rapor_no           varchar(20)    not null,
  rapor_tipi         rapor_tipi     not null,
  rapor_tarihi       date           not null,
  revizyon_no        smallint       not null default 0 check (revizyon_no >= 0),
  onceki_rapor_id    bigint         references rapor (rapor_id) on delete restrict,
  durum              rapor_durumu   not null default 'TASLAK',
  onay_zamani        timestamptz,
  veri_goruntusu     jsonb,                                    -- onay anındaki değişmez kopya (VG-31)
  dogrulama_kodu     varchar(64)    not null,
  kaynak             rapor_kaynagi  not null default 'SISTEM',
  imzali_pdf_dosya_id bigint        references ek_dosya (dosya_id) on delete restrict,
  surum              integer        not null default 1,
  olusturma_zamani   timestamptz    not null default now(),
  guncelleme_zamani  timestamptz    not null default now(),
  constraint uq_rapor_kontrol unique (kontrol_id),
  constraint uq_rapor_no_rev unique (rapor_no, revizyon_no),
  constraint uq_rapor_dogrulama unique (dogrulama_kodu),
  constraint ck_rapor_no_bicim check (rapor_no ~ '^B-(PR|M|PE|S)-[0-9]{9}$'),
  constraint ck_rapor_no_onek check (
       (rapor_tipi = 'RPR001' and rapor_no like 'B-PR-%')
    or (rapor_tipi = 'RPR002' and rapor_no like 'B-M-%')
    or (rapor_tipi = 'RPR003' and rapor_no like 'B-PE-%')
    or (rapor_tipi = 'RPR004' and rapor_no like 'B-S-%')),
  constraint ck_rapor_onayli check (durum <> 'ONAYLANDI' or (onay_zamani is not null and veri_goruntusu is not null))
);

create table rapor_numara_sayaci (
  rapor_tipi rapor_tipi not null,
  yil        smallint   not null check (yil between 2000 and 2100),
  son_sira   integer    not null default 0 check (son_sira between 0 and 99999),
  primary key (rapor_tipi, yil)
);

-- ---------- aktarım, sistem, bildirim ----------
create table aktarim_kaydi (
  aktarim_id         bigint       generated always as identity primary key,
  kullanici_id       bigint       not null references kullanici (kullanici_id) on delete restrict,
  kaynak_dosya_adi   varchar(255) not null,
  aktarim_zamani     timestamptz  not null default now()
);

create table aktarim_satiri (
  satir_id               bigint         generated always as identity primary key,
  aktarim_id             bigint         not null references aktarim_kaydi (aktarim_id) on delete restrict,
  satir_no               integer        not null,
  ham_veri               jsonb          not null,
  durum                  aktarim_durumu not null,
  hata_mesaji            text,
  bina_id                bigint         references bina (bina_id) on delete restrict,
  benzerlik_skoru        numeric(4,3)   check (benzerlik_skoru between 0 and 1),
  olusturulan_kontrol_id bigint         references kontrol (kontrol_id) on delete restrict,
  constraint uq_aktarim_satir unique (aktarim_id, satir_no),
  constraint ck_aktarim_hata check (durum <> 'HATALI' or hata_mesaji is not null)
);

create table sistem_parametresi (
  parametre_adi     varchar(50)    primary key,
  deger             varchar(100)   not null,
  veri_tipi         parametre_tipi not null,
  aciklama          varchar(250),
  guncelleme_zamani timestamptz    not null default now()
);

create table islem_logu (
  log_id         bigint      generated always as identity primary key,
  tablo_adi      varchar(63) not null,
  kayit_anahtari varchar(100) not null,
  islem_turu     islem_turu  not null,
  eski_deger     jsonb,
  yeni_deger     jsonb,
  kullanici_id   bigint      references kullanici (kullanici_id) on delete set null,
  islem_zamani   timestamptz not null default now()
);

create table eposta_kaydi (
  eposta_id      bigint         generated always as identity primary key,
  baca_id        bigint         references baca (baca_id) on delete restrict,
  personel_id    bigint         references personel (personel_id) on delete restrict,
  alici_adresi   varchar(120)   not null,
  konu           varchar(200)   not null,
  tur            varchar(20)    not null default 'HATIRLATMA',
  planlanan_vade date,
  durum          eposta_durumu  not null default 'BEKLIYOR',
  deneme_sayisi  smallint       not null default 0,
  hata_mesaji    text,
  gonderim_zamani timestamptz,
  olusturma_zamani timestamptz  not null default now(),
  -- aynı baca, aynı alıcı, aynı vade için tek kayıt (VG-107)
  constraint uq_eposta_vade unique nulls not distinct (baca_id, personel_id, planlanan_vade)
);

create table esitleme_kaydi (
  esitleme_id     bigint          generated always as identity primary key,
  kullanici_id    bigint          not null references kullanici (kullanici_id) on delete restrict,
  kontrol_id      bigint          references kontrol (kontrol_id) on delete restrict,
  istemci_kimligi uuid            not null,
  sonuc           esitleme_sonucu not null,
  mesaj           text,
  cihaz_bilgisi   varchar(100),
  istemci_zamani  timestamptz     not null,
  sunucu_zamani   timestamptz     not null default now(),
  constraint uq_esitleme_istemci unique (istemci_kimligi)
);


-- ===== 0003_dizinler.sql =====
-- =====================================================================
-- 0003_dizinler.sql  |  Dizinleme (indeks) stratejisi ve ek kısıtlar
-- Her dizinin yanında hangi sorguyu hızlandırdığı yazılıdır.
-- PostgreSQL, birincil/benzersiz kısıtlar için dizini kendisi kurar;
-- yabancı anahtarlar için kurmaz, bu nedenle aşağıda elle açılır.
-- =====================================================================

-- ---------- bulanık arama (pg_trgm GIN) ----------
-- Tekrarlı bina denetimi ve arşiv aramasında benzerlik sorgusu (VG-03, VG-72)
create index ix_bina_adres_trgm    on bina    using gin (adres_normalize extensions.gin_trgm_ops);
create index ix_musteri_ad_trgm    on musteri using gin (ad_normalize    extensions.gin_trgm_ops);
create index ix_firma_unvan_trgm   on firma   using gin (unvan_normalize extensions.gin_trgm_ops);

-- ---------- yabancı anahtar dizinleri (birleştirme/silme kontrolü ve JOIN hızı) ----------
create index ix_ilce_il              on ilce (il_id);
create index ix_bina_ilce_mahalle    on bina (ilce_id, mahalle) where aktif_mi;           -- il/ilçe/mahalle filtresi
create index ix_personel_firma       on personel (firma_id);
create index ix_baca_bina            on baca (bina_id);
create index ix_baca_tesisat         on baca (tesisat_no) where tesisat_no is not null;   -- tesisat/abone no ile arama
create index ix_baca_abone           on baca (abone_no)   where abone_no   is not null;
create index ix_baca_imalatci        on baca (imalatci_firma_id) where imalatci_firma_id is not null;
create index ix_baca_montajci        on baca (montajci_firma_id) where montajci_firma_id is not null;
create index ix_cihaz_baca           on yakici_cihaz (baca_id);
create index ix_hat_baca             on baca_hatti (baca_id);
create index ix_direnc_hat           on hat_direnc_unsuru (hat_id);

-- ---------- kontrol ve rapor (en sık okunan tablolar) ----------
create index ix_kontrol_baca_tarih   on kontrol (baca_id, muayene_tarihi desc);           -- bir bacanın geçmişi
create index ix_kontrol_musteri      on kontrol (musteri_id);
create index ix_kontrol_yapan        on kontrol (yapan_personel_id);
create index ix_kontrol_onceki       on kontrol (onceki_kontrol_id) where onceki_kontrol_id is not null;
create index ix_kontrol_acik         on kontrol (kontrol_turu, muayene_tarihi) where durum = 'ACIK';   -- ana paneldeki açık işler
create index ix_madde_sonuc_madde    on kontrol_madde_sonucu (madde_id);
create index ix_kontrol_not_kontrol  on kontrol_notu (kontrol_id);
create index ix_ek_dosya_kontrol     on ek_dosya (kontrol_id);
create index ix_rapor_tarih          on rapor (rapor_tarihi desc);                         -- arşiv listesi, tarih aralığı
create index ix_rapor_durum          on rapor (durum, rapor_tipi);
create index ix_rapor_onceki         on rapor (onceki_rapor_id) where onceki_rapor_id is not null;
create index ix_rapor_tipi_tarih     on rapor (rapor_tipi, rapor_tarihi desc);

-- ---------- iş kuralını dizinle zorlayan kısmi benzersizler ----------
-- Aynı numaralı raporun aynı anda yalnızca bir onaylı (geçerli) sürümü olur (VG-32)
create unique index ux_rapor_gecerli_no  on rapor (rapor_no) where durum = 'ONAYLANDI';
-- Bir rapora aynı anda yalnız bir canlı revizyon açılabilir
create unique index ux_rapor_tek_revizyon on rapor (onceki_rapor_id) where onceki_rapor_id is not null and durum <> 'GECERSIZ';
-- Aynı baca ve türde aynı anda yalnız bir açık kontrol
create unique index ux_kontrol_tek_acik  on kontrol (baca_id, kontrol_turu) where durum = 'ACIK';
-- Aynı ad ve telefonla yinelenen müşteri açılmaz
create unique index ux_musteri_ad_tel    on musteri (ad_normalize, coalesce(telefon, ''));

-- ---------- sistem tabloları ----------
create index ix_kullanici_bekleyen   on kullanici (olusturma_zamani) where durum = 'BEKLIYOR';
create index ix_kullanici_onaylayan  on kullanici (onaylayan_id) where onaylayan_id is not null;
create index ix_aktarim_kullanici    on aktarim_kaydi (kullanici_id);
create index ix_aktarim_satir_durum  on aktarim_satiri (aktarim_id, durum);
create index ix_aktarim_satir_bina   on aktarim_satiri (bina_id) where bina_id is not null;
create index ix_log_kayit            on islem_logu (tablo_adi, kayit_anahtari, islem_zamani desc);   -- bir kaydın tarihçesi
create index ix_log_zaman            on islem_logu (islem_zamani desc);
create index ix_log_kullanici        on islem_logu (kullanici_id) where kullanici_id is not null;
create index ix_eposta_durum_vade    on eposta_kaydi (durum, planlanan_vade);                          -- gönderim kuyruğu
create index ix_eposta_baca          on eposta_kaydi (baca_id) where baca_id is not null;
create index ix_esitleme_kullanici   on esitleme_kaydi (kullanici_id, sunucu_zamani desc);

-- ---------- çekiş hesabı tutarlılığı: işaretler ölçülen değerden türer ----------
alter table cekis_yuk_degeri
  add constraint ck_yuk_basinc   check (basinc_uygun       = (basinc_sarti    >= 0)),
  add constraint ck_yuk_negatif  check (negatif_basinc_uygun = (negatif_basinc >= 0)),
  add constraint ck_yuk_sicaklik check (sicaklik_uygun     = (sicaklik_farki  >= 0));


-- ===== 0004_fonksiyonlar.sql =====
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


-- ===== 0005_tetikleyiciler.sql =====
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


-- ===== 0006_yordamlar.sql =====
-- =====================================================================
-- 0006_yordamlar.sql  |  Saklı yordamlar (iş akışı) ve sorgu fonksiyonları
-- Uygulama bu yordamları supabase.rpc(...) ile çağırır. Yazma yapanlar
-- SECURITY DEFINER'dır ve yetkiyi kendi içinde denetler.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Oturum / kullanıcı yönetimi
-- ---------------------------------------------------------------------
create or replace function sp_giris() returns jsonb
language plpgsql security definer set search_path = public as $$
declare k kullanici%rowtype; p personel%rowtype; f firma%rowtype;
begin
  select * into k from kullanici where auth_kullanici_id = auth.uid();
  if not found then return jsonb_build_object('durum', 'YOK'); end if;
  update kullanici set son_giris_zamani = now() where kullanici_id = k.kullanici_id;
  if k.personel_id is not null then
    select * into p from personel where personel_id = k.personel_id;
    select * into f from firma where firma_id = p.firma_id;
  end if;
  return jsonb_build_object(
    'kullanici_id', k.kullanici_id, 'eposta', k.eposta,
    'durum', case when k.durum = 'AKTIF' and not k.aktif_mi then 'PASIF' else k.durum::text end,
    'rol', k.rol, 'personel_id', k.personel_id,
    'ad_soyad', case when p.personel_id is not null then p.ad || ' ' || p.soyad end,
    'firma', f.unvan, 'onay_yetkisi', coalesce(p.onay_yetkisi, false));
end $$;

create or replace function sp_kullanici_onayla(p_kullanici_id bigint, p_personel_id bigint, p_rol kullanici_rol)
returns void language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici
     set durum = 'AKTIF', personel_id = p_personel_id, rol = p_rol, aktif_mi = true,
         onaylayan_id = v_yon, onay_zamani = now()
   where kullanici_id = p_kullanici_id and durum in ('BEKLIYOR', 'RED');
  if not found then raise exception 'Onaylanacak bekleyen kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

create or replace function sp_kullanici_reddet(p_kullanici_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici set durum = 'RED', onaylayan_id = v_yon, onay_zamani = now()
   where kullanici_id = p_kullanici_id and durum = 'BEKLIYOR';
  if not found then raise exception 'Reddedilecek bekleyen kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

create or replace function sp_kullanici_durum_ayarla(p_kullanici_id bigint, p_aktif boolean) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici set aktif_mi = p_aktif where kullanici_id = p_kullanici_id and durum = 'AKTIF';
  if not found then raise exception 'Aktif kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

create or replace function sp_kullanici_rol_degistir(p_kullanici_id bigint, p_rol kullanici_rol) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici set rol = p_rol where kullanici_id = p_kullanici_id and durum = 'AKTIF';
  if not found then raise exception 'Aktif kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

-- Kurulum: ilk yöneticiyi atar. Yalnızca veritabanı sahibi/service_role çağırabilir (aşağıda REVOKE).
create or replace function sp_ilk_yonetici_ata(p_eposta text, p_ad text, p_soyad text, p_firma_id bigint) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_pid bigint; v_kid bigint;
begin
  if exists (select 1 from kullanici where rol = 'YONETICI' and durum = 'AKTIF') then
    raise exception 'Sistemde zaten aktif bir yönetici var.' using errcode = 'VT009';
  end if;
  select kullanici_id into v_kid from kullanici where eposta = lower(p_eposta);
  if v_kid is null then
    raise exception 'Önce % adresiyle Google ile bir kez giriş yapılmalı.', p_eposta using errcode = 'VT014';
  end if;
  insert into personel (firma_id, ad, soyad, eposta, onay_yetkisi) values (p_firma_id, p_ad, p_soyad, lower(p_eposta), true)
  returning personel_id into v_pid;
  update kullanici set personel_id = v_pid, rol = 'YONETICI', durum = 'AKTIF', onay_zamani = now() where kullanici_id = v_kid;
  return v_kid;
end $$;

-- ---------------------------------------------------------------------
-- Bina: benzer kayıt bulma ve birleştirme (VG-03, VG-72)
-- ---------------------------------------------------------------------
create or replace function fn_benzer_bina_bul(p_ilce_id int, p_mahalle text, p_cadde text, p_dis text, p_ic text)
returns table (bina_id bigint, adres_ham text, bina_adi varchar, skor numeric, ayni_mi boolean)
language plpgsql stable set search_path = public, extensions as $$
declare
  v_anahtar text := fn_bina_anahtar(p_mahalle, p_cadde, p_dis, p_ic);
  v_uyari numeric := fn_param_sayi('benzerlik_uyari_esigi', 0.60);
  v_ayni  numeric := fn_param_sayi('benzerlik_ayni_esigi', 0.85);
begin
  return query
  select b.bina_id, b.adres_ham, b.bina_adi, s.skor,
         (s.skor >= v_ayni) as ayni_mi
    from (select b2.bina_id,
                 (case when fn_sayilar(b2.adres_normalize) <> fn_sayilar(v_anahtar)
                       then least(extensions.similarity(b2.adres_normalize, v_anahtar)::numeric, 0.84)
                       else extensions.similarity(b2.adres_normalize, v_anahtar)::numeric end) as skor
            from bina b2
           where b2.ilce_id = p_ilce_id and b2.aktif_mi) s
    join bina b on b.bina_id = s.bina_id
   where s.skor >= v_uyari
   order by s.skor desc, b.bina_id
   limit 10;
end $$;

create or replace function sp_bina_birlestir(p_kaynak bigint, p_hedef bigint) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI'); v_i1 int; v_i2 int;
begin
  if p_kaynak = p_hedef then raise exception 'Kaynak ve hedef bina aynı olamaz.' using errcode = 'VT010'; end if;
  select ilce_id into v_i1 from bina where bina_id = p_kaynak;
  select ilce_id into v_i2 from bina where bina_id = p_hedef;
  if v_i1 is null or v_i2 is null then raise exception 'Bina bulunamadı.' using errcode = 'VT010'; end if;
  update baca set bina_id = p_hedef where bina_id = p_kaynak;
  update aktarim_satiri set bina_id = p_hedef where bina_id = p_kaynak;
  update bina set aktif_mi = false where bina_id = p_kaynak;
end $$;

-- ---------------------------------------------------------------------
-- Kontrol kaydetme (çevrimiçi ve çevrimdışı eşitleme ortak yordamı)
-- ---------------------------------------------------------------------
-- VG-38: kontrolün ayrıntı tabloları (madde sonuçları, çekiş, sızdırmazlık, standart, not) tek bir JSON özetinde
-- toplanır; sp_kontrol_kaydet kayıttan önce ve sonra bu özeti karşılaştırır, değiştiyse işlem günlüğüne tek satır yazar.
create or replace function fn_kontrol_detay_ozeti(p_kontrol_id bigint) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'maddeler', (select jsonb_object_agg(madde_id, jsonb_build_object('sonuc', sonuc, 'aciklama', aciklama)) from kontrol_madde_sonucu where kontrol_id = p_kontrol_id),
    'cekis', (select jsonb_agg((to_jsonb(c) - 'hesap_id' - 'kontrol_id') || jsonb_build_object('yukler',
               (select jsonb_agg(to_jsonb(y) - 'hesap_id' - 'yuk_id' order by y.yuk_durumu) from cekis_yuk_degeri y where y.hesap_id = c.hesap_id)))
               from cekis_hesabi c where c.kontrol_id = p_kontrol_id),
    'sizdirmazlik', (select jsonb_agg(to_jsonb(s) - 'test_id' - 'kontrol_id') from sizdirmazlik_testi s where s.kontrol_id = p_kontrol_id),
    'standartlar', (select jsonb_agg(standart_id order by standart_id) from kontrol_standart where kontrol_id = p_kontrol_id),
    'notlar', (select jsonb_agg(jsonb_build_object('not_id', not_id, 'metin', serbest_metin) order by sira_no) from kontrol_notu where kontrol_id = p_kontrol_id));
$$;

create or replace function sp_kontrol_kaydet(p_payload jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');   -- VG-99: kontrol verisini mühendisler yazar
  k jsonb := coalesce(p_payload -> 'kontrol', '{}'::jsonb);
  v_id bigint; v_istemci uuid; v_mevcut kontrol%rowtype; v_yeni kontrol%rowtype;
  v_beklenen int := nullif(p_payload ->> 'beklenen_surum', '')::int;
  c jsonb; v_hesap bigint; y jsonb; s jsonb; v_ilk boolean := false; v_detay_once jsonb; v_detay_sonra jsonb;
begin
  v_id      := nullif(k ->> 'kontrol_id', '')::bigint;
  v_istemci := nullif(k ->> 'istemci_kimligi', '')::uuid;
  if v_id is null and v_istemci is not null then
    select kontrol_id into v_id from kontrol where istemci_kimligi = v_istemci;
  end if;

  if v_id is null then
    v_ilk := true;
    v_yeni := jsonb_populate_record(null::kontrol, k);
    insert into kontrol (baca_id, musteri_id, kontrol_turu, onceki_kontrol_id, talep_kaynagi, talep_eden_firma_id, talep_tarihi,
                         muayene_tarihi, yapan_personel_id, onaylayan_personel_id, sonuc_aciklamasi, revizyon_mu,
                         istemci_kimligi, olusturan_kullanici_id)
    values (v_yeni.baca_id, v_yeni.musteri_id, v_yeni.kontrol_turu, v_yeni.onceki_kontrol_id, v_yeni.talep_kaynagi,
            v_yeni.talep_eden_firma_id, v_yeni.talep_tarihi, v_yeni.muayene_tarihi, v_yeni.yapan_personel_id,
            v_yeni.onaylayan_personel_id, v_yeni.sonuc_aciklamasi, coalesce(v_yeni.revizyon_mu, false),
            v_istemci, v_kul)
    returning kontrol_id into v_id;
  else
    select * into v_mevcut from kontrol where kontrol_id = v_id for update;
    if not found then raise exception 'Kontrol bulunamadı.' using errcode = 'VT001'; end if;
    if v_beklenen is not null and v_beklenen <> v_mevcut.surum then
      return jsonb_build_object('sonuc', 'CAKISMA', 'kontrol_id', v_id, 'sunucu_surumu', v_mevcut.surum,
        'mesaj', 'Kayıt başka bir cihazda veya kullanıcıda değiştirilmiş.');
    end if;
    if v_mevcut.durum <> 'ACIK' then
      raise exception 'Yalnızca açık kontrol düzenlenebilir.' using errcode = 'VT004';
    end if;
    v_detay_once := fn_kontrol_detay_ozeti(v_id);
    v_yeni := jsonb_populate_record(v_mevcut, k);
    update kontrol set musteri_id = v_yeni.musteri_id, talep_kaynagi = v_yeni.talep_kaynagi,
           talep_eden_firma_id = v_yeni.talep_eden_firma_id, talep_tarihi = v_yeni.talep_tarihi,
           muayene_tarihi = v_yeni.muayene_tarihi, yapan_personel_id = v_yeni.yapan_personel_id,
           onaylayan_personel_id = v_yeni.onaylayan_personel_id, sonuc_aciklamasi = v_yeni.sonuc_aciklamasi
     where kontrol_id = v_id;
  end if;

  -- maddeler
  if p_payload ? 'madde_sonuclari' then
    delete from kontrol_madde_sonucu where kontrol_id = v_id;
    insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_id, (e ->> 'madde_id')::smallint, (e ->> 'sonuc')::madde_sonucu, nullif(e ->> 'aciklama', '')
      from jsonb_array_elements(p_payload -> 'madde_sonuclari') e;
  end if;

  -- çekiş hesabı
  if p_payload ? 'cekis' then
    delete from cekis_yuk_degeri where hesap_id in (select hesap_id from cekis_hesabi where kontrol_id = v_id);
    delete from cekis_hesabi where kontrol_id = v_id;
    c := p_payload -> 'cekis';
    if c is not null and jsonb_typeof(c) = 'object' then
      insert into cekis_hesabi (kontrol_id, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, atik_gaz_tesisati_turu,
             guzergah, hava_temini, kurulum_odasi, agiz_tipi, agiz_zeta, mekan, rakim, guvenlik_se, duzeltme_sh,
             t_baca_agzi, t_disarida, t_isitilmayan, t_sicak_alan, t_cevre_havasi, isletme_turu, uyarilar)
      select v_id, coalesce(r.hesap_yazilimi, 'kesa-aladin'), r.yazilim_surumu, coalesce(r.hesap_standardi, 'EN_13384_1'),
             coalesce(r.hesap_tarihi, current_date), r.atik_gaz_tesisati_turu, coalesce(r.guzergah, 'BINA_DISINDA'),
             r.hava_temini, r.kurulum_odasi, r.agiz_tipi, r.agiz_zeta, r.mekan, r.rakim, r.guvenlik_se, r.duzeltme_sh,
             r.t_baca_agzi, r.t_disarida, r.t_isitilmayan, r.t_sicak_alan, r.t_cevre_havasi, r.isletme_turu, r.uyarilar
        from jsonb_populate_record(null::cekis_hesabi, c) r
      returning hesap_id into v_hesap;
      for y in select * from jsonb_array_elements(coalesce(c -> 'yukler', '[]'::jsonb)) loop
        insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, atesleme_guc_kw, co2_orani, atik_gaz_debisi,
               yanma_havasi_debisi, hava_ihtiyaci, atik_gaz_sicakligi, azami_sevk_basinci, gercek_sevk_basinci,
               basinc_sarti, basinc_uygun, negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
        select v_hesap, r.yuk_durumu, r.nominal_guc_kw, r.atesleme_guc_kw, r.co2_orani, r.atik_gaz_debisi,
               r.yanma_havasi_debisi, r.hava_ihtiyaci, r.atik_gaz_sicakligi, r.azami_sevk_basinci, r.gercek_sevk_basinci,
               r.basinc_sarti, (r.basinc_sarti >= 0), r.negatif_basinc, (r.negatif_basinc >= 0),
               r.sicaklik_farki, (r.sicaklik_farki >= 0), r.atik_gaz_hizi
          from jsonb_populate_record(null::cekis_yuk_degeri, y) r;
      end loop;
    end if;
  end if;

  -- sızdırmazlık
  if p_payload ? 'sizdirmazlik' then
    delete from sizdirmazlik_testi where kontrol_id = v_id;
    s := p_payload -> 'sizdirmazlik';
    if s is not null and jsonb_typeof(s) = 'object' then
      insert into sizdirmazlik_testi (kontrol_id, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi,
             test_basinci, baca_capi, test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak)
      select v_id, r.cihaz_marka, r.cihaz_model, r.cihaz_seri_no, r.kalibrasyon_tarihi, r.test_yontemi, r.test_basinci,
             r.baca_capi, r.test_uzunlugu, coalesce(r.kacak_birimi, 'M3_H'), r.izin_verilen_kacak, r.olculen_kacak
        from jsonb_populate_record(null::sizdirmazlik_testi, s) r;
    end if;
  end if;

  if p_payload ? 'standartlar' then
    delete from kontrol_standart where kontrol_id = v_id;
    insert into kontrol_standart (kontrol_id, standart_id)
    select distinct v_id, e::smallint from jsonb_array_elements_text(p_payload -> 'standartlar') e;
  elsif v_ilk then
    -- FR-27: kontrol açılırken türe göre varsayılan standartlar eklenir
    insert into kontrol_standart (kontrol_id, standart_id)
    select v_id, s.standart_id from standart s
     where s.aktif_mi and case v_yeni.kontrol_turu when 'PROJE' then s.proje_varsayilan when 'MONTAJ' then s.montaj_varsayilan
                                                   when 'PERIYODIK' then s.periyodik_varsayilan else s.sizdirmazlik_varsayilan end;
  end if;

  if p_payload ? 'notlar' then
    delete from kontrol_notu where kontrol_id = v_id;
    insert into kontrol_notu (kontrol_id, not_id, serbest_metin, sira_no)
    select v_id, nullif(e ->> 'not_id', '')::smallint, nullif(e ->> 'serbest_metin', ''), ord::smallint
      from jsonb_array_elements(p_payload -> 'notlar') with ordinality as t(e, ord);
  end if;

  v_detay_sonra := fn_kontrol_detay_ozeti(v_id);
  if v_detay_sonra is distinct from v_detay_once then
    insert into islem_logu (tablo_adi, kayit_anahtari, islem_turu, eski_deger, yeni_deger, kullanici_id)
    values ('kontrol_ayrinti', v_id::text, case when v_ilk then 'INSERT' else 'UPDATE' end::islem_turu,
            v_detay_once, v_detay_sonra, v_kul);
  end if;
  select * into v_mevcut from kontrol where kontrol_id = v_id;
  return jsonb_build_object('sonuc', 'BASARILI', 'kontrol_id', v_id, 'surum', v_mevcut.surum);
end $$;

-- Çevrimdışı taslakları sunucuya işler; aynı istemci kimliğiyle tekrar çağrı güvenlidir (VG-108, VG-109)
create or replace function sp_taslak_esitle(p_payload jsonb, p_cihaz text default null, p_istemci_zamani timestamptz default now())
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');   -- VG-99: kontrol verisini mühendisler yazar
  -- Her çevrimdışı gönderimin kendi kimliği vardır (esitleme_kimligi). Kontrolün kalıcı istemci_kimligi yalnız
  -- yeni kontrolün kopyalanmasını önler; eşitleme tekrarı için kullanılırsa aynı kontrolde ikinci çevrimdışı
  -- düzenleme "zaten gönderildi" sayılıp kaybolurdu. (Eski istemciler için istemci_kimligi yedek olarak okunur.)
  v_ist uuid := coalesce(nullif(p_payload ->> 'esitleme_kimligi', ''), nullif(p_payload -> 'kontrol' ->> 'istemci_kimligi', ''))::uuid;
  v_onceki esitleme_kaydi%rowtype; v_sonuc jsonb; v_durum esitleme_sonucu; v_mesaj text; v_kid bigint;
begin
  if v_ist is null then raise exception 'İstemci kimliği zorunludur.' using errcode = 'VT011'; end if;
  select * into v_onceki from esitleme_kaydi where istemci_kimligi = v_ist;
  if found and v_onceki.sonuc = 'BASARILI' then
    return jsonb_build_object('sonuc', 'BASARILI', 'tekrar', true, 'kontrol_id', v_onceki.kontrol_id);
  end if;
  begin
    v_sonuc := sp_kontrol_kaydet(p_payload);
    v_durum := (v_sonuc ->> 'sonuc')::esitleme_sonucu;
    v_kid   := (v_sonuc ->> 'kontrol_id')::bigint;
    v_mesaj := v_sonuc ->> 'mesaj';
  exception when others then
    v_durum := 'HATA'; v_mesaj := sqlerrm; v_kid := null;
    v_sonuc := jsonb_build_object('sonuc', 'HATA', 'mesaj', sqlerrm, 'kod', sqlstate);
  end;
  insert into esitleme_kaydi (kullanici_id, kontrol_id, istemci_kimligi, sonuc, mesaj, cihaz_bilgisi, istemci_zamani)
  values (v_kul, v_kid, v_ist, v_durum, v_mesaj, p_cihaz, p_istemci_zamani)
  on conflict (istemci_kimligi) do update
     set sonuc = excluded.sonuc, mesaj = excluded.mesaj, kontrol_id = excluded.kontrol_id,
         cihaz_bilgisi = excluded.cihaz_bilgisi, sunucu_zamani = now();
  return v_sonuc;
end $$;

-- ---------------------------------------------------------------------
-- Rapor üretimi, onay, revizyon, iptal
-- ---------------------------------------------------------------------
-- Raporun hazır olup olmadığını denetler ve kontrol sonucunu ölçülerden türetir
create or replace function fn_kontrol_sonuc_hesapla(p_kontrol_id bigint) returns kontrol_sonucu
language plpgsql stable security definer set search_path = public as $$
declare k kontrol%rowtype; v_sonuc kontrol_sonucu; v_eksik int; v_ud int; v_gs kontrol_sonucu; v_test varchar;
begin
  select * into k from kontrol where kontrol_id = p_kontrol_id;
  if not found then raise exception 'Kontrol bulunamadı.' using errcode = 'VT001'; end if;

  if k.kontrol_turu = 'PROJE' then
    select genel_sonuc into v_gs from cekis_hesabi where kontrol_id = p_kontrol_id;
    if v_gs is null then raise exception 'Proje kontrolü için çekiş hesabı ve yük değerleri girilmelidir.' using errcode = 'VT011'; end if;
    v_sonuc := v_gs;
  elsif k.kontrol_turu in ('MONTAJ', 'PERIYODIK') then
    select count(*) into v_eksik from kontrol_maddesi m
     where m.aktif_mi and not exists (select 1 from kontrol_madde_sonucu s where s.kontrol_id = p_kontrol_id and s.madde_id = m.madde_id);
    if v_eksik > 0 then raise exception 'Kontrol listesinde % madde işaretlenmemiş.', v_eksik using errcode = 'VT011'; end if;
    select count(*) into v_ud from kontrol_madde_sonucu where kontrol_id = p_kontrol_id and sonuc = 'UD';
    v_sonuc := case when v_ud > 0 then 'UYGUN_DEGIL' else 'UYGUN' end;
    -- FR-29, VG-61: periyodik kontrol sahadan alınan verilerle yapılan çekiş simülasyonuna dayanır → çekiş hesabı zorunlu.
    -- Montajda isteğe bağlıdır. Girilen hesabın "uygun değil" sonucu kontrol sonucunu da "uygun değil" yapar.
    -- (Arşiv aktarımı bu fonksiyonu çağırmaz; eski raporlar bu kuraldan muaftır.)
    if k.kontrol_turu = 'PERIYODIK' and not exists (select 1 from cekis_hesabi where kontrol_id = p_kontrol_id) then
      raise exception 'Periyodik kontrol için çekiş hesabı ve yük değerleri girilmelidir.' using errcode = 'VT011';
    end if;
    if exists (select 1 from cekis_hesabi where kontrol_id = p_kontrol_id) then
      select genel_sonuc into v_gs from cekis_hesabi where kontrol_id = p_kontrol_id;
      if v_gs is null then raise exception 'Çekiş hesabı açılmış ama yük değerleri girilmemiş.' using errcode = 'VT011'; end if;
      if v_gs = 'UYGUN_DEGIL' then v_sonuc := 'UYGUN_DEGIL'; end if;
    end if;
  else
    select sonuc into v_test from sizdirmazlik_testi where kontrol_id = p_kontrol_id;
    if v_test is null then raise exception 'Sızdırmazlık test ölçümleri girilmelidir.' using errcode = 'VT011'; end if;
    v_sonuc := case when v_test = 'SAGLADI' then 'UYGUN' else 'UYGUN_DEGIL' end;
  end if;

  if v_sonuc = 'UYGUN_DEGIL' and coalesce(btrim(k.sonuc_aciklamasi), '') = '' then
    raise exception '"Uygun değil" sonuçlar için sonuç açıklaması zorunludur.' using errcode = 'VT003';
  end if;
  return v_sonuc;
end $$;

create or replace function sp_rapor_olustur(p_kontrol_id bigint) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'); k kontrol%rowtype; v_sonuc kontrol_sonucu;
  v_tip rapor_tipi; v_no varchar; v_id bigint;
begin
  select * into k from kontrol where kontrol_id = p_kontrol_id for update;
  if not found then raise exception 'Kontrol bulunamadı.' using errcode = 'VT001'; end if;
  if k.durum <> 'ACIK' then raise exception 'Yalnızca açık kontrolden rapor üretilir.' using errcode = 'VT004'; end if;
  if exists (select 1 from rapor where kontrol_id = p_kontrol_id) then
    raise exception 'Bu kontrol için rapor zaten üretilmiş.' using errcode = 'VT004';
  end if;
  v_sonuc := fn_kontrol_sonuc_hesapla(p_kontrol_id);
  update kontrol set sonuc = v_sonuc where kontrol_id = p_kontrol_id;
  v_tip := fn_rapor_tipi_of(k.kontrol_turu);
  v_no  := sp_rapor_no_uret(v_tip, extract(year from current_date)::int);
  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, dogrulama_kodu)
  values (p_kontrol_id, v_no, v_tip, current_date, fn_dogrulama_kodu())
  returning rapor_id into v_id;
  return v_id;
end $$;

-- onay anında tüm içerik değişmez JSON olarak saklanır (VG-31)
create or replace function fn_rapor_goruntusu(p_kontrol_id bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'kontrol', to_jsonb(k) - 'istemci_kimligi',
    'baca', to_jsonb(b) || jsonb_build_object(
        'imalatci', (select unvan from firma where firma_id = b.imalatci_firma_id),
        'montajci', (select unvan from firma where firma_id = b.montajci_firma_id),
        'myk3', (select p.ad || ' ' || p.soyad || coalesce(' (' || p.myk_belge_no || ')', '') from personel p where p.personel_id = b.myk3_personel_id),
        'myk4', (select p.ad || ' ' || p.soyad || coalesce(' (' || p.myk_belge_no || ')', '') from personel p where p.personel_id = b.myk4_personel_id)),
    'bina', to_jsonb(bi) || jsonb_build_object('ilce_adi', ic.ilce_adi, 'il_adi', il.il_adi),
    'musteri', jsonb_build_object('ad_unvan', m.ad_unvan, 'telefon', m.telefon, 'eposta', m.eposta),
    'talep_eden_firma', (select f.unvan from firma f where f.firma_id = k.talep_eden_firma_id),
    'yapan', (select jsonb_build_object('ad_soyad', p.ad || ' ' || p.soyad, 'unvan', p.unvan, 'myk_seviye', p.myk_seviye,
                                        'myk_belge_no', p.myk_belge_no, 'firma', f.unvan)
                from personel p join firma f on f.firma_id = p.firma_id where p.personel_id = k.yapan_personel_id),
    'onaylayan', (select jsonb_build_object('ad_soyad', p.ad || ' ' || p.soyad, 'unvan', p.unvan, 'myk_belge_no', p.myk_belge_no)
                    from personel p where p.personel_id = k.onaylayan_personel_id),
    'cihazlar', coalesce((select jsonb_agg(to_jsonb(c) order by c.cihaz_id) from yakici_cihaz c where c.baca_id = k.baca_id and c.aktif_mi), '[]'),
    'hatlar', coalesce((select jsonb_agg(to_jsonb(h) || jsonb_build_object('direnc_unsurlari',
                 coalesce((select jsonb_agg(to_jsonb(d) order by d.direnc_id) from hat_direnc_unsuru d where d.hat_id = h.hat_id), '[]'))
                 order by h.hat_id) from baca_hatti h where h.baca_id = k.baca_id and h.aktif_mi), '[]'),
    'cekis', (select to_jsonb(ch) || jsonb_build_object('yukler',
                 coalesce((select jsonb_agg(to_jsonb(y) order by y.yuk_durumu) from cekis_yuk_degeri y where y.hesap_id = ch.hesap_id), '[]'))
                from cekis_hesabi ch where ch.kontrol_id = k.kontrol_id),
    'maddeler', coalesce((select jsonb_agg(jsonb_build_object('sira_no', mm.sira_no, 'madde_metni', mm.madde_metni,
                 'madde_grubu', mm.madde_grubu, 'sonuc', s.sonuc, 'aciklama', s.aciklama) order by mm.sira_no)
                from kontrol_madde_sonucu s join kontrol_maddesi mm on mm.madde_id = s.madde_id where s.kontrol_id = k.kontrol_id), '[]'),
    'sizdirmazlik', (select to_jsonb(t) from sizdirmazlik_testi t where t.kontrol_id = k.kontrol_id),
    'standartlar', coalesce((select jsonb_agg(sd.standart_kodu order by sd.standart_kodu)
                from kontrol_standart ks join standart sd on sd.standart_id = ks.standart_id where ks.kontrol_id = k.kontrol_id), '[]'),
    'notlar', coalesce((select jsonb_agg(coalesce(n.serbest_metin, ns.not_metni) order by n.sira_no)
                from kontrol_notu n left join not_sablonu ns on ns.not_id = n.not_id where n.kontrol_id = k.kontrol_id), '[]')
  )
  from kontrol k
  join baca b on b.baca_id = k.baca_id
  join bina bi on bi.bina_id = b.bina_id
  join ilce ic on ic.ilce_id = bi.ilce_id
  join il on il.il_id = ic.il_id
  join musteri m on m.musteri_id = k.musteri_id
  where k.kontrol_id = p_kontrol_id
$$;

-- taslak/onaylı önizleme: yalnız aktif kullanıcılar çağırabilir
create or replace function fn_rapor_onizleme(p_kontrol_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not fn_aktif_mi() then raise exception 'Hesabınız henüz onaylanmadı.' using errcode = 'VT014'; end if;
  return fn_rapor_goruntusu(p_kontrol_id);
end $$;

create or replace function sp_raporu_onayla(p_rapor_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('ONAY_MUHENDISI');   -- VG-99: rapor onayı yalnız onay mühendisi
  v_per bigint := fn_personel_id();
  r rapor%rowtype; k kontrol%rowtype; v_sonuc kontrol_sonucu; v_gor jsonb;
begin
  select * into r from rapor where rapor_id = p_rapor_id for update;
  if not found then raise exception 'Rapor bulunamadı.' using errcode = 'VT001'; end if;
  if r.durum <> 'TASLAK' then raise exception 'Yalnızca taslak rapor onaylanabilir.' using errcode = 'VT004'; end if;
  select * into k from kontrol where kontrol_id = r.kontrol_id for update;
  if not coalesce((select onay_yetkisi from personel where personel_id = v_per), false) then
    raise exception 'Onay yetkiniz tanımlı değil.' using errcode = 'VT006';
  end if;
  if v_per = k.yapan_personel_id then
    raise exception 'Raporu hazırlayan kişi aynı raporu onaylayamaz (ikinci göz ilkesi).' using errcode = 'VT006';
  end if;
  v_sonuc := fn_kontrol_sonuc_hesapla(k.kontrol_id);
  update kontrol set sonuc = v_sonuc, onaylayan_personel_id = v_per, durum = 'TAMAMLANDI' where kontrol_id = k.kontrol_id;
  v_gor := fn_rapor_goruntusu(k.kontrol_id);
  -- revizyon ise önceki sürüm önce geçersiz kılınır (aynı numaralı tek geçerli sürüm kuralı)
  if r.onceki_rapor_id is not null then
    update rapor set durum = 'GECERSIZ' where rapor_id = r.onceki_rapor_id and durum = 'ONAYLANDI';
  end if;
  perform set_config('vt.onay', 'on', true);
  update rapor set durum = 'ONAYLANDI', onay_zamani = now(), veri_goruntusu = v_gor where rapor_id = p_rapor_id;
  perform set_config('vt.onay', 'off', true);
  return jsonb_build_object('rapor_id', p_rapor_id, 'rapor_no', r.rapor_no, 'sonuc', v_sonuc);
end $$;

create or replace function sp_kontrol_iptal(p_kontrol_id bigint, p_gerekce text) returns void
language plpgsql security definer set search_path = public as $$
declare v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');
begin
  if coalesce(btrim(p_gerekce), '') = '' then raise exception 'İptal gerekçesi zorunludur.' using errcode = 'VT003'; end if;
  update kontrol set durum = 'IPTAL', sonuc_aciklamasi = coalesce(sonuc_aciklamasi || E'\n', '') || 'İptal gerekçesi: ' || p_gerekce
   where kontrol_id = p_kontrol_id and durum = 'ACIK';
  if not found then raise exception 'Yalnızca açık kontrol iptal edilebilir.' using errcode = 'VT004'; end if;
  update rapor set durum = 'GECERSIZ' where kontrol_id = p_kontrol_id and durum = 'TASLAK';
end $$;

-- Onaylı rapor için revizyon açar: kontrol ve ayrıntıları kopyalanır, aynı numaranın sonraki revizyonu taslak olur
create or replace function sp_revizyon_ac(p_rapor_id bigint, p_gerekce text) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');   -- VG-99: kontrol verisini mühendisler yazar
  r rapor%rowtype; k kontrol%rowtype; v_yk bigint; v_yr bigint; v_eh bigint; v_yh bigint;
begin
  if coalesce(btrim(p_gerekce), '') = '' then raise exception 'Revizyon gerekçesi zorunludur.' using errcode = 'VT012'; end if;
  select * into r from rapor where rapor_id = p_rapor_id for update;
  if not found or r.durum <> 'ONAYLANDI' then
    raise exception 'Yalnızca güncel ve onaylı rapora revizyon açılabilir.' using errcode = 'VT012';
  end if;
  if exists (select 1 from rapor where onceki_rapor_id = p_rapor_id and durum <> 'GECERSIZ') then
    raise exception 'Bu raporun açık bir revizyonu zaten var.' using errcode = 'VT012';
  end if;
  select * into k from kontrol where kontrol_id = r.kontrol_id;

  insert into kontrol (baca_id, musteri_id, kontrol_turu, onceki_kontrol_id, talep_kaynagi, talep_eden_firma_id, talep_tarihi,
                       muayene_tarihi, yapan_personel_id, sonuc_aciklamasi, revizyon_mu, olusturan_kullanici_id)
  values (k.baca_id, k.musteri_id, k.kontrol_turu, k.kontrol_id, k.talep_kaynagi, k.talep_eden_firma_id, k.talep_tarihi,
          k.muayene_tarihi, k.yapan_personel_id, k.sonuc_aciklamasi, true, v_kul)
  returning kontrol_id into v_yk;

  insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_yk, madde_id, sonuc, aciklama from kontrol_madde_sonucu where kontrol_id = k.kontrol_id;
  insert into kontrol_standart (kontrol_id, standart_id)
    select v_yk, standart_id from kontrol_standart where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, not_id, serbest_metin, sira_no)
    select v_yk, not_id, serbest_metin, sira_no from kontrol_notu where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, serbest_metin, sira_no)
    values (v_yk, 'Revizyon gerekçesi: ' || p_gerekce, coalesce((select max(sira_no) from kontrol_notu where kontrol_id = v_yk), 0) + 1);
  insert into sizdirmazlik_testi (kontrol_id, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi,
                                  test_basinci, baca_capi, test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak)
    select v_yk, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi, test_basinci, baca_capi,
           test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak from sizdirmazlik_testi where kontrol_id = k.kontrol_id;

  select hesap_id into v_eh from cekis_hesabi where kontrol_id = k.kontrol_id;
  if v_eh is not null then
    insert into cekis_hesabi (kontrol_id, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, atik_gaz_tesisati_turu,
           guzergah, hava_temini, kurulum_odasi, agiz_tipi, agiz_zeta, mekan, rakim, guvenlik_se, duzeltme_sh,
           t_baca_agzi, t_disarida, t_isitilmayan, t_sicak_alan, t_cevre_havasi, isletme_turu, uyarilar)
      select v_yk, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, atik_gaz_tesisati_turu,
             guzergah, hava_temini, kurulum_odasi, agiz_tipi, agiz_zeta, mekan, rakim, guvenlik_se, duzeltme_sh,
             t_baca_agzi, t_disarida, t_isitilmayan, t_sicak_alan, t_cevre_havasi, isletme_turu, uyarilar
        from cekis_hesabi where hesap_id = v_eh
      returning hesap_id into v_yh;
    insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, atesleme_guc_kw, co2_orani, atik_gaz_debisi,
           yanma_havasi_debisi, hava_ihtiyaci, atik_gaz_sicakligi, azami_sevk_basinci, gercek_sevk_basinci,
           basinc_sarti, basinc_uygun, negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
      select v_yh, yuk_durumu, nominal_guc_kw, atesleme_guc_kw, co2_orani, atik_gaz_debisi,
             yanma_havasi_debisi, hava_ihtiyaci, atik_gaz_sicakligi, azami_sevk_basinci, gercek_sevk_basinci,
             basinc_sarti, basinc_uygun, negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi
        from cekis_yuk_degeri where hesap_id = v_eh;
  end if;

  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, revizyon_no, onceki_rapor_id, dogrulama_kodu)
  values (v_yk, r.rapor_no, r.rapor_tipi, current_date, r.revizyon_no + 1, r.rapor_id, fn_dogrulama_kodu())
  returning rapor_id into v_yr;
  return v_yr;
end $$;

-- ---------------------------------------------------------------------
-- Geçmiş rapor aktarımı (Excel/CSV satırı) — satır başına kendi alt işlemi (SAVEPOINT)
-- ---------------------------------------------------------------------
create or replace function sp_arsiv_satiri_aktar(p_aktarim_id bigint, p_satir_no int, p_ham jsonb,
                                                 p_bina_id bigint default null, p_yeni_bina boolean default false)
returns aktarim_durumu
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_kul bigint := fn_yetki_zorunlu('BURO');   -- VG-99: arşiv aktarımını büro yapar
  v_per bigint := fn_personel_id(); v_yapan bigint; v_talep talep_kaynagi; v_talep_firma bigint;
  v_durum aktarim_durumu := 'BASARILI'; v_hata text; v_bina bigint := p_bina_id; v_skor numeric := null; v_kontrol bigint;
  v_il smallint; v_ilce int; v_musteri bigint; v_baca bigint; v_tur kontrol_turu; v_tip rapor_tipi; v_tarih date; v_muayene date;
  v_ad text; v_tel text; v_sonuc kontrol_sonucu; v_aday record; v_anahtar text; v_ayni numeric; v_uyari numeric;
  v_eski text; v_no varchar; v_tes text := nullif(btrim(coalesce(p_ham ->> 'tesisat_no', '')), ''); v_n int;
begin
  if not exists (select 1 from aktarim_kaydi where aktarim_id = p_aktarim_id) then
    raise exception 'Aktarım kaydı bulunamadı.' using errcode = 'VT011';
  end if;
  v_ayni := fn_param_sayi('benzerlik_ayni_esigi', 0.85);
  v_uyari := fn_param_sayi('benzerlik_uyari_esigi', 0.60);

  begin   -- alt işlem: hata olursa bu satırın tüm değişiklikleri geri alınır
    perform set_config('vt.arsiv', 'on', true);
    -- VG-111: UTF-8 olmayan dosya okunurken bozulan karakter (U+FFFD) satırı hatalı yapar
    if strpos(p_ham::text, chr(65533)) > 0 then
      raise exception 'Karakter kodlaması bozuk: dosya UTF-8 olarak kaydedilmemiş.';
    end if;
    -- istemci tek sütunlu adresi ayrıştıramadıysa satır yanlış binaya yazılmasın diye reddedilir
    if coalesce(btrim(p_ham ->> 'adres_hatasi'), '') <> '' then
      raise exception 'Adres ayrıştırılamadı: %', p_ham ->> 'adres_hatasi';
    end if;
    -- adres
    select il_id into v_il from il where fn_tr_sade(il_adi) = fn_tr_sade(p_ham ->> 'il');
    if v_il is null then raise exception 'İl bulunamadı: %', coalesce(p_ham ->> 'il', '(boş)'); end if;
    select ilce_id into v_ilce from ilce where il_id = v_il and fn_tr_sade(ilce_adi) = fn_tr_sade(p_ham ->> 'ilce');
    if v_ilce is null then
      if coalesce(btrim(p_ham ->> 'ilce'), '') = '' then raise exception 'İlçe boş.'; end if;
      -- yazım hatalı ilçe sessizce yeni ilçe açmasın: önce Tanımlar → İlçeler'den eklenmeli
      raise exception 'İlçe "%" % ilinde tanımlı değil; yazımı kontrol edin ya da önce Tanımlar → İlçeler''den ekleyin.',
        btrim(p_ham ->> 'ilce'), (select il_adi from il where il_id = v_il);
    end if;
    if coalesce(btrim(p_ham ->> 'mahalle'), '') = '' then raise exception 'Mahalle boş.'; end if;

    -- tür, tarih
    v_tur := case upper(coalesce(p_ham ->> 'rapor_tipi', ''))
               when 'RPR001' then 'PROJE' when 'PROJE' then 'PROJE'
               when 'RPR002' then 'MONTAJ' when 'MONTAJ' then 'MONTAJ'
               when 'RPR003' then 'PERIYODIK' when 'PERIYODIK' then 'PERIYODIK'
               when 'RPR004' then 'SIZDIRMAZLIK' when 'SIZDIRMAZLIK' then 'SIZDIRMAZLIK'
               else null end;
    if v_tur is null then raise exception 'Rapor tipi tanınmadı: %', coalesce(p_ham ->> 'rapor_tipi', '(boş)'); end if;
    v_tip := fn_rapor_tipi_of(v_tur);
    -- rapor tarihi raporun tarihidir; muayene tarihi ayrıca geldiyse kontrolün tarihi odur (yoksa rapor tarihi).
    -- Rapor tarihi yoksa muayene tarihi yedek olarak rapor tarihine de yazılır.
    begin v_muayene := nullif(btrim(p_ham ->> 'muayene_tarihi'), '')::date; exception when others then
      raise exception 'Muayene tarihi okunamadı: %', p_ham ->> 'muayene_tarihi'; end;
    begin v_tarih := coalesce(nullif(btrim(p_ham ->> 'rapor_tarihi'), '')::date, v_muayene); exception when others then v_tarih := null; end;
    if v_tarih is null then raise exception 'Rapor tarihi okunamadı: %', coalesce(p_ham ->> 'rapor_tarihi', '(boş)'); end if;
    v_muayene := coalesce(v_muayene, v_tarih);
    if v_muayene > v_tarih then raise exception 'Muayene tarihi (%) rapor tarihinden (%) sonra olamaz.', v_muayene, v_tarih; end if;
    -- sonuç: boşsa UYGUN; Türkçe yazımlar (UYGUN DEĞİL, U.D.) sadeleştirilerek tanınır, tanınmayan değer satırı reddeder
    v_sonuc := case fn_tr_sade(p_ham ->> 'sonuc')
                 when '' then 'UYGUN' when 'uygun' then 'UYGUN' when 'u' then 'UYGUN'
                 when 'uygun degil' then 'UYGUN_DEGIL' when 'ud' then 'UYGUN_DEGIL' when 'u d' then 'UYGUN_DEGIL'
                 else null end;
    if v_sonuc is null then raise exception 'Sonuç tanınmadı: %', p_ham ->> 'sonuc'; end if;
    v_ad := btrim(coalesce(p_ham ->> 'musteri_adi', ''));
    if v_ad = '' then raise exception 'Müşteri adı boş.'; end if;
    v_tel := fn_telefon_duzelt(p_ham ->> 'telefon');

    -- bina eşleştirme
    if v_bina is null and not p_yeni_bina then
      v_anahtar := fn_bina_anahtar(p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak', p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no');
      select bina_id into v_bina from bina where ilce_id = v_ilce and adres_normalize = v_anahtar;
      if found then v_skor := 1;
      else
        select * into v_aday from fn_benzer_bina_bul(v_ilce, p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak',
                                                    p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no') limit 1;
        if found then
          v_skor := v_aday.skor;
          if v_aday.skor >= v_ayni then v_bina := v_aday.bina_id;
          else v_bina := v_aday.bina_id; v_durum := 'ELLE_ESLESTIRME_BEKLIYOR'; end if;
        end if;
      end if;
    end if;

    if v_durum = 'BASARILI' then
      if v_bina is null then
        insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no, bina_adi, adres_ham, adres_normalize)
        values (v_ilce, p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak', p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no',
                p_ham ->> 'bina_adi', left(coalesce(btrim(p_ham ->> 'adres'), ''), 300), '')   -- FR-03: belgedeki özgün adres metni
        returning bina_id into v_bina;
        v_skor := coalesce(v_skor, 1);
      end if;

      select musteri_id into v_musteri from musteri
       where ad_normalize = fn_ad_normalize(v_ad) and coalesce(telefon, '') = coalesce(v_tel, '');
      if v_musteri is null then
        insert into musteri (musteri_tipi, ad_unvan, ad_normalize, telefon, eposta)
        values (coalesce(nullif(upper(p_ham ->> 'musteri_tipi'), '')::musteri_tipi, 'SAHIS'), v_ad, '', v_tel, p_ham ->> 'eposta')
        returning musteri_id into v_musteri;
      end if;

      -- baca seçimi (tesisat no bacaları ayırt eder):
      --  * tesisat no varsa: binada aynı tesisat no'lu aktif baca → o; yoksa tesisat no'su boş TEK aktif baca → o (tesisat no doldurulur);
      --    ikisi de yoksa yeni baca.
      --  * tesisat no yoksa: binada tek aktif baca → o; hiç yoksa yeni baca; birden fazla varsa hangi baca olduğu bilinemez → HATALI.
      if v_tes is not null then
        select baca_id into v_baca from baca where bina_id = v_bina and aktif_mi and tesisat_no = v_tes order by baca_id limit 1;
        if v_baca is null then
          select count(*), min(baca_id) into v_n, v_baca from baca where bina_id = v_bina and aktif_mi and tesisat_no is null;
          if v_n = 1 then update baca set tesisat_no = v_tes where baca_id = v_baca; else v_baca := null; end if;
        end if;
      else
        select count(*), min(baca_id) into v_n, v_baca from baca where bina_id = v_bina and aktif_mi;
        if v_n > 1 then
          raise exception 'Binada % aktif baca var; raporun hangi bacaya ait olduğu için tesisat no gerekli.', v_n;
        end if;
      end if;
      if v_baca is null then
        insert into baca (bina_id, tesisat_no, abone_no, yakma_tertibati, baca_konumu, baca_statusu)
        values (v_bina, v_tes, nullif(p_ham ->> 'abone_no', ''),
                coalesce(nullif(upper(p_ham ->> 'yakma_tertibati'), '')::yakma_tertibati, 'B_TIPI'),
                coalesce(nullif(upper(p_ham ->> 'baca_konumu'), '')::baca_konumu, 'BINA_DISI'), 'MEVCUT')
        returning baca_id into v_baca;
      end if;

      if exists (select 1 from kontrol k join rapor r on r.kontrol_id = k.kontrol_id
                  where k.baca_id = v_baca and k.kontrol_turu = v_tur and k.muayene_tarihi = v_muayene and r.kaynak = 'ARSIV') then
        raise exception 'Aynı baca, tür ve tarihte arşiv raporu zaten aktarılmış.';
      end if;

      -- muayeneyi yapan kişi adı sistemdeki personelle eşleşiyorsa kontrol ona yazılır (istatistik ve hatırlatma
      -- doğru kişiye gitsin); eşleşmezse aktarımı yapan büro personeli kaydedilir, adı ham veride kalır.
      select coalesce((select p.personel_id from personel p
                        where fn_ad_normalize(p.ad || ' ' || p.soyad) = fn_ad_normalize(coalesce(p_ham ->> 'muayeneyi_yapan', ''))
                        order by p.aktif_mi desc, p.personel_id limit 1), v_per) into v_yapan;
      -- talep kaynağı (FR-58): "gaz/Esgaz" → gaz dağıtım (firma adı eşleşirse ya da tek gaz dağıtım firması varsa),
      -- "montaj/firma" → montaj firması; boş ya da tanınmazsa şahsi.
      v_talep := case when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'gaz' then 'GAZ_DAGITIM'
                      when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'montaj|firma' then 'MONTAJ_FIRMASI' else 'SAHSI' end::talep_kaynagi;
      v_talep_firma := null;
      if v_talep in ('GAZ_DAGITIM', 'MONTAJ_FIRMASI') then
        select f.firma_id into v_talep_firma from firma f
         where f.aktif_mi and nullif(btrim(coalesce(p_ham ->> 'talep_eden_firma', '')), '') is not null
           and fn_ad_normalize(f.unvan) like '%' || fn_ad_normalize(p_ham ->> 'talep_eden_firma') || '%'
         order by f.firma_id limit 1;
        if v_talep_firma is null and v_talep = 'GAZ_DAGITIM' and (select count(*) from firma where firma_turu = 'GAZ_DAGITIM' and aktif_mi) = 1 then
          select firma_id into v_talep_firma from firma where firma_turu = 'GAZ_DAGITIM' and aktif_mi;
        end if;
        if v_talep = 'MONTAJ_FIRMASI' and v_talep_firma is null then
          select montajci_firma_id into v_talep_firma from baca where baca_id = v_baca;
          if v_talep_firma is null then v_talep := 'SAHSI'; end if;
        end if;
        if v_talep = 'GAZ_DAGITIM' and v_talep_firma is null then
          raise exception 'Gaz dağıtım talebi için firma bulunamadı: %', coalesce(p_ham ->> 'talep_eden_firma', '(boş)');
        end if;
      end if;
      insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, talep_eden_firma_id, muayene_tarihi, yapan_personel_id, sonuc, durum,
                           sonuc_aciklamasi, olusturan_kullanici_id)
      values (v_baca, v_musteri, v_tur, v_talep, v_talep_firma, v_muayene, v_yapan, v_sonuc, 'TAMAMLANDI',
              case when v_sonuc = 'UYGUN_DEGIL' then coalesce(p_ham ->> 'aciklama', 'Arşiv aktarımı') end, v_kul)
      returning kontrol_id into v_kontrol;
      -- VG-95 / VG-96: sistem biçimindeki eski rapor numarası aynen korunur; sayaç o numaranın devamından sürer.
      v_eski := upper(btrim(coalesce(p_ham ->> 'eski_rapor_no', '')));
      if v_eski ~ '^B-(PR|M|PE|S)-[0-9]{9}$' then
        if v_eski not like (case v_tip when 'RPR001' then 'B-PR-' when 'RPR002' then 'B-M-' when 'RPR003' then 'B-PE-' else 'B-S-' end) || '%' then
          raise exception 'Rapor numarası (%) rapor türüyle uyuşmuyor.', v_eski;
        end if;
        if exists (select 1 from rapor where rapor_no = v_eski) then
          raise exception 'Rapor numarası % sistemde zaten kayıtlı.', v_eski;
        end if;
        insert into rapor_numara_sayaci as s (rapor_tipi, yil, son_sira)
        values (v_tip, substr(right(v_eski, 9), 1, 4)::smallint, right(v_eski, 5)::int)
        on conflict (rapor_tipi, yil) do update set son_sira = greatest(s.son_sira, excluded.son_sira);
        v_no := v_eski;
      else
        v_no := sp_rapor_no_uret(v_tip, extract(year from v_tarih)::int);
      end if;
      insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, durum, onay_zamani, veri_goruntusu, dogrulama_kodu, kaynak)
      values (v_kontrol, v_no, v_tip, v_tarih, 'ONAYLANDI', now(),
              jsonb_build_object('kaynak', 'ARSIV', 'eski_rapor_no', p_ham ->> 'eski_rapor_no', 'ham_veri', p_ham),
              fn_dogrulama_kodu(), 'ARSIV');
    end if;
    perform set_config('vt.arsiv', 'off', true);
  exception when others then
    v_durum := 'HATALI'; v_hata := sqlerrm; v_kontrol := null;
    perform set_config('vt.arsiv', 'off', true);
  end;

  insert into aktarim_satiri (aktarim_id, satir_no, ham_veri, durum, hata_mesaji, bina_id, benzerlik_skoru, olusturulan_kontrol_id)
  values (p_aktarim_id, p_satir_no, p_ham, v_durum, v_hata,
          case when v_durum = 'HATALI' then null else v_bina end,
          case when v_durum = 'HATALI' then null else least(v_skor, 1) end, v_kontrol)
  on conflict (aktarim_id, satir_no) do update
     set ham_veri = excluded.ham_veri, durum = excluded.durum, hata_mesaji = excluded.hata_mesaji,
         bina_id = excluded.bina_id, benzerlik_skoru = excluded.benzerlik_skoru, olusturulan_kontrol_id = excluded.olusturulan_kontrol_id;
  return v_durum;
end $$;

-- bekleyen satırı kullanıcının kararıyla işler: p_bina_id verilirse o binaya, null ise yeni bina açılır
create or replace function sp_arsiv_elle_esle(p_satir_id bigint, p_bina_id bigint) returns aktarim_durumu
language plpgsql security definer set search_path = public as $$
declare v_kul bigint := fn_yetki_zorunlu('BURO'); s aktarim_satiri%rowtype;
begin
  select * into s from aktarim_satiri where satir_id = p_satir_id and durum in ('ELLE_ESLESTIRME_BEKLIYOR', 'HATALI');
  if not found then raise exception 'İşlenecek satır bulunamadı.' using errcode = 'VT011'; end if;
  return sp_arsiv_satiri_aktar(s.aktarim_id, s.satir_no, s.ham_veri, p_bina_id, p_bina_id is null);
end $$;

-- ---------------------------------------------------------------------
-- Sorgu fonksiyonları (SECURITY INVOKER: RLS geçerlidir)
-- ---------------------------------------------------------------------
create or replace function fn_bina_gecmisi(p_bina_id bigint)
returns table (rapor_id bigint, rapor_no varchar, rapor_tipi rapor_tipi, rapor_tarihi date, revizyon_no smallint,
               durum rapor_durumu, sonuc kontrol_sonucu, kaynak rapor_kaynagi, baca_id bigint, baca_tanimi varchar, kontrol_id bigint)
language sql stable set search_path = public as $$
  select r.rapor_id, r.rapor_no, r.rapor_tipi, r.rapor_tarihi, r.revizyon_no, r.durum, k.sonuc, r.kaynak,
         b.baca_id, b.baca_tanimi, k.kontrol_id
    from baca b join kontrol k on k.baca_id = b.baca_id join rapor r on r.kontrol_id = k.kontrol_id
   where b.bina_id = p_bina_id
   order by r.rapor_tarihi desc, r.rapor_id desc
$$;

-- FR-54: son onaylı periyodik kontrol veya sızdırmazlık testinden itibaren periyot (ay) dolan / dolmak üzere olan bacalar
create or replace function fn_yaklasan_periyodik(p_gun int default 30)
returns table (baca_id bigint, bina_id bigint, adres text, musteri_id bigint, musteri_adi varchar, musteri_eposta varchar,
               son_kontrol_tarihi date, vade date, kalan_gun int, son_rapor_no varchar, yapan_personel_id bigint)
language sql stable set search_path = public as $$
  with son as (
    select distinct on (k.baca_id) k.baca_id, k.musteri_id, k.muayene_tarihi, r.rapor_no, k.yapan_personel_id
      from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
     where k.kontrol_turu in ('PERIYODIK', 'SIZDIRMAZLIK')
     order by k.baca_id, k.muayene_tarihi desc, k.kontrol_id desc),
  vadeli as (
    select s.*, (s.muayene_tarihi + make_interval(months => fn_param_sayi('periyodik_ay', 12)::int))::date as vade from son s)
  select v.baca_id, b.bina_id, bi.adres_ham, m.musteri_id, m.ad_unvan, m.eposta, v.muayene_tarihi,
         v.vade, (v.vade - current_date)::int, v.rapor_no, v.yapan_personel_id
    from vadeli v
    join baca b on b.baca_id = v.baca_id and b.aktif_mi and b.baca_statusu = 'MEVCUT'
    join bina bi on bi.bina_id = b.bina_id and bi.aktif_mi
    join musteri m on m.musteri_id = v.musteri_id
   where v.vade <= current_date + p_gun
     and not exists (select 1 from kontrol a where a.baca_id = v.baca_id and a.kontrol_turu = 'PERIYODIK' and a.durum = 'ACIK')
   order by v.vade
$$;

-- FR-65 / FR-66: hatırlatmalar ilgili muayene personeline ve aktif yöneticilere kuyruğa alınır.
-- (baca, personel, vade) tekil olduğundan aynı vade için aynı kişiye ikinci e-posta oluşmaz (VG-107).
create or replace function sp_hatirlatma_planla(p_gun int default null) returns int
language plpgsql security definer set search_path = public as $$
declare v_gun int := coalesce(p_gun, fn_param_sayi('hatirlatma_gun', 30)::int); v_say int;
begin
  if auth.uid() is not null and not fn_yonetici_mi() then
    raise exception 'Bu işlem için yönetici yetkisi gerekir.' using errcode = 'VT006';
  end if;
  insert into eposta_kaydi (baca_id, personel_id, alici_adresi, konu, tur, planlanan_vade)
  select y.baca_id, a.personel_id, a.eposta,
         left(case when y.kalan_gun < 0 then 'Vadesi geçen periyodik kontrol — ' else 'Yaklaşan periyodik kontrol — ' end || y.adres, 200),
         'HATIRLATMA', y.vade
    from fn_yaklasan_periyodik(v_gun) y
    cross join lateral (
      select p.personel_id, p.eposta from personel p
       where p.personel_id = y.yapan_personel_id and p.aktif_mi and p.eposta is not null
      union
      select k.personel_id, coalesce(p.eposta, k.eposta) from kullanici k left join personel p on p.personel_id = k.personel_id
       where k.rol = 'YONETICI' and k.durum = 'AKTIF' and k.aktif_mi) a
  on conflict do nothing;
  get diagnostics v_say = row_count;
  return v_say;
end $$;

-- FR-55: dönem, personel, firma ve sonuç bazında istatistikler; en sık uygunsuz maddeler
create or replace function fn_istatistik(p_baslangic date default null, p_bitis date default null) returns jsonb
language sql stable set search_path = public as $$
  with r as (
    select ra.rapor_id, ra.rapor_tipi, ra.rapor_tarihi, ra.kaynak, k.kontrol_id, k.sonuc, k.yapan_personel_id, k.onaylayan_personel_id,
           k.talep_kaynagi, k.talep_eden_firma_id, b.montajci_firma_id
      from rapor ra join kontrol k on k.kontrol_id = ra.kontrol_id join baca b on b.baca_id = k.baca_id
     where ra.durum = 'ONAYLANDI'
       and ra.rapor_tarihi >= coalesce(p_baslangic, date '1900-01-01') and ra.rapor_tarihi <= coalesce(p_bitis, current_date))
  select jsonb_build_object(
    'donem', jsonb_build_object('baslangic', p_baslangic, 'bitis', coalesce(p_bitis, current_date)),
    'toplam', jsonb_build_object('rapor', (select count(*) from r),
                                 'uygun_degil', (select count(*) from r where sonuc = 'UYGUN_DEGIL'),
                                 'arsiv', (select count(*) from r where kaynak = 'ARSIV')),
    'aylik', coalesce((select jsonb_agg(x order by x.ay) from (
        select to_char(rapor_tarihi, 'YYYY-MM') ay, count(*) toplam,
               count(*) filter (where rapor_tipi = 'RPR001') proje, count(*) filter (where rapor_tipi = 'RPR002') montaj,
               count(*) filter (where rapor_tipi = 'RPR003') periyodik, count(*) filter (where rapor_tipi = 'RPR004') sizdirmazlik,
               count(*) filter (where sonuc = 'UYGUN_DEGIL') uygun_degil
          from r group by 1) x), '[]'),
    'personel', coalesce((select jsonb_agg(x order by x.kontrol desc, x.ad) from (
        select p.ad || ' ' || p.soyad ad,
               count(*) filter (where r.yapan_personel_id = p.personel_id) kontrol,
               count(*) filter (where r.yapan_personel_id = p.personel_id and r.sonuc = 'UYGUN_DEGIL') uygun_degil,
               count(*) filter (where r.onaylayan_personel_id = p.personel_id) onay
          from personel p join r on p.personel_id in (r.yapan_personel_id, r.onaylayan_personel_id)
         group by p.personel_id, p.ad, p.soyad) x), '[]'),
    'montajci_firma', coalesce((select jsonb_agg(x order by x.oran desc nulls last, x.rapor desc) from (
        select f.unvan, count(*) rapor, count(*) filter (where r.sonuc = 'UYGUN_DEGIL') uygun_degil,
               round(100.0 * count(*) filter (where r.sonuc = 'UYGUN_DEGIL') / count(*), 1) oran
          from r join firma f on f.firma_id = r.montajci_firma_id group by f.unvan) x), '[]'),
    'talep_kaynagi', coalesce((select jsonb_agg(x) from (
        select r.talep_kaynagi, coalesce(f.unvan, '—') firma, count(*) rapor
          from r left join firma f on f.firma_id = r.talep_eden_firma_id group by 1, 2 order by 3 desc) x), '[]'),
    'sik_uygunsuzluk', coalesce((select jsonb_agg(x order by x.sira) from (
        select rank() over (order by count(*) filter (where s.sonuc = 'UD') desc) sira, m.sira_no, m.madde_metni,
               count(*) filter (where s.sonuc = 'UD') uygun_degil, count(*) degerlendirme,
               round(100.0 * count(*) filter (where s.sonuc = 'UD') / nullif(count(*) filter (where s.sonuc <> 'NU'), 0), 1) oran
          from r join kontrol_madde_sonucu s on s.kontrol_id = r.kontrol_id join kontrol_maddesi m on m.madde_id = s.madde_id
         group by m.madde_id, m.sira_no, m.madde_metni
        having count(*) filter (where s.sonuc = 'UD') > 0
         order by 4 desc limit 10) x), '[]'),
    -- VG-86: en sık uygun değil çıkan maddeler, kontrol türü ve yıl kırılımında (her grupta ilk 5)
    'sik_uygunsuzluk_tur_yil', coalesce((select jsonb_agg(x order by x.yil desc, x.kontrol_turu, x.sira) from (
        select * from (
          select g.*, rank() over (partition by g.kontrol_turu, g.yil order by g.uygun_degil desc, g.sira_no) sira from (
            select k.kontrol_turu, extract(year from r.rapor_tarihi)::int yil, m.sira_no, m.madde_metni, count(*) uygun_degil
              from r join kontrol k on k.kontrol_id = r.kontrol_id join kontrol_madde_sonucu s on s.kontrol_id = r.kontrol_id and s.sonuc = 'UD'
              join kontrol_maddesi m on m.madde_id = s.madde_id
             group by 1, 2, 3, 4) g) t where t.sira <= 5) x), '[]'),
    -- VG-87: mühendis bazında aylık kontrol sayısı ve muayene ile onay arasındaki ortalama süre (gün)
    'muhendis_aylik', coalesce((select jsonb_agg(x order by x.ay desc, x.ad) from (
        select p.ad || ' ' || p.soyad ad, to_char(k.muayene_tarihi, 'YYYY-MM') ay, count(*) kontrol,
               round(avg(ra.onay_zamani::date - k.muayene_tarihi) filter (where r.kaynak = 'SISTEM'), 1) ort_onay_gun
          from r join kontrol k on k.kontrol_id = r.kontrol_id join rapor ra on ra.rapor_id = r.rapor_id
          join personel p on p.personel_id = k.yapan_personel_id
         group by p.personel_id, p.ad, p.soyad, 2) x), '[]'),
    -- VG-89: ısıl güç aralığı ve yakıt türüne göre çekiş hesabı uygunluk oranı
    'cekis_uygunluk', coalesce((select jsonb_agg(x order by x.yakit_turu, x.sira) from (
        select g.yakit_turu, g.sira, g.aralik, count(*) hesap, count(*) filter (where g.genel_sonuc = 'UYGUN') uygun,
               round(100.0 * count(*) filter (where g.genel_sonuc = 'UYGUN') / count(*), 1) oran
          from (select distinct on (c.hesap_id) c.hesap_id, c.genel_sonuc, y.yakit_turu,
                       case when y.isil_guc_kcal_h <= 20640 then 1 when y.isil_guc_kcal_h <= 42990 then 2
                            when y.isil_guc_kcal_h <= 85985 then 3 else 4 end sira,
                       case when y.isil_guc_kcal_h <= 20640 then '≤ 24 kW' when y.isil_guc_kcal_h <= 42990 then '24–50 kW'
                            when y.isil_guc_kcal_h <= 85985 then '50–100 kW' else '> 100 kW' end aralik
                  from r join cekis_hesabi c on c.kontrol_id = r.kontrol_id
                  join kontrol k on k.kontrol_id = r.kontrol_id
                  join yakici_cihaz y on y.baca_id = k.baca_id and y.aktif_mi
                 where c.genel_sonuc is not null
                 order by c.hesap_id, y.isil_guc_kcal_h desc) g
         group by g.yakit_turu, g.sira, g.aralik) x), '[]'))
$$;
-- Herkese açık rapor doğrulama: kişisel veri veya tam adres dönmez
create or replace function fn_rapor_dogrula(p_kod text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r record;
begin
  select ra.rapor_no, ra.rapor_tipi, ra.rapor_tarihi, ra.revizyon_no, ra.durum, ra.kaynak, ra.rapor_id, k.sonuc, k.kontrol_turu,
         ic.ilce_adi, il.il_adi,
         exists (select 1 from rapor y where y.onceki_rapor_id = ra.rapor_id and y.durum = 'ONAYLANDI') as yeni_surum_var
    into r
    from rapor ra join kontrol k on k.kontrol_id = ra.kontrol_id
    join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id
    join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
   where ra.dogrulama_kodu = upper(btrim(coalesce(p_kod, '')));
  if not found then return jsonb_build_object('bulundu', false); end if;
  return jsonb_build_object('bulundu', true, 'rapor_no', r.rapor_no, 'rapor_tipi', r.rapor_tipi, 'rapor_tarihi', r.rapor_tarihi,
    'revizyon_no', r.revizyon_no, 'durum', r.durum, 'kaynak', r.kaynak, 'sonuc', r.sonuc,
    'guncel_mi', (r.durum = 'ONAYLANDI'), 'daha_yeni_surum_var', r.yeni_surum_var, 'il', r.il_adi, 'ilce', r.ilce_adi);
end $$;

-- Ana panel sayaçları
create or replace function fn_panel_ozeti() returns jsonb
language plpgsql stable set search_path = public as $$
declare v jsonb;
begin
  select jsonb_build_object(
    'acik_kontrol', (select count(*) from kontrol where durum = 'ACIK'),
    'onay_bekleyen_rapor', (select count(*) from rapor where durum = 'TASLAK'),
    'yaklasan_periyodik', (select count(*) from fn_yaklasan_periyodik(fn_param_sayi('hatirlatma_gun', 30)::int) where kalan_gun >= 0),
    'geciken_periyodik', (select count(*) from fn_yaklasan_periyodik(0) where kalan_gun < 0),
    'bekleyen_kullanici', (select count(*) from kullanici where durum = 'BEKLIYOR'),
    'elle_esleme_bekleyen', (select count(*) from aktarim_satiri where durum = 'ELLE_ESLESTIRME_BEKLIYOR'),
    'son_12_ay', coalesce((select jsonb_object_agg(rapor_tipi, n) from
         (select rapor_tipi, count(*) n from rapor where durum in ('ONAYLANDI','GECERSIZ')
           and rapor_tarihi >= current_date - interval '12 months' group by rapor_tipi) t), '{}'::jsonb),
    'uygun_degil_son_12_ay', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id
         where r.durum = 'ONAYLANDI' and k.sonuc = 'UYGUN_DEGIL' and r.rapor_tarihi >= current_date - interval '12 months')
  ) into v;
  return v;
end $$;


-- ===== 0007_guvenlik.sql =====
-- =====================================================================
-- 0007_guvenlik.sql  |  Satır düzeyi güvenlik (RLS) ve yetkiler
-- İlkeler:
--  * anon: yalnızca fn_rapor_dogrula çalıştırabilir.
--  * authenticated: hiçbir tabloda DELETE hakkı yoktur (kayıt silinmez, aktif_mi/IPTAL ile kapatılır).
--  * onay bekleyen kullanıcı yalnızca kendi kullanıcı satırını ve sp_giris'i görür.
--  * rapor, sayaç, günlük, aktarım gibi tablolara yazma yalnızca yordamlar üzerinden olur.
-- =====================================================================

-- ---------- genel yetkiler ----------
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

grant usage on schema public to anon, authenticated, service_role;
grant select, insert, update on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant all on all tables    in schema public to service_role;
grant all on all sequences in schema public to service_role;

-- yazımı yalnızca yordamla yapılan tablolardan doğrudan yazma hakkı alınır
revoke insert, update on rapor, rapor_numara_sayaci, islem_logu, kullanici, aktarim_kaydi, aktarim_satiri,
                          esitleme_kaydi, eposta_kaydi, ilce, il
  from authenticated;
grant insert on aktarim_kaydi to authenticated;   -- dosya yükleme başlığı (RLS ile sınırlı)
grant insert, update on ilce to authenticated;    -- yönetici yeni ilçe ekleyebilir (RLS ile sınırlı)
grant select on rapor_numara_sayaci to authenticated;

-- yardımcı fonksiyonlar RLS ilkelerinde kullanılır
grant execute on function fn_kullanici_id(), fn_aktif_mi(), fn_rol(), fn_yonetici_mi(), fn_personel_id(),
                          fn_rol_var(variadic kullanici_rol[]) to authenticated;
grant execute on function fn_tr_sade(text), fn_ad_normalize(text), fn_adres_normalize(text), fn_bina_anahtar(text, text, text, text),
                          fn_sayilar(text), fn_telefon_duzelt(text), fn_kw_kcal(numeric), fn_kcal_kw(numeric),
                          fn_param(text), fn_param_sayi(text, numeric) to authenticated, service_role;
grant execute on function fn_rapor_tipi_of(kontrol_turu) to authenticated, service_role;

-- uygulamanın çağırdığı yordamlar
grant execute on function sp_giris(), sp_kullanici_onayla(bigint, bigint, kullanici_rol), sp_kullanici_reddet(bigint),
      sp_kullanici_durum_ayarla(bigint, boolean), sp_kullanici_rol_degistir(bigint, kullanici_rol),
      fn_benzer_bina_bul(int, text, text, text, text), sp_bina_birlestir(bigint, bigint),
      sp_kontrol_kaydet(jsonb), sp_taslak_esitle(jsonb, text, timestamptz),
      sp_rapor_olustur(bigint), sp_raporu_onayla(bigint), sp_kontrol_iptal(bigint, text), sp_revizyon_ac(bigint, text),
      sp_arsiv_satiri_aktar(bigint, int, jsonb, bigint, boolean), sp_arsiv_elle_esle(bigint, bigint),
      fn_bina_gecmisi(bigint), fn_yaklasan_periyodik(int), sp_hatirlatma_planla(int), fn_panel_ozeti(),
      fn_kontrol_sonuc_hesapla(bigint), fn_rapor_onizleme(bigint), fn_istatistik(date, date)
  to authenticated;
grant execute on function sp_hatirlatma_planla(int), fn_yaklasan_periyodik(int) to service_role;
grant execute on function sp_ilk_yonetici_ata(text, text, text, bigint) to service_role;
grant execute on function fn_rapor_dogrula(text) to anon, authenticated;

-- ---------- RLS açılışı ----------
do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table %I enable row level security', t);
  end loop;
end $$;

-- ---------- okuma: aktif kullanıcı her yerden okur (günlük, e-posta ve kullanıcı hariç) ----------
do $$ declare t text; begin
  foreach t in array array['il','ilce','adres_kisaltma','bina','musteri','firma','personel','baca','yakici_cihaz','baca_hatti',
      'hat_direnc_unsuru','standart','kontrol_maddesi','not_sablonu','kontrol','cekis_hesabi','cekis_yuk_degeri',
      'kontrol_madde_sonucu','sizdirmazlik_testi','kontrol_standart','kontrol_notu','ek_dosya','rapor','sistem_parametresi'] loop
    execute format('create policy %I on %I for select to authenticated using (fn_aktif_mi())', t || '_oku', t);
  end loop;
end $$;

-- ---------- yazma: tanım tabloları yalnızca yönetici ----------
do $$ declare t text; begin
  foreach t in array array['adres_kisaltma','standart','kontrol_maddesi','not_sablonu','sistem_parametresi','ilce'] loop
    execute format('create policy %I on %I for insert to authenticated with check (fn_yonetici_mi())', t || '_ekle', t);
    execute format('create policy %I on %I for update to authenticated using (fn_yonetici_mi()) with check (fn_yonetici_mi())', t || '_guncelle', t);
  end loop;
end $$;

-- ---------- yazma (VG-99, Tablo 5.17): müşteri/adres/baca/cihaz/hat tüm aktif rollere; firma-personel ekleme yönetici+büro, güncelleme yönetici ----------
do $$ declare t text; begin
  foreach t in array array['bina','musteri','baca','yakici_cihaz','baca_hatti','hat_direnc_unsuru'] loop
    execute format('create policy %I on %I for insert to authenticated with check (fn_aktif_mi())', t || '_ekle', t);
    execute format('create policy %I on %I for update to authenticated using (fn_aktif_mi()) with check (fn_aktif_mi())', t || '_guncelle', t);
  end loop;
  foreach t in array array['firma','personel'] loop
    execute format('create policy %I on %I for insert to authenticated with check (fn_rol_var(''YONETICI'',''BURO''))', t || '_ekle', t);
    execute format('create policy %I on %I for update to authenticated using (fn_yonetici_mi()) with check (fn_yonetici_mi())', t || '_guncelle', t);
  end loop;
end $$;

-- kontrol: yalnız muayene ve onay mühendisleri, yalnız açık (taslak) kayıtlar; yönetici ve büro okur (VG-99).
create policy kontrol_ekle     on kontrol for insert to authenticated with check (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'));
create policy kontrol_guncelle on kontrol for update to authenticated
  using (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') and durum = 'ACIK') with check (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'));

-- ek dosya: yükleyen kendi adına ekler
create policy ek_dosya_ekle on ek_dosya for insert to authenticated
  with check (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') and yukleyen_id = fn_kullanici_id());

-- ---------- kullanıcı: kendi satırı herkes (onay bekleyen dahil), tümü yönetici ----------
create policy kullanici_oku on kullanici for select to authenticated
  using (auth_kullanici_id = auth.uid() or fn_yonetici_mi());

-- ---------- günlük, e-posta, aktarım, eşitleme ----------
create policy log_oku on islem_logu for select to authenticated using (fn_yonetici_mi());
create policy eposta_oku on eposta_kaydi for select to authenticated using (fn_rol_var('YONETICI', 'BURO'));
create policy aktarim_oku on aktarim_kaydi for select to authenticated using (fn_rol_var('YONETICI', 'BURO'));
create policy aktarim_ekle on aktarim_kaydi for insert to authenticated
  with check (fn_rol_var('BURO') and kullanici_id = fn_kullanici_id());
create policy aktarim_satir_oku on aktarim_satiri for select to authenticated using (fn_rol_var('YONETICI', 'BURO'));
create policy esitleme_oku on esitleme_kaydi for select to authenticated
  using (fn_yonetici_mi() or kullanici_id = fn_kullanici_id());
create policy sayac_oku on rapor_numara_sayaci for select to authenticated using (fn_yonetici_mi());


-- ===== 0008_gorunumler.sql =====
-- =====================================================================
-- 0008_gorunumler.sql  |  Liste ekranları ve dışa aktarım için görünümler
-- security_invoker: görünüm, çağıran kullanıcının RLS yetkileriyle çalışır.
-- =====================================================================

create view v_bina_ozet with (security_invoker = true) as
select bi.bina_id, bi.adres_ham, bi.bina_adi, bi.mahalle, bi.cadde_sokak, bi.dis_kapi_no, bi.ic_kapi_no, bi.rakim, bi.aktif_mi,
       bi.adres_normalize || ' ' || fn_tr_sade(coalesce(bi.bina_adi, '') || ' ' || ic.ilce_adi) as ara,
       ic.ilce_id, ic.ilce_adi, il.il_id, il.il_adi,
       (select count(*) from baca b where b.bina_id = bi.bina_id and b.aktif_mi)  as baca_sayisi,
       (select max(r.rapor_tarihi) from baca b join kontrol k on k.baca_id = b.baca_id
          join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI' where b.bina_id = bi.bina_id) as son_rapor_tarihi
  from bina bi join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id;

create view v_baca_ozet with (security_invoker = true) as
select b.baca_id, b.bina_id, b.baca_tanimi, b.tesisat_no, b.abone_no, b.yakma_tertibati, b.baca_konumu, b.baca_statusu,
       b.montaj_tarihi, b.aktif_mi, bi.adres_ham, ic.ilce_adi, il.il_adi,
       bi.adres_normalize || ' ' || coalesce(b.tesisat_no, '') || ' ' || coalesce(b.abone_no, '') || ' ' || fn_tr_sade(coalesce(b.baca_tanimi, '') || ' ' || ic.ilce_adi) as ara,
       (select count(*) from yakici_cihaz c where c.baca_id = b.baca_id and c.aktif_mi)               as cihaz_sayisi,
       (select coalesce(sum(c.isil_guc_kcal_h * c.cihaz_sayisi), 0) from yakici_cihaz c where c.baca_id = b.baca_id and c.aktif_mi) as toplam_kcal_h,
       (select max(r.rapor_tarihi) from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
          where k.baca_id = b.baca_id)                                                               as son_rapor_tarihi,
       im.unvan as imalatci_unvan, mo.unvan as montajci_unvan
  from baca b join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
  left join firma im on im.firma_id = b.imalatci_firma_id
  left join firma mo on mo.firma_id = b.montajci_firma_id;

create view v_kontrol_liste with (security_invoker = true) as
select k.kontrol_id, k.kontrol_turu, k.durum, k.sonuc, k.muayene_tarihi, k.revizyon_mu, k.surum, k.baca_id,
       bi.bina_id, bi.adres_ham, ic.ilce_adi, m.musteri_id, m.ad_unvan as musteri_adi,
       yp.ad || ' ' || yp.soyad as yapan, op.ad || ' ' || op.soyad as onaylayan,
       r.rapor_id, r.rapor_no, r.rapor_tipi, r.durum as rapor_durumu, r.revizyon_no,
       bi.adres_normalize || ' ' || m.ad_normalize || ' ' || lower(coalesce(r.rapor_no, '')) as ara
  from kontrol k
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id
  left join rapor r on r.kontrol_id = k.kontrol_id;

create view v_rapor_liste with (security_invoker = true) as
select r.rapor_id, r.rapor_no, r.rapor_tipi, r.rapor_tarihi, r.revizyon_no, r.durum, r.kaynak, r.dogrulama_kodu, r.onay_zamani,
       k.kontrol_id, k.kontrol_turu, k.sonuc, k.muayene_tarihi,
       bi.bina_id, bi.adres_ham, bi.mahalle, ic.ilce_adi, il.il_adi,
       m.ad_unvan as musteri_adi, b.baca_id, b.tesisat_no,
       yp.ad || ' ' || yp.soyad as yapan, op.ad || ' ' || op.soyad as onaylayan,
       k.talep_kaynagi, tf.unvan as talep_eden_firma, mf.unvan as montajci_firma,
       -- FR-57: dışa aktarımda ısıl güç kcal/h cinsinden
       (select coalesce(sum(c.isil_guc_kcal_h * c.cihaz_sayisi), 0) from yakici_cihaz c where c.baca_id = b.baca_id and c.aktif_mi) as toplam_kcal_h,
       -- FR-53: müşteri, adres, rapor no, tesisat, personel ve firmaya göre aksan duyarsız arama
       bi.adres_normalize || ' ' || m.ad_normalize || ' ' || lower(r.rapor_no) || ' ' || coalesce(b.tesisat_no, '') || ' ' ||
       fn_tr_sade(concat_ws(' ', yp.ad, yp.soyad, op.ad, op.soyad, tf.unvan, mf.unvan, ic.ilce_adi)) as ara
  from rapor r join kontrol k on k.kontrol_id = r.kontrol_id
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id
  join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id
  left join firma tf on tf.firma_id = k.talep_eden_firma_id
  left join firma mf on mf.firma_id = b.montajci_firma_id;

create view v_kullanici_liste with (security_invoker = true) as
select u.kullanici_id, u.eposta, u.durum, u.rol, u.aktif_mi, u.olusturma_zamani, u.onay_zamani, u.son_giris_zamani,
       p.personel_id, p.ad || ' ' || p.soyad as personel, f.unvan as firma, a.eposta as onaylayan_eposta
  from kullanici u left join personel p on p.personel_id = u.personel_id
  left join firma f on f.firma_id = p.firma_id left join kullanici a on a.kullanici_id = u.onaylayan_id;

create view v_personel_liste with (security_invoker = true) as
select p.personel_id, p.firma_id, f.unvan as firma, p.ad, p.soyad, p.unvan, p.telefon, p.eposta, p.myk_seviye, p.myk_belge_no,
       p.myk_belge_gecerlilik, p.onay_yetkisi, p.aktif_mi,
       case when p.myk_belge_gecerlilik is not null and p.myk_belge_gecerlilik < current_date then true else false end as myk_suresi_dolmus
  from personel p join firma f on f.firma_id = p.firma_id;

-- Excel/CSV dışa aktarım: düz, sütun başlıkları Türkçe okunur
create view v_disa_aktarim_rapor with (security_invoker = true) as
select r.rapor_no as "Rapor No", r.revizyon_no as "Revizyon", r.rapor_tipi as "Rapor Tipi", r.rapor_tarihi as "Rapor Tarihi",
       r.durum as "Durum", k.sonuc as "Sonuç", il.il_adi as "İl", ic.ilce_adi as "İlçe", bi.mahalle as "Mahalle",
       bi.cadde_sokak as "Cadde/Sokak", bi.dis_kapi_no as "Dış Kapı No", bi.ic_kapi_no as "İç Kapı No",
       m.ad_unvan as "Müşteri", b.tesisat_no as "Tesisat No", b.yakma_tertibati as "Yakma Tertibatı",
       yp.ad || ' ' || yp.soyad as "Yapan", op.ad || ' ' || op.soyad as "Onaylayan", r.kaynak as "Kaynak"
  from rapor r join kontrol k on k.kontrol_id = r.kontrol_id
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id
  join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id;

grant select on v_bina_ozet, v_baca_ozet, v_kontrol_liste, v_rapor_liste, v_kullanici_liste, v_personel_liste, v_disa_aktarim_rapor
  to authenticated;


-- ===== 0009_tanimlar.sql =====
-- =====================================================================
-- 0009_tanimlar.sql  |  Tanım (referans) verileri
-- Yönetici ekranından düzenlenebilir; buradaki değerler başlangıç kümesidir.
-- =====================================================================

insert into il (il_id, il_adi) values
 (1,'Adana'),(2,'Adıyaman'),(3,'Afyonkarahisar'),(4,'Ağrı'),(5,'Amasya'),(6,'Ankara'),(7,'Antalya'),(8,'Artvin'),(9,'Aydın'),
 (10,'Balıkesir'),(11,'Bilecik'),(12,'Bingöl'),(13,'Bitlis'),(14,'Bolu'),(15,'Burdur'),(16,'Bursa'),(17,'Çanakkale'),(18,'Çankırı'),
 (19,'Çorum'),(20,'Denizli'),(21,'Diyarbakır'),(22,'Edirne'),(23,'Elazığ'),(24,'Erzincan'),(25,'Erzurum'),(26,'Eskişehir'),
 (27,'Gaziantep'),(28,'Giresun'),(29,'Gümüşhane'),(30,'Hakkâri'),(31,'Hatay'),(32,'Isparta'),(33,'Mersin'),(34,'İstanbul'),
 (35,'İzmir'),(36,'Kars'),(37,'Kastamonu'),(38,'Kayseri'),(39,'Kırklareli'),(40,'Kırşehir'),(41,'Kocaeli'),(42,'Konya'),
 (43,'Kütahya'),(44,'Malatya'),(45,'Manisa'),(46,'Kahramanmaraş'),(47,'Mardin'),(48,'Muğla'),(49,'Muş'),(50,'Nevşehir'),
 (51,'Niğde'),(52,'Ordu'),(53,'Rize'),(54,'Sakarya'),(55,'Samsun'),(56,'Siirt'),(57,'Sinop'),(58,'Sivas'),(59,'Tekirdağ'),
 (60,'Tokat'),(61,'Trabzon'),(62,'Tunceli'),(63,'Şanlıurfa'),(64,'Uşak'),(65,'Van'),(66,'Yozgat'),(67,'Zonguldak'),
 (68,'Aksaray'),(69,'Bayburt'),(70,'Karaman'),(71,'Kırıkkale'),(72,'Batman'),(73,'Şırnak'),(74,'Bartın'),(75,'Ardahan'),
 (76,'Iğdır'),(77,'Yalova'),(78,'Karabük'),(79,'Kilis'),(80,'Osmaniye'),(81,'Düzce');

-- Eskişehir ilçeleri (diğer iller arşiv aktarımında ya da yönetici ekranından eklenir)
insert into ilce (il_id, ilce_adi) values
 (26,'Alpu'),(26,'Beylikova'),(26,'Çifteler'),(26,'Günyüzü'),(26,'Han'),(26,'İnönü'),(26,'Mahmudiye'),(26,'Mihalgazi'),
 (26,'Mihalıççık'),(26,'Odunpazarı'),(26,'Sarıcakaya'),(26,'Seyitgazi'),(26,'Sivrihisar'),(26,'Tepebaşı');

-- Adres kısaltmaları: sol sütun fn_tr_sade biçimindedir (küçük harf, aksansız). Boş karşılık = atılan sözcük.
insert into adres_kisaltma (kisaltma, acik_hali) values
 ('cd','cadde'),('cad','cadde'),('cadde','cadde'),('caddesi','cadde'),
 ('sk','sokak'),('sok','sokak'),('sokak','sokak'),('sokagi','sokak'),
 ('mah','') ,('mh',''),('mahalle',''),('mahallesi',''),
 ('bulv','bulvar'),('blv','bulvar'),('bul','bulvar'),('bulvar','bulvar'),('bulvari','bulvar'),
 ('apt','apartman'),('apartman','apartman'),('apartmani','apartman'),
 ('sit','site'),('site','site'),('sitesi','site'),
 ('no','no'),('numara','no'),
 ('d','daire'),('daire','daire'),
 ('bl','blok'),('blok','blok'),
 ('mevkii','mevki'),('mevki','mevki'),
 ('kapi','kapi'),('kp','kapi'),
 ('kat','kat'),('k','kat');

-- Varsayılan standartlar raporun Tablo 2.1'ine göredir (FR-27):
--   RPR001 proje: TS EN 13384-1+A1, TS EN 13384-2+A1 · RPR002 montaj: TS EN 15287-1+A1, TS EN 15287-2, TS 7363
--   RPR003 periyodik: beşi birden · RPR004 sızdırmazlık: TS EN 15287-1+A1, TS EN 15287-2
-- Diğerleri seçilebilir ama varsayılan değildir. Kimlik sırası (1–5) seed ve testlerde kullanılır.
insert into standart (standart_kodu, standart_adi, proje_varsayilan, montaj_varsayilan, periyodik_varsayilan, sizdirmazlik_varsayilan) values
 ('TS EN 13384-1+A1', 'Bacalar — Isıl ve akışkanlar dinamiği hesaplama metotları — Bölüm 1: Tek cihaz bağlı bacalar',          true,  false, true,  false),
 ('TS EN 13384-2+A1', 'Bacalar — Isıl ve akışkanlar dinamiği hesaplama metotları — Bölüm 2: Birden fazla cihaz bağlı bacalar',  true,  false, true,  false),
 ('TS EN 15287-1+A1', 'Bacalar — Tasarım, montaj ve devreye alma — Bölüm 1: Bacalı (oda havası kullanan) cihazlar için bacalar', false, true,  true,  true),
 ('TS EN 15287-2',    'Bacalar — Tasarım, montaj ve devreye alma — Bölüm 2: Oda havasından bağımsız (hermetik) cihazlar için bacalar', false, true, true, true),
 ('TS 7363',          'Doğal gaz yakıcı cihazlar için atık gaz tahliye bacaları',                                                false, true,  true,  false),
 ('ESGAZ ST.12.04',   'Eskişehir Doğal Gaz — Baca kontrollerinde esas alınan teknik doküman',                                   false, false, false, false),
 ('TS EN 1856-1',     'Bacalar — Metal bacalar için gerekler — Sistem bacaları',                                                false, false, false, false),
 ('TS EN 1856-2',     'Bacalar — Metal bacalar için gerekler — Metal astarlar ve bağlantı bacaları',                            false, false, false, false),
 ('TS EN 1443',       'Bacalar — Genel şartlar',                                                                                false, false, false, false);

-- 20 maddelik kontrol listesi (montaj ve periyodik): firmanın Word raporundaki (RPR002/RPR003 şablonu) sırayla
-- 19 "Baca montaj uygunluk kontrolü" maddesi + "Yapılan testler ve ölçümler" bölümündeki sızdırmazlık testi.
-- tools/word_xlsx dönüştürücüsünün M01–M20 sütunları bu sira_no'lara karşılık gelir.
-- Metinler yönetici ekranından güncellenir; sürümleme için gecerlilik_baslangic kullanılır.
insert into kontrol_maddesi (sira_no, madde_metni, madde_grubu) values
 ( 1, 'Baca montajının projesine göre uygunluk durumu',                                                        'MONTAJ_UYGUNLUK'),
 ( 2, 'CE işareti ve etiket bilgileri kontrolü',                                                                'MONTAJ_UYGUNLUK'),
 ( 3, 'Baca güzergâh, eğim, süreklilik, yön değiştirme, çap ve uzunluk kontrolü',                              'MONTAJ_UYGUNLUK'),
 ( 4, 'Baca plakasının uygunluk durumu',                                                                        'MONTAJ_UYGUNLUK'),
 ( 5, 'Yanıcı malzemelere olan uzaklık ve insan temasına karşı korunması',                                      'MONTAJ_UYGUNLUK'),
 ( 6, 'Baca bağlantı, birleşim kontrolleri ve test manşonu kontrolü',                                           'MONTAJ_UYGUNLUK'),
 ( 7, 'Baca taşıyıcı desteği ve ara taşıyıcıların kontrolü',                                                    'MONTAJ_UYGUNLUK'),
 ( 8, 'Baca çıkış konumu ve çatı üzeri yüksekliğinin kontrolü',                                                 'MONTAJ_UYGUNLUK'),
 ( 9, 'Bacanın çatı üstü desteği ve sabitlemesinin kontrolü',                                                   'MONTAJ_UYGUNLUK'),
 (10, 'Bacanın yan binalara, yapılara, menfez, havalandırma cihazlarına ve pencere gibi açıklıklara mesafe kontrolü', 'MONTAJ_UYGUNLUK'),
 (11, 'Bacanın geçtiği şaftın; kattan, tavandan veya duvarlardan geçiyorsa kontrolü',                           'MONTAJ_UYGUNLUK'),
 (12, 'İlave komponentler; yangın durdurucu, gömlek ve tavan desteği kontrolü',                                 'MONTAJ_UYGUNLUK'),
 (13, 'Modüllerin üzerindeki izolasyonun kontrolü',                                                             'MONTAJ_UYGUNLUK'),
 (14, 'Bacanın yapısını bozan deformasyon durumu',                                                              'MONTAJ_UYGUNLUK'),
 (15, 'Bacanın amacı dışında kullanılması durumu',                                                              'MONTAJ_UYGUNLUK'),
 (16, 'Şaft içerisine yağmur suyu girişinin engellenmesi',                                                      'MONTAJ_UYGUNLUK'),
 (17, 'Bakım, temizlik ve test için bırakılan muayene kapaklarının ulaşılabilirlik durumu',                     'MONTAJ_UYGUNLUK'),
 (18, 'Nötralizasyon kabı, topraklama ve drenaj kontrolü',                                                      'MONTAJ_UYGUNLUK'),
 (19, 'Hesap dökümünün uygunluk durumu',                                                                        'MONTAJ_UYGUNLUK'),
 (20, 'Sızdırmazlık testi',                                                                                     'TEST_OLCUM');

insert into not_sablonu (not_metni, varsayilan_mi) values
 ('Bu rapor, yalnızca muayene tarihindeki durumu yansıtır.', true),
 ('Uygunsuzlukların giderilmesinden sonra yeniden muayene yapılması gerekir.', false),
 ('Baca temizliği ve bakımı kullanıcının sorumluluğundadır.', false),
 ('Rapor, onaylı sürümü doğrulama koduyla sistemde sorgulanabilir.', true);

insert into sistem_parametresi (parametre_adi, deger, veri_tipi, aciklama) values
 ('benzerlik_ayni_esigi',        '0.85',  'ONDALIK', 'Bu değer ve üstü benzerlikte (rakamlar aynıysa) bina aynı sayılır ve otomatik eşleşir.'),
 ('benzerlik_uyari_esigi',       '0.60',  'ONDALIK', 'Bu değerle ayni eşik arası: kullanıcıya "benzer bina var" uyarısı, aktarımda elle eşleştirme.'),
 ('periyodik_ay',                '12',    'TAMSAYI', 'Periyodik kontrol aralığı (ay).'),
 ('hatirlatma_gun',              '30',    'TAMSAYI', 'Vadeden kaç gün önce hatırlatma e-postası kuyruğa alınır.'),
 ('kalibrasyon_gecerlilik_gun',  '365',   'TAMSAYI', 'Ölçüm cihazı kalibrasyonunun muayene tarihine göre en fazla yaşı (gün).'),
 ('max_dosya_mb',                '20',    'TAMSAYI', 'Ek dosya üst boyutu (MB).'),
 ('yedek_saklama_gun',           '30',    'TAMSAYI', 'Günlük yedeklerin saklanma süresi (gün).'),
 ('rapor_dogrulama_url',         '',      'METIN',   'Raporlardaki QR kodunun işaret edeceği uygulama adresi (örn. https://baca.example.com).');


-- ===== 0010_depolama.sql =====
-- =====================================================================
-- 0010_depolama.sql  |  Ek dosyalar için Supabase Storage kovası ve erişim kuralları
-- Yalnızca gerçek Supabase'de çalışır (storage şeması yoksa sessizce atlanır; demo/test ortamı).
-- =====================================================================
do $$
begin
  if to_regclass('storage.buckets') is null then
    raise notice 'storage şeması yok: depolama kuralları atlandı (demo/test ortamı).';
    return;
  end if;

  insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('ek-dosyalar', 'ek-dosyalar', false, 20971520,
          array['application/pdf', 'image/jpeg', 'image/png'])
  on conflict (id) do update set file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

  drop policy if exists ek_dosya_oku on storage.objects;
  drop policy if exists ek_dosya_yukle on storage.objects;
  -- okuma: aktif (onaylı) her kullanıcı; yükleme: kontrol yapan/onaylayan roller; silme ve güncelleme yok
  create policy ek_dosya_oku on storage.objects for select to authenticated
    using (bucket_id = 'ek-dosyalar' and public.fn_aktif_mi());
  create policy ek_dosya_yukle on storage.objects for insert to authenticated
    with check (bucket_id = 'ek-dosyalar' and public.fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'));
end $$;


-- ===== 0011_butunluk.sql =====
-- =====================================================================
-- 0011_butunluk.sql  |  Kapsam denetiminde (16.12.2026) bulunan bütünlük açıklarının kapatılması
-- Kural: istemci (authenticated) rolü bu alanları doğrudan yazamaz; yalnız SECURITY DEFINER yordamlar
-- (rapor onayı, arşiv aktarımı, kontrol kaydı) yazabilir. Yordamların içinde current_user, sahip roldür.
-- =====================================================================

-- 1) FR-22/23/25, VG-55/56: baca statüsü elle değiştirilerek süreç sırası atlatılamaz.
--    YENI → MEVCUT geçişini yalnız sızdırmazlık raporunun onayı (tg_rapor_onay_sonrasi) yapar.
create or replace function tg_baca_statu_kilit() returns trigger language plpgsql set search_path = public as $$
begin
  if new.baca_statusu is distinct from old.baca_statusu and current_user in ('authenticated', 'anon') then
    raise exception 'Baca durumu elle değiştirilemez; yeni baca, sızdırmazlık raporu onaylanınca kendiliğinden "mevcut" olur.'
      using errcode = 'VT001';
  end if;
  return new;
end $$;
drop trigger if exists tg_04_statu_kilit on baca;
create trigger tg_04_statu_kilit before update on baca for each row execute function tg_baca_statu_kilit();

-- 2) VG-57: kontrolün sonucu, durumu ve onaylayanı yalnız rapor/onay/iptal yordamlarıyla değişir;
--    istemci kontrolü yalnız "açık ve sonuçsuz" olarak ekleyebilir.
--    VG-63: aynı bacaya aynı gün aynı türde ikinci kontrol açılamaz (iptal edilenler ve revizyonlar hariç).
--    VG-54: arşiv aktarımında da muayene tarihi gelecekte olamaz.
create or replace function tg_kontrol_butunluk() returns trigger language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated', 'anon') then
    if tg_op = 'INSERT' and (new.durum <> 'ACIK' or new.sonuc is not null) then
      raise exception 'Kontrol açık ve sonuçsuz açılır; sonuç rapor onayında belirlenir.' using errcode = 'VT004';
    end if;
    if tg_op = 'UPDATE' and (new.durum is distinct from old.durum or new.sonuc is distinct from old.sonuc
                             or new.onaylayan_personel_id is distinct from old.onaylayan_personel_id) then
      raise exception 'Kontrolün sonucu, durumu ve onaylayanı yalnız rapor onayı veya iptal işlemiyle değişir.' using errcode = 'VT004';
    end if;
  end if;
  if new.muayene_tarihi > current_date then
    raise exception 'Muayene tarihi gelecekte olamaz.' using errcode = 'VT002';
  end if;
  if tg_op = 'UPDATE' and new.muayene_tarihi is distinct from old.muayene_tarihi
     and exists (select 1 from rapor r where r.kontrol_id = new.kontrol_id and r.rapor_tarihi < new.muayene_tarihi) then
    raise exception 'Muayene tarihi, bu kontrolün rapor tarihinden sonraya alınamaz.' using errcode = 'VT002';
  end if;
  if tg_op = 'INSERT' and not new.revizyon_mu and exists (
       select 1 from kontrol k where k.baca_id = new.baca_id and k.kontrol_turu = new.kontrol_turu
          and k.muayene_tarihi = new.muayene_tarihi and k.durum <> 'IPTAL' and not k.revizyon_mu) then
    raise exception 'Bu bacada aynı gün aynı türde bir kontrol zaten kayıtlı.' using errcode = 'VT001';
  end if;
  return new;
end $$;
drop trigger if exists tg_04_butunluk on kontrol;
create trigger tg_04_butunluk before insert or update on kontrol for each row execute function tg_kontrol_butunluk();

-- 3) VG-54: rapor tarihi gelecekte olamaz ve muayene tarihinden önce olamaz (arşiv aktarımı dahil;
--    arşivde bu hata satırı HATALI yapar, diğer satırlar etkilenmez).
create or replace function tg_rapor_tarih() returns trigger language plpgsql set search_path = public as $$
declare v_muayene date;
begin
  if new.rapor_tarihi > current_date then
    raise exception 'Rapor tarihi gelecekte olamaz.' using errcode = 'VT002';
  end if;
  select muayene_tarihi into v_muayene from kontrol where kontrol_id = new.kontrol_id;
  if new.rapor_tarihi < v_muayene then
    raise exception 'Rapor tarihi muayene tarihinden önce olamaz.' using errcode = 'VT002';
  end if;
  return new;
end $$;
drop trigger if exists tg_04_tarih on rapor;
create trigger tg_04_tarih before insert on rapor for each row execute function tg_rapor_tarih();

-- 4) VG-42: bir bacada aynı tipte (yatay/dikey) tek aktif hat.
create unique index if not exists ux_hat_aktif on baca_hatti (baca_id, hat_tipi) where aktif_mi;

-- 5) VG-112: ek dosya yalnız PDF, JPG veya PNG.
alter table ek_dosya drop constraint if exists ck_ek_dosya_tur;
alter table ek_dosya add constraint ck_ek_dosya_tur check (lower(dosya_adi) ~ '\.(pdf|jpe?g|png)$');
do $$
begin
  if to_regclass('storage.buckets') is not null then
    update storage.buckets set allowed_mime_types = array['application/pdf', 'image/jpeg', 'image/png'] where id = 'ek-dosyalar';
  end if;
end $$;

-- 6) FR-60/VG-105: onay bekleyen kullanıcı sonuç hesabını doğrudan çağıramasın (yalnız yordamların içinden).
revoke execute on function fn_kontrol_sonuc_hesapla(bigint) from public, authenticated, anon;


-- ===== 0012_tamamlama.sql =====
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


-- ===== 0013_aktarim_alanlari.sql =====
-- =====================================================================
-- 0013_aktarim_alanlari.sql  |  VG-93: geçmiş rapor aktarımında cihaz, hat ölçüsü, rakım ve firma bilgileri (17.12.2026)
-- sp_arsiv_satiri_aktar 0006'daki hâlinin üzerine genişletilir (imza ve yetkiler aynı; CREATE OR REPLACE).
-- Yeni (isteğe bağlı) p_ham alanları — istemci (web/js/lib/xlsx-io.js) sayıları ve kodları hazırlar:
--   cihaz_marka, cihaz_model, yakit_turu (DOGALGAZ|LPG|SIVI_YAKIT|KATI_YAKIT), isil_guc, isil_guc_birim (KW|KCAL_H),
--   atik_gaz_sicakligi (°C), cikis_capi (mm), cihaz_sayisi, brulor_tipi, seri_no      → yakici_cihaz
--   {yatay|dikey}_cap (mm), _etkili_yukseklik (m), _toplam_uzunluk (m), _model, _bolum_sayisi,
--   _uretici, _sistem_tanimi                                                           → baca_hatti
--   rakim (m)                                                                          → bina.rakim
--   imalatci_firma, montajci_firma (unvan)                                             → baca.imalatci/montajci_firma_id
-- Kurallar:
--   * Var olan kayıt ezilmez, yalnız boş olan doldurulur (bacada aktif cihaz/aynı tipte aktif hat varsa eklenmez,
--     bina rakımı ve bacanın firmaları boşsa yazılır). Arşiv satırları her sırayla gelebilir; eski rapor güncel
--     bilgiyi bozmasın diye.
--   * Bu bilgilerdeki bir eksik ya da hata satırı düşürmez: o parça kendi alt işleminde (BEGIN … EXCEPTION) atlanır,
--     nedeni satırın notuna (aktarim_satiri.hata_mesaji, durum BASARILI kalır) ve raporun veri görüntüsüne yazılır.
--   * Firma eşleştirme: sadeleştirilmiş unvanı (fn_ad_normalize) aynı olan firma kullanılır; yoksa yeni firma açılır
--     (imalatçı → IMALAT, montajcı → MONTAJ, ikisi aynıysa IMALAT_MONTAJ, hat üreticisi → IMALAT).
--   * Önceki kurallar (satır başına SAVEPOINT, ELLE_ESLESTIRME_BEKLIYOR, tesisat no ile baca seçimi, muayeneyi yapan
--     ve talep kaynağı eşleşmesi, eski rapor numarasının korunması) değişmedi. Bacanın montajcı firması bu satırda
--     doldurulduysa "montaj firması" talebi o firmaya bağlanır.
-- =====================================================================

create or replace function sp_arsiv_satiri_aktar(p_aktarim_id bigint, p_satir_no int, p_ham jsonb,
                                                 p_bina_id bigint default null, p_yeni_bina boolean default false)
returns aktarim_durumu
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_kul bigint := fn_yetki_zorunlu('BURO');   -- VG-99: arşiv aktarımını büro yapar
  v_per bigint := fn_personel_id(); v_yapan bigint; v_talep talep_kaynagi; v_talep_firma bigint;
  v_durum aktarim_durumu := 'BASARILI'; v_hata text; v_bina bigint := p_bina_id; v_skor numeric := null; v_kontrol bigint;
  v_il smallint; v_ilce int; v_musteri bigint; v_baca bigint; v_tur kontrol_turu; v_tip rapor_tipi; v_tarih date; v_muayene date;
  v_ad text; v_tel text; v_sonuc kontrol_sonucu; v_aday record; v_anahtar text; v_ayni numeric; v_uyari numeric;
  v_eski text; v_no varchar; v_tes text := nullif(btrim(coalesce(p_ham ->> 'tesisat_no', '')), ''); v_n int;
  -- VG-93
  v_not text[] := '{}'; v_firmalar jsonb := '{}'; v_fk text; v_fturu text; v_fad text; v_fid bigint; v_eksik text[];
  v_h text; v_hetiket text; v_imalatci bigint; v_montajci bigint; v_x numeric;
begin
  if not exists (select 1 from aktarim_kaydi where aktarim_id = p_aktarim_id) then
    raise exception 'Aktarım kaydı bulunamadı.' using errcode = 'VT011';
  end if;
  v_ayni := fn_param_sayi('benzerlik_ayni_esigi', 0.85);
  v_uyari := fn_param_sayi('benzerlik_uyari_esigi', 0.60);

  begin   -- alt işlem: hata olursa bu satırın tüm değişiklikleri geri alınır
    perform set_config('vt.arsiv', 'on', true);
    -- VG-111: UTF-8 olmayan dosya okunurken bozulan karakter (U+FFFD) satırı hatalı yapar
    if strpos(p_ham::text, chr(65533)) > 0 then
      raise exception 'Karakter kodlaması bozuk: dosya UTF-8 olarak kaydedilmemiş.';
    end if;
    -- istemci tek sütunlu adresi ayrıştıramadıysa satır yanlış binaya yazılmasın diye reddedilir
    if coalesce(btrim(p_ham ->> 'adres_hatasi'), '') <> '' then
      raise exception 'Adres ayrıştırılamadı: %', p_ham ->> 'adres_hatasi';
    end if;
    -- adres
    select il_id into v_il from il where fn_tr_sade(il_adi) = fn_tr_sade(p_ham ->> 'il');
    if v_il is null then raise exception 'İl bulunamadı: %', coalesce(p_ham ->> 'il', '(boş)'); end if;
    select ilce_id into v_ilce from ilce where il_id = v_il and fn_tr_sade(ilce_adi) = fn_tr_sade(p_ham ->> 'ilce');
    if v_ilce is null then
      if coalesce(btrim(p_ham ->> 'ilce'), '') = '' then raise exception 'İlçe boş.'; end if;
      -- yazım hatalı ilçe sessizce yeni ilçe açmasın: önce Tanımlar → İlçeler'den eklenmeli
      raise exception 'İlçe "%" % ilinde tanımlı değil; yazımı kontrol edin ya da önce Tanımlar → İlçeler''den ekleyin.',
        btrim(p_ham ->> 'ilce'), (select il_adi from il where il_id = v_il);
    end if;
    if coalesce(btrim(p_ham ->> 'mahalle'), '') = '' then raise exception 'Mahalle boş.'; end if;

    -- tür, tarih
    v_tur := case upper(coalesce(p_ham ->> 'rapor_tipi', ''))
               when 'RPR001' then 'PROJE' when 'PROJE' then 'PROJE'
               when 'RPR002' then 'MONTAJ' when 'MONTAJ' then 'MONTAJ'
               when 'RPR003' then 'PERIYODIK' when 'PERIYODIK' then 'PERIYODIK'
               when 'RPR004' then 'SIZDIRMAZLIK' when 'SIZDIRMAZLIK' then 'SIZDIRMAZLIK'
               else null end;
    if v_tur is null then raise exception 'Rapor tipi tanınmadı: %', coalesce(p_ham ->> 'rapor_tipi', '(boş)'); end if;
    v_tip := fn_rapor_tipi_of(v_tur);
    -- rapor tarihi raporun tarihidir; muayene tarihi ayrıca geldiyse kontrolün tarihi odur (yoksa rapor tarihi).
    -- Rapor tarihi yoksa muayene tarihi yedek olarak rapor tarihine de yazılır.
    begin v_muayene := nullif(btrim(p_ham ->> 'muayene_tarihi'), '')::date; exception when others then
      raise exception 'Muayene tarihi okunamadı: %', p_ham ->> 'muayene_tarihi'; end;
    begin v_tarih := coalesce(nullif(btrim(p_ham ->> 'rapor_tarihi'), '')::date, v_muayene); exception when others then v_tarih := null; end;
    if v_tarih is null then raise exception 'Rapor tarihi okunamadı: %', coalesce(p_ham ->> 'rapor_tarihi', '(boş)'); end if;
    v_muayene := coalesce(v_muayene, v_tarih);
    if v_muayene > v_tarih then raise exception 'Muayene tarihi (%) rapor tarihinden (%) sonra olamaz.', v_muayene, v_tarih; end if;
    -- sonuç: boşsa UYGUN; Türkçe yazımlar (UYGUN DEĞİL, U.D.) sadeleştirilerek tanınır, tanınmayan değer satırı reddeder
    v_sonuc := case fn_tr_sade(p_ham ->> 'sonuc')
                 when '' then 'UYGUN' when 'uygun' then 'UYGUN' when 'u' then 'UYGUN'
                 when 'uygun degil' then 'UYGUN_DEGIL' when 'ud' then 'UYGUN_DEGIL' when 'u d' then 'UYGUN_DEGIL'
                 else null end;
    if v_sonuc is null then raise exception 'Sonuç tanınmadı: %', p_ham ->> 'sonuc'; end if;
    v_ad := btrim(coalesce(p_ham ->> 'musteri_adi', ''));
    if v_ad = '' then raise exception 'Müşteri adı boş.'; end if;
    v_tel := fn_telefon_duzelt(p_ham ->> 'telefon');

    -- bina eşleştirme
    if v_bina is null and not p_yeni_bina then
      v_anahtar := fn_bina_anahtar(p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak', p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no');
      select bina_id into v_bina from bina where ilce_id = v_ilce and adres_normalize = v_anahtar;
      if found then v_skor := 1;
      else
        select * into v_aday from fn_benzer_bina_bul(v_ilce, p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak',
                                                    p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no') limit 1;
        if found then
          v_skor := v_aday.skor;
          if v_aday.skor >= v_ayni then v_bina := v_aday.bina_id;
          else v_bina := v_aday.bina_id; v_durum := 'ELLE_ESLESTIRME_BEKLIYOR'; end if;
        end if;
      end if;
    end if;

    if v_durum = 'BASARILI' then
      if v_bina is null then
        insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no, bina_adi, adres_ham, adres_normalize)
        values (v_ilce, p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak', p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no',
                p_ham ->> 'bina_adi', left(coalesce(btrim(p_ham ->> 'adres'), ''), 300), '')   -- FR-03: belgedeki özgün adres metni
        returning bina_id into v_bina;
        v_skor := coalesce(v_skor, 1);
      end if;

      select musteri_id into v_musteri from musteri
       where ad_normalize = fn_ad_normalize(v_ad) and coalesce(telefon, '') = coalesce(v_tel, '');
      if v_musteri is null then
        insert into musteri (musteri_tipi, ad_unvan, ad_normalize, telefon, eposta)
        values (coalesce(nullif(upper(p_ham ->> 'musteri_tipi'), '')::musteri_tipi, 'SAHIS'), v_ad, '', v_tel, p_ham ->> 'eposta')
        returning musteri_id into v_musteri;
      end if;

      -- baca seçimi (tesisat no bacaları ayırt eder):
      --  * tesisat no varsa: binada aynı tesisat no'lu aktif baca → o; yoksa tesisat no'su boş TEK aktif baca → o (tesisat no doldurulur);
      --    ikisi de yoksa yeni baca.
      --  * tesisat no yoksa: binada tek aktif baca → o; hiç yoksa yeni baca; birden fazla varsa hangi baca olduğu bilinemez → HATALI.
      if v_tes is not null then
        select baca_id into v_baca from baca where bina_id = v_bina and aktif_mi and tesisat_no = v_tes order by baca_id limit 1;
        if v_baca is null then
          select count(*), min(baca_id) into v_n, v_baca from baca where bina_id = v_bina and aktif_mi and tesisat_no is null;
          if v_n = 1 then update baca set tesisat_no = v_tes where baca_id = v_baca; else v_baca := null; end if;
        end if;
      else
        select count(*), min(baca_id) into v_n, v_baca from baca where bina_id = v_bina and aktif_mi;
        if v_n > 1 then
          raise exception 'Binada % aktif baca var; raporun hangi bacaya ait olduğu için tesisat no gerekli.', v_n;
        end if;
      end if;
      if v_baca is null then
        insert into baca (bina_id, tesisat_no, abone_no, yakma_tertibati, baca_konumu, baca_statusu)
        values (v_bina, v_tes, nullif(p_ham ->> 'abone_no', ''),
                coalesce(nullif(upper(p_ham ->> 'yakma_tertibati'), '')::yakma_tertibati, 'B_TIPI'),
                coalesce(nullif(upper(p_ham ->> 'baca_konumu'), '')::baca_konumu, 'BINA_DISI'), 'MEVCUT')
        returning baca_id into v_baca;
      end if;

      if exists (select 1 from kontrol k join rapor r on r.kontrol_id = k.kontrol_id
                  where k.baca_id = v_baca and k.kontrol_turu = v_tur and k.muayene_tarihi = v_muayene and r.kaynak = 'ARSIV') then
        raise exception 'Aynı baca, tür ve tarihte arşiv raporu zaten aktarılmış.';
      end if;

      -- ---------- VG-93: firma, rakım, cihaz ve hat bilgileri (isteğe bağlı; her parça kendi alt işleminde) ----------
      -- firmalar: imalatçı, montajcı ve hat üreticileri unvanla eşlenir, yoksa açılır
      begin
        for v_fk, v_fturu in select * from (values ('imalatci_firma', 'IMALAT'), ('montajci_firma', 'MONTAJ'),
                                                   ('yatay_uretici', 'IMALAT'), ('dikey_uretici', 'IMALAT')) as t(k, tur) loop
          v_fad := left(nullif(btrim(coalesce(p_ham ->> v_fk, '')), ''), 200);
          continue when v_fad is null or fn_ad_normalize(v_fad) = '';
          select firma_id into v_fid from firma where unvan_normalize = fn_ad_normalize(v_fad);
          if v_fid is null then
            if v_fk = 'imalatci_firma' and fn_ad_normalize(v_fad) = fn_ad_normalize(p_ham ->> 'montajci_firma') then v_fturu := 'IMALAT_MONTAJ'; end if;
            insert into firma (unvan, unvan_normalize, firma_turu) values (v_fad, '', v_fturu::firma_turu) returning firma_id into v_fid;
          end if;
          v_firmalar := v_firmalar || jsonb_build_object(v_fk, v_fid);
        end loop;
        select imalatci_firma_id, montajci_firma_id into v_imalatci, v_montajci from baca where baca_id = v_baca;
        if v_firmalar ? 'imalatci_firma' and v_imalatci is not null and v_imalatci <> (v_firmalar ->> 'imalatci_firma')::bigint then
          v_not := v_not || 'Bacada farklı bir imalatçı firma kayıtlı; değiştirilmedi.'::text;
        end if;
        if v_firmalar ? 'montajci_firma' and v_montajci is not null and v_montajci <> (v_firmalar ->> 'montajci_firma')::bigint then
          v_not := v_not || 'Bacada farklı bir montajcı firma kayıtlı; değiştirilmedi.'::text;
        end if;
        if (v_imalatci is null and v_firmalar ? 'imalatci_firma') or (v_montajci is null and v_firmalar ? 'montajci_firma') then
          update baca set imalatci_firma_id = coalesce(imalatci_firma_id, (v_firmalar ->> 'imalatci_firma')::bigint),
                          montajci_firma_id = coalesce(montajci_firma_id, (v_firmalar ->> 'montajci_firma')::bigint)
           where baca_id = v_baca;
        end if;
      exception when others then
        v_firmalar := '{}';
        v_not := v_not || ('Firma bilgisi kaydedilmedi: ' || sqlerrm);
      end;

      -- rakım (bina): yalnız boşsa
      begin
        v_x := nullif(btrim(coalesce(p_ham ->> 'rakim', '')), '')::numeric;
        if v_x is not null then
          update bina set rakim = v_x where bina_id = v_bina and rakim is null;
        end if;
      exception when others then
        v_not := v_not || ('Rakım kaydedilmedi: ' || sqlerrm);
      end;

      -- yakıcı cihaz: bacada aktif cihaz yoksa eklenir
      begin
        if coalesce(btrim(p_ham ->> 'cihaz_marka'), '') <> '' or coalesce(btrim(p_ham ->> 'cihaz_model'), '') <> ''
           or coalesce(btrim(p_ham ->> 'isil_guc'), '') <> '' then
          v_eksik := array_remove(array[
            case when coalesce(btrim(p_ham ->> 'cihaz_marka'), '') = '' then 'marka' end,
            case when coalesce(btrim(p_ham ->> 'cihaz_model'), '') = '' then 'model' end,
            case when coalesce(btrim(p_ham ->> 'yakit_turu'), '') = '' then 'yakıt türü' end,
            case when coalesce(btrim(p_ham ->> 'isil_guc'), '') = '' then 'ısıl güç' end,
            case when coalesce(btrim(p_ham ->> 'isil_guc_birim'), '') = '' then 'ısıl güç birimi' end], null);
          if cardinality(v_eksik) > 0 then
            v_not := v_not || ('Cihaz bilgisi eksik (' || array_to_string(v_eksik, ', ') || '); cihaz kaydedilmedi.');
          elsif exists (select 1 from yakici_cihaz where baca_id = v_baca and aktif_mi
                         and fn_ad_normalize(marka) = fn_ad_normalize(p_ham ->> 'cihaz_marka')
                         and fn_ad_normalize(model) = fn_ad_normalize(p_ham ->> 'cihaz_model')) then
            null;   -- aynı cihaz zaten kayıtlı
          elsif exists (select 1 from yakici_cihaz where baca_id = v_baca and aktif_mi) then
            v_not := v_not || 'Bacada başka bir aktif cihaz kayıtlı; arşivdeki cihaz eklenmedi.'::text;
          else
            insert into yakici_cihaz (baca_id, marka, model, yakit_turu, isil_guc_deger, isil_guc_birim, atik_gaz_sicakligi,
                                      cikis_capi, cihaz_sayisi, brulor_tipi, seri_no)
            values (v_baca, left(btrim(p_ham ->> 'cihaz_marka'), 80), left(btrim(p_ham ->> 'cihaz_model'), 80),
                    upper(btrim(p_ham ->> 'yakit_turu'))::yakit_turu, (p_ham ->> 'isil_guc')::numeric,
                    upper(btrim(p_ham ->> 'isil_guc_birim'))::isil_guc_birim,
                    nullif(btrim(coalesce(p_ham ->> 'atik_gaz_sicakligi', '')), '')::numeric,
                    round(nullif(btrim(coalesce(p_ham ->> 'cikis_capi', '')), '')::numeric)::smallint,
                    coalesce(round(nullif(btrim(coalesce(p_ham ->> 'cihaz_sayisi', '')), '')::numeric)::smallint, 1),
                    coalesce(nullif(upper(btrim(coalesce(p_ham ->> 'brulor_tipi', ''))), '')::brulor_tipi, 'DIGER'),
                    left(nullif(btrim(coalesce(p_ham ->> 'seri_no', '')), ''), 50));
          end if;
        end if;
      exception when others then
        v_not := v_not || ('Cihaz kaydedilmedi: ' || sqlerrm);
      end;

      -- yatay / dikey hat: bacada aynı tipte aktif hat yoksa eklenir (VG-42: tipte tek aktif hat)
      foreach v_h in array array['yatay', 'dikey'] loop
        v_hetiket := case v_h when 'yatay' then 'Yatay hat' else 'Dikey hat' end;
        begin
          continue when coalesce(btrim(p_ham ->> (v_h || '_cap')), '') = '' and coalesce(btrim(p_ham ->> (v_h || '_etkili_yukseklik')), '') = ''
                    and coalesce(btrim(p_ham ->> (v_h || '_toplam_uzunluk')), '') = '';
          v_eksik := array_remove(array[
            case when coalesce(btrim(p_ham ->> (v_h || '_cap')), '') = '' then 'çap' end,
            case when coalesce(btrim(p_ham ->> (v_h || '_etkili_yukseklik')), '') = '' then 'etkili yükseklik' end,
            case when coalesce(btrim(p_ham ->> (v_h || '_toplam_uzunluk')), '') = '' then 'toplam uzunluk' end], null);
          if cardinality(v_eksik) > 0 then
            v_not := v_not || (v_hetiket || ' bilgisi eksik (' || array_to_string(v_eksik, ', ') || '); hat kaydedilmedi.');
          elsif exists (select 1 from baca_hatti where baca_id = v_baca and aktif_mi and hat_tipi = upper(v_h)::hat_tipi) then
            if not exists (select 1 from baca_hatti where baca_id = v_baca and aktif_mi and hat_tipi = upper(v_h)::hat_tipi
                            and cap = round((p_ham ->> (v_h || '_cap'))::numeric)) then
              v_not := v_not || (v_hetiket || ' bacada farklı ölçüyle kayıtlı; değiştirilmedi.');
            end if;
          else
            insert into baca_hatti (baca_id, hat_tipi, uretici_firma_id, model, bolum_sayisi, cap, etkili_yukseklik, toplam_uzunluk, sistem_tanimi)
            values (v_baca, upper(v_h)::hat_tipi, (v_firmalar ->> (v_h || '_uretici'))::bigint,
                    left(nullif(btrim(coalesce(p_ham ->> (v_h || '_model'), '')), ''), 80),
                    coalesce(round(nullif(btrim(coalesce(p_ham ->> (v_h || '_bolum_sayisi'), '')), '')::numeric)::smallint, 1),
                    round((p_ham ->> (v_h || '_cap'))::numeric)::smallint,
                    (p_ham ->> (v_h || '_etkili_yukseklik'))::numeric, (p_ham ->> (v_h || '_toplam_uzunluk'))::numeric,
                    left(nullif(btrim(coalesce(p_ham ->> (v_h || '_sistem_tanimi'), '')), ''), 100));
          end if;
        exception when others then
          v_not := v_not || (v_hetiket || ' kaydedilmedi: ' || sqlerrm);
        end;
      end loop;

      -- muayeneyi yapan kişi adı sistemdeki personelle eşleşiyorsa kontrol ona yazılır (istatistik ve hatırlatma
      -- doğru kişiye gitsin); eşleşmezse aktarımı yapan büro personeli kaydedilir, adı ham veride kalır.
      select coalesce((select p.personel_id from personel p
                        where fn_ad_normalize(p.ad || ' ' || p.soyad) = fn_ad_normalize(coalesce(p_ham ->> 'muayeneyi_yapan', ''))
                        order by p.aktif_mi desc, p.personel_id limit 1), v_per) into v_yapan;
      -- talep kaynağı (FR-58): "gaz/Esgaz" → gaz dağıtım (firma adı eşleşirse ya da tek gaz dağıtım firması varsa),
      -- "montaj/firma" → montaj firması; boş ya da tanınmazsa şahsi.
      v_talep := case when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'gaz' then 'GAZ_DAGITIM'
                      when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'montaj|firma' then 'MONTAJ_FIRMASI' else 'SAHSI' end::talep_kaynagi;
      v_talep_firma := null;
      if v_talep in ('GAZ_DAGITIM', 'MONTAJ_FIRMASI') then
        select f.firma_id into v_talep_firma from firma f
         where f.aktif_mi and nullif(btrim(coalesce(p_ham ->> 'talep_eden_firma', '')), '') is not null
           and fn_ad_normalize(f.unvan) like '%' || fn_ad_normalize(p_ham ->> 'talep_eden_firma') || '%'
         order by f.firma_id limit 1;
        if v_talep_firma is null and v_talep = 'GAZ_DAGITIM' and (select count(*) from firma where firma_turu = 'GAZ_DAGITIM' and aktif_mi) = 1 then
          select firma_id into v_talep_firma from firma where firma_turu = 'GAZ_DAGITIM' and aktif_mi;
        end if;
        if v_talep = 'MONTAJ_FIRMASI' and v_talep_firma is null then
          select montajci_firma_id into v_talep_firma from baca where baca_id = v_baca;
          if v_talep_firma is null then v_talep := 'SAHSI'; end if;
        end if;
        if v_talep = 'GAZ_DAGITIM' and v_talep_firma is null then
          raise exception 'Gaz dağıtım talebi için firma bulunamadı: %', coalesce(p_ham ->> 'talep_eden_firma', '(boş)');
        end if;
      end if;
      insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, talep_eden_firma_id, muayene_tarihi, yapan_personel_id, sonuc, durum,
                           sonuc_aciklamasi, olusturan_kullanici_id)
      values (v_baca, v_musteri, v_tur, v_talep, v_talep_firma, v_muayene, v_yapan, v_sonuc, 'TAMAMLANDI',
              case when v_sonuc = 'UYGUN_DEGIL' then coalesce(p_ham ->> 'aciklama', 'Arşiv aktarımı') end, v_kul)
      returning kontrol_id into v_kontrol;
      -- VG-95 / VG-96: sistem biçimindeki eski rapor numarası aynen korunur; sayaç o numaranın devamından sürer.
      v_eski := upper(btrim(coalesce(p_ham ->> 'eski_rapor_no', '')));
      if v_eski ~ '^B-(PR|M|PE|S)-[0-9]{9}$' then
        if v_eski not like (case v_tip when 'RPR001' then 'B-PR-' when 'RPR002' then 'B-M-' when 'RPR003' then 'B-PE-' else 'B-S-' end) || '%' then
          raise exception 'Rapor numarası (%) rapor türüyle uyuşmuyor.', v_eski;
        end if;
        if exists (select 1 from rapor where rapor_no = v_eski) then
          raise exception 'Rapor numarası % sistemde zaten kayıtlı.', v_eski;
        end if;
        insert into rapor_numara_sayaci as s (rapor_tipi, yil, son_sira)
        values (v_tip, substr(right(v_eski, 9), 1, 4)::smallint, right(v_eski, 5)::int)
        on conflict (rapor_tipi, yil) do update set son_sira = greatest(s.son_sira, excluded.son_sira);
        v_no := v_eski;
      else
        v_no := sp_rapor_no_uret(v_tip, extract(year from v_tarih)::int);
      end if;
      insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, durum, onay_zamani, veri_goruntusu, dogrulama_kodu, kaynak)
      values (v_kontrol, v_no, v_tip, v_tarih, 'ONAYLANDI', now(),
              jsonb_build_object('kaynak', 'ARSIV', 'eski_rapor_no', p_ham ->> 'eski_rapor_no', 'ham_veri', p_ham)
                || case when cardinality(v_not) > 0 then jsonb_build_object('aktarim_notlari', to_jsonb(v_not)) else '{}'::jsonb end,
              fn_dogrulama_kodu(), 'ARSIV');
    end if;
    perform set_config('vt.arsiv', 'off', true);
  exception when others then
    v_durum := 'HATALI'; v_hata := sqlerrm; v_kontrol := null; v_not := '{}';
    perform set_config('vt.arsiv', 'off', true);
  end;

  insert into aktarim_satiri (aktarim_id, satir_no, ham_veri, durum, hata_mesaji, bina_id, benzerlik_skoru, olusturulan_kontrol_id)
  values (p_aktarim_id, p_satir_no, p_ham, v_durum,
          -- başarılı satırda atlanan isteğe bağlı bilgiler "Not:" olarak yazılır (VG-93)
          case when v_durum = 'HATALI' then v_hata
               when cardinality(v_not) > 0 then 'Not: ' || array_to_string(v_not, ' ') end,
          case when v_durum = 'HATALI' then null else v_bina end,
          case when v_durum = 'HATALI' then null else least(v_skor, 1) end, v_kontrol)
  on conflict (aktarim_id, satir_no) do update
     set ham_veri = excluded.ham_veri, durum = excluded.durum, hata_mesaji = excluded.hata_mesaji,
         bina_id = excluded.bina_id, benzerlik_skoru = excluded.benzerlik_skoru, olusturulan_kontrol_id = excluded.olusturulan_kontrol_id;
  return v_durum;
end $$;


-- ===== 0014_sinif_demo_ve_kalite.sql =====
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


-- ===== 0015_vt_nesneleri.sql =====
-- =====================================================================
-- 0015_vt_nesneleri.sql  |  Veri tabanı nesnelerinin açıklamaları ve "Veri tabanı nesneleri" ekranı (17.12.2026)
-- 1) Her saklı yordam, fonksiyon, tetikleyici fonksiyonu ve tetikleyici için COMMENT ON ile Türkçe açıklama:
--    "<amaç>. Kullanıldığı yer: <ekran> → <işlem>. Gereksinim: <FR/VG/NFR>."
--    Açıklamalar veri tabanı kataloğunda (pg_description) durur; \df+ , Supabase Studio ve uygulamadaki
--    "Veri tabanı nesneleri" ekranı aynı metni gösterir.
-- 2) fn_vt_nesneleri(): yordam/fonksiyon/tetikleyici listesi, kodları (pg_get_functiondef / pg_get_triggerdef) ve
--    şema özet sayıları. fn_vt_nesne_kullanim(): son N günde işlem günlüğüne düşen satırlar (tetikleyicilerin
--    gerçekten çalıştığını göstermek için).
-- Açıklamalar ada göre yazılır: aynı adlı bütün imzalara uygulanır, veri tabanında olmayan ad (ör. henüz
-- kurulmamış bir migrasyonun nesnesi) sessizce atlanır. Migrasyon tekrar çalıştırılabilir.
-- =====================================================================

-- ---------- 1) açıklama sözlüğü ----------
-- sablon: aynı fonksiyonu kullanan tetikleyicinin açıklaması (%1$s = tablo adı); boşsa fonksiyon açıklaması kullanılır.
-- Sözlük geçici tabloda değil, tek bir DO bloğunun içinde jsonb olarak tutulur (Supabase SQL Editor'de
-- geçici tablo sonraki bloklarda görünmeyebildiği için).
do $vt$
declare d jsonb; r record; p record; t record; v_metin text;
begin
  select jsonb_object_agg(ad, jsonb_build_object('aciklama', aciklama, 'sablon', sablon)) into d
    from (values
-- ===== saklı yordamlar (sp_) =====
('sp_giris', $c$Oturum açan kullanıcının durumunu (AKTIF, BEKLIYOR, RED, PASIF), rolünü ve personel bilgisini döndürür, son giriş zamanını yazar. Kullanıldığı yer: Giriş → Google ile giriş sonrası her açılış; "Onay bekleniyor" ekranı bu sonuca göre gösterilir. Gereksinim: FR-19, FR-60, VG-16.$c$, null),
('sp_ilk_yonetici_ata', $c$Kurulumda ilk yöneticiyi atar (personel kaydı açar, rol YONETICI); sistemde aktif yönetici varsa VT009 ile reddeder. Kullanıldığı yer: yalnız Supabase SQL Editor'de kurulumda bir kez (service_role). Gereksinim: FR-61.$c$, null),
('sp_kullanici_onayla', $c$Onay bekleyen kullanıcıyı bir personele bağlayıp rol vererek etkinleştirir. Kullanıldığı yer: Kullanıcılar → Onayla. Gereksinim: FR-61, VG-105.$c$, null),
('sp_kullanici_reddet', $c$Onay bekleyen kullanıcının başvurusunu reddeder; kişi sisteme giremez. Kullanıldığı yer: Kullanıcılar → Reddet. Gereksinim: FR-61.$c$, null),
('sp_kullanici_durum_ayarla', $c$Aktif kullanıcıyı pasife alır veya yeniden etkinleştirir; pasif kullanıcının erişimi RLS ile hemen kesilir. Kullanıldığı yer: Kullanıcılar → Pasife al / Etkinleştir. Gereksinim: FR-63.$c$, null),
('sp_kullanici_rol_degistir', $c$Aktif kullanıcının rolünü değiştirir (son yönetici tg_kullanici_denetim ile korunur). Kullanıldığı yer: Kullanıcılar → rol seçimi. Gereksinim: FR-61, VG-99.$c$, null),
('sp_bina_birlestir', $c$Mükerrer binanın bacalarını ve aktarım satırlarını hedef binaya taşır, kaynak binayı silmeden pasife alır (VT010). Kullanıldığı yer: Müşteri ve bina → bina ayrıntısı → Başka binayla birleştir. Gereksinim: FR-08, VG-74.$c$, null),
('sp_kontrol_kaydet', $c$Kontrolü ve bütün ayrıntılarını (madde sonuçları, çekiş hesabı ve yükleri, sızdırmazlık testi, standartlar, notlar) tek işlemde ekler veya günceller; sürüm farklıysa üzerine yazmaz, CAKISMA döndürür. Kullanıldığı yer: Yeni kontrol → Kontrolü başlat; Kontrol formu → Kaydet. Gereksinim: FR-27, FR-70, VG-38, VG-99.$c$, null),
('sp_taslak_esitle', $c$Çevrimdışı kaydedilen kontrol taslağını sunucuya işler; aynı eşitleme kimliğiyle tekrar gönderimde kopya açmaz, hatayı SAVEPOINT ile yakalayıp esitleme_kaydi tablosuna yazar. Kullanıldığı yer: bağlantı gelince otomatik (Çevrimdışı taslaklar ekranı). Gereksinim: FR-69, FR-70, VG-108, VG-109.$c$, null),
('sp_rapor_olustur', $c$Açık kontrolden TASLAK rapor üretir: rapora hazırlığı denetler, sonucu ölçümlerden hesaplar, rapor numarası ve doğrulama kodu verir. Kullanıldığı yer: Kontrol formu → Özet ve rapor → Kaydet ve rapor taslağı oluştur. Gereksinim: FR-42, VG-30, VG-61.$c$, null),
('sp_rapor_no_uret', $c$Rapor tipi ve yıl başına kesintisiz rapor numarası üretir (ör. B-PR-202600001); tek INSERT … ON CONFLICT DO UPDATE satır kilidi kullandığı için eşzamanlı iki istek aynı numarayı alamaz. Kullanıldığı yer: sp_rapor_olustur ve arşiv aktarımı içinden (Kaydet ve rapor taslağı oluştur). Gereksinim: FR-42, VG-51, VG-52.$c$, null),
('sp_raporu_onayla', $c$Taslak raporu onay mühendisi onaylar: hazırlayan kişi onaylayamaz (ikinci göz), sonuç yeniden hesaplanır, onay anındaki veri değişmez kopya (veri_goruntusu) olarak saklanır, revizyonsa eski sürüm GECERSIZ olur. Kullanıldığı yer: Rapor önizleme → Raporu onayla. Gereksinim: FR-45, FR-46, FR-47, VG-31, VG-60.$c$, null),
('sp_revizyon_ac', $c$Onaylı rapor için kontrolü ve ayrıntılarını kopyalar, aynı rapor numarasının sonraki revizyonunu TASLAK açar; açık revizyon varsa VT012. Kullanıldığı yer: Rapor önizleme → Revizyon aç. Gereksinim: FR-46, VG-62.$c$, null),
('sp_kontrol_iptal', $c$Açık kontrolü gerekçesiyle iptal eder (silmez, durum IPTAL), varsa taslak raporunu geçersiz kılar. Kullanıldığı yer: Kontrol formu → Kontrolü iptal et. Gereksinim: VG-77.$c$, null),
('sp_arsiv_satiri_aktar', $c$Eski raporun Excel/CSV satırını ya da tarayıcıda okunan Word (.docx) raporunu aktarır: adresi var olan binayla eşler veya bina açar, müşteri, baca, kontrol ve onaylı ARSIV raporu oluşturur; boşsa cihaz, hat, rakım ve imalatçı/montajcı firmayı da yazar (var olanı ezmez); her satır kendi SAVEPOINT'inde (BEGIN … EXCEPTION) çalışır, hatalı satır diğerlerini bozmaz. Kullanıldığı yer: Geçmiş rapor aktarımı → n satırı aktar. Gereksinim: FR-49, FR-50, VG-93, VG-94, VG-95, VG-96.$c$, null),
('sp_arsiv_elle_esle', $c$Elle eşleştirme bekleyen aktarım satırını seçilen binaya bağlayarak ya da yeni bina açarak yeniden aktarır. Kullanıldığı yer: Geçmiş rapor aktarımı → bekleyen satırda binaya bağla / yeni bina. Gereksinim: FR-50, VG-94.$c$, null),
('sp_hatirlatma_planla', $c$Vadesi yaklaşan veya geçen bacalar için ilgili muayene personeline ve yöneticilere hatırlatma e-postalarını kuyruğa alır; aynı vade için aynı kişiye ikinci e-posta oluşmaz. Kullanıldığı yer: Periyodik takvim → Hatırlatma e-postalarını kuyruğa al; E-posta kayıtları → Yeni hatırlatmaları kuyruğa al; günlük zamanlanmış görev. Gereksinim: FR-65, FR-66, VG-107.$c$, null),
-- 0013 / 0014 ile gelebilecek yordamlar (yoksa atlanır)
('sp_test_verisi_yukle', $c$GEÇİCİ (sınıf sunumu): uydurma test verisini (@ornek.test) iş kurallarından geçirerek yükler; yalnız aktif yönetici, veri zaten yüklüyse VT015. Kullanıldığı yer: Tanımlar ekranı (şirkete teslimden önce kaldırılacak). Gereksinim: sunum aracı.$c$, null),
('sp_tum_verileri_sifirla', $c$GEÇİCİ (sınıf sunumu): iş tablolarını boşaltır, kullanıcıları ve tanımları korur; yalnız aktif yönetici ve tam onay metniyle ("TÜM VERİLERİ SİL", yoksa VT015). Kullanıldığı yer: Tanımlar ekranı (şirkete teslimden önce kaldırılacak). Gereksinim: sunum aracı.$c$, null),
('sp_hata_kaydet', $c$Reddedilen (hata verip geri alınan) işlem denemesini kullanıcı, işlem adı, SQLSTATE ve iletiyle hata_kaydi tablosuna yazar; dakikada en çok 60 kayıt. Kullanıldığı yer: istemci bir veri tabanı kuralı hatası aldığında otomatik; yönetici İşlem günlüğünde görür. Gereksinim: NFR-11, VG-38.$c$, null),
('sp_adres_anahtarlarini_yenile', $c$Kısaltma tablosu değişince var olan binaların adres anahtarlarını yeniden hesaplar ve başka binayla çakışanları (birleştirme adayı) listeler; yalnız yönetici. Kullanıldığı yer: Tanımlar → Adres kısaltmaları → Kaydet sonrası. Gereksinim: VG-33.$c$, null),

-- ===== fonksiyonlar (fn_) =====
('fn_tr_sade', $c$Metni Türkçe karakter ve noktalamadan arındırıp küçük harfe çevirir (aksan duyarsız karşılaştırma için). Kullanıldığı yer: arka planda; ad/adres normalizasyonu ve arşiv aktarımında ilçe adı eşleştirme. Gereksinim: FR-04, NFR-14.$c$, null),
('fn_ad_normalize', $c$Müşteri, firma ve personel adını karşılaştırma için sadeleştirir. Kullanıldığı yer: müşteri/firma normalizasyon tetikleyicileri; Kontroller → arama (v_kontrol_liste). Gereksinim: FR-02, VG-73.$c$, null),
('fn_adres_normalize', $c$Adres kısaltmalarını adres_kisaltma tablosuna göre açar (ör. "gül sk. no:5" → "gul sokak no 5"). Kullanıldığı yer: Müşteri ve bina → bina kaydı (tg_bina_normalize üzerinden). Gereksinim: FR-04, VG-05.$c$, null),
('fn_bina_anahtar', $c$Mahalle, cadde, dış ve iç kapı numarasından binanın karşılaştırma anahtarını (adres_normalize) üretir. Kullanıldığı yer: tg_bina_normalize ve fn_benzer_bina_bul (bina kaydı, benzer bina uyarısı). Gereksinim: FR-51, VG-05.$c$, null),
('fn_sayilar', $c$Adres anahtarındaki sayıları sırayla döndürür; "No 5" ile "No 15" aynı bina sayılmasın diye benzerlik puanını sınırlar. Kullanıldığı yer: fn_benzer_bina_bul (benzer bina uyarısı). Gereksinim: FR-05, VG-72.$c$, null),
('fn_telefon_duzelt', $c$Telefon numarasını tek biçime (0 ile başlayan 11 hane) çevirir. Kullanıldığı yer: müşteri, firma ve personel kaydında normalizasyon tetikleyicileri. Gereksinim: VG-76.$c$, null),
('fn_kw_kcal', $c$kW değerini kcal/h'ye çevirir (1 kW = 859,845 kcal/h). Kullanıldığı yer: istemciye açık birim dönüşüm yardımcısı; ısıl güç hesaplanan sütunu aynı katsayıyı kullanır. Gereksinim: FR-11, VG-09, VG-25.$c$, null),
('fn_kcal_kw', $c$kcal/h değerini kW'a çevirir. Kullanıldığı yer: istemciye açık birim dönüşüm yardımcısı. Gereksinim: FR-11, VG-25.$c$, null),
('fn_param', $c$sistem_parametresi tablosundan bir ayarı metin olarak okur. Kullanıldığı yer: yordamların içinden; değerler Tanımlar → Sistem parametreleri ekranından değiştirilir. Gereksinim: VG-36.$c$, null),
('fn_param_sayi', $c$Sistem parametresini sayı olarak okur, yoksa varsayılanı döndürür (periyot ayı, hatırlatma günü, benzerlik eşikleri, kalibrasyon süresi). Kullanıldığı yer: fn_yaklasan_periyodik, fn_benzer_bina_bul, tg_detay_tur_denetim vb. Gereksinim: VG-36.$c$, null),
('fn_kullanici_id', $c$Oturumdaki Supabase kullanıcısının kullanici_id değerini verir. Kullanıldığı yer: RLS politikaları (ek dosya, aktarım, eşitleme) ve işlem günlüğü tetikleyicisi. Gereksinim: FR-62, VG-100.$c$, null),
('fn_aktif_mi', $c$Oturumdaki kullanıcı onaylı ve aktif mi? Kullanıldığı yer: bütün tabloların okuma RLS politikaları; onay bekleyen kullanıcı hiçbir veri göremez. Gereksinim: FR-60, FR-63, VG-105.$c$, null),
('fn_rol', $c$Oturumdaki aktif kullanıcının rolünü döndürür. Kullanıldığı yer: fn_rol_var ve fn_yonetici_mi üzerinden RLS politikaları. Gereksinim: FR-62, VG-99.$c$, null),
('fn_rol_var', $c$Kullanıcının verilen rollerden birine sahip olup olmadığını döndürür. Kullanıldığı yer: RLS politikaları (kontrolü yalnız mühendis yazar, firma/personeli yönetici ve büro ekler vb.). Gereksinim: VG-99, NFR-09.$c$, null),
('fn_yonetici_mi', $c$Kullanıcı yönetici mi? Kullanıldığı yer: tanım tablolarının, kullanıcı listesinin ve işlem günlüğünün RLS politikaları; sp_hatirlatma_planla. Gereksinim: VG-81, VG-99.$c$, null),
('fn_personel_id', $c$Oturumdaki kullanıcının bağlı olduğu personel kimliğini verir. Kullanıldığı yer: sp_raporu_onayla (ikinci göz denetimi). Gereksinim: FR-47.$c$, null),
('fn_yetki_zorunlu', $c$Yordamların ilk satırında çağrılır: kullanıcı onaysızsa VT014, rolü yetkisizse VT006 hatası verir; yetkiliyse kullanici_id döndürür. Kullanıldığı yer: bütün sp_ yordamları. Gereksinim: FR-62, VG-101.$c$, null),
('fn_dogrulama_kodu', $c$Rapor için 16 karakterlik rastgele doğrulama (QR) kodu üretir. Kullanıldığı yer: sp_rapor_olustur, sp_revizyon_ac ve arşiv aktarımı içinden. Gereksinim: FR-48, VG-91.$c$, null),
('fn_rapor_tipi_of', $c$Kontrol türünden rapor tipini verir (PROJE → RPR001 … SIZDIRMAZLIK → RPR004). Kullanıldığı yer: sp_rapor_olustur ve tg_rapor_denetim (tip–tür uyumu). Gereksinim: FR-20, VG-53.$c$, null),
('fn_benzer_bina_bul', $c$Aynı ilçede adresi benzeyen binaları pg_trgm benzerlik puanıyla (ix_bina_adres_trgm dizini) listeler. Kullanıldığı yer: Müşteri ve bina → yeni bina formu (benzer bina uyarısı); Geçmiş rapor aktarımı (sp_arsiv_satiri_aktar). Gereksinim: FR-05, FR-50, VG-72.$c$, null),
('fn_kontrol_detay_ozeti', $c$Kontrolün ayrıntı tablolarını tek JSON özetine çevirir; sp_kontrol_kaydet kayıttan önce ve sonra karşılaştırıp işlem günlüğüne tek "kontrol_ayrinti" satırı yazar. Kullanıldığı yer: Kontrol formu → Kaydet (yordamın içinden). Gereksinim: VG-38, NFR-11.$c$, null),
('fn_kontrol_sonuc_hesapla', $c$Rapora hazırlığı denetler ve kontrol sonucunu ölçümlerden türetir (UYGUN / UYGUN_DEGIL); eksik veride VT011, açıklamasız "uygun değil"de VT003. İstemciye kapalıdır. Kullanıldığı yer: sp_rapor_olustur ve sp_raporu_onayla içinden. Gereksinim: VG-57, VG-58, VG-61.$c$, null),
('fn_rapor_goruntusu', $c$Rapordaki bütün bilgileri (bina, baca, cihaz, hat, çekiş, madde, standart, not, kişiler) iç içe JSONB olarak tek sorguda toplar; onayda değişmez kopya olarak saklanır. Kullanıldığı yer: sp_raporu_onayla ve fn_rapor_onizleme. Gereksinim: FR-15, FR-45, VG-31.$c$, null),
('fn_rapor_onizleme', $c$Taslak raporun A4 önizlemesi için verileri döndürür (yalnız aktif kullanıcı). Kullanıldığı yer: Rapor önizleme ekranı (taslak rapor açılınca). Gereksinim: FR-45.$c$, null),
('fn_bina_gecmisi', $c$Bir binanın bütün bacalarındaki raporları tarih sırasıyla listeler. Kullanıldığı yer: Müşteri ve bina → bina ayrıntısı → rapor geçmişi. Gereksinim: FR-51, VG-82.$c$, null),
('fn_yaklasan_periyodik', $c$Son onaylı periyodik veya sızdırmazlık kontrolünden itibaren periyodu dolan ya da dolmak üzere olan bacaları listeler (CTE + DISTINCT ON + make_interval). Kullanıldığı yer: Panel; Periyodik takvim; sp_hatirlatma_planla. Gereksinim: FR-54, VG-84.$c$, null),
('fn_istatistik', $c$Onaylı raporlardan dönem, ay, personel, montajcı firma, talep kaynağı, en sık uygunsuz madde, mühendis bazında aylık sayı ve çekiş uygunluk kırılımlarını tek JSON'da döndürür. Kullanıldığı yer: İstatistikler ekranı (dönem seçimi, Excel). Gereksinim: FR-55, VG-85, VG-86, VG-87, VG-89.$c$, null),
('fn_rapor_dogrula', $c$Doğrulama (QR) koduyla raporun geçerliliğini giriş yapmamış kişiye gösterir; kişisel veri ve tam adres döndürmez. Kullanıldığı yer: QR okutulunca açılan Rapor doğrulama sayfası (anonim). Gereksinim: FR-48, VG-91.$c$, null),
('fn_panel_ozeti', $c$Panel sayaçlarını (açık kontrol, onay bekleyen rapor, yaklaşan/geciken periyodik, bekleyen kullanıcı, elle eşleştirme) tek çağrıda döndürür. Kullanıldığı yer: Panel; sol menü rozetleri. Gereksinim: FR-54.$c$, null),
('fn_tamamlanmamis_yeni_baca', $c$Projesi veya montajı onaylanmış ama sonraki adımı belirlenen süreyi (varsayılan 90 gün) aşan yeni bacaları listeler. Kullanıldığı yer: İstatistikler → Tamamlanmamış yeni baca süreçleri. Gereksinim: VG-88.$c$, null),
('fn_olasi_mukerrer', $c$Benzer adresli binaları (pg_trgm) ve aynı ad ya da telefonlu müşterileri olası mükerrer olarak listeler. Kullanıldığı yer: İstatistikler → Olası mükerrer kayıtlar. Gereksinim: VG-73, VG-90.$c$, null),
('fn_vt_nesneleri', $c$Veri tabanındaki saklı yordam, fonksiyon ve tetikleyicileri açıklamaları ve kodlarıyla, şema özet sayılarıyla birlikte döndürür (yalnız aktif yönetici ve mühendis). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri. Gereksinim: sunum/dokümantasyon.$c$, null),
('fn_vt_nesne_kullanim', $c$Son N günde işlem günlüğüne tablo bazında düşen ekleme/güncelleme/silme sayılarını döndürür; tetikleyicilerin çalıştığını gösterir (yalnız yönetici). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri → Tetikleyiciler. Gereksinim: VG-100.$c$, null),

-- ===== tetikleyici fonksiyonları (tg_) ve bağlı tetikleyiciler =====
('tg_guncelleme_zamani', $c$Satır güncellenince guncelleme_zamani sütununu şimdiki zamana ayarlar. Kullanıldığı yer: 11 tabloda her güncellemede (BEFORE UPDATE). Gereksinim: NFR-11.$c$,
 $c$%1$s satırı güncellenince guncelleme_zamani alanını yeniler. Kullanıldığı yer: %1$s kaydını düzenleyen her ekran → Kaydet. Gereksinim: NFR-11.$c$),
('tg_surum_denetimi', $c$İstemcinin okuduğu sürüm sunucudakinden farklıysa güncellemeyi VT013 ile reddeder, değilse sürümü bir artırır (iyimser kilitleme). Kullanıldığı yer: Kontrol formu → Kaydet; Rapor önizleme → Raporu onayla. Gereksinim: FR-71, VG-109.$c$,
 $c$%1$s tablosunda eşzamanlı düzenlemeyi yakalar: okunan sürüm değişmişse VT013, değilse surum + 1. Kullanıldığı yer: %1$s kaydını güncelleyen ekran (Kontrol formu → Kaydet, Raporu onayla). Gereksinim: FR-71, VG-109.$c$),
('tg_bina_normalize', $c$Bina adres parçalarını temizler, karşılaştırma anahtarını (adres_normalize) hesaplar ve özgün adres metnini gerekirse yeniden kurar. Kullanıldığı yer: Müşteri ve bina → bina ekle/düzenle; arşiv aktarımı. Gereksinim: FR-04, VG-05.$c$, null),
('tg_musteri_normalize', $c$Müşteri adını sadeleştirir (ad_normalize), telefonu tek biçime, e-postayı küçük harfe çevirir. Kullanıldığı yer: Müşteri ve bina → müşteri ekle/düzenle; Yeni kontrol sihirbazı; arşiv aktarımı. Gereksinim: FR-02, VG-76.$c$, null),
('tg_firma_normalize', $c$Firma unvanını sadeleştirir (unvan_normalize, tekil dizin), telefon ve e-postayı tek biçime çevirir. Kullanıldığı yer: Firma ve personel → firma ekle/düzenle. Gereksinim: VG-73, VG-76.$c$, null),
('tg_personel_normalize', $c$Personel adını, telefonunu ve e-postasını temizler. Kullanıldığı yer: Firma ve personel → personel ekle/düzenle; Kullanıcılar → onaylarken yeni personel. Gereksinim: VG-76.$c$, null),
('tg_baca_denetim', $c$Montaj tarihi gelecekte olamaz; bacaya yazılan MYK Seviye 3/4 personelinin belgesi uygun seviyede ve montaj tarihinde geçerli olmalıdır (VT002, VT006). Kullanıldığı yer: Bacalar → baca ekle/düzenle. Gereksinim: FR-09, VG-65.$c$, null),
('tg_kontrol_denetim', $c$Süreç sırasını zorlar (yeni bacada proje → montaj → sızdırmazlık; periyodik yalnız mevcut bacada), önceki kontrole zincir bağını kendiliğinden kurar; tarih, yapan/onaylayan ve revizyon kurallarını denetler (VT001, VT002, VT006, VT012). Kullanıldığı yer: Yeni kontrol → Kontrolü başlat. Gereksinim: FR-22, FR-23, FR-25, VG-55, VG-60.$c$, null),
('tg_detay_tur_denetim', $c$Ayrıntı satırının kontrol türüne uygunluğunu (ör. sızdırmazlık kontrolüne çekiş hesabı eklenemez, VT008) ve ölçüm cihazı kalibrasyonunun geçerliliğini (VT007) denetler. Kullanıldığı yer: Kontrol formu → Çekiş hesabı / Kontrol listesi / Sızdırmazlık testi → Kaydet. Gereksinim: VG-46, VG-66.$c$,
 $c$%1$s satırının bağlı olduğu kontrolün türüne uygun olmasını (VT008), sızdırmazlık testinde kalibrasyonun geçerli olmasını (VT007) denetler. Kullanıldığı yer: Kontrol formu → ilgili sekme → Kaydet. Gereksinim: VG-46, VG-66.$c$),
('tg_madde_aktif_denetim', $c$Kullanımdan kaldırılmış (pasif) kontrol maddesinin yeni kontrolde işaretlenmesini engeller (VT008). Kullanıldığı yer: Kontrol formu → Kontrol listesi → Kaydet. Gereksinim: FR-38.$c$, null),
('tg_cekis_genel_sonuc', $c$Çekiş hesabının genel sonucunu yük satırlarındaki basınç, negatif basınç ve sıcaklık işaretlerinden türetir; sonuç elle girilemez (AFTER). Kullanıldığı yer: Kontrol formu → Çekiş hesabı → Kaydet. Gereksinim: FR-34, VG-58.$c$, null),
('tg_kontrol_kilit', $c$Onaylı (veya geçersiz) raporu olan kontrol satırının değiştirilmesini ve silinmesini engeller (VT004). Kullanıldığı yer: onaylı raporun kontrol formu salt okunur açılır; REST ile doğrudan deneme de reddedilir. Gereksinim: FR-46, VG-62.$c$, null),
('tg_detay_kilit', $c$Onaylı raporun ayrıntı satırlarının (çekiş, yük, madde, sızdırmazlık, standart, not) eklenmesini, değiştirilmesini ve silinmesini engeller (VT004). Kullanıldığı yer: onaylı kontrolün formu; düzeltme yalnız Revizyon aç ile. Gereksinim: FR-46, VG-62.$c$,
 $c$Onaylı raporun %1$s satırlarını kilitler: ekleme, güncelleme ve silme VT004 ile reddedilir. Kullanıldığı yer: onaylı kontrolün formu; düzeltme yalnız Rapor önizleme → Revizyon aç ile. Gereksinim: FR-46, VG-62.$c$),
('tg_rapor_kilit', $c$Onaylı raporun içeriğini kilitler; yalnız durum (GECERSIZ) ve imzalı PDF bağlantısı değişebilir, onaylı/geçersiz rapor silinemez (VT004). Kullanıldığı yer: Rapor önizleme (onaylı rapor). Gereksinim: FR-46, VG-31, VG-62.$c$, null),
('tg_rapor_denetim', $c$Rapor tipi–kontrol türü uyumunu (VT005) ve revizyon numarası kurallarını (VT012) denetler; raporun yalnız onay yordamıyla (işlem içi vt.onay bayrağı) onaylanmasına izin verir (VT004). Kullanıldığı yer: Kaydet ve rapor taslağı oluştur; Raporu onayla; Revizyon aç. Gereksinim: FR-46, VG-53, VG-61.$c$, null),
('tg_rapor_onay_sonrasi', $c$Rapor onaylanınca önceki revizyonu GECERSIZ yapar; "uygun" sızdırmazlık raporunda bacayı YENI'den MEVCUT'a çevirir (AFTER, SECURITY DEFINER). Kullanıldığı yer: Rapor önizleme → Raporu onayla. Gereksinim: FR-24, VG-56.$c$, null),
('tg_kullanici_denetim', $c$Sistemdeki son aktif yöneticinin pasife alınmasını, reddedilmesini veya rolünün değiştirilmesini engeller (VT009). Kullanıldığı yer: Kullanıcılar → rol değiştir / pasife al. Gereksinim: FR-61.$c$, null),
('tg_auth_yeni_kullanici', $c$Google ile ilk girişte Supabase auth.users kaydına karşılık kullanici satırını BEKLIYOR durumunda ve Google adıyla açar. Kullanıldığı yer: Giriş → Google ile giriş (ilk kez) → "Onay bekleniyor". Gereksinim: FR-19, FR-60, VG-105.$c$, null),
('tg_islem_logu', $c$Her ekleme, güncelleme ve silmeyi eski ve yeni değerleriyle (JSONB), kullanıcı ve zamanla işlem günlüğüne yazar (AFTER, SECURITY DEFINER). Kullanıldığı yer: İşlem günlüğü ekranı (yönetici). Gereksinim: FR-64, VG-100, NFR-11.$c$,
 $c$%1$s tablosundaki her ekleme, güncelleme ve silmeyi eski/yeni değerleriyle islem_logu tablosuna yazar. Kullanıldığı yer: %1$s kaydını değiştiren her ekran; sonuç İşlem günlüğü → Tablo: %1$s süzgeciyle görülür. Gereksinim: FR-64, VG-100, NFR-11.$c$),
('tg_log_degistirilemez', $c$Günlük satırlarının (işlem günlüğü, hata kaydı) güncellenmesini ve silinmesini engeller (VT004). Kullanıldığı yer: islem_logu ve hata_kaydi tabloları; SQL ile bile değiştirme denemesi reddedilir. Gereksinim: VG-81.$c$,
 $c$%1$s satırlarının güncellenmesini ve silinmesini engeller (VT004). Kullanıldığı yer: %1$s tablosu; SQL ile bile değiştirme denemesi reddedilir. Gereksinim: VG-81.$c$),
('tg_baca_statu_kilit', $c$Baca statüsünün (YENI / MEVCUT) uygulama kullanıcısı tarafından elle değiştirilmesini engeller (VT001); statü yalnız uygun sızdırmazlık onayıyla değişir. Kullanıldığı yer: Bacalar → baca düzenle. Gereksinim: FR-22, VG-55, VG-56.$c$, null),
('tg_kontrol_butunluk', $c$Kontrolün sonucunun ve durumunun istemcice yazılmasını, aynı bacaya aynı gün aynı türde ikinci kontrolü ve gelecek tarihli muayeneyi engeller (VT001, VT002, VT004). Kullanıldığı yer: Yeni kontrol → Kontrolü başlat; Kontrol formu → Kaydet; arşiv aktarımı. Gereksinim: VG-54, VG-57, VG-63.$c$, null),
('tg_rapor_tarih', $c$Rapor tarihinin gelecekte veya muayene tarihinden önce olmasını engeller (VT002), arşiv aktarımı dahil. Kullanıldığı yer: Kaydet ve rapor taslağı oluştur; Geçmiş rapor aktarımı. Gereksinim: VG-54.$c$, null),
('tg_imzali_pdf_bagla', $c$Kontrole "imzalı rapor" türünde dosya eklenince onu geçerli onaylı rapora bağlar; dosya onaydan önce yüklendiyse onay anında bağlar. Kullanıldığı yer: Kontrol formu → ek dosya yükleme; Rapor önizleme → Raporu onayla. Gereksinim: FR-44, VG-30.$c$,
 $c$%1$s üzerinde: imzalı rapor PDF'ini kontrolün onaylı raporuna bağlar (ek_dosya eklenince veya rapor onaylanınca). Kullanıldığı yer: ek dosya yükleme; Raporu onayla. Gereksinim: FR-44, VG-30.$c$)
  ) v(ad, aciklama, sablon);

  -- fonksiyon açıklamaları (aynı adlı bütün imzalara)
  for r in select key as ad, value->>'aciklama' as aciklama from jsonb_each(d) loop
    for p in select pr.oid::regprocedure as imza from pg_proc pr
              where pr.proname = r.ad and pr.pronamespace = 'public'::regnamespace loop
      execute format('comment on function %s is %L', p.imza, r.aciklama);
    end loop;
  end loop;

  -- tetikleyici açıklamaları: tetikleyicinin fonksiyonuna göre (şablon varsa tablo adıyla)
  for t in select tg.tgname, tg.tgrelid::regclass as tablo, tg.tgfoid, c.relname, n.nspname, pr.proname
             from pg_trigger tg join pg_class c on c.oid = tg.tgrelid join pg_namespace n on n.oid = c.relnamespace
             join pg_proc pr on pr.oid = tg.tgfoid
            where not tg.tgisinternal and pr.pronamespace = 'public'::regnamespace loop
    v_metin := case when d ? t.proname then coalesce(format(d->t.proname->>'sablon', t.relname), d->t.proname->>'aciklama') end;
    -- sözlükte yoksa (ör. kendi açıklamasını yazan sonraki migrasyon) tetikleyici fonksiyonunun açıklaması
    v_metin := coalesce(v_metin, obj_description(t.tgfoid, 'pg_proc'));
    continue when v_metin is null;
    begin
      execute format('comment on trigger %I on %s is %L', t.tgname, t.tablo, v_metin);
    exception when insufficient_privilege then
      -- Supabase'de auth.users tablosunun sahibi supabase_auth_admin'dir; açıklama yazılamazsa fonksiyon açıklaması yeter.
      raise notice 'Tetikleyici açıklaması atlandı: % (%): %', t.tgname, t.tablo, sqlerrm;
    end;
  end loop;
end $vt$;

-- ---------- 2) fn_vt_nesneleri: ekran için katalog okuması ----------
create or replace function fn_vt_nesneleri() returns jsonb
language plpgsql stable security definer set search_path = public, pg_catalog as $$
declare v jsonb;
begin
  if not fn_aktif_mi() then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not fn_rol_var('YONETICI', 'MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') then
    raise exception 'Bu ekran yalnız yönetici ve mühendislere açıktır.' using errcode = 'VT006';
  end if;

  with fonk as (   -- eklentiye ait olmayan public fonksiyonları
    select p.oid, p.proname, p.prosecdef, p.prorettype, l.lanname,
           p.prorettype = 'trigger'::regtype as tetikleyici_mi
      from pg_proc p join pg_language l on l.oid = p.prolang
     where p.pronamespace = 'public'::regnamespace and p.prokind in ('f', 'p')
       and not exists (select 1 from pg_depend d where d.classid = 'pg_proc'::regclass and d.objid = p.oid and d.deptype = 'e')),
  tet as (
    select t.oid, t.tgname, t.tgtype::int as tip, t.tgfoid, t.tgenabled, n.nspname, c.relname
      from pg_trigger t join pg_class c on c.oid = t.tgrelid join pg_namespace n on n.oid = c.relnamespace
     where not t.tgisinternal and t.tgfoid in (select oid from fonk where tetikleyici_mi))
  select jsonb_build_object(
    'yordamlar', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', f.proname,
          'tur', case when f.proname like 'sp\_%' then 'yordam' else 'fonksiyon' end,
          'argumanlar', pg_get_function_arguments(f.oid),
          'donus', pg_get_function_result(f.oid),
          'dil', f.lanname,
          'guvenlik', case when f.prosecdef then 'definer' else 'invoker' end,
          'istemci', has_function_privilege('authenticated', f.oid, 'EXECUTE'),
          'anonim', has_function_privilege('anon', f.oid, 'EXECUTE'),
          'aciklama', obj_description(f.oid, 'pg_proc'),
          'kod', pg_get_functiondef(f.oid)) order by f.proname, f.oid)
        from fonk f where not f.tetikleyici_mi), '[]'::jsonb),
    'tetikleyici_fonksiyonlari', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', f.proname,
          'guvenlik', case when f.prosecdef then 'definer' else 'invoker' end,
          'tetikleyici_sayisi', (select count(*) from tet where tet.tgfoid = f.oid),
          'aciklama', obj_description(f.oid, 'pg_proc'),
          'kod', pg_get_functiondef(f.oid)) order by f.proname)
        from fonk f where f.tetikleyici_mi), '[]'::jsonb),
    'tetikleyiciler', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', t.tgname,
          'tablo', case when t.nspname = 'public' then t.relname else t.nspname || '.' || t.relname end,
          'zaman', case when t.tip & 2 <> 0 then 'BEFORE' when t.tip & 64 <> 0 then 'INSTEAD OF' else 'AFTER' end,
          'olaylar', array_remove(array[case when t.tip & 4 <> 0 then 'INSERT' end, case when t.tip & 16 <> 0 then 'UPDATE' end,
                                        case when t.tip & 8 <> 0 then 'DELETE' end, case when t.tip & 32 <> 0 then 'TRUNCATE' end], null),
          'satir', t.tip & 1 <> 0,
          'etkin', t.tgenabled <> 'D',
          'fonksiyon', (select proname from pg_proc where oid = t.tgfoid),
          'aciklama', coalesce(obj_description(t.oid, 'pg_trigger'), obj_description(t.tgfoid, 'pg_proc')),
          'kod', pg_get_triggerdef(t.oid, true)) order by t.nspname <> 'public', t.relname, t.tgname)
        from tet t), '[]'::jsonb),
    'ozet', jsonb_build_object(
      'tablo', (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind in ('r', 'p')),
      'gorunum', (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind in ('v', 'm')),
      'tetikleyici', (select count(*) from tet where nspname = 'public'),
      'tetikleyici_diger_sema', (select count(*) from tet where nspname <> 'public'),
      'tetikleyici_fonksiyonu', (select count(*) from fonk where tetikleyici_mi),
      'fonksiyon', (select count(*) from fonk where not tetikleyici_mi),
      'yordam', (select count(*) from fonk where not tetikleyici_mi and proname like 'sp\_%'),
      'politika', (select count(*) from pg_policies where schemaname = 'public'),
      'dizin', (select count(*) from pg_indexes where schemaname = 'public'),
      'aciklamali', (select count(*) from fonk where obj_description(fonk.oid, 'pg_proc') is not null)))
  into v;
  return v;
end $$;

-- ---------- fn_vt_nesne_kullanim: tetikleyicilerin günlüğe yazdığı satırlar ----------
create or replace function fn_vt_nesne_kullanim(p_gun int default 30) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not fn_aktif_mi() then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not fn_yonetici_mi() then
    raise exception 'İşlem günlüğü yalnız yöneticiye açıktır.' using errcode = 'VT006';
  end if;
  select jsonb_build_object(
    'gun', p_gun,
    'toplam', coalesce(sum(x.toplam), 0),
    'tablolar', coalesce(jsonb_agg(to_jsonb(x) order by x.toplam desc, x.tablo), '[]'::jsonb))
    into v
    from (select l.tablo_adi as tablo,
                 count(*) filter (where l.islem_turu = 'INSERT') as ekleme,
                 count(*) filter (where l.islem_turu = 'UPDATE') as guncelleme,
                 count(*) filter (where l.islem_turu = 'DELETE') as silme,
                 count(*) as toplam, max(l.islem_zamani) as son_islem
            from islem_logu l
           where l.islem_zamani >= now() - make_interval(days => greatest(coalesce(p_gun, 30), 1))
           group by l.tablo_adi) x;
  return v;
end $$;

revoke all on function fn_vt_nesneleri(), fn_vt_nesne_kullanim(int) from public, anon;
grant execute on function fn_vt_nesneleri(), fn_vt_nesne_kullanim(int) to authenticated;

-- yeni iki fonksiyonun açıklaması (yukarıdaki döngü bunlar oluşturulmadan çalıştı)
comment on function fn_vt_nesneleri() is $c$Veri tabanındaki saklı yordam, fonksiyon ve tetikleyicileri açıklamaları ve kodlarıyla, şema özet sayılarıyla birlikte döndürür (yalnız aktif yönetici ve mühendis). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri. Gereksinim: sunum/dokümantasyon.$c$;
comment on function fn_vt_nesne_kullanim(int) is $c$Son N günde işlem günlüğüne tablo bazında düşen ekleme/güncelleme/silme sayılarını döndürür; tetikleyicilerin çalıştığını gösterir (yalnız yönetici). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri → Tetikleyiciler. Gereksinim: VG-100.$c$;


-- ===== 0016_il_ilce.sql =====
-- =====================================================================
-- 0016_il_ilce.sql  |  Çevre illerin ilçeleri (VG-06)
-- Firma Eskişehir dışında komşu illerden de kontrol talebi alabildiği için
-- Ankara, Afyonkarahisar, Bilecik ve Kütahya'nın bütün ilçeleri eklenir.
-- Eskişehir ilçeleri 0009'da vardır; tekrar çalıştırılabilir (on conflict).
-- =====================================================================

insert into ilce (il_id, ilce_adi) values
 -- Ankara (06) — 25 ilçe
 (6,'Akyurt'),(6,'Altındağ'),(6,'Ayaş'),(6,'Bala'),(6,'Beypazarı'),(6,'Çamlıdere'),(6,'Çankaya'),(6,'Çubuk'),
 (6,'Elmadağ'),(6,'Etimesgut'),(6,'Evren'),(6,'Gölbaşı'),(6,'Güdül'),(6,'Haymana'),(6,'Kahramankazan'),(6,'Kalecik'),
 (6,'Keçiören'),(6,'Kızılcahamam'),(6,'Mamak'),(6,'Nallıhan'),(6,'Polatlı'),(6,'Pursaklar'),(6,'Sincan'),
 (6,'Şereflikoçhisar'),(6,'Yenimahalle'),
 -- Afyonkarahisar (03) — 18 ilçe
 (3,'Başmakçı'),(3,'Bayat'),(3,'Bolvadin'),(3,'Çay'),(3,'Çobanlar'),(3,'Dazkırı'),(3,'Dinar'),(3,'Emirdağ'),
 (3,'Evciler'),(3,'Hocalar'),(3,'İhsaniye'),(3,'İscehisar'),(3,'Kızılören'),(3,'Merkez'),(3,'Sandıklı'),
 (3,'Sinanpaşa'),(3,'Sultandağı'),(3,'Şuhut'),
 -- Bilecik (11) — 8 ilçe
 (11,'Bozüyük'),(11,'Gölpazarı'),(11,'İnhisar'),(11,'Merkez'),(11,'Osmaneli'),(11,'Pazaryeri'),(11,'Söğüt'),(11,'Yenipazar'),
 -- Kütahya (43) — 13 ilçe
 (43,'Altıntaş'),(43,'Aslanapa'),(43,'Çavdarhisar'),(43,'Domaniç'),(43,'Dumlupınar'),(43,'Emet'),(43,'Gediz'),
 (43,'Hisarcık'),(43,'Merkez'),(43,'Pazarlar'),(43,'Simav'),(43,'Şaphane'),(43,'Tavşanlı')
on conflict (il_id, ilce_adi) do nothing;


-- ===== ilk firma (yönetici atamak için gerekli; varsa eklenmez) =====
insert into firma (unvan, firma_turu)
select 'Adil Muayene Kontrol ve Eğitim Hizmetleri', 'MUAYENE'
where not exists (select 1 from firma where firma_turu = 'MUAYENE');

commit;

-- Kontrol (beklenen: tablo 31, tetikleyici 57 + auth.users üzerinde 1, dizin 96, politika 63)
select
  (select count(*) from information_schema.tables where table_schema='public' and table_type='BASE TABLE') as tablo,
  (select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and not t.tgisinternal) as tetikleyici_public,
  (select count(*) from pg_indexes where schemaname='public') as dizin,
  (select count(*) from pg_policies where schemaname='public') as politika,
  (select count(*) from firma) as firma;
