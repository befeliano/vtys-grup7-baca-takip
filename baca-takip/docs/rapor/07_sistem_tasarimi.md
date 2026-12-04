# 7. Sistem Tasarımı

Bu bölümde sistemin mimarisi, bileşenleri ve bileşenlerin sorumlulukları verilmektedir. İş kurallarının hangi katmanda uygulandığı, kimlik doğrulama ve yetkilendirme akışı, kontrol ve raporun yaşam döngüsü, çevrimdışı çalışma ve sistemin çalıştığı ortamlar ayrı alt başlıklarda açıklanmıştır. Veri tabanının kendisi Altıncı Bölüm'de, geliştirilen nesneler Sekizinci Bölüm'de ayrıntılı olarak verilmiştir.

## 7.1 Mimari Genel Bakış

Sistem üç katmandan oluşur (Şekil 7.1):

1. **İstemci (PWA):** Tarayıcıda ve telefonda çalışan, kurulum gerektirmeyen web uygulamasıdır. HTML, CSS ve JavaScript modülleriyle yazılmıştır. Paketleme veya derleme yapılmaz; `npm run build` yalnızca kullanılan kütüphaneleri `web/vendor` klasörüne kopyalar.
2. **Supabase arka ucu:** PostgreSQL 17 veri tabanı, kimlik doğrulama (Supabase Auth), otomatik REST arayüzü (PostgREST), dosya deposu (Storage) ve sunucu fonksiyonundan (Edge Function) oluşur.
3. **Dış servisler ve işletim:** Statik dosyaların yayımı (Cloudflare Pages), e-posta gönderimi (Brevo; test için Mailtrap) ve günlük şifreli yedek (GitHub Actions).

İstemci veri tabanına doğrudan bağlanmaz. Her istek, oturumdaki JWT ile PostgREST'e gider. PostgREST isteği, JWT'deki kullanıcıya karşılık gelen veri tabanı rolüyle (`anon` veya `authenticated`) çalıştırır; satır düzeyi güvenlik (RLS) kuralları bu rol ve kullanıcının onay durumuna göre uygulanır.

> Şekil 7.1 Sistem mimarisi ve bileşenler arası veri akışı  (docs/rapor/sekil_mimari.png)

## 7.2 Bileşenler ve Sorumlulukları

Tablo: Bileşenler ve Sorumlulukları

| Bileşen | Teknoloji | Sorumluluk |
|---|---|---|
| Arayüz | HTML, CSS, JavaScript (ES modülleri) | 22 ekran; role göre menü; form doğrulama; rapor önizleme ve yazdırma |
| Veri erişim katmanı | supabase-js 2 | Oturum yönetimi, tablo/görünüm okuma-yazma, yordam (RPC) çağrısı, hata kodu çevirisi |
| Çevrimdışı katman | Service Worker, IndexedDB | Uygulama kabuğunu önbelleğe alma; bağlantı yokken kaydedilen kontrolleri kuyrukta tutma ve sonra eşitleme |
| Kimlik doğrulama | Supabase Auth, Google OAuth 2.0 | Google ile giriş; JWT üretimi; ilk girişte kullanıcı kaydının "onay bekliyor" durumunda açılması |
| Veri tabanı | PostgreSQL 17 | Veri, bütünlük kısıtları, iş kuralları (tetikleyici, yordam), yetkilendirme (RLS), işlem günlüğü |
| Dosya deposu | Supabase Storage | Hesap dökümü, fotoğraf, imzalı rapor gibi ek dosyalar (en çok 20 MB) |
| Bildirim | Edge Function + Cron, Brevo | Periyodik kontrol hatırlatmalarını kuyruğa alma ve gönderme |
| Yayın | Cloudflare Pages | `web/` klasörünü HTTPS üzerinden sunma |
| Yedek | GitHub Actions, gpg | Her gün `pg_dump` alıp AES-256 ile şifreleyerek 30 gün saklama; aylık geri yükleme denemesi |

## 7.3 İş Kurallarının Yeri

Tasarımın temel kararı, iş kurallarının **veri tabanında** tutulmasıdır. Örneğin süreç sırası, onaylı kaydın değiştirilememesi, sonucun ölçümden türetilmesi ve hazırlayan kişinin kendi raporunu onaylayamaması tetikleyici, kısıt ve saklı yordamlarla sağlanır. Bu kararın gerekçeleri:

* **Tek doğruluk kaynağı:** Aynı kural hem arayüzde hem sunucuda ayrı ayrı yazılmaz; arayüz yalnızca kullanıcıya erken uyarı verir.
* **Atlatılamazlık:** Arayüz atlanıp REST arayüzüne doğrudan istek gönderilse bile kural veri tabanında çalışır.
* **Ders kapsamı:** Kısıt, tetikleyici, saklı yordam, görünüm, dizin ve hata yönetimi veri tabanı katmanında somut olarak gösterilir.

