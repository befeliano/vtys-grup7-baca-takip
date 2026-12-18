# 8. Çalışma Adam-Saat Değerleri

```degisiklik
* v3.1'deki görev ve adam-saat tabloları (rapor tarihi 04.12.2026'ya kadar) korunmuş, 04.12.2026 – 26.12.2026 final dönemi eklenmiştir.
* v3.1'de "planlanan" olarak verilen çalışmaların gerçekleşen hâli görev tablosuna işlenmiştir; gerçekleşmeyenler (Brevo ile canlı gönderim, şifreli yedeğin canlı çalıştırılması, firma ile saha kabul testi) Dokuzuncu Bölüm'de belirtilmiştir.
```

Bu bölümde her ekip üyesinin projedeki görevi, yaptığı işler ve harcadığı adam-saat verilmiştir. 6 Kasım'a kadarki ve 6 Kasım – 4 Aralık arasındaki değerler v3.1 raporundaki tablodan alınmıştır. Final dönemi (4–26 Aralık) değerleri, depo geçmişindeki işler ve ekip üyelerinin bildirdiği çalışma süreleri esas alınarak tahmin edilmiştir; 20 Aralık'a kadar planlanan video kaydı ve demo provası da bu sütuna dahildir.

## 8.1 Ekip Üyelerinin Görevleri

Tablo: Ekip Üyelerinin Görevleri ve Projede Yaptıkları

| Ekip üyesi | Görev | Projede yaptıkları |
|---|---|---|
| Mustafa Erdem SOLMAZ (152120201122) | Koordinatör, iş analizi | Firma ile görüşmeler ve iş akışının çıkarılması; gereksinim analizinin (v0.2 – v3.1) yazımı ve koordinasyonu; kesa-aladin çekiş hesabı alanlarının ve kontrol listesi maddelerinin firmanın formlarıyla eşlenmesi; gereksinimlerin uygulamayla madde madde karşılaştırılması; demo verisi; final döneminde kapsam denetimi bulgularının önceliklendirilmesi, demo senaryosu ve sunum koordinasyonu |
| Burak Efe ŞAHİN (152120231040) | Ön yüz (front-end) | 23 ekranın geliştirilmesi (HTML, CSS, JavaScript); rol tabanlı menü ve arayüz tasarımı; kontrol formu ve canlı sonuç hesabı; QR'lı A4 rapor, JSON/XML indirme; istatistik ekranı; PWA kabuğu ve çevrimdışı taslak ekranı; uçtan uca tarayıcı testi; final döneminde çevrimdışı eşitleme hatasının giderilmesi, yeni istatistik bölümleri, cihaz değiştirme, telefon düzeni, Adil Muayene logosu ve önbellek ayarları; rapor yazımı |
| Eren KARAGÜL (152120231065) | Arka yüz, veri tabanı | 32 tablonun DDL'i, kısıtlar ve dizinler; tetikleyiciler, saklı yordamlar ve fonksiyonlar; RLS politikaları ve rol yetkileri; hata kodları (VT001–VT015); görünümler ve istatistik sorguları; iş kuralı testleri; E/R diyagramlarının şemadan üretilmesi; final döneminde canlı Supabase kurulumu, tek dosyalık kurulum betiği, 0011 bütünlük ve 0012 tamamlama migrasyonları, canlı güncelleme yaması |
| Kıvanç Erdem ARSLAN (151220222122) | Entegrasyonlar | Word → Excel dönüştürücüsü (Python); XLSX/CSV içe ve dışa aktarım; Google girişi ve kullanıcı onay akışı, Google Cloud OAuth istemcisi, gizlilik sayfası; Supabase projesinin açılması; e-posta Edge Function'ı (Brevo/Mailtrap); yedekleme ve geri yükleme iş akışları; final döneminde alan adının alınması ve Hostinger yayını (.htaccess), canlı ortamda Google girişinin denenmesi, aylık geri yükleme iş akışı, kurulum belgesi |

## 8.2 Harcanan Adam-Saat

Tablo: Ekip Üyelerinin Harcadığı Adam-Saat

| Ekip üyesi | 6 Kasım'a kadar | 6 Kasım – 4 Aralık | 4 – 26 Aralık (final dönemi, döküm) | Toplam |
|---|---|---|---|---|
| Burak Efe ŞAHİN | 72 | 44 | Çevrimdışı eşitleme hatası ve testleri 6; yeni istatistik bölümleri ve arayüz düzeltmeleri 10; logo, önbellek, telefon düzeni 6; canlı ekran görüntüleri ve final raporu 10; demo provası 4 = 36 | 152 |
| Eren KARAGÜL | 75 | 46 | Canlı Supabase kurulumu ve tek dosya betiği 6; 0011 bütünlük kuralları 8; 0012 sorgular ve tamamlama 10; canlı yama ve doğrulaması 4; testler 4 = 32 | 153 |
| Mustafa Erdem SOLMAZ | 68 | 34 | Kapsam denetimi bulgularının incelenmesi 6; firmaya gösterim ve kabul senaryosunun hazırlanması 4; demo ve video senaryosu 8; final raporu ve sürüm tablosu 6; koordinasyon 4 = 28 | 130 |
| Kıvanç Erdem ARSLAN | 66 | 36 | Alan adı ve Hostinger yayını 6; canlı Google girişi ve kullanıcı onayı 4; gizlilik sayfası ve OAuth ayarları 4; yedek ve geri yükleme iş akışları 6; e-posta zamanlaması ve kurulum belgesi 4; video kaydı 4 = 28 | 130 |
| Grup toplamı | 281 | 160 | 124 | 565 |

Ekip final döneminde haftada ortalama dört gün, kişi başına günde 2–3 saat çalışmıştır. Toplam 565 adam-saatin yaklaşık yarısı (281 saat) gereksinim analizi ve veri tabanı tasarımına, kalan kısmı uygulamanın geliştirilmesine, canlıya alınmasına ve final hazırlığına harcanmıştır.
