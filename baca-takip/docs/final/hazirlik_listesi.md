# Final Hazırlık Listesi ve Muhtemel Jüri Soruları

Grup 7 · Baca Takip ve Kontrol Sistemi · İlk sürüm 4 Aralık 2026 · **Güncelleme 17 Aralık 2026**

Takvim: **final raporu (`grp_A_7_ReportFinal.pdf`), kod arşivi (`grp_A_7_codes.zip`) ve video
(`grp_A_7_SunumVideoFinal.mp4`) 26 Aralık 23.00**, **uygulama sunumu 28 Aralık 2026** (21 Aralık'ta isteğe bağlı ön gösterim; sunum en çok 10 dk).

Sunum biçimi (hocanın kuralı): sınıfta PowerPoint yok, doğrudan ürün gösterilir → `sinif_demosu.md`. Video ayrıdır,
sunum ağırlıklıdır → `video_senaryosu.md`. Eski `demo_senaryosu.md` ve `sunum_taslagi.md` 4 Aralık durumunu
(Cloudflare planı, canlı ortam yok, 53 tetikleyici, 49 test) anlatır. Yalnız arşiv olarak kalır, sınıfta kullanılmaz.

Sorumlular öneridir; ekip toplantısında kesinleştirin.

---

## 0. Durum (17.12.2026, kaynak: `docs/final_rapor/00_bilgiler.md`)

| Konu | Durum |
|---|---|
| Supabase projesi (PostgreSQL 17, Avrupa), 0001–0010 kurulumu | Yapıldı (canlı) |
| Alan adı + Hostinger yayını (https://adilmuayeneyonetim.com, `.htaccess`) | Yapıldı (canlı) |
| Google ile giriş → "Onay bekleniyor" → `sp_ilk_yonetici_ata` → panel | Canlıda doğrulandı |
| Anonim rapor doğrulama (`fn_rapor_dogrula`), anonim kullanıcının tablo okuyamaması | Canlıda doğrulandı |
| 17.12 canlı veritabanı yaması (`supabase/guncellemeler/2026-12-17_canli_guncelleme.sql`: 0011 + 0012 + 16–17.12 düzeltmeleri) | SQL Editor'de çalıştırıldı (17.12). **Katalog sayılarıyla doğrulanması gerekiyor → H-02** |
| Güncel `web/` dosyalarının Hostinger'a yüklenmesi | **Kontrol edilecek → H-01** |
| `npm test` 52/52, `npm run e2e` 29/29 (PGlite / Edge) | Yapıldı (17.12) |
| Brevo ile gerçek e-posta, günlük zamanlama (`guncellemeler/eposta_zamanlama.sql`) | Canlıda çalışıyor (17.12.2026) |
| Storage'a dosya yükleme | Canlıda denendi (17.12.2026); imzalı PDF bağlama canlıda denenmedi |
| Word (.docx) doğrudan aktarım | Otomatik testli, **canlıda denenmedi** |
| GitHub Actions yedek / geri yükleme | Hazır, sırlar tanımlanmadı, **denenmedi**. Set: `gunluk-yedek.yml` + `aylik-geri-yukleme.yml` (eski `yedek.yml` silindi). |
| Çok kullanıcılı eşzamanlılık, büyük veri başarımı (canlıda), Chrome/Safari | Denenmedi (başarım yalnız PGlite'ta ölçüldü) |
| SMS/GSM | Yok (kapsam dışı; ücretli) |

---

## 1. Sunum öncesi yapılacaklar

### 1.1 Canlı ortam (en geç 19 Aralık)

| # | Yapılacak | Sorumlu | Bitti mi? |
|---|---|---|---|
| H-01 | **Web dosyaları canlıda mı?** Yerelde `npm install && npm run build` → `web/` klasörünün tamamı (`.htaccess`, `vendor/`, `demo-sql/` dahil) zip'lenip Hostinger Dosya Yöneticisi'nde `public_html`'e açılır. Kontrol: siteyi açınca İstatistikler'de "Tamamlanmamış yeni baca süreçleri" ve "Olası mükerrer" bölümleri görünüyor mu; `sw.js` içindeki `SURUM` (şu an `baca-takip-v9`) tarayıcıda yükleniyor mu (F12 → Application → Service Workers). Eski sürüm görünüyorsa Ctrl+Shift+R. `?demo=selim.aydin` ile demo modunun açıldığı da denenir (demo SQL dosyaları `.txt` olarak yayımlanıyor, `.htaccess` notu). | Kıvanç (yükleme) + Burak (kontrol) | ☐ |
| H-02 | **Canlı yamanın tam uygulandığını doğrula:** `sinif_demosu.md` §6 **SQL 1** canlıda çalıştırılır. Beklenen `32 / 7 / 59 / 25 / 58 / 21 / 64 / 99` (tablo / görünüm / tetikleyici / tetikleyici fonksiyonu / fonksiyon-yordam / `sp_` / politika / dizin). Fark varsa hangi nesnenin eksik olduğu bulunur. Yama tek işlemdir: hata verdiyse hiçbir şey uygulanmamıştır, yeniden çalıştırılır. Ayrıca `select fn_olasi_mukerrer(5);` ve `select * from fn_tamamlanmamis_yeni_baca();` hatasız dönmeli (0012'den gelir). | Eren | ☐ |
| H-03 | **Google test kullanıcıları:** Google Cloud Console → OAuth consent screen. "Testing" modundaysa dört ekip hesabı **ve sınıfta 2. adımda kullanılacak, daha önce siteye hiç girmemiş 5. hesap** (provada kullanılacak bir 6. hesap da) "Test users" listesine eklenir. Bu hesaplar listede değilse Google girişi "erişim engellendi" der. Yayın moduna alma kararı (raporda "gelecek çalışma") ayrı. Supabase → Authentication → URL Configuration'da site adresi `https://adilmuayeneyonetim.com` olmalı. | Kıvanç | ☐ |
| H-04 | **Roller:** Mustafa yönetici; Burak muayene mühendisi (personelde onay yetkisi **yok**); Eren onay mühendisi (onay yetkisi **var**); Kıvanç büro. Kullanıcılar ekranından kontrol edilir. 5. hesap için **personel kaydı önceden açılır** (Firma ve personel), kullanıcıya bağlanmaz. Onaylarken bu kayıt seçilecek. | Mustafa | ☐ |
| H-05 | **Canlı demo verisi** (gerçek müşteri verisi YOK, KVKK; `seed.sql` canlıda **çalıştırılmaz**: `auth.users`'a sahte kullanıcı ekler). Arayüzden uydurma verilerle girilir: (a) Odunpazarı / Büyükdere Mah. / Atatürk Cad. No 45 binası; (b) statüsü **Yeni** bir baca; (c) **Burak'ın** açtığı açık bir periyodik kontrol (çekiş hesabı girilmemiş); (d) çevrimdışı adımı için ikinci bir açık kontrol; (e) **Eren'in kendi yaptığı** bir kontrolden üretilmiş **taslak rapor** (ikinci göz uyarısı için); (f) birkaç onaylı rapor, en az birinde U.D. madde (istatistik ve günlük dolu görünsün); (g) mümkünse proje ve montajı onaylı bir yeni baca (süreç zincirini göstermek için). Muayene tarihleri bugün veya geçmiş olmalı (gelecek tarih VT002). | Mustafa + Eren + Burak | ☐ |
| H-06 | **Aktarım dosyası:** `supabase/tests/veri/word_aktarim_ornek.xlsx` canlıda **sunumdan önce yüklenmez** (sınıfta bir kez yüklenecek; ikinci yüklemede eski numaralı satırlar "zaten kayıtlı" hatasına düşer). Prova demo modunda (`?demo=can.kaya`) yapılır. Canlıda yalnız bir kez sınıfta yüklenecek. Provada canlıya yüklendiyse sınıfta "aynı dosyayı tekrar yüklüyorum, numaralar zaten kayıtlı olduğu için satırlar hatalı düşüyor" denir, ya da demo modu kullanılır. | Kıvanç | ☐ |
| H-07 | **Çevrimdışı akış canlıda bir kez denenir:** F12 → Network → Offline → kontrolde Kaydet → "Bağlantı yok…" → Online → "Çevrimdışı taslaklar" rozeti 0. Ardından SQL Editor'de `select sonuc, mesaj, sunucu_zamani from esitleme_kaydi order by esitleme_id desc limit 3;` ile kayıt görülür. Denenmezse sınıfta "canlıda ilk kez" denir. | Burak | ☐ |
| H-08 | **QR:** onaylı bir raporun QR'ı telefonla okutulur, `https://adilmuayeneyonetim.com/#/dogrula/<kod>` açılmalı (`web/config.js` → `dogrulamaTabanUrl`). | Kıvanç | ☐ |
| H-09 | **SQL Editor'de rol taklidi:** `sinif_demosu.md` §6 SQL 4 (`set local role authenticated` + `request.jwt.claim.sub` / `request.jwt.claims`) canlıda denenir. VT001 dönmeli. `UPDATE 0` dönüyorsa taklit çalışmıyordur: SQL Editor'ün üstündeki rol seçiciyle (authenticated + kullanıcı) denenir. O da olmazsa sınıfta SQL 4 atlanır, kural `npm test`'teki "Bütünlük (0011)" testiyle gösterilir. SQL 3 ve SQL 5 taklit gerektirmez. | Eren | ☐ |
| H-10 | **Yedek iş akışı:** karar verildi (Kıvanç'ın seti). Sırlar (`SUPABASE_DB_URL`, `YEDEK_PAROLASI`) girilmeyecekse raporda ve sunumda "hazır, çalıştırılmadı" denir. | Kıvanç + Mustafa | ☐ |

### 1.2 Belge ve teslim (26 Aralık 23.00)

| # | Yapılacak | Sorumlu | Bitti mi? |
|---|---|---|---|
| H-11 | E/R şekillerini yeniden üret (`node tools/er/sema.mjs && node tools/er/ciz.mjs`). 0012'deki `kullanici.ad_soyad` şekle girsin. `sekil_mimari.png`'de Cloudflare yazıyorsa Hostinger olarak düzelt. | Eren | ☐ |
| H-12 | `npm test` (52) ve `npm run e2e` (29) son kez koşturulur. Sayı değişirse rapor, video ve `00_bilgiler.md` birlikte güncellenir. | Burak | ☐ |
| H-13 | Video: `video_senaryosu.md`'ye göre kayıt, birleştirme, sıkıştırma (≤ 20 MB, ≤ 10 dk), son izleme. | Kıvanç (kayıt) + herkes kendi sahnesi | ☐ |
| H-14 | Kod arşivi `grp_A_7_codes.zip`: `node_modules/` yok. `web/config.js`'te yalnız anon anahtar. Service role anahtarı, Brevo/Mailtrap anahtarı, DB URL, yedek parolası hiçbir dosyada yok (`grep -ri "service_role\|BREVO_API_KEY=\|postgresql://"` ile kontrol). `tools/word_xlsx/girdi` ve `cikti` arşive girmez. Gerçek müşteri belgeleri (`RPR*.docx`, e-imzalı PDF) arşive girmez. | Mustafa (koordine) + Kıvanç (kontrol) | ☐ |

### 1.3 Prova

| # | Yapılacak | Sorumlu | Tarih | Bitti mi? |
|---|---|---|---|---|
| H-15 | **Prova 1** (kronometreyle, `sinif_demosu.md` adım 1–12, canlı). Süreyi aşan adım işaretlenir. B planına geçiş (adrese `?demo=` ekleme) bir kez denenir. | Tüm ekip | 19 Ara | ☐ |
| H-16 | **Prova 2** (§3'teki sorular birbirine sorulur; özellikle hocanın başlıkları: karmaşık sorgu örneği, hata ayıklama, entegrasyonların canlı durumu). | Tüm ekip | 20 veya 27 Ara | ☐ |
| H-17 | Prova sonrası canlı veri yeniden hazırlanır: provada onaylanan rapor ve açılan revizyon geri alınamaz (DELETE yok). Sınıf için **yeni** açık periyodik kontrol ve yeni taslak (H-05 c, d, e) açılır. Provada kullanılan Google test hesabı artık "bekliyor" değildir, sınıfta başka hesap kullanılır (H-03). | Mustafa + Burak + Eren | Sunumdan önceki gün | ☐ |

### 1.4 Sunum günü

**Bir gün önce / sabah**

- [ ] **Supabase projesini uyandır:** ücretsiz plan bir süre kullanılmayınca projeyi duraklatır. Supabase panelinde
  proje "Paused" ise **Restore** (birkaç dakika sürer). Ardından SQL Editor'de SQL 1 çalıştırılır ve site bir kez
  açılıp giriş yapılır. Sunumdan birkaç gün önce de bir kez giriş yapılarak duraklama önlenir.
- [ ] Sitenin açıldığı ve sürümün güncel olduğu kontrol edilir (H-01). Gerekirse Ctrl+Shift+R.
- [ ] Hazırlanan verinin yerinde olduğu kontrol edilir (H-05 listesi): açık periyodik kontrol, Eren'in taslağı,
  Yeni baca, No 45 binası, 5. Google hesabı ve ona ait personel kaydı.
- [ ] Yerel B planı makinede hazır: `cd baca-takip && npm install && npm run build && npm start` →
  `http://localhost:5173/?demo=selim.aydin` açılıyor mu? (İnternetsiz çalışır; PGlite ilk açılışta birkaç saniye
  WASM yükler.) Demo modunda B planı için aynı durumlar hazırlanır (Ayşe'nin kendi taslağı vb.). Sonra **Sıfırla'ya
  basılmaz.**
- [ ] Şarj, HDMI / USB-C dönüştürücü, telefon (QR okutma ve gerekirse internet paylaşımı).

**30 dakika önce**

- [ ] Edge'de sekmeler: yönetici (Mustafa), muayene mühendisi (Burak), onay mühendisi (Eren), büro (Kıvanç), her biri
  ayrı profilde girişli. InPrivate pencere (5. hesap ve anonim QR). Supabase SQL Editor'de SQL 1–6 ayrı sekmelerde
  hazır (API Keys / Connection string / Secrets sayfaları kapalı). Yerel `npm start` arka planda açık.
- [ ] `word_aktarim_ornek.xlsx` masaüstünde, dosya seçicide kolay bulunur yerde.
- [ ] Yakınlaştırma %125–150 (arka sıradan okunabilsin); bildirimler kapalı.

### 1.5 Yedek plan (sırasıyla)

1. **Canlı site açık ama Google girişi sorunlu:** zaten girişli sekmelerle devam edilir. 2. adım demo modunda
   gösterilir (`?demo=selim.aydin` → Kullanıcı değiştir → onay bekleyen kullanıcı).
2. **Canlı site / Supabase yanıt vermiyor:** aynı adrese `?demo=selim.aydin` eklenir. Tarayıcı içi PostgreSQL, aynı
   migrasyonlar; sarı DEMO şeridi görünür ve bunu söyleriz.
3. **İnternet yok:** yerel `npm start` → `http://localhost:5173/?demo=…` (roller: `selim.aydin` yönetici,
   `mehmet.yilmaz` muayene mühendisi, `ayse.demir` onay mühendisi, `can.kaya` büro). SQL gösterimi yerine terminalde
   `npm test` (VT kodlarıyla geçen test adları) çalıştırılır.
4. **Her şey başarısız:** `docs/rapor/ekran_*.png` ekran görüntüleri sırayla gösterilir: giris, bekliyor,
   kullanicilar, benzer_bina, kontrol_listesi, cekis_hesabi, rapor_taslak, rapor_onayli, dogrulama, aktarim,
   istatistik, gunluk.

### 1.6 Gizli bilgi kuralları

- Supabase sırları: `EPOSTA_SAGLAYICI`, `BREVO_API_KEY`, `GONDEREN_EPOSTA`, `GONDEREN_AD`, `MAILTRAP_TOKEN`. GitHub
  sırları: `SUPABASE_DB_URL`, `YEDEK_PAROLASI`. Değerler yalnız ilgili panellere girilir; belgeye, videoya, ekran
  görüntüsüne, sohbete yazılmaz.
- Sunumda ve videoda Supabase'in **API Keys**, **Database → Connection string**, **Edge Functions → Secrets**
  sayfaları açılmaz. `eposta_zamanlama.sql`'deki `<ANAHTAR>` yer tutucusu doldurulmuş hâliyle ekranda gösterilmez.
- Kayıtta ve sınıfta ekip üyelerinin kişisel e-posta adresleri mümkünse görünmez (Kullanıcılar ekranı hızlı geçilir,
  videoda bulanıklaştırılır).

---

## 2. Sorumluluk özeti

| Kişi | Sunum öncesi | Sınıf demosu (`sinif_demosu.md`) | Video (`video_senaryosu.md`) |
|---|---|---|---|
| Mustafa Erdem SOLMAZ | H-04, H-05, H-10, H-14, H-17 | Adım 1, 2 (onay), 11, 12 | Sahne 1, 2, 8 |
| Burak Efe ŞAHİN | H-01 (kontrol), H-05, H-07, H-12 | Adım 5, 9, 10 | Sahne 4, 6 |
| Eren KARAGÜL | H-02, H-05, H-09, H-11 | Adım 4, 6, SQL 1–6 | Sahne 3, 5 |
| Kıvanç Erdem ARSLAN | H-01 (yükleme), H-03, H-06, H-08, H-10, H-13 | Adım 2 (giriş), 3, 7, 8 | Sahne 7 |

---

## 3. Muhtemel jüri soruları ve kısa cevaplar

Sayılar 17.12.2026 kataloğundan (`00_bilgiler.md`). Parantezdeki ad, soruyu cevaplayacak kişidir.

**1. Neden iş kurallarını uygulamada değil veritabanında yazdınız?**
Atlatılamasınlar diye. İstemci PostgREST'e doğrudan istek atsa da tetikleyici ve kısıt çalışır. Arayüz yalnız erken
uyarı verir. Sınıfta SQL 3 ve SQL 5 ile arayüzün sunmadığı işlemi doğrudan SQL'le deneyip VT001 ve VT004 aldık.
Final dönemindeki bağımsız denetimde birkaç kuralın doğrudan SQL ile atlatılabildiğini bulduk ve 0011'de kapattık
(statü kilidi, sonuç/durum kilidi, aynı gün aynı tür kontrol). (Eren)

**2. Karmaşık sorgu örneği verir misiniz?** *(hocanın başlığı)*
`fn_istatistik` (0006/0012): ortak CTE, `count(*) FILTER`, `rank() OVER (PARTITION BY kontrol_turu, yil)` ile grup
başına ilk 5 uygunsuz madde, `avg(...) FILTER` ile mühendis başına muayene-onay süresi, `DISTINCT ON` ile ısıl güç
aralığı. `fn_yaklasan_periyodik`: CTE + `DISTINCT ON` + `make_interval`. `fn_benzer_bina_bul` ve
`fn_olasi_mukerrer`: pg_trgm `similarity()` ve `%` operatörü, trigram GIN dizini. Hepsi bir ekranın arkasında
çalışıyor. (Burak / Eren)

**3. Hata ayıklamayı nasıl yaptınız?** *(hocanın başlığı)*
Her kural kendi SQLSTATE koduyla döner (VT001–VT014). İstemci kodu tanıyıp Türkçe ileti gösterir. Adlı CHECK ve UNIQUE
kısıtlar da Türkçeye çevrilir. Toplu işlemlerde hata kaybolmaz: aktarımda `aktarim_satiri.hata_mesaji`'na,
eşitlemede `esitleme_kaydi.mesaj`'a yazılır. 52 otomatik testin her biri beklenen hata kodunu denetler. Testler
gerçek hatalar da yakaladı: aynı kontrolde ikinci çevrimdışı düzenlemenin kaybolması (17.12'de düzeltildi, her
gönderim artık kendi `esitleme_kimligi` ile). (Eren / Burak)

**4. Tasarımınız hangi normal formda? Bilinçli olarak bozduğunuz yer var mı?**
3NF hedefli: adres `il → ilce → bina` zinciri, çoka çok ilişkiler ara tablolarda. İstisnalar bilinçli:
`veri_goruntusu` onay anının yasal kopyası. `adres_normalize` tetikleyiciyle üretilen arama anahtarı. kcal/h ve
sızdırmazlık sonucu GENERATED sütun, elle yazılamadığı için anomali üretmez. (Eren)

**5. `veri_goruntusu` JSONB tekrar eden veri değil mi?**
Evet, bilerek. Rapor resmi belgedir; madde metni, cihaz veya müşteri bilgisi sonradan değişse de onaylı rapor aynı
kalmalıdır. `postgres` bile değiştiremez (`tg_rapor_kilit`, VT004; SQL 5). Düzeltme revizyonla yapılır. (Eren)

**6. Benzer binayı nasıl buluyorsunuz? "No 5" ile "No 15" karışmaz mı?**
Kısaltmalar açılır, Türkçe karakterler sadeleşir, aynı ilçedeki binalarla `similarity()` hesaplanır. ≥ 0,85 ve
rakamlar aynıysa aynı bina, 0,60–0,85 arası uyarı. Rakamlar farklıysa skor 0,84'e kırpılır, otomatik eşleşme olmaz
(SQL 2: metin benzerliği 0,77, rakamlar farklı). Eşikler `sistem_parametresi`'nde. (Kıvanç / Eren)

**7. İki kişi aynı anda onay verirse aynı rapor numarası çıkar mı?**
Hayır. Numara `rapor_numara_sayaci` üzerinde tek bir `INSERT … ON CONFLICT DO UPDATE … RETURNING` ile alınır (satır
kilidi). Ayrıca `ux_rapor_gecerli_no` aynı numaranın tek geçerli sürümünü zorlar. Çok kullanıcılı eşzamanlılık testini
canlıda yapmadık, bunu açıkça söylüyoruz. (Eren)

**8. RLS nasıl çalışıyor, menü gizlemeden farkı ne?**
63 politika her sorguda `fn_aktif_mi()` / `fn_rol_var()` ile kullanıcının o anki durumunu denetler. 0012'de bu çağrılar
`(select …)` içine alındı, sorgu başına bir kez hesaplanıyor. Onay bekleyen kullanıcı hiç satır görmez. Anonim
kullanıcı tabloya erişemez (42501), yalnız `fn_rapor_dogrula`'yı çalıştırır. Menü gizleme yalnız kolaylık. (Kıvanç / Eren)

**9. `SECURITY DEFINER` yordamlar RLS'i atlamıyor mu?**
Atlar. Bu yüzden her yordamın ilk satırı `fn_yetki_zorunlu(...)` (onaylı mı, rolü uygun mu) ve `search_path`
sabittir. Rapor, kullanıcı, sayaç ve günlük tablolarına istemcinin doğrudan yazma yetkisi yoktur. 0011'de
`fn_kontrol_sonuc_hesapla`'nın istemciden çağrılması da kapatıldı. (Eren)

**10. Neden hiç DELETE yok?**
Denetim izi ve yasal belge. Kayıt `aktif_mi = false`, kontrol `IPTAL` (gerekçe zorunlu), rapor `GECERSIZ` olur.
Mükerrer bina `sp_bina_birlestir` ile birleştirilir. FK'ler RESTRICT. (Eren)

**11. 59 tetikleyici çok değil mi? Başarım?**
Çoğu satır başına hafif denetim. 24 tetikleyici fonksiyonu birden çok tabloda kullanılır (ör. `tg_islem_logu` 16
tabloda). Ölçüm yalnız PGlite'ta yapıldı: RLS düzeltmesiyle filtresiz sayım 13 s'den 1 s'ye indi. Canlıda
`EXPLAIN ANALYZE` ölçümü gelecek çalışma olarak raporda. Ölçmediğimiz hızlanmayı iddia etmiyoruz. (Eren)

**12. Çevrimdışı iki cihazdan aynı kayıt düzenlenirse?**
Her kayıtta `surum` var. Eski sürümle gelen kayıt `CAKISMA` döner, istemci üzerine yazmaz, çakışma ekranı açar
(doğrudan güncellemede VT013). Aynı gönderim iki kez gelirse `esitleme_kimligi` ikinciyi yok sayar. Onaylı kayıt
hiçbir durumda değişmez. (Burak)

**13. Onaylı raporda hata varsa?**
`sp_revizyon_ac` kontrolü ve ayrıntılarını kopyalar, aynı numaranın `revizyon_no + 1` taslağını açar. Onaylanınca
önceki sürüm `GECERSIZ` olur. Tek açık revizyon: `ux_rapor_tek_revizyon`. Eski QR "daha yeni sürüm var" der. (Eren)

**14. İkinci göz nerede zorlanıyor?**
`sp_raporu_onayla` hazırlayan ile onaylayanı karşılaştırır (VT006). `ck_kontrol_farkli_kisi` CHECK kısıtı ikinci
katmandır. Onaylayanın personelinde `onay_yetkisi` işaretli olmalı. Arayüz düğmeyi de gizler ve uyarı kutusu
gösterir. (Eren)

**15. Parolalar nerede? Google hesabı olan herkes girebilir mi?**
Parola tutulmaz. İlk girişte `tg_auth_yeni_kullanici` kullanıcıyı `BEKLIYOR` açar (0012'den beri Google adıyla).
Yönetici personel ve rol verene kadar RLS hiç veri döndürmez. Son aktif yönetici pasife alınamaz (VT009). Google onay
ekranı şu an test modunda, yalnız listedeki hesaplar girebiliyor. (Kıvanç)

**16. Demo modu ile canlı arasında fark var mı?**
Migrasyon dosyaları aynı. Demo, tarayıcıdaki PGlite (PostgreSQL 18.6), canlı Supabase PostgreSQL 17. Canlı kurulumda
migrasyonlar PG17'de sorunsuz kuruldu. Testler PGlite'ta koşuyor. Supabase'e özgü `auth` şeması testte
`demo_taklit.sql` ile taklit ediliyor. Fark riski dış bileşenlerde (Storage, Edge Function, Cron) ve bunların canlı
durumunu açıkça söylüyoruz. (Eren / Kıvanç)

**17. Entegrasyonlarınız neler, hangileri canlıda?** *(hocanın başlığı)*
Canlıda: Google girişi ve onay akışı, QR doğrulama, XLSX/CSV içe aktarım (Windows-1254 CSV dahil), XLSX/CSV/JSON/XML
dışa aktarım, Word → Excel dönüştürücü (Python, `tools/word_xlsx`). Brevo ile hatırlatma
e-postası (Edge Function + `pg_cron`, her gün 09.00), Storage'a dosya yükleme. Hazır ama canlıda denenmedi: Word
(.docx) doğrudan aktarım, yedek iş akışı. Yok: SMS/GSM (teslimden sonra eklenecek). (Kıvanç)

**18. Yedekleme planınız?**
GitHub Actions ile günlük şifreli `pg_dump` ve aylık geri yükleme denemesi yazıldı. Kıvanç'ın iki dosyalı seti kullanılıyor. Sırlar tanımlanmadığı için henüz hiç çalışmadı; bunu "hazır, çalıştırılmadı" olarak
söylüyoruz. (Kıvanç)

**19. KVKK açısından veri yurt dışında tutulabilir mi?**
Ders kapsamında yalnız uydurma veri. Proje Avrupa bölgesinde. Gerçek veri için firmanın onayı ve hukuki
değerlendirme gerekir. Doğrulama sayfası kişisel veri ve açık adres döndürmez. (Mustafa)

**20. Geçmiş Word raporlarını nasıl aldınız, hatalı satır aktarımı bozmaz mı?**
Dönüştürücü tahmin yapmaz, anlamadığını `_ham` sütununda saklar. Aktarımda her satır `BEGIN … EXCEPTION` bloğunda
(SAVEPOINT) işlenir, hatalı satır yalnız kendini geri alır ve hata iletisiyle kaydedilir. Eski numara korunur, sayaç
devamından sürer. Tanımsız ilçe ve ayrıştırılamayan adres satırı HATALI olur. (Kıvanç)

**21. Hatırlatma e-postası aynı kişiye her gün gider mi?**
Gitmez: (baca, personel, vade) `UNIQUE NULLS NOT DISTINCT`. Planlama `ON CONFLICT DO NOTHING`. Gönderimde çift
gönderim kilidi var, deneme sayısı en çok 3. Gönderim canlıda denendi. (Kıvanç)

**22. Ara sunumdan bu yana veri yapısında neler değişti?** *(hocanın "revizyonlar" başlığı)*
29 → 32 tablo, 36 → 45 FK, adlar `snake_case`, 32 ENUM, hesaplanan sütunlar. v3.1 → final: 53 → 59 tetikleyici,
20 → 25 tetikleyici fonksiyonu, 45 → 58 fonksiyon/yordam, 95 → 99 dizin (`ux_hat_aktif`). 0011 bütünlük
kuralları, 0012 VG-86–90 sorguları, imzalı PDF bağlama, `kullanici.ad_soyad`. (Mustafa / Eren)

**23. Yönetici yanlışlıkla bir raporu değiştirebilir mi?**
Hayır. Yönetici kontrol ve raporu yalnız okur (VG-99, Tablo 5.17). Onaylı rapor rol fark etmeksizin tetikleyiciyle
kilitli. Her değişiklik `islem_logu`'na eski/yeni değerle yazılır, günlük değiştirilemez. (Eren)

**24. Ekip içinde iş nasıl bölündü?** *(hocanın "ekip dengesi" başlığı)*
Toplam 565 adam-saat: Burak 152 (ön yüz, çevrimdışı, istatistik ekranları), Eren 153 (şema, tetikleyici, yordam,
RLS, canlı kurulum ve yamalar), Mustafa 130 (gereksinim analizi, kapsam denetimi, senaryolar, rapor, koordinasyon),
Kıvanç 130 (Google girişi, Word dönüştürücü, aktarım, e-posta, yedek, alan adı ve yayın, video). (Mustafa)
