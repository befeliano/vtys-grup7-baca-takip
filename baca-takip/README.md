# Baca Takip ve Kontrol Sistemi

Adil Muayene Kontrol ve Eğitim Hizmetleri için baca kontrol, rapor ve periyodik takip sistemi.
ESOGÜ · VTYS A Şubesi · Grup 7. Mimari: **Supabase (PostgreSQL + Auth + Storage) + HTML/CSS/JS (PWA)**, barındırma Hostinger (https://adilmuayeneyonetim.com).

## Hızlı başlangıç (demo)

Demo modu, gerçek PostgreSQL motorunu (PGlite) tarayıcıda çalıştırır; migrasyonlar, RLS ve yordamlar aynen uygulanır. Hesap gerekmez.

```bash
npm install
npm run build      # kütüphaneleri web/vendor altına, SQL dosyalarını web/demo-sql altına kopyalar
npm start          # http://localhost:5173
```

Giriş ekranında bir demo kullanıcısı seçin (yönetici, muayene mühendisi, onay mühendisi, büro, onay bekleyen).
`?demo=ayse.demir` ile doğrudan o kullanıcı olarak açılır. Sağ üstteki **Sıfırla** demo verisini yeniden kurar.

```bash
npm test           # 52 test: 27 veritabanı (iş kuralları, rol matrisi/RLS, kilitler, aktarım, çevrimdışı eşitleme),
                   #   20 adres ayrıştırma / sütun eşleme birim testi, 5 arşiv aktarımı (Word→Excel çıktısı, tesisat/ilçe kuralları)
npm run e2e        # tarayıcıda uçtan uca senaryo (npm start açıkken; Windows + Edge)
```

## Klasör yapısı

```
supabase/
  migrations/            0001 eklentiler+ENUM → 0010 depolama (sıralı çalıştırılır)
  seed.sql               demo verisi (üretimde çalıştırmayın)
  demo_taklit.sql        yalnız test/demo: auth şeması ve roller (gerçek Supabase'de zaten var)
  tests/                 PGlite ile iş kuralı testleri, adres ayrıştırma/eşleme birim testleri
  tests/veri/            word_aktarim_ornek.xlsx: Word dönüştürücü biçiminde UYDURMA verili örnek aktarım dosyası
  functions/eposta-gonder/  hatırlatma e-postası gönderen Edge Function (Brevo / Mailtrap)
web/                     yayımlanan klasör (Hostinger public_html içine bunun içeriği yüklenir)
  index.html, config.js, manifest.webmanifest, sw.js
  css/app.css
  js/main.js             açılış, oturum, kabuk, yönlendirme
  js/data/               client.js (gerçek/demo seçimi), demo.js (tarayıcıda PostgreSQL), api.js (hata çevirisi)
  js/lib/                ui.js, router.js, liste.js, ortak.js, offline.js (IndexedDB kuyruğu), xlsx-io.js (aktarım sütun eşleme), adres.js (adres ayrıştırıcı)
  js/pages/              her ekran bir dosya (giris, panel, binalar, kontrol_form, rapor_onizleme, aktarim, …)
tools/                   build-web.mjs, serve.mjs, db.mjs, e2e.mjs (29 adım), shot.mjs, cdp.mjs
tools/er/                şemadan E/R diyagramı üretici (node tools/er/sema.mjs && node tools/er/ciz.mjs → docs/er/)
tools/word_xlsx/         eski Word raporlarını aktarım Excel'ine çeviren Python aracı (Kıvanç; bkz. tools/word_xlsx/README.md)
tools/rapor/             rapor parçaları: şekiller, ekran görüntüleri, md → docx, Word birleştirme (rapor31.ps1)
docs/                    E/R diyagramları, rapor bölüm metinleri (md) ve görselleri
../.github/workflows/gunluk-yedek.yml, aylik-geri-yukleme.yml  günlük şifreli pg_dump yedeği (NFR-12) ve aylık geri yükleme denemesi (NFR-13).
                         Depo kökü bir üst klasördür (VTYS-Proje); GitHub Actions yalnız kökteki .github/workflows'u okur.
```

## Gerçek kurulum (Supabase)

1. **Supabase projesi** oluşturun. SQL Editor'de `supabase/migrations/0001…0010` dosyalarını sırayla çalıştırın
   (veya `supabase db push`). `seed.sql`'i çalıştırmayın.
2. **Google girişi:** Authentication → Providers → Google'ı açın (Google Cloud Console'da OAuth istemcisi oluşturup
   Client ID/Secret girin; yetkili yönlendirme adresi Supabase'in verdiği callback). Authentication → URL Configuration'a
   sitenizin adresini ekleyin. **Authentication → Providers → Email'i kapatın** (giriş yalnız Google ile; e-posta/parola ile
   hesap açılmasın).