Veri değiştiren yordamlar `SECURITY DEFINER` olarak tanımlıdır ve ilk satırda `fn_yetki_zorunlu(...)` ile çağıranın onaylı ve yetkili olduğunu denetler. Kurala aykırı durumda `RAISE EXCEPTION ... USING ERRCODE = 'VT0xx'` ile anlamlı bir hata kodu döner; arayüz bu kodu kullanıcıya Türkçe mesaj olarak gösterir (bkz. Bölüm 9.5).

## 7.4 Kimlik Doğrulama ve Yetkilendirme Akışı

1. Kullanıcı "Google ile giriş yap" düğmesine basar; Supabase Auth Google OAuth akışını yürütür ve bir JWT döndürür.
2. İlk girişte `auth.users` tablosuna eklenen satır, `tg_auth_yeni_kullanici` tetikleyicisiyle `kullanici` tablosuna **BEKLIYOR** durumunda kopyalanır.
3. Uygulama açılışta `sp_giris()` yordamını çağırır. Durum AKTIF değilse "onay bekleniyor" ekranı gösterilir. Bu kullanıcı için RLS kuralları zaten hiçbir veri döndürmez.
4. Yönetici, Kullanıcılar ekranında kişiyi bir personel kaydıyla eşleştirip rol verir (`sp_kullanici_onayla`).
5. Sonraki her istekte RLS kuralları `fn_aktif_mi()` ve `fn_rol_var(...)` yardımcılarıyla kullanıcının durumunu ve rolünü denetler.
6. Rapor doğrulama sayfası oturumsuz çalışır: `anon` rolü yalnızca `fn_rapor_dogrula` fonksiyonunu çalıştırabilir; bu fonksiyon kişisel veri ve açık adres döndürmez.

Tablo: Rollerin Veri Erişimi

| Rol | Okuma | Yazma |
|---|---|---|
| Yönetici | Tümü (işlem günlüğü dahil) | Kullanıcı onayı ve rolleri, tanımlar, firma ve personel, müşteri/bina/baca, bina birleştirme. Kontrol ve rapor verisini yalnız okur |
| Muayene mühendisi | Tümü; işlem günlüğü, kullanıcı hesapları, aktarım ve e-posta kayıtları hariç (kendi kullanıcı kaydı okunur) | Müşteri, bina, baca; kontrol ve ayrıntıları (yalnız açık kontrol); rapor taslağı; revizyon |
| Onay mühendisi | Tümü; işlem günlüğü, kullanıcı hesapları, aktarım ve e-posta kayıtları hariç (kendi kullanıcı kaydı okunur) | Muayene mühendisinin yapabildikleri + rapor onayı (hazırlayan kişi hariç) |
| Büro personeli | Tümü; işlem günlüğü ve kullanıcı hesapları hariç (kendi kullanıcı kaydı okunur) | Müşteri, bina, baca; firma ve personel ekleme; geçmiş rapor aktarımı |
| anon (oturumsuz) | Yok | Yalnızca rapor doğrulama fonksiyonu |

Bu dağılım Bölüm 5'teki rol–erişim tablosunun (VG-99) aynısıdır ve veri tabanında hem RLS politikalarıyla hem de yordamların ilk satırındaki `fn_yetki_zorunlu(...)` denetimiyle uygulanır. Hiçbir rolün `DELETE` yetkisi yoktur. Kayıtlar `aktif_mi`, `IPTAL` veya `GECERSIZ` durumlarıyla kapatılır.

## 7.5 Kontrol ve Rapor Yaşam Döngüsü

Şekil 7.2'nin üst bölümü yeni bir bacanın geçmesi gereken süreç sırasını, alt bölümü bir kontrolün ve raporunun aldığı durumları gösterir.

Yeni bir bacada sıra proje kontrolü → montaj kontrolü → sızdırmazlık testidir. Her adım, bir önceki adımın onaylı ve "uygun" sonuçlu kontrolüne zincir bağıyla (`onceki_kontrol_id`) bağlanır. Sızdırmazlık raporu "uygun" olarak onaylandığında baca MEVCUT statüsüne geçer; bundan sonra bacada yalnızca periyodik kontrol açılabilir (FR-22 – FR-25).

Bir kontrol ACIK durumda açılır ve bu durumdayken muayene ve onay mühendisleri tarafından düzenlenebilir. Rapor taslağı üretildiğinde rapor TASLAK durumundadır; onaylanınca rapor ONAYLANDI, kontrol TAMAMLANDI olur ve ikisi de kilitlenir. Düzeltme gerektiğinde revizyon açılır: kontrol ve ayrıntıları kopyalanır, aynı numaranın bir sonraki revizyonu hazırlanır ve bu revizyon onaylandığında önceki sürüm GECERSIZ olur. Açık bir kontrol gerekçe yazılarak IPTAL edilebilir. Geçişlerin hangi yordamla, kim tarafından yapıldığı ve veri tabanının neyi denetlediği Tablo 7.3'te verilmiştir.

