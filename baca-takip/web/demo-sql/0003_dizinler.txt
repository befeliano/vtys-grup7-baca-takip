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
