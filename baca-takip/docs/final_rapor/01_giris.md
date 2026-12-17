# 1. Giriş

```degisiklik
* Bu rapor, Gereksinim Analizi Raporu v3.1'in (04.12.2026) yerini alan final raporudur (v4.0). v3.1'deki on bölümlük gereksinim analizi yapısı yerine dersin final rapor yönergesindeki dokuz bölümlük yapı kullanılmıştır; ayrıntılı gereksinim metinleri İkinci Bölüm'de karşılanma durumlarıyla birlikte özetlenmiştir.
* Eklenen: uygulamanın canlı yayını (adilmuayeneyonetim.com, Supabase), Google ile girişin canlıda doğrulanması, 16–17 Aralık'taki kapsam denetimi ve sonrasında yapılan düzeltmeler (0011 ve 0012 migrasyonları), sürüm kontrol tablosu ve özdeğerlendirme.
* 17.12.2026'da eklenen: Word doğrudan aktarımı, reddedilen denemelerin kaydı, Türkçe sıralama, Veri tabanı nesneleri ekranı, komşu illerin ilçeleri, sınıf sunumu araçları (geçici); e-posta, zamanlanmış görev ve Storage'ın canlıda denenmesi.
* Çıkarılan: v3.1'deki "sonraki süreç için planlar" ve takvim tabloları, tamamlandıkları için Sekizinci ve Dokuzuncu Bölüm'de gerçekleşen çalışmalar olarak yeniden yazılmıştır.
```

## 1.1 Projenin Amacı ve Hedefi

Baca Takip ve Kontrol Sistemi, Eskişehir'de baca muayenesi yapan Adil Muayene Kontrol ve Eğitim Hizmetleri için geliştirilmiş bir veri tabanı uygulamasıdır. Firma iki hizmet yürütür: mevcut bacaların gaz dağıtım şirketi (Esgaz) ya da şahsi talep üzerine periyodik kontrolü ve yeni bacaların proje, montaj ve sızdırmazlık süreçlerinin denetimi. Proje başlamadan önce bu işler Word belgeleri ve dağınık Excel dosyalarıyla yürütülüyordu; aynı adres her raporda farklı yazıldığı için bir binanın geçmiş kontrolleri bir araya getirilemiyor, periyodik kontrol vadesi elle izleniyor ve rapor numaraları elle veriliyordu.

Projenin amacı, bu süreçleri tek bir ilişkisel veri tabanında toplayarak:

* aynı bina ve bacanın farklı yazılmış adreslerle de olsa tek kayıt olarak tutulmasını,
* yeni bacada proje → montaj → sızdırmazlık sırasının ve mevcut bacada periyodik kontrolün kurallarının veri tabanı düzeyinde zorlanmasını,
* raporun ikinci bir onay mühendisi tarafından onaylanmasını, onaydan sonra değiştirilememesini ve QR kodla herkesçe doğrulanabilmesini,
* periyodik vadesi yaklaşan bacaların izlenip e-postayla hatırlatılmasını,
* internetin olmadığı sahada da kontrol verisinin girilebilmesini,
* firmanın eski Word raporlarının sisteme aktarılmasını

sağlamaktır. Hedef, firmanın günlük işini gerçekten görebilecek, rol tabanlı yetkilendirmesi olan ve verinin bütünlüğünü uygulamaya değil veri tabanına emanet eden bir sistemdir.

## 1.2 Kullanılan Teknolojiler

Tablo: Kullanılan Teknolojiler

