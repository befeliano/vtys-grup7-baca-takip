-- =====================================================================
-- FİRMAYA TESLİMDEN ÖNCE ÇALIŞTIRIN: sınıf sunumu araçlarını kaldırır.
-- Sıra: 1) Gerekirse uygulamada Tanımlar → "Tüm verileri sıfırla" ile test verisini silin.
--       2) Bu dosyanın tamamını Supabase SQL Editor'de bir kez çalıştırın (tek işlem).
--       3) web/js/pages/tanimlar.js içinde  const SINIF_SUNUMU = true;  satırını  false  yapın ve web/ klasörünü
--          yeniden yükleyin (kart yalnız yöneticiye görünür; fonksiyonlar kaldırıldığı için düğmeler artık hata verir).
--       4) Depoda supabase/migrations/0014_sinif_demo_ve_kalite.sql dosyasındaki "1) SINIF SUNUMU ARAÇLARI"
--          bölümünü de silin ya da bu dosyayı 0016 numarasıyla migrasyonlara ekleyin; yoksa yeni kurulum onları
--          yeniden oluşturur.
-- Kalıcı kalanlar (kaldırılmaz): hata_kaydi + sp_hata_kaydet (NFR-11), kısaltma → adres anahtarı (VG-33),
-- Türkçe sıralama (NFR-14).
-- =====================================================================
begin;
drop function if exists sp_tum_verileri_sifirla(text);
drop function if exists sp_test_verisi_yukle();
drop function if exists fn_test_kontrol(jsonb);
drop function if exists fn_test_rapor_onayla(bigint, bigint);
drop function if exists fn_test_revizyon(bigint, text, bigint, int);
commit;

-- Kontrol: aşağıdaki sorgu boş dönmeli
select proname from pg_proc where pronamespace = 'public'::regnamespace
   and proname in ('sp_tum_verileri_sifirla', 'sp_test_verisi_yukle', 'fn_test_kontrol', 'fn_test_rapor_onayla', 'fn_test_revizyon');
