# 10. Görev Paylaşımı, Çalışma Süresi ve Sonraki Süreç

Bu bölümde ekip üyelerinin görevleri, rapor tarihine kadar harcanan adam-saat, proje sonuna kadar planlanan çalışmalar, riskler ve takvim verilmektedir. Ekip v3.0 raporundan (6 Kasım 2026) bu yana yaklaşık dört hafta boyunca, çoğunlukla haftada üç gün olmak üzere kişi başına haftada ortalama 8–12 saat çalışmıştır; kişi bazındaki döküm Tablo 10.2'de verilmiştir.

## 10.1 Görev Paylaşımı ve Yapılan İşler

Tablo: Ekip Üyelerinin Görevleri ve Yaptıkları

| Ekip üyesi | Rol | Rapor tarihine kadar yaptıkları |
|---|---|---|
| Mustafa Erdem SOLMAZ (koordinatör) | Koordinasyon, iş analizi | Firma ile görüşmeler ve iş akışının doğrulanması; kesa-aladin çekiş hesabı alanlarının forma eşlenmesi; kontrol listesi maddelerinin ve rapor alanlarının RPR şablonlarıyla karşılaştırılması; gereksinimlerin uygulamayla madde madde karşılaştırılması (12 başlık altında 15 gereksinimdeki sapmanın bulunması); demo verisinin hazırlanması |
| Burak Efe ŞAHİN | Ön yüz (front-end) | 22 ekranın geliştirilmesi (HTML, CSS, JavaScript); rol tabanlı menü; kontrol formu ve canlı sonuç hesabı; QR'lı A4 rapor, JSON/XML indirme; istatistik ekranı; PWA kabuğu ve çevrimdışı taslak ekranı; tarayıcı uçtan uca test senaryosu; rapor yazımı |
| Eren KARAGÜL | Arka yüz, veri tabanı | 31 tablonun DDL'i, kısıtlar ve 95 dizin; 53 tetikleyici, 20 tetikleyici fonksiyonu ve 45 fonksiyon/yordam; 63 RLS politikası ve rol yetkileri; hata kodları (VT001–VT014); görünümler ve istatistik sorguları; 24 iş kuralı testi; E/R diyagramlarının şemadan üretilmesi |
| Kıvanç Erdem ARSLAN | Entegrasyonlar | Eski Word raporlarını aktarım Excel'ine çeviren Python dönüştürücüsü (python-docx, openpyxl; Veri, Uyarı Özeti, Uyarılar, Hatalar sayfaları); XLSX/CSV içe aktarım (sütun eşleme, tek sütun adresin ayrıştırılması, adres ve elle eşleştirme) ve aktarım testleri (20 birim, 5 Word aktarım testi), dışa aktarım; Google girişi ve kullanıcı onay akışı, Google Cloud'da OAuth istemcisi, onay ekranı ve KVKK/gizlilik bilgilendirme sayfası, Supabase projesinin açılması; e-posta Edge Function'ı (Brevo/Mailtrap), Brevo hesabı ve test gönderimi; gpg ile şifrelenen günlük yedek ve aylık geri yükleme denemesi iş akışı; kurulum belgesi (README) |

## 10.2 Harcanan Adam-Saat

Tablo: Rapor Tarihine Kadar Harcanan Adam-Saat

| Ekip üyesi | 6 Kasım'a kadar | 6 Kasım – rapor tarihi arası (döküm) | Toplam |
|---|---|---|---|
| Burak Efe ŞAHİN | 72 | Ekranların geliştirilmesi 22; kontrol formu ve rapor çıktısı 10; çevrimdışı/PWA 4; uçtan uca test 2; rapor yazımı 6 = **44** | **116** |
| Eren KARAGÜL | 75 | Şema, kısıt ve dizinler 12; tetikleyici ve yordamlar 16; RLS ve yetkiler 6; sorgular ve istatistik 4; veri tabanı testleri 6; E/R üretimi 2 = **46** | **121** |
| Mustafa Erdem SOLMAZ | 68 | Firma görüşmesi ve doğrulama 8; kesa-aladin ve form eşlemesi 8; madde ve şablon kontrolü 4; gereksinim–uygulama karşılaştırması 8; demo verisi 2; koordinasyon 4 = **34** | **102** |
| Kıvanç Erdem ARSLAN | 66 | Word → Excel dönüştürücü 5; içe/dışa aktarım 7; Google girişi ve onay akışı 6; e-posta fonksiyonu 8; yedek iş akışı 4; kurulum belgesi ve test 6 = **36** | **102** |
| **Grup toplamı** | **281** | **160** | **441** |

## 10.3 Proje Sonuna Kadar Planlanan Çalışmalar

Tablo: Proje Sonuna Kadar Planlanan Çalışmalar