| Katman | Teknoloji | Kullanım amacı |
|---|---|---|
| Veri tabanı | PostgreSQL 17 (Supabase) | Tablolar, kısıtlar, tetikleyiciler, saklı yordamlar, satır düzeyi güvenlik (RLS) |
| Demo ve test veri tabanı | PGlite (tarayıcıda ve Node.js'te çalışan PostgreSQL 18.6) | Giriş gerektirmeyen demo modu, 52 otomatik veri tabanı testi |
| Eklentiler | pg_trgm, unaccent | Benzer adres bulma (trigram benzerliği), Türkçe karakter sadeleştirme |
| Kimlik doğrulama | Supabase Auth, Google OAuth | Parolasız Google ile giriş, yönetici onayı |
| Ön yüz | HTML, CSS, JavaScript (çerçevesiz), PWA, IndexedDB | 23 ekran, çevrimdışı taslak ve otomatik eşitleme |
| Sunucu işlevleri | Supabase Edge Functions (Deno), pg_cron | Hatırlatma e-postası gönderimi ve günlük zamanlama |
| Dosya ve rapor | Supabase Storage, SheetJS, QR kod üreteci | Ek dosyalar, XLSX/CSV, JSON/XML dışa aktarım, QR'lı A4 rapor |
| Yayın | Hostinger (adilmuayeneyonetim.com), GitHub | Web yayını, sürüm denetimi, yedekleme iş akışları |
| Entegrasyon araçları | Python (python-docx, openpyxl) | Eski Word raporlarını aktarım Excel'ine dönüştürme |

## 1.3 Yapılan Çalışmalar ve Gelinen Nokta

Proje, dersin adımlarına göre Ekim'de gereksinim analiziyle (v1), Kasım başında birinci sunumla (v2), Kasım–Aralık'ta veri tabanı tasarımı ve uygulamanın geliştirilmesiyle (v3.1) ve Aralık'ta canlıya alma ve finalle (v4.0) ilerlemiştir. Sürümlerin ayrıntısı raporun başındaki sürüm kontrol tablosunda verilmiştir.

Final itibarıyla veri tabanı 32 tablo, 7 görünüm, 32 ENUM tipi, 45 yabancı anahtar, 99 dizin, 59 tetikleyici, 58 fonksiyon ve saklı yordam ile 64 RLS politikasından oluşmaktadır (0001–0016 migrasyonları). Uygulama https://adilmuayeneyonetim.com adresinde canlı Supabase veri tabanıyla yayındadır. Google ile giriş, onay bekleme ve yönetici onayı akışı canlı ortamda denenmiştir. Aynı uygulama, adrese `?demo=` eklenerek giriş yapmadan tarayıcı içindeki PostgreSQL ile de çalıştırılabilmektedir.

16–17 Aralık'ta gereksinimler iki bağımsız denetimle tek tek uygulamaya karşı sınanmıştır. Bulunan açıklar 0011 (bütünlük kuralları) ve 0012 (eksik sorgular ve tamamlamalar) migrasyonlarıyla kapatılmıştır. Bunlardan biri de çevrimdışı çalışmada aynı kontrolde ikinci düzenlemenin kaybolmasıydı. 17 Aralık'ta kalan eksikler de tamamlanmıştır: Word raporlarının uygulamaya doğrudan aktarımı (0013), reddedilen denemelerin kaydı, Türkçe sıralama ve kısaltma değişince adres anahtarlarının yenilenmesi (0014), her yordam, fonksiyon ve tetikleyicinin nerede kullanıldığını gösteren Veri tabanı nesneleri ekranı (0015) ve komşu dört ilin ilçeleri (0016). Sınıf sunumu için uydurma test verisi yükleyen ve tüm verileri sıfırlayan geçici araçlar da eklenmiştir; bunlar şirkete teslimden önce kaldırılacaktır. Son durumda 69 otomatik test ve 29 adımlık tarayıcı senaryosu hatasız geçmektedir.

Google ile giriş, e-posta gönderimi ve günlük zamanlanmış görev, Storage'a dosya yükleme ve 0013–0016 güncellemeleri canlı ortamda denenmiştir. Canlı ortamda henüz denenmeyenler de açıkça belirtilmiştir: şifreli yedekleme iş akışı, çok kullanıcılı eşzamanlılık ve büyük veri başarımı. Gereksinimlerin karşılanma durumu İkinci Bölüm'de, özdeğerlendirme Dokuzuncu Bölüm'de verilmiştir.

## 1.4 Raporun Düzeni

İkinci Bölüm'de birinci sunumdan sonra eklenen gereksinimler ve final gereksinimlerin karşılanma durumu verilmiştir. Üçüncü Bölüm'de veri yapısının son hâli yer almaktadır. Dördüncü ve Beşinci Bölüm'de sırasıyla karmaşık sorgular ile saklı yordam, tetikleyici ve hata ayıklama kullanımı anlatılmıştır. Altıncı Bölüm'de kullanıcı arayüzü ve devreye alma, Yedinci Bölüm'de diğer entegrasyonlar bulunmaktadır. Sekizinci Bölüm'de ekip üyelerinin görevleri ve adam-saat değerleri, Dokuzuncu Bölüm'de sonuç ve özdeğerlendirme verilmiştir. Her bölümün başındaki kutuda o bölümde önceki sürüme göre eklenen, çıkarılan ve değişen konular özetlenmiştir.
