# Final raporu için ortak bilgi sayfası (rapora girmez; yazarlar için)

Bu dosya, final raporunu yazan herkesin AYNI sayıları ve ifadeleri kullanması içindir. Sayı gerekiyorsa buradan al;
emin değilsen migrasyonlardan say, tahmin etme.

## Kimlik
- Ders: Veri Tabanı Yönetim Sistemleri (A şubesi), ESOGÜ Bilgisayar Mühendisliği. Ders öğretmeni: Prof. Dr. Ahmet YAZICI.
- Grup 7. Teslim adı: `grp_A_7_ReportFinal.pdf` (en çok 10 MB). Teslim (ESUZEM): 26.12.2026 23.00. Uygulama sunumu: 28.12.2026 (21.12 ön gösterim isteğe bağlı). Sunum en çok 10 dk.
- Ekip: 152120201122 Mustafa Erdem SOLMAZ (koordinatör, iş analizi) · 152120231040 Burak Efe ŞAHİN (ön yüz)
  · 152120231065 Eren KARAGÜL (arka yüz, veri tabanı) · 151220222122 Kıvanç Erdem ARSLAN (entegrasyonlar).
- Paydaş: Adil Muayene Kontrol ve Eğitim Hizmetleri (Adil Baca Kontrol). Proje yetkilisi ve iletişim bilgisi kapakta,
  v3.1 kapağındakiyle aynı (yalnız kapakta; başka yerde gerçek kişi adı/telefonu kullanma).
- Canlı uygulama: https://adilmuayeneyonetim.com (Hostinger; Supabase PostgreSQL 17, Avrupa bölgesi). Demo modu:
  https://adilmuayeneyonetim.com/?demo=selim.aydin (tarayıcı içi PostgreSQL, giriş gerektirmez; kullanıcılar:
  selim.aydin yönetici, mehmet.yilmaz muayene mühendisi, ayse.demir onay mühendisi, can.kaya büro).
- Kod deposu: GitHub (özel) `vtys-grup7-baca-takip`; teslim kod arşivi `grp_A_7_codes.zip`.

## Sürüm geçmişi (dosya tarihlerinden)
| Sürüm | Tarih | Ders adımı | Dosya |
|---|---|---|---|
| v0.2 | 10.10.2026 | Adım 0 | req_analysisv0.2.docx |
| v1.1 | 16.10.2026 | Adım 1 (gereksinim analizi) | grp_A_7ReqAnalyV1.1.pdf |
| v2.0 | 16.10.2026 | Adım 2 | grp_A_7ReqAnalyV2.0.docx/pdf |
| v2.1 | 01.11.2026 | Adım 2, 1. sunum (02.11.2026) | grp_A_7ReqAnalyV2.1.docx, grp_A_7sun1.pdf |
| v3.0 | 06.11.2026 | Adım 3 (veri tabanı tasarımı) | grp_A_7_GereksimimRapor3.0.docx/pdf |
| v3.1 | 04.12.2026 | Adım 3 güncelleme (uygulama + gereksinim karşılaştırması) | grp_A_7_GereksimimRapor3.1.docx, grp_A_7_GereksinimRapor3.1.pdf |
| Final (v4.0) | 26.12.2026 | Adım 4 | grp_A_7_ReportFinal.pdf |

