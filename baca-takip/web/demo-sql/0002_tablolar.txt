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
