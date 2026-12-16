-- Baca Takip: canlı Supabase kurulumu (0001…0012 + ilk firma). OTOMATİK ÜRETİLİR (npm run build); elle düzenlemeyin.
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