| Ekip üyesi | Planlanan |
|---|---|
| Mustafa Erdem SOLMAZ | Firma ile kabul testi (proje → montaj → sızdırmazlık → periyodik akışının gerçek örneklerle denenmesi); kontrol listesi metinlerinin Esgaz formuyla son kez eşitlenmesi; değerlendirme tablolarının doldurulması ve sisteme yüklenmesi |
| Burak Efe ŞAHİN | Firma geri bildirimine göre arayüz düzeltmeleri; rapor çıktısının firmanın antetli şablonuna uyarlanması; demo senaryosunun hazırlanması; final raporu, sunum ve tanıtım videosu |
| Eren KARAGÜL | Migrasyonların canlı Supabase projesinde çalıştırılması; testlerin gerçek veri tabanında da koşturulması; sık sorguların `EXPLAIN ANALYZE` ile ölçülüp gerekirse dizin eklenmesi; ilk geri yükleme denemesi |
| Kıvanç Erdem ARSLAN | Uygulamanın canlı Supabase projesine bağlanması ve uçtan uca denenmesi (Google ile giriş → onay bekleniyor → yönetici onayı; Edge Function ile hatırlatma e-postası); Google OAuth'un yayın moduna alınması; Brevo gönderici doğrulaması ve günlük zamanlanmış görevin açılması; yedek iş akışına gizli değişkenlerin tanımlanıp ilk şifreli yedeğin ve geri yükleme denemesinin canlı projede çalıştırılması; Cloudflare Pages yayını; firmanın eski Word raporlarının dönüştürücüyle Excel'e çevrilip aktarılması |

## 10.4 Takvim

Tablo: Proje Takvimi

| Dönem | Planlanan çalışma | Sorumlu |
|---|---|---|
| 29 Kasım – 6 Aralık | Raporun son okuması ve teslimi (6 Aralık); değerlendirme tablosunun yüklenmesi | Tüm ekip, Mustafa |
| 7 – 13 Aralık | Canlı Supabase kurulumu ve migrasyonlar; Google girişi, Brevo, zamanlanmış görev ve şifreli yedek bağlantıları; uçtan uca deneme; firma ile kabul testi | Eren, Kıvanç, Mustafa |
| 14 – 19 Aralık | Cloudflare Pages yayını; geri bildirim düzeltmeleri; antetli rapor şablonu; sorgu performansı ölçümü; demo senaryosunun hazırlanması | Kıvanç, Burak, Eren |
| 20 Aralık | Final dokümanı, kod arşivi ve tanıtım videosunun teslimi | Tüm ekip |
| 21 / 28 Aralık | Final sunumu (demo senaryosuyla canlı gösterim) | Tüm ekip |

## 10.5 Riskler

Tablo: Başlıca Riskler ve Önlemler

| Risk | Önlem |
|---|---|
| Test ve demo motoru (PGlite, PostgreSQL 18) ile Supabase (PostgreSQL 17) arasında sürüm farkı | Migrasyonlar PostgreSQL 17 ile uyumlu sözdiziminde yazılmıştır; canlı kurulumda PostgreSQL 17 üzerinde çalıştırılıp testler orada da koşturulacak |
| Demo ortamı (tarayıcıdaki PostgreSQL) ile Supabase arasında davranış farkı | Aynı migrasyonlar her iki ortamda çalışır; kurulumdan hemen sonra testler gerçek veri tabanında koşturulacak |
| Supabase ücretsiz planında projenin hareketsizlik nedeniyle duraklaması | Sunum ve teslimden önce projenin uyandırılması; günlük yedek |
| Google girişi ve e-posta gönderiminin canlı ortamda henüz uçtan uca denenmemiş olması | Denemenin 7–13 Aralık'ta yapılması; sorun giderilemezse sunumda aynı akışın demo modunda gösterilmesi |
| Google onay ekranının test modunda kalması | Yayın moduna alma; test kullanıcılarının eklenmesi |
| E-postanın spama düşmesi | Doğrulanmış gönderici; gösterimde Mailtrap; gönderim kaydı ve yeniden deneme |
| Rapor çıktısının firma şablonuna birebir uymaması | Antetli şablonun firma ile birlikte son hâle getirilmesi |
| Gerçek müşteri verisinin KVKK açısından yurt dışına aktarılması | Anonim veri; Avrupa bölgesi; firma onayı olmadan gerçek veri yüklenmemesi |

## 10.6 Sonraki Süreç İçin Planlar

* Sistemin canlı Supabase projesinde kurulup uçtan uca denenmesi, Cloudflare Pages'te yayınlanması ve firmaya kullanıcı hesaplarıyla açılması.
* Kabul testi geri bildirimlerinin uygulanması ve final sürümünün dondurulması.
* Final raporu, sunumu, kod arşivi ve tanıtım videosunun hazırlanması; kendi ve çapraz proje değerlendirme tablolarının doldurulması.
