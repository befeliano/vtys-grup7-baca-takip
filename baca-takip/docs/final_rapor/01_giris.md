# 1. Giriş

```degisiklik
* Bu rapor, v3.1'in (04.12.2026) yerini alan final raporudur (v4.0); dersin final yönergesindeki dokuz bölümlük yapı kullanılmıştır. Her bölümün başındaki kutu o bölümde eklenen, çıkarılan ve değişen konuları özetler.
* Eklenen: canlı yayın (adilmuayeneyonetim.com, Supabase), kapsam denetimi ve düzeltmeler (0011–0016), sürüm kontrol tablosu, özdeğerlendirme. Çıkarılan: v3.1'deki plan ve takvim tabloları (gerçekleşen çalışmalar olarak Sekizinci ve Dokuzuncu Bölüm'e taşındı).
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
| Demo ve test veri tabanı | PGlite (tarayıcıda ve Node.js'te çalışan PostgreSQL 18.6) | Giriş gerektirmeyen demo modu, 69 otomatik test |
| Eklentiler | pg_trgm, unaccent | Benzer adres bulma (trigram benzerliği), Türkçe karakter sadeleştirme |
| Kimlik doğrulama | Supabase Auth, Google OAuth | Parolasız Google ile giriş, yönetici onayı |
| Ön yüz | HTML, CSS, JavaScript (çerçevesiz), PWA, IndexedDB | 23 ekran, çevrimdışı taslak ve otomatik eşitleme |
| Sunucu işlevleri | Supabase Edge Functions (Deno), pg_cron | Hatırlatma e-postası gönderimi ve günlük zamanlama |
| Dosya ve rapor | Supabase Storage, SheetJS, QR kod üreteci | Ek dosyalar, XLSX/CSV, JSON/XML dışa aktarım, QR'lı A4 rapor |
| Yayın | Hostinger (adilmuayeneyonetim.com), GitHub | Web yayını, sürüm denetimi, yedekleme iş akışları |
| Entegrasyon araçları | Python (python-docx, openpyxl) | Eski Word raporlarını aktarım Excel'ine dönüştürme |

## 1.3 Yapılan Çalışmalar ve Gelinen Nokta

Proje Ekim'de gereksinim analiziyle (v1), Kasım'da birinci sunumla (v2), Kasım–Aralık'ta veri tabanı ve uygulamayla (v3.1), Aralık'ta canlıya alma ve finalle (v4.0) ilerlemiştir (sürüm kontrol tablosu).

Final itibarıyla veri tabanı 32 tablo, 7 görünüm, 32 ENUM tipi, 45 yabancı anahtar, 99 dizin, 59 tetikleyici, 58 fonksiyon ve saklı yordam ile 64 RLS politikasından oluşmaktadır (0001–0016 migrasyonları). Uygulama https://adilmuayeneyonetim.com adresinde canlı Supabase veri tabanıyla yayındadır. Google ile giriş ve yönetici onayı, e-posta hatırlatması, dosya yükleme ve 0013–0016 güncellemeleri canlıda denenmiş; yedekleme, eşzamanlılık ve büyük veri başarımı henüz denenmemiştir (Dokuzuncu Bölüm). Aynı uygulama, adrese `?demo=` eklenerek giriş yapmadan tarayıcı içindeki PostgreSQL ile de çalıştırılabilmektedir.

16–17 Aralık'ta gereksinimler tek tek uygulamaya karşı denetlenmiş, bulunan açıklar 0011–0016 migrasyonlarıyla kapatılmıştır. 69 otomatik test ve 29 adımlık tarayıcı senaryosu hatasız geçmektedir.