3. **İlk yönetici:** uygulamaya Google ile bir kez girin (“onay bekleniyor” ekranı görünür), sonra SQL Editor'de:
   ```sql
   select sp_ilk_yonetici_ata('siz@gmail.com', 'Ad', 'Soyad', (select firma_id from firma limit 1));
   ```
   (önce `insert into firma (unvan, firma_turu) values ('Adil Muayene …','MUAYENE');`). Sonrası kullanıcılar uygulamadan onaylanır.
4. **`web/config.js`**: `supabaseUrl` ve `supabaseAnonKey` (anon anahtarı herkese açık olabilir; güvenlik RLS'tedir) girin.
5. **Yayın:** `web/` klasörünün içeriğini Hostinger public_html içine yükleyin (derleme komutu yok; önce yerelde `npm run build` çalıştırıp `web/vendor` dosyalarının
   depoya girdiğinden emin olun, `web/vendor/pglite` ve `web/demo-sql` üretimde gerekmez).
6. **E-posta:** `supabase functions deploy eposta-gonder`; `supabase secrets set EPOSTA_SAGLAYICI=brevo BREVO_API_KEY=… GONDEREN_EPOSTA=…`
   (test için `mailtrap` + `MAILTRAP_TOKEN`). Dashboard → Integrations → Cron ile günde bir çağırın.
7. **Yedek:** GitHub deposuna `SUPABASE_DB_URL` ve `YEDEK_PAROLASI` (uzun, rastgele parola; depo dışında da saklayın) gizli değişkenlerini ekleyin.
   Depo kökündeki `.github/workflows/gunluk-yedek.yml` her gün 01:30 UTC'de `pg_dump` alır, gpg AES256 ile şifreler ve
   30 gün saklar (tablo başına kayıt sayımı da şifreli olarak eklenir). Parola yoksa iş durur; `SUPABASE_DB_URL` yoksa geçici bir
   deneme veri tabanının yedeği alınır (test modu). `aylik-geri-yukleme.yml` her ayın 1'inde (ya da Actions → Run workflow) son
   başarılı yedeği indirir, çözer, boş bir PostgreSQL 17'ye geri yükler ve sayımları karşılaştırır; son yedek 48 saatten eskiyse hata verir.
   Elle açmak: `gpg --decrypt yedek-….dump.gpg > yedek.dump`.

## Roller

| Rol | Yapabildikleri |
|---|---|
| Yönetici | Kullanıcı onayı/rol, tanımlar, firma/personel, müşteri/bina/baca, günlük, bina birleştirme; kontrol ve raporu yalnız okur |
| Muayene mühendisi | Kontrol açar/doldurur, rapor taslağı üretir, revizyon açar |
| Onay mühendisi | Muayene mühendisinin yaptıkları + rapor onayı (hazırlayan kişi hariç, personelde “onay yetkisi” işaretli olmalı) |
| Büro | Müşteri, bina, baca; firma/personel ekleme; geçmiş rapor aktarımı; e-posta kayıtları |

Bu dağılım raporun Tablo 5.17'sindeki (VG-99) rol–erişim matrisiyle aynıdır.

Google ile ilk giren kişi `BEKLIYOR` olur; onaylanana kadar yalnız “onay bekleniyor” ekranını görür (RLS ile veri de dönmez).

## Veritabanı tasarım notları

* **31 tablo**, adlar `snake_case` (raporda camelCase gösterilen alanların karşılığı). Hiçbir tabloda `DELETE` yetkisi yoktur; kayıtlar `aktif_mi` / `IPTAL` ile kapatılır.
* **Onaylı kayıt değişmez:** onay anında tüm içerik `rapor.veri_goruntusu` (JSONB) olarak kopyalanır; kontrol ve ayrıntı satırları tetikleyicilerle kilitlenir. Düzeltme = revizyon (aynı numara, `revizyon_no+1`).
* **Sonuçlar elle girilmez:** çekiş hesabı genel sonucu yük satırlarından, sızdırmazlık sonucu ölçümden, kontrol sonucu madde cevaplarından türetilir.
* **Süreç sırası:** yeni bacada proje → montaj → sızdırmazlık (tetikleyici, `VT001`). Hata kodları `VT001…VT014`.
* **Tekrarlı bina:** adres kısaltmaları açılıp sadeleştirilir; `pg_trgm` benzerliği ≥ 0,85 ve rakamlar aynıysa aynı bina, 0,60–0,85 uyarı/elle eşleştirme. `no 5` ile `no 15` asla otomatik eşleşmez.
* **Dizin ve politika sayıları:** public şemada **96 dizin** (birincil anahtar ve unique kısıtların dizinleri dahil; `0003_dizinler.sql`'de açıkça tanımlı 41),
  **63 RLS politikası** public şemada + `0010_depolama.sql`'de `storage.objects` için 2.
* **Dizinler** `0003_dizinler.sql` içinde, her biri hangi sorguyu hızlandırdığıyla birlikte: trigram GIN (bulanık arama), yabancı anahtar dizinleri, kısmi benzersiz dizinler (tek geçerli rapor, tek açık kontrol, tek açık revizyon).
* **Çevrimdışı:** `istemci_kimligi` (uuid) tekrar gönderimde kopya oluşmasını, `surum` sütunu aynı kaydın iki yerde ezilmesini önler (`VT013` / “çakışma” ekranı).

## Bilinen sınırlar

* Şemalar, raporun 31 tablolu tasarımından türetildi; ayrı bir SQL dosyanız varsa karşılaştırıp birleştirin.
* Gerçek Supabase projesine (Google OAuth, Storage yükleme, Edge Function, Cron) bağlanıp denenmedi; aynı SQL PGlite'ta test edildi ve istemci kodu demo adaptörüyle koşturuldu. İlk kurulumda adım adım doğrulayın.
* Başlangıçta yalnız Eskişehir ilçeleri tanımlı; başka ilçeler Tanımlar → İlçeler'den eklenir. Arşiv aktarımı yeni ilçe açmaz: ilde tanımlı olmayan ilçe adı (çoğu zaman yazım hatası) satırı “hatalı” yapar. Kontrol listesinin 20 maddesi firmanın Word periyodik raporundan alındı (19 montaj uygunluk maddesi + sızdırmazlık testi); varsayılan standartlar raporun Tablo 2.1'ine göredir (ör. periyodik: TS EN 13384-1+A1, TS EN 13384-2+A1, TS EN 15287-1+A1, TS EN 15287-2, TS 7363).
* **Word raporlarının aktarımı:** `tools/word_xlsx` çıktısı (`cikti/aktarim.xlsx`) Geçmiş rapor aktarımı ekranına doğrudan yüklenir. Tek “Adres” sütunu mahalle / cadde-sokak / dış-iç kapı no / ilçe-il olarak ayrıştırılır; ayrıştırılamayan (mahallesiz ya da birden fazla “NO:” içeren) adres satırı aktarılmaz, nedeniyle “hatalı” listesine düşer.
  Baca seçimi tesisat no'ya göredir: aynı tesisat no'lu baca → o; yoksa binadaki tesisat no'su boş tek baca (tesisat no doldurulur); yoksa yeni baca.
  Tesisat no'suz satır, binada birden fazla aktif baca varsa “hatalı” olur.
* **Periyodik kontrolde çekiş hesabı zorunludur** (FR-29, VG-61: periyodik kontrol sahadan alınan verilerle çekiş simülasyonuna dayanır);
  girilmeden rapor üretilmez (`VT011`). Arşivden aktarılan eski raporlar bu kuraldan muaftır.
* Rapor PDF'i tarayıcının “Yazdır → PDF olarak kaydet” özelliğiyle alınır (kurumsal antetli şablon sonradan eklenebilir).
* Çevrimdışı çalışma, formun bağlantı varken açılmış olmasını gerektirir; çevrimdışıyken yeni veri çekilemez.