## Şema (final, PGlite ile sayıldı 17.12.2026)
31 tablo · 7 görünüm · 32 ENUM · 44 yabancı anahtar · 61 CHECK · 23 UNIQUE kısıt · 96 dizin ·
57 tetikleyici (public) + 1 (auth.users) · 24 tetikleyici fonksiyonu · 48 fonksiyon/yordam (17'si `sp_` yordamı) ·
63 RLS politikası (+2 Storage) · hata kodları VT001–VT014. Migrasyonlar: 0001–0012 (`baca-takip/supabase/migrations`).
- v3.1'de: 53 tetikleyici, 20 tetikleyici fonksiyonu, 45 fonksiyon/yordam, 95 dizin idi.
- 0011_butunluk.sql (16.12): baca statüsü kilidi, kontrol sonuç/durum kilidi, aynı gün aynı tür kontrol yasağı, rapor tarihi
  kuralları (gelecek/muayene öncesi; arşiv dahil), tek aktif hat (ux_hat_aktif), ek dosya türü (PDF/JPG/PNG),
  fn_kontrol_sonuc_hesapla istemciye kapalı.
- 0012_tamamlama.sql (17.12): VG-86–VG-90 sorguları (fn_istatistik kırılımları, fn_tamamlanmamis_yeni_baca,
  fn_olasi_mukerrer), imzalı PDF'in onaylı rapora otomatik bağlanması, kullanici.ad_soyad (Google adı), kontrol
  aramasında personel/firma, RLS işlevlerinin `(select fn_aktif_mi())` biçimine alınması.
- Diğer 16–17.12 değişiklikleri: çevrimdışı eşitleme hatası düzeltmesi (aynı kontrolde ikinci çevrimdışı düzenleme
  kayboluyordu; her gönderim kendi esitleme_kimligi ile), kontrol ayrıntı değişikliklerinin işlem günlüğüne özet
  satırı (tablo_adi = 'kontrol_ayrinti'), arşiv aktarımında muayeneyi yapan/talep kaynağı eşleşmesi, Windows-1254
  CSV desteği, aramada adres kısaltmalarının açılması, 1000'er satırlık sayfalı dışa aktarım, cihaz değiştirme
  (eski cihaz geçmişte), tüm CHECK kısıtları için Türkçe ileti, 360 px telefon düzeni, e-posta çift gönderim kilidi.

## Testler (17.12.2026)
- `npm test`: 52/52 (iş kuralları 27, aktarım eşleme 20, Word aktarım 5) — PGlite (PostgreSQL 18.6) üzerinde.
- `npm run e2e`: 29/29 adım — Microsoft Edge (headless) ile demo modunda uçtan uca senaryo.
- Canlı yama, eski şemaya uygulandığında sıfırdan kurulumla aynı sayıları veriyor (tablo/tetikleyici/dizin/politika/fonksiyon/sütun).

## Canlıda doğrulananlar / doğrulanmayanlar (DÜRÜSTLÜK KURALI)
- Doğrulandı (canlı): Supabase kurulumu (31 tablo vb.), alan adında yayın, Google ile giriş → "Onay bekleniyor" →
  sp_ilk_yonetici_ata ile yönetici → panel; anonim rapor doğrulama fonksiyonu; anonim kullanıcının tabloyu okuyamaması.
- Canlıda doğrulandı (17.12, ekip bildirdi): e-posta gönderimi (Edge Function + Brevo).
- Canlıda doğrulandı (17.12): günlük Cron işi baca-takip-hatirlatma-1 (0 6 * * *), çağrı 200.
- Canlıda denenmedi (yazarken "hazır, canlıda denenmedi" de):
  GitHub Actions yedek/geri yükleme (sırlar tanımlanmadı), çok kullanıcılı eşzamanlılık,
  büyük veri başarımı (yalnız PGlite'ta ölçüldü), Chrome/Safari (yalnız Edge).
- Yedek: gunluk-yedek.yml + aylik-geri-yukleme.yml tutuldu, yedek.yml silindi (17.12 ekip kararı).

## Kalan sınırlılıklar (Sonuç bölümünde "gelecek çalışma")
- Türkçe sıralama: 0014 `tr_siralama` (canlıda kurulu). Dışa aktarımlarda tarih ISO, değerler kod biçiminde.
- İlçe listesi 5 il, 78 ilçe (0016); diğerleri Tanımlar ekranından eklenir.
- Aktarım (Excel/CSV/Word) cihaz, hat, rakım ve firmayı da yazar (0013); gerçek müşteri belgesiyle canlıda denenmedi.
- Kısaltma değişince bina anahtarları yeniden hesaplanır (0014).


## 0013–0016 sonrası sayılar (17.12.2026)
32 tablo, 313 sütun, 7 görünüm, 32 ENUM, 45 FK, 61 CHECK, 23 UNIQUE, 99 dizin, 59 tetikleyici (+1 auth.users), 25 tetikleyici fonksiyonu,
58 fonksiyon/yordam (21 sp_), 64 politika (+2 Storage), VT001–VT015, 69 test, 29 e2e adımı, 23 ekran. Storage yükleme canlıda denendi.
