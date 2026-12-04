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