> Şekil 7.2 Yeni baca süreci ve kontrol–rapor durum geçişleri  (docs/rapor/sekil_yasam.png)

Tablo: Kontrol ve Rapor Durum Geçişleri

| Geçiş | Yordam | Kim yapabilir | Veri tabanının denetledikleri |
|---|---|---|---|
| Kontrol açma / kaydetme | `sp_kontrol_kaydet` | Muayene ve onay mühendisi | Süreç sırası (VT001), tarih (VT002), tür–ayrıntı uyumu (VT008), kalibrasyon (VT007) |
| Rapor taslağı | `sp_rapor_olustur` | Muayene ve onay mühendisi | Eksik veri (VT011), "uygun değil" için açıklama (VT003); rapor numarası üretimi |
| Onay | `sp_raporu_onayla` | Onay mühendisi (hazırlayan dışında) | Onay yetkisi ve ikinci göz ilkesi (VT006); sonucun yeniden hesaplanması; değişmez kopya |
| Revizyon | `sp_revizyon_ac` | Muayene ve onay mühendisi | Yalnızca onaylı rapora ve tek açık revizyon (VT012) |
| İptal | `sp_kontrol_iptal` | Muayene ve onay mühendisi | Yalnızca açık kontrol; gerekçe zorunlu |

Onaylanan raporun bütün içeriği (bina, baca, cihazlar, hatlar, ölçümler, madde sonuçları, standartlar, notlar, kişiler) onay anında `rapor.veri_goruntusu` sütununa JSONB olarak kopyalanır. Sonradan bir tanım (örneğin bir kontrol maddesinin metni) değişse bile eski rapor aynı kalır.

## 7.6 Çevrimdışı Çalışma ve Eşzamanlılık

Saha çalışmasında bağlantı kopabileceği için kontrol formu çevrimdışı kaydedilebilir:

1. Bağlantı yokken "Kaydet" denildiğinde form verisi, tekil bir **istemci kimliği** (uuid) ve kaydın okunduğu andaki **sürüm** numarasıyla birlikte IndexedDB kuyruğuna yazılır.
2. Bağlantı geri geldiğinde kuyruk sırayla `sp_taslak_esitle` yordamına gönderilir. Her gönderim `esitleme_kaydi` tablosuna yazılır.
3. Aynı istemci kimliği ikinci kez gelirse yordam yeni kayıt açmaz; önceki sonucu döndürür. Böylece bağlantı kesilip yeniden denendiğinde kopya kontrol oluşmaz.
4. Kayıt bu arada başka biri tarafından değiştirilmişse (sunucudaki sürüm farklıysa) üzerine yazılmaz; sonuç "çakışma" olarak döner ve taslak "Çevrimdışı taslaklar" ekranında kullanıcıya bırakılır.

## 7.7 Ortamlar ve Proje Yapısı

Aynı SQL migrasyon dosyaları üç ortamda çalıştırılır:

Tablo: Ortamlar

| Ortam | Veri tabanı | Amaç |
|---|---|---|
| Test | PGlite 0.5 (Node.js içinde; PostgreSQL 18 motoru, migrasyonlar 17 ile uyumlu sözdiziminde) | 49 otomatik test (`npm test`) |
| Demo | PGlite 0.5 (tarayıcı içinde, IndexedDB'de kalıcı; PostgreSQL 18 motoru) | Hesap gerekmeden tam uygulama; sunum ve uçtan uca test (`npm run e2e`) |
| Üretim | Supabase PostgreSQL 17 (kurulum final öncesi) | Gerçek kullanım; Google girişi, Storage, e-posta, yedek |

```
baca-takip/
  supabase/migrations/   0001 eklentiler + ENUM … 0010 depolama (sıralı)
  supabase/tests/        iş kuralı testleri
  supabase/functions/    eposta-gonder (Edge Function)
  web/                   yayımlanan uygulama (index.html, css/, js/, sw.js)
  web/js/data/           Supabase / demo istemcisi, hata çevirisi
  web/js/lib/            arayüz bileşenleri, çevrimdışı kuyruk, XLSX/CSV
  web/js/pages/          her ekran ayrı modül
  tools/                 kütüphane kopyalama, yerel sunucu, uçtan uca test, E/R üretici
  tools/word_xlsx/       Word → Excel dönüştürücü (Python)
  docs/er/               şemadan otomatik üretilen E/R diyagramları
```
