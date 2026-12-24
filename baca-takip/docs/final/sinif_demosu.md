# Final Sınıf Demosu · Canlı Ürün Gösterimi (~10 dk, PowerPoint yok)

Grup 7 · Baca Takip ve Kontrol Sistemi · Sunum 28 Aralık 2026 (en çok 10 dk) · Hazırlanma 17.12.2026

Hocanın kuralı: sınıfta slayt yok, doğrudan ürün kullanılır; saklı yordam, fonksiyon, tetikleyici ve gelişmiş
sorguların her biri için bir kullanım örneği gösterilir. Bu belge o akışı adım adım verir. Eski `demo_senaryosu.md`
4 Aralık durumuna (canlı ortam yokken) göre yazılmıştır; sınıfta bu belge kullanılır.

Tüm nesne adları `supabase/migrations/0001…0012` dosyalarından kontrol edildi. Altıncı bölümdeki SQL'ler 17.12.2026'da
PGlite'ta (seed verisiyle) çalıştırıldı, beklenen sonuçlar oradan alındı. Canlı veritabanında satır sayıları ve
numaralar farklı olabilir.

---

## 0. Ortam ve roller

| | A planı (canlı) | B planı (aynı adreste demo modu) |
|---|---|---|
| Adres | https://adilmuayeneyonetim.com | https://adilmuayeneyonetim.com/?demo=selim.aydin (internet yoksa yerelde `npm start` → http://localhost:5173/?demo=selim.aydin) |
| Giriş | Google | Giriş yok; sarı **DEMO** şeridindeki **Kullanıcı değiştir** düğmesi veya adresteki `?demo=` |
| Yönetici | Mustafa'nın Google hesabı | `?demo=selim.aydin` |
| Muayene mühendisi (onay yetkisi yok) | Burak | `?demo=mehmet.yilmaz` |
| Onay mühendisi | Eren | `?demo=ayse.demir` |
| Büro | Kıvanç | `?demo=can.kaya` |
| Onay bekleyen | Önceden **hiç girmemiş** 5. Google test hesabı | Demo kullanıcı listesindeki "onay bekleyen" (yeni.kullanici) |

Demo modunda migrasyonların aynısı tarayıcıdaki PostgreSQL'de (PGlite) çalışır. RLS, tetikleyiciler ve yordamlar
aynıdır, ama veriler canlı veritabanı değil o tarayıcıdaki veridir. B planına geçersek hocaya bunu açıkça söyleriz
(sarı şerit zaten gösteriyor).

Tarayıcı düzeni (Edge): her rol için ayrı profil ya da pencere açılır, sekmeler önceden açılıp girişler yapılır.
1. sekme yönetici, 2. sekme muayene mühendisi, 3. sekme onay mühendisi, 4. sekme büro, 5. sekme InPrivate (Google test
hesabı ve anonim QR doğrulama), 6. sekme Supabase SQL Editor (altıncı bölümdeki SQL'ler hazır yapıştırılmış).

Demodan önce hazırlanmış olması gereken veri (ayrıntı: `hazirlik_listesi.md`):
- Odunpazarı / Büyükdere / Atatürk Cad. No 45 adresinde bir bina (benzer bina uyarısı için),
- statüsü **Yeni** olan bir baca (süreç sırası ve statü kilidi için),
- Burak'ın açtığı, çekiş hesabı henüz girilmemiş, **açık bir periyodik kontrol**,
- **Eren'in kendi hazırladığı** taslak rapor (ikinci göz uyarısı için),
- en az bir onaylı rapor ve geçmişe ait birkaç rapor (istatistik ve günlük boş görünmesin),
- personel kaydı açılmış ama kullanıcıya bağlanmamış bir kişi (Google test hesabını onaylarken seçilecek),
- `supabase/tests/veri/word_aktarim_ornek.xlsx` (uydurma verili aktarım dosyası; canlıda **bir kez** yüklenecek).

---

## 1. Akış özeti

| # | Süre | Konuşan | Konu | Ana veritabanı nesnesi |
|---|---|---|---|---|
| 1 | 0:00–0:40 | Mustafa | Açılış, panel | `fn_panel_ozeti`, `fn_yaklasan_periyodik` |
| 2 | 0:40–1:50 | Kıvanç → Mustafa | Google girişi → onay bekleniyor → yönetici onayı | `tg_auth_yeni_kullanici`, `sp_giris`, RLS `fn_aktif_mi`, `sp_kullanici_onayla` |
| 3 | 1:50–2:30 | Kıvanç | Benzer bina uyarısı | `fn_benzer_bina_bul` (pg_trgm), `ix_bina_adres_trgm` |
| 4 | 2:30–3:30 | Eren | Süreç sırası (VT001), baca statüsü elle değişmez | `tg_kontrol_denetim`, `tg_baca_statu_kilit` |
| 5 | 3:30–5:00 | Burak | U.D. açıklamasız kayıt hatası, çekiş hesabı, rapor taslağı ve rapor numarası | `ck_madde_aciklama`, `sp_kontrol_kaydet`, `tg_cekis_genel_sonuc`, `sp_rapor_olustur`, `sp_rapor_no_uret` |
| 6 | 5:00–6:15 | Eren | İkinci göz, onay, onaylı rapor kilidi, revizyon | `sp_raporu_onayla`, `tg_rapor_kilit`, `sp_revizyon_ac` |
| 7 | 6:15–6:50 | Kıvanç | QR ile anonim doğrulama | `fn_rapor_dogrula` |
| 8 | 6:50–7:40 | Kıvanç | Geçmiş rapor aktarımı (satır başına SAVEPOINT) | `sp_arsiv_satiri_aktar`, `sp_arsiv_elle_esle` |
| 9 | 7:40–8:10 | Burak | JSON / XML / XLSX / CSV dışa aktarım | `veri_goruntusu`, `v_*` görünümleri |
| 10 | 8:10–9:00 | Burak | Çevrimdışı kayıt ve otomatik eşitleme | `sp_taslak_esitle`, `esitleme_kaydi`, `tg_surum_denetimi` |
| 11 | 9:00–9:50 | Mustafa (+ Eren SQL) | İstatistik, yeni kırılımlar, tamamlanmamış yeni baca, olası mükerrer | `fn_istatistik`, `fn_tamamlanmamis_yeni_baca`, `fn_olasi_mukerrer` |
| 12 | 9:50–10:20 | Mustafa | İşlem günlüğü, kapanış | `tg_islem_logu`, `tg_log_degistirilemez` |

Konuşma süresi: Mustafa ≈ 2:30 · Kıvanç ≈ 2:45 · Burak ≈ 2:50 · Eren ≈ 2:30 (SQL'lerle ≈ 3:00).
Süre aşılırsa önce 9. adım kısaltılır (yalnız JSON), sonra 11. adımdaki SQL atlanır.

---

## 2. Adım adım senaryo

Her adımda: **Konuşan**, **Ekran ve tıklama**, **Arkada çalışan** (nesne · migrasyon dosyası), **Görülen sonuç**,
**Hocaya tek cümle**.

### Adım 1 · Açılış (Mustafa, 0:40)

- **Ekran ve tıklama:** 1. sekme (yönetici) → sol menü **Panel**. Sayaçlar ve "Vadesi yaklaşan / geçen bacalar"
  tablosu gösterilir.
- **Arkada çalışan:** `fn_panel_ozeti` (0006). İçinde `fn_yaklasan_periyodik` (0006) çalışır: CTE + `DISTINCT ON`
  ile her bacanın son onaylı periyodik veya sızdırmazlık kontrolünü bulur, `make_interval` ile vadeyi hesaplar
  (periyot `sistem_parametresi.periyodik_ay`). Açık kontroller için kısmi dizin `ix_kontrol_acik` (0003).
- **Görülen sonuç:** açık kontrol, onay bekleyen rapor, yaklaşan ve geciken periyodik sayıları, bekleyen kullanıcı rozeti.
- **Hocaya:** "Firmanın Word'de yazdığı dört rapor tipini tek bir PostgreSQL veritabanına taşıdık; kuralların hepsi
  veritabanında, şimdi her birini ekranda tetikleyerek göstereceğiz."

### Adım 2 · Google girişi → onay bekleniyor → yönetici onayı (Kıvanç 0:40 + Mustafa 0:30)

- **Ekran ve tıklama (Kıvanç):** 5. sekme (InPrivate) → adres → **Google ile giriş** → daha önce hiç girmemiş test
  hesabı seçilir. "Onay bekleniyor" ekranı açılır.
- **Arkada çalışan:** Supabase Auth `auth.users`'a satır ekler; `tg_auth_yeni_kullanici` tetikleyicisi (ilk hâli
  0005, Google adını da alan son hâli 0012) `kullanici` tablosuna `durum = 'BEKLIYOR'` satırı açar. Uygulama
  `sp_giris` (0006) ile durumu okur. RLS politikaları (0007; 0012'de `(select fn_aktif_mi())` biçimine alındı)
  `fn_aktif_mi()` (0004) yanlış döndüğü için hiçbir tablodan satır döndürmez.
- **Ekran ve tıklama (Mustafa):** 1. sekme → **Kullanıcılar** (menüde bekleyen rozeti görünür) → yeni satırda
  **Onayla** → personel (önceden açılan kayıt) ve rol (ör. Büro) seçilir → kaydet. Kıvanç InPrivate sekmesini yeniler.
- **Arkada çalışan:** `sp_kullanici_onayla` (0006). İlk satırı `fn_yetki_zorunlu('YONETICI')` (0004): çağıran
  onaylı değilse VT014, yönetici değilse VT006. Güncellemede `tg_03_denetim` → `tg_kullanici_denetim` (0005, son
  aktif yönetici korunur, VT009) ve `tg_99_log` → `tg_islem_logu` (0005) çalışır. Onay bekleyen kişi bulunamazsa VT006.
- **Görülen sonuç:** yenilenen sekmede panel ve rolüne uygun menü açılır.
- **Hocaya:** "Parola tutmuyoruz. Google'la giren herkes önce 'bekliyor' olur ve yönetici onaylayana kadar RLS ona
  tek satır göstermez. Bu akış canlıda denendi."

> Not: test hesabı bir kez onaylandıktan sonra bu adım aynı hesapla tekrarlanamaz (DELETE yok). Provada başka bir
> hesap kullanın.

### Adım 3 · Benzer bina uyarısı (Kıvanç, 0:40)

- **Ekran ve tıklama:** 4. sekme (büro) → **Müşteri ve bina** → sağ üstteki **+ Bina** düğmesi. İl Eskişehir, ilçe Odunpazarı, mahalle
  `Büyükdere Mah.`, cadde `Atatürk Cad.`, dış kapı `45` yazılır. Sonra kapı no `145` yapılır. Kaydetmeden **Vazgeç**.
- **Arkada çalışan:** form her tuşta `fn_benzer_bina_bul` (0006) çağırır. Adres `fn_bina_anahtar` →
  `fn_adres_normalize` (kısaltmalar `adres_kisaltma` tablosundan açılır) → `fn_tr_sade` (unaccent) (hepsi 0004) ile
  sadeleşir. `extensions.similarity()` (pg_trgm) ile aynı ilçedeki binalarla karşılaştırılır (trigram GIN dizini
  `ix_bina_adres_trgm`, 0003). `fn_sayilar` (0004) rakamları karşılaştırır, farklıysa skor 0,84'e kırpılır. Eşikler
  `sistem_parametresi`: `benzerlik_uyari_esigi` 0,60, `benzerlik_ayni_esigi` 0,85. Bina kaydedilirse
  `tg_04_normalize` → `tg_bina_normalize` (0005) aynı anahtarı `adres_normalize` sütununa yazar.
- **Görülen sonuç:** "Benzer 1 bina kayıtlı … benzerlik %100". `145` yazınca aynı bina **%84** ile listelenir, yani
  uyarı verir ama "aynı bina" saymaz. (PGlite'ta ölçülen: No 45 → skor 1, `ayni_mi = true`; No 145 → 0,84, `false`.)
- **Hocaya:** "'Atatürk Cd. No:45' ile 'Atatürk Caddesi No 45' aynı binadır, 'No 145' değildir. Bunu trigram
  benzerliği ve rakam kuralı veritabanında ayırıyor."

### Adım 4 · Süreç sırası ve baca statüsü (Eren, 1:00)

- **Ekran ve tıklama:** 3. sekme (onay mühendisi) → **Bacalar** → Durum filtresi **Yeni** → bir baca → **Yeni kontrol**.
  Tür seçeneklerinde yalnız sıradaki adım (Proje) çıktığı gösterilir. Sonra **Düzenle**: formda "Baca durumu"
  alanının bulunmadığı gösterilir.
- Ardından 6. sekme (SQL Editor): **SQL 3**, sonra **SQL 4** çalıştırılır (bkz. 6. bölüm).
- **Arkada çalışan:** `tg_03_denetim` → `tg_kontrol_denetim` (0005): statüsü `YENI` olan bacada periyodik kontrol
  VT001; montaj ve sızdırmazlık için önceki adımın onaylı ve uygun kontrolü aranır, bulunursa `onceki_kontrol_id`
  bağlanır; mevcut bacada proje/montaj VT001. `tg_04_statu_kilit` → `tg_baca_statu_kilit` (0011): istemci rolü
  (`authenticated`/`anon`) `baca_statusu`'nu değiştiremez (VT001). YENI → MEVCUT geçişini yalnız sızdırmazlık
  raporunun onayında `tg_92_onay_sonrasi` → `tg_rapor_onay_sonrasi` (0005) yapar.
- **Görülen sonuç:** SQL 3 → `VT001 Periyodik kontrol yalnızca mevcut bacalarda yapılır; yeni bacada önce proje,
  montaj ve sızdırmazlık tamamlanmalıdır.` SQL 4 → `VT001 Baca durumu elle değiştirilemez; yeni baca, sızdırmazlık
  raporu onaylanınca kendiliğinden "mevcut" olur.`
- **Hocaya:** "Arayüz yanlış seçeneği zaten sunmuyor, ama asıl engel veritabanında. Arayüzü atlayıp doğrudan SQL ile
  denesek de tetikleyici durduruyor."

### Adım 5 · Periyodik kontrol: U.D. hatası, çekiş hesabı, rapor numarası (Burak, 1:30)

- **Ekran ve tıklama:** 2. sekme (muayene mühendisi) → **Kontroller** → hazırlanmış açık periyodik kontrol →
  **Kontrol listesi** sekmesi → bir maddede **U.D.** seçilir, açıklama kutusu boş bırakılır → **Kaydet**.
- **Arkada çalışan:** `sp_kontrol_kaydet` (0006, SECURITY DEFINER, tek işlem). Madde satırı eklenirken CHECK kısıtı
  `ck_madde_aciklama check (sonuc <> 'UD' or aciklama is not null)` (0002) ihlal edilir. Uygulamanın veri katmanı
  (`web/js/data/api.js`) kısıt adını Türkçe iletiye çevirir. Tüm işlem geri alınır.
- **Görülen sonuç:** kırmızı bildirim: **"Uygun değil" olarak işaretlenen maddede açıklama zorunludur.**
- **Ekran ve tıklama:** açıklama yazılır. Kalan maddeler **Boş olanları U yap** ile doldurulur. **Çekiş hesabı** sekmesinde tam
  yük satırına nominal güç (kW) ile basınç şartı, negatif basınç ve sıcaklık farkı (pozitif değerler) girilir →
  **Kaydet**. **Genel** sekmesinde sonuç açıklaması yazılır (bir madde U.D. olduğu için sonuç "uygun değil" olacak).
  **Özet ve rapor** → **Kaydet ve rapor taslağı oluştur**.
- **Arkada çalışan:** `sp_kontrol_kaydet` yük satırlarının `basinc_uygun / negatif_basinc_uygun / sicaklik_uygun`
  işaretlerini ölçülen değerden türetir. `nominal_guc_kcal_h` GENERATED sütundur (kW × 859,845, 0002).
  `tg_93_genel_sonuc` → `tg_cekis_genel_sonuc` (0005) `cekis_hesabi.genel_sonuc`'u yük satırlarından hesaplar
  (elle girilemez). Ayrıntı tablolarında `tg_03_tur_uyumu` → `tg_detay_tur_denetim`, `tg_03_madde_aktif` →
  `tg_madde_aktif_denetim` ve `tg_01_kilit` → `tg_detay_kilit` (0005) çalışır. Ayrıntı değiştiyse
  `fn_kontrol_detay_ozeti` (0006) karşılaştırması sonucunda günlüğe `kontrol_ayrinti` satırı yazılır.
  Rapor düğmesi `sp_rapor_olustur` (0006) çağırır: `fn_kontrol_sonuc_hesapla` (0006) eksik madde veya çekiş hesabı
  yoksa VT011, "uygun değil" sonuçta açıklama yoksa VT003 verir. Ardından `fn_rapor_tipi_of` ve `sp_rapor_no_uret`
  (0004) çalışır: `INSERT … ON CONFLICT (rapor_tipi, yil) DO UPDATE … RETURNING` ile tip ve yıl başına kesintisiz
  sayaç tutulur. `fn_dogrulama_kodu` (0004) QR kodunu üretir. Raporda `tg_03_denetim` → `tg_rapor_denetim` (VT005
  tip uyumu, 0005) ve `tg_04_tarih` → `tg_rapor_tarih` (0011) çalışır.
- **Görülen sonuç:** kcal/h değeri kendiliğinden dolar, çekiş sonucu "Uygun" görünür. Rapor taslağı `B-PE-2026xxxxx`
  numarasıyla açılır, "Taslak" etiketi görünür, onay düğmesi görünmez (muayene mühendisi onaylayamaz).
- **Hocaya:** "Sonuçları kimse elle yazmıyor: madde, çekiş ve test değerlerinden veritabanı türetiyor. Rapor numarası
  iki kişi aynı anda onaya gönderse bile tek bir upsert satırıyla çakışmadan veriliyor."

### Adım 6 · İkinci göz, onay, kilit, revizyon (Eren, 1:15)

- **Ekran ve tıklama:** 3. sekme (onay mühendisi) → **Raporlar ve arşiv** → önce **kendi hazırladığı** taslak açılır:
  sarı kutu "Bu raporu siz hazırladığınız için onaylayamazsınız; ikinci bir onay mühendisi onaylamalıdır." Sonra
  Burak'ın az önce ürettiği taslak → **Raporu onayla**.
- **Arkada çalışan:** `sp_raporu_onayla` (0006): `fn_yetki_zorunlu('ONAY_MUHENDISI')`, personelde `onay_yetkisi`
  yoksa VT006, hazırlayan = onaylayan ise **VT006 "Raporu hazırlayan kişi aynı raporu onaylayamaz (ikinci göz
  ilkesi)."** İkinci katman: `ck_kontrol_farkli_kisi` CHECK (0002). Ardından sonuç yeniden hesaplanır, kontrol
  `TAMAMLANDI` olur, `fn_rapor_goruntusu` (0006) tüm içeriği `rapor.veri_goruntusu` JSONB'sine kopyalar.
  `vt.onay` oturum ayarı açılmadan `tg_rapor_denetim` doğrudan onayı reddeder (VT004). Onay sonrası
  `tg_92_onay_sonrasi` (önceki sürüm GEÇERSİZ, sızdırmazlıkta baca MEVCUT) ve `tg_06_imzali_pdf` →
  `tg_imzali_pdf_bagla` (0012) çalışır. Durum değişince `tg_02_surum` → `tg_surum_denetimi` (0005) sürümü artırır.
- **Ekran ve tıklama:** **Kontrol kaydı** düğmesiyle formun salt okunur olduğu gösterilir. SQL Editor'de **SQL 5**.
  Sonra raporda **Revizyon aç** → gerekçe "Adres düzeltmesi" → onay.
- **Arkada çalışan:** `tg_01_kilit` → `tg_rapor_kilit` (0005): onaylı raporda `durum` ve `imzali_pdf_dosya_id`
  dışındaki her alan JSONB karşılaştırmasıyla kilitlidir (VT004). Kontrol için `tg_kontrol_kilit`, ayrıntılar için
  `tg_detay_kilit` (0005). `sp_revizyon_ac` (0006) kontrolü ve tüm ayrıntılarını kopyalar, aynı numaranın
  `revizyon_no + 1` taslağını açar. Bir rapora tek açık revizyon kuralını kısmi benzersiz dizin
  `ux_rapor_tek_revizyon` (0003) sağlar.
- **Görülen sonuç:** rapor "Onaylandı", kontrol sonucu "Uygun değil". SQL 5 → `VT004 Onaylanmış raporun içeriği
  değiştirilemez; revizyon açın.` Revizyon sonrası başlıkta **Rev.1** ve "Revizyon zinciri" görünür.
- **Hocaya:** "Onaylı rapor yasal belge. Tablo sahibi bile değiştiremiyor; düzeltme aynı numaranın yeni revizyonu
  olarak açılıyor, eski sürüm silinmiyor."

### Adım 7 · QR ile anonim doğrulama (Kıvanç, 0:35)

- **Ekran ve tıklama:** onaylı raporun altındaki QR telefonla okutulur, ya da InPrivate sekmede (oturum kapalı)
  `https://adilmuayeneyonetim.com/#/dogrula/<doğrulama kodu>` açılır.
- **Arkada çalışan:** `fn_rapor_dogrula` (0006, SECURITY DEFINER). 0007'de `anon` rolüne yalnız bu fonksiyonun
  EXECUTE yetkisi verilir; tüm tablolar anon'a kapalıdır. Kişisel veri ve tam adres dönmez, yalnız rapor no, tip,
  tarih, durum, sonuç ve il/ilçe döner. Yeni bir revizyon onaylandıysa `daha_yeni_surum_var = true` döner.
- **Görülen sonuç:** "Geçerli rapor" kartı: rapor no, tür, tarih, sonuç, Eskişehir / ilçe.
- **Hocaya:** "Raporu eline alan herkes giriş yapmadan doğrulayabiliyor, ama müşteri adı veya adres görmüyor. Bu
  fonksiyon canlıda denendi."

### Adım 8 · Geçmiş rapor aktarımı (Kıvanç, 0:50)

- **Ekran ve tıklama:** 4. sekme (büro) → **Geçmiş rapor aktarımı** → `word_aktarim_ornek.xlsx` seçilir (Word →
  Excel dönüştürücüsünün, `tools/word_xlsx`, ürettiği biçimde uydurma veri) → sütun eşleme önizlemesi → **N satırı aktar**.
  Sonuç tablosunda bir "elle eşleştirme bekliyor" satırı **Bu binayla eşleştir** ile işlenir.
- **Arkada çalışan:** her satır için `sp_arsiv_satiri_aktar` (0006, yalnız `BURO`): gövde `BEGIN … EXCEPTION WHEN
  OTHERS` bloğudur, yani PL/pgSQL alt işlemi (SAVEPOINT). Hatalı satır yalnız kendi değişikliklerini geri alır,
  `aktarim_satiri`'na hata iletisiyle yazılır (`ck_aktarim_hata`, 0002), diğer satırlar etkilenmez. Bina eşleme önce
  tam anahtar, sonra `fn_benzer_bina_bul` ile yapılır. Sistem biçimindeki eski rapor numarası korunur ve sayaç
  `ON CONFLICT … greatest(...)` ile ileri alınır. `vt.arsiv` ayarı süreç sırası kuralını eski raporlar için kapatır,
  tarih kuralları (`tg_kontrol_butunluk`, `tg_rapor_tarih`, 0011) arşivde de geçerlidir. Elle eşleme
  `sp_arsiv_elle_esle` (0006).
- **Görülen sonuç:** testteki sonuç (boş veritabanında): 5 satır → 3 başarılı, 1 elle eşleştirme bekliyor (No 15,
  No 5'e otomatik bağlanmaz), 1 hatalı ("Adres ayrıştırılamadı: … mahalle"). Canlıda mevcut veriye göre dağılım
  değişebilir. Dosya ikinci kez yüklenirse eski numaralı satırlar "Rapor numarası … sistemde zaten kayıtlı" ile
  hatalı olur. Bu da bir kural örneğidir, ama canlı veriyi kirletmemek için bir kez yükleyin.
- **Hocaya:** "Bozuk bir satır yüzlerce satırlık aktarımı bozmuyor: her satır kendi savepoint'inde çalışıyor ve
  hatası satırın yanına yazılıyor."

### Adım 9 · Dışa aktarım (Burak, 0:30)

- **Ekran ve tıklama:** onaylı rapor sayfasında **JSON** ve **XML** düğmeleri, sonra **Raporlar ve arşiv** (ya da
  **Bacalar**) listesinde **Excel** ve **CSV**. İndirilen dosyalar kısaca açılır.
- **Arkada çalışan:** JSON ve XML, onay anında dondurulan `rapor.veri_goruntusu`'ndan üretilir
  (`web/js/lib/xlsx-io.js`). Listeler `security_invoker = true` görünümlerden (`v_rapor_liste`, `v_baca_ozet`,
  0008) gelir, yani RLS dışa aktarımda da geçerlidir. Sunucu tek istekte en çok 1000 satır verdiği için dışa aktarım
  1000'er satırlık sayfalarla tamamını alır.
- **Görülen sonuç:** `.json`, `.xml`, `.xlsx`, `.csv` dosyaları iner.
- **Hocaya:** "Onaylı raporun JSON'u, onay anındaki değişmez kopyadır; sonradan tanımlar değişse de dışa aktarılan
  belge değişmez."

### Adım 10 · Çevrimdışı kayıt ve otomatik eşitleme (Burak, 0:50)

- **Ekran ve tıklama:** 2. sekme → açık bir kontrol (ör. revizyon taslağı ya da hazırlanmış ikinci açık kontrol) →
  F12 → Network → **Offline** (ya da Wi-Fi kapatılır). Ekranın üstünde çevrimdışı şeridi çıkar. Bir alan değiştirilip
  **Kaydet**: "Bağlantı yok: kontrol bu cihazda saklandı…" Menüde **Çevrimdışı taslaklar** rozeti 1 olur.
  Network → **Online**.
- **Arkada çalışan:** istemci kaydı IndexedDB'ye `esitleme_kimligi` (uuid) ile yazar (`web/js/lib/offline.js`).
  Tarayıcının `online` olayında `sp_taslak_esitle` (0006) çağrılır: aynı kimlik daha önce başarıyla işlendiyse
  tekrar yazmaz (idempotent), değilse `sp_kontrol_kaydet`'i kendi alt işleminde çalıştırır ve sonucu
  `esitleme_kaydi`'na yazar. Kayıt başka cihazda değiştiyse `beklenen_surum` farkı `CAKISMA` döner, istemci üzerine
  yazmak yerine "çakışma" penceresi açar. Doğrudan güncellemede aynı kuralı `tg_surum_denetimi` (VT013) uygular.
- **Görülen sonuç:** birkaç saniye içinde rozet 0'a iner, kontrol sayfası yenilenince değişiklik sunucudan gelir.
- **Hocaya:** "Sahada bodrumda bağlantı yoksa veri kaybolmuyor. Bağlantı gelince aynı yordam tek işlemde yazıyor;
  iki kez gönderilse de kopya oluşmuyor."
- **Dürüstlük:** bu akış demo modunda uçtan uca testle (`npm run e2e`) denendi. Canlıda provada denenmediyse
  "canlıda ilk kez deniyoruz" deyin.

### Adım 11 · İstatistik ve yeni kırılımlar (Mustafa, 0:50; isterse Eren SQL 6)

- **Ekran ve tıklama:** 1. sekme (yönetici) → **İstatistikler** → tarih aralığı boş (tümü). Sırayla: "Mühendis
  bazında aylık kontrol", "Isıl güç ve yakıta göre çekiş uygunluğu", "Kontrol türü ve yıla göre en sık uygunsuz
  maddeler", "Tamamlanmamış yeni baca süreçleri", "Olası mükerrer binalar / müşteriler".
- **Arkada çalışan:** `fn_istatistik` (0006; kırılımlar 0012 ile canlı yamada): ortak CTE, `count(*) FILTER`,
  `rank() OVER (PARTITION BY kontrol_turu, yil …)` ile grup başına ilk 5 (VG-86), `avg(...) FILTER` ile muayene ile
  onay arasındaki ortalama gün (VG-87), `DISTINCT ON` ile her hesabın en güçlü cihazı ve ısıl güç aralığı (VG-89).
  `fn_tamamlanmamis_yeni_baca` (0012, VG-88): `DISTINCT ON` + `NOT EXISTS` + parametre `yeni_baca_bekleme_gun` (90).
  `fn_olasi_mukerrer` (0012, VG-90): pg_trgm `%` operatörü ve `similarity()` ile bina çiftleri, ad veya telefonla
  müşteri çiftleri.
- **Görülen sonuç:** tablolar dolu görünür. Tamamlanmamış yeni baca ve mükerrer listesi boşsa "kayıt yok" yazar:
  "veri yok, sorgu çalışıyor" deyin ve SQL 6 ile sorguyu gösterin.
- **Hocaya:** "Karmaşık sorgu örneklerimiz bunlar: pencere fonksiyonu, FILTER'lı toplama, DISTINCT ON ve trigram
  benzerliği. Hepsi uygulamada bir ekranın arkasında çalışıyor."

### Adım 12 · İşlem günlüğü ve kapanış (Mustafa, 0:30)

- **Ekran ve tıklama:** **İşlem günlüğü** → en üstteki satırlar (az önceki onay, revizyon, kullanıcı onayı) → bir
  satıra tıklanınca eski / yeni değer.
- **Arkada çalışan:** 16 tabloda `tg_99_log` → `tg_islem_logu` (0005, AFTER INSERT/UPDATE/DELETE, eski ve yeni
  değer JSONB, yalnız sürüm/zaman değiştiyse yazmaz). Kontrol ayrıntıları için `sp_kontrol_kaydet` özet satırı
  (`tablo_adi = 'kontrol_ayrinti'`). Günlüğün kendisi `tg_01_degistirilemez` → `tg_log_degistirilemez` (0005) ile
  değiştirilemez (VT004). Günlüğü yalnız yönetici okur (politika `log_oku`, 0007).
- **Hocaya (kapanış):** "Hiçbir tabloda DELETE yok, her değişiklik kimin yaptığıyla günlükte. Gösterdiğimiz her kural
  `npm test` içindeki 69 testte ve 29 adımlık tarayıcı senaryosunda da var. E-posta gönderimi ve dosya
  yükleme canlıda denendi; yedek iş akışı hazır ama henüz çalıştırılmadı."

---

## 3. Saklı yordam / fonksiyon / tetikleyici → kullanım örneği (hocanın "her biri için bir use case" isteği)

Soru gelirse bu tablodan cevap verilir. "Demoda" sütunu adım numarasıdır. "—" olanlar sınıfta gösterilmez; kullanım
örneği sözlü anlatılır ya da SQL ile gösterilir.

### 3.1 Yazma yordamları (17 `sp_`)

| Yordam (dosya) | Kullanım örneği | Demoda |
|---|---|---|
| `sp_giris` (0006) | Oturum açınca kullanıcının durumu, rolü, personeli | 2 |
| `sp_ilk_yonetici_ata` (0006) | Kurulumda ilk yönetici; yalnız SQL Editor'den (istemciye kapalı) | — (canlıda kurulumda kullanıldı) |
| `sp_kullanici_onayla` (0006) | Bekleyen Google kullanıcısına personel ve rol verme | 2 |
| `sp_kullanici_reddet` (0006) | Başvuruyu reddetme | — |
| `sp_kullanici_durum_ayarla` (0006) | Kullanıcıyı pasife alma (son yönetici korunur, VT009) | — |
| `sp_kullanici_rol_degistir` (0006) | Rol değiştirme | — |
| `sp_bina_birlestir` (0006) | Mükerrer binayı birleştirme (bacalar taşınır, kaynak pasif) | — (11'deki mükerrer listesinden sonra yapılan işlem) |
| `sp_kontrol_kaydet` (0006) | Kontrol ve tüm ayrıntılarını tek işlemde kaydetme | 5 |
| `sp_taslak_esitle` (0006) | Çevrimdışı taslağı idempotent eşitleme | 10 |
| `sp_rapor_olustur` (0006) | Rapor taslağı ve numarası | 5 |
| `sp_rapor_no_uret` (0004) | Tip ve yıl başına kesintisiz numara (upsert) | 5 |
| `sp_raporu_onayla` (0006) | İkinci göz onayı, değişmez kopya | 6 |
| `sp_kontrol_iptal` (0006) | Açık kontrolü gerekçeyle iptal (taslak rapor GEÇERSİZ) | — |
| `sp_revizyon_ac` (0006) | Onaylı rapora revizyon | 6 |
| `sp_arsiv_satiri_aktar` (0006) | Excel/CSV satırını SAVEPOINT içinde aktarma | 8 |
| `sp_arsiv_elle_esle` (0006) | Bekleyen satırı seçilen binaya bağlama | 8 |
| `sp_hatirlatma_planla` (0006) | Vadesi yaklaşan bacalar için e-posta kuyruğu, `UNIQUE NULLS NOT DISTINCT` ile tek kayıt | — (gönderim canlıda denendi) |

### 3.2 Sorgu ve yardımcı fonksiyonlar (seçme)

| Fonksiyon (dosya) | Kullanım örneği | Demoda |
|---|---|---|
| `fn_benzer_bina_bul` (0006) | Bina formunda benzer adres uyarısı | 3 |
| `fn_tr_sade`, `fn_adres_normalize`, `fn_bina_anahtar`, `fn_sayilar` (0004) | Adres anahtarı, rakam karşılaştırma | 3, SQL 2 |
| `fn_telefon_duzelt`, `fn_kw_kcal`, `fn_kcal_kw` (0004) | `+90 532 …` → `0532…`; kW ↔ kcal/h | 5 (kcal/h) |
| `fn_yetki_zorunlu`, `fn_aktif_mi`, `fn_rol_var`, `fn_rol`, `fn_yonetici_mi`, `fn_personel_id`, `fn_kullanici_id` (0004) | Her yordamın ilk satırı ve RLS politikaları | 2, 6 |
| `fn_param`, `fn_param_sayi` (0004) | Eşik ve periyotlar `sistem_parametresi`'nden | 3, 11 |
| `fn_kontrol_sonuc_hesapla` (0006) | Sonucu maddelerden, çekişten, testten türetme; VT003, VT011 | 5 |
| `fn_kontrol_detay_ozeti` (0006) | Ayrıntı değişikliği için günlük özeti | 5, 12 |
| `fn_rapor_goruntusu`, `fn_rapor_onizleme` (0006) | Onay anındaki değişmez JSON, taslak önizleme | 6, 9 |
| `fn_rapor_dogrula` (0006) | Anonim QR doğrulama | 7 |
| `fn_dogrulama_kodu`, `fn_rapor_tipi_of` (0004) | QR kodu, tür → rapor tipi | 5 |
| `fn_panel_ozeti`, `fn_yaklasan_periyodik` (0006) | Panel sayaçları, periyodik takvim | 1 |
| `fn_bina_gecmisi` (0006) | Bina sayfasındaki rapor geçmişi | — (bina detayında görünür) |
| `fn_istatistik` (0006 + kırılımlar 0012) | İstatistik ekranı | 11 |
| `fn_tamamlanmamis_yeni_baca`, `fn_olasi_mukerrer` (0012) | VG-88, VG-90 | 11 |

### 3.3 Tetikleyiciler (59 tetikleyici, 25 tetikleyici fonksiyonu)

| Tetikleyici fonksiyonu (dosya) | Bağlı olduğu tetikleyiciler | Kullanım örneği | Demoda |
|---|---|---|---|
| `tg_kontrol_denetim` (0005) | `tg_03_denetim` on kontrol | Süreç sırası, zincir bağı, gelecek tarih, pasif personel | 4, SQL 3 |
| `tg_kontrol_butunluk` (0011) | `tg_04_butunluk` on kontrol | Sonuç/durum elle yazılamaz; aynı gün aynı tür kontrol yok | — (SQL ile, VT004 / VT001) |
| `tg_baca_statu_kilit` (0011) | `tg_04_statu_kilit` on baca | Statü elle değişmez | 4, SQL 4 |
| `tg_baca_denetim` (0005) | `tg_03_denetim` on baca | MYK Seviye 3/4 belgesi, montaj tarihi | — |
| `tg_detay_tur_denetim` (0005) | `tg_03_tur_uyumu` (3 tablo) | Sızdırmazlığa çekiş eklenmez; kalibrasyon 365 gün (VT007) | 5 |
| `tg_madde_aktif_denetim` (0005) | `tg_03_madde_aktif` | Kullanımdan kalkmış madde seçilemez | 5 |
| `tg_cekis_genel_sonuc` (0005) | `tg_93_genel_sonuc` on cekis_yuk_degeri | Çekiş genel sonucunu türetir | 5 |
| `tg_kontrol_kilit`, `tg_detay_kilit`, `tg_rapor_kilit` (0005) | `tg_01_kilit` (8 tablo) | Onaylı kayıt değişmez | 6, SQL 5 |
| `tg_rapor_denetim` (0005) | `tg_03_denetim` on rapor | Tip uyumu, revizyon numarası, onay yalnız yordamla | 5, 6 |
| `tg_rapor_tarih` (0011) | `tg_04_tarih` on rapor | Rapor tarihi gelecekte veya muayeneden önce olamaz | 8 |
| `tg_rapor_onay_sonrasi` (0005) | `tg_92_onay_sonrasi` | Eski sürüm GEÇERSİZ; sızdırmazlık onayında baca MEVCUT | 6 |
| `tg_imzali_pdf_bagla` (0012) | `tg_93_imzali_pdf` on ek_dosya, `tg_06_imzali_pdf` on rapor | İmzalı PDF onaylı rapora bağlanır | — (dosya yükleme canlıda denendi, imzalı PDF bağlama denenmedi) |
| `tg_surum_denetimi` (0005) | `tg_02_surum` on kontrol, rapor | İyimser eşzamanlılık (VT013) | 10 |
| `tg_bina_normalize`, `tg_musteri_normalize`, `tg_firma_normalize`, `tg_personel_normalize` (0005) | `tg_04_normalize` | Arama anahtarı, telefon/e-posta düzeltme | 3 |
| `tg_guncelleme_zamani` (0005) | `tg_05_guncelleme` (11 tablo) | `guncelleme_zamani` | — |
| `tg_kullanici_denetim` (0005) | `tg_03_denetim` on kullanici | Son aktif yönetici korunur (VT009) | 2 |
| `tg_auth_yeni_kullanici` (0005, 0012) | `tg_auth_yeni_kullanici` on auth.users | Google ile ilk girişte BEKLIYOR | 2 |
| `tg_islem_logu` (0005) | `tg_99_log` (16 tablo) | Eski/yeni değer günlüğü | 12 |
| `tg_log_degistirilemez` (0005) | `tg_01_degistirilemez` on islem_logu | Günlük değiştirilemez | 12 |

Tetikleyici adlarındaki sayı (`tg_01_`, `tg_03_`, `tg_99_`) çalışma sırasını belirler. PostgreSQL aynı olaydaki
tetikleyicileri ada göre sıralar: önce kilit, sonra denetim, en son günlük.

---

## 4. Hata ayıklama: hocaya nasıl anlatılır (Eren, soru gelirse)

- Her iş kuralı hatası kendi SQLSTATE koduyla atılır: VT001 süreç sırası … VT014 onaylanmamış kullanıcı (liste 0004
  başında). İstemci kodu tanır ve iletiyi Türkçe gösterir. Adlı CHECK/UNIQUE kısıtlar `api.js`'te Türkçe iletiye,
  adsız `<tablo>_<sütun>_check` kısıtları sütun adından üretilen iletiye çevrilir.
- Yordam içindeki hatalar veriyi kaybetmez: `sp_arsiv_satiri_aktar` hatayı `aktarim_satiri.hata_mesaji`'na,
  `sp_taslak_esitle` `esitleme_kaydi.mesaj`'a yazar. Kullanıcı neyin neden reddedildiğini görür.
- Testlerde her kural beklenen hata koduyla doğrulanır (`supabase/tests/is_kurallari.test.mjs`, ör. "Bütünlük
  (0011): statü, sonuç ve aynı gün kontrol elle yazılamaz…"). `npm test` 69/69.
- Başarım: RLS işlevleri 0012'de `(select fn_aktif_mi())` biçimine alındı (InitPlan, sorgu başına bir kez). Denetim
  ölçümünde filtresiz sayım 13 s'den 1 s'ye indi. Bu ölçüm PGlite'ta yapıldı, canlıda yapılmadı.

---

## 5. B planı geçişleri

| Aksaklık | Yapılacak |
|---|---|
| Google girişi açılmıyor / test hesabı yok | 2. adımı demo modunda göster: `?demo=selim.aydin` → **Kullanıcı değiştir** → onay bekleyen kullanıcı → "Onay bekleniyor"; tekrar yönetici → Kullanıcılar → Onayla. "Canlıda aynı akış 17.12'den önce denendi" de. |
| Canlı site yavaş / Supabase uyanmadı | Aynı adrese `?demo=` ekle. İnternet yoksa yerelde `npm start` → `http://localhost:5173/?demo=…` (önceden `npm run build` yapılmış olmalı). |
| SQL Editor açılmıyor | SQL 3–5'in sonucu demo modunda da arayüzden görülemez. Şunlardan biri: terminalde `npm test` (ilgili test adları VT kodlarıyla geçer) ya da ekran görüntüsü. |
| Hazır veri yok (boş istatistik, açık kontrol yok) | Demo moduna geç: seed verisinde açık periyodik kontrol (mehmet.yilmaz), taslak proje raporu, onaylı raporlar ve arşiv satırları vardır. |
| Aktarım dosyası canlıda daha önce yüklendi | Demo modunda can.kaya ile yükle. |

Demo modunda prova yapıldıysa **Sıfırla**'ya basmayın. Hazırladığınız durumlar (Ayşe'nin kendi taslağı gibi) o
tarayıcıda saklıdır. Sıfırla seed verisine döner.

---

## 6. Supabase SQL Editor'de gösterilecek 6 kısa SQL

Kurallar: yalnız SELECT, ya da kesin hata veren ve veriyi değiştirmeyen deneme. Hata alan ifade işlemi geri alır.
Statü denemesi ayrıca `begin … rollback` içindedir. Supabase SQL Editor bir çalıştırmadaki ifadeleri tek işlemde
gönderir ve son ifadenin sonucunu gösterir. Her SQL'i ayrı çalıştırın. **API Keys / Connection string / Secrets
sayfalarını açmayın.**

### SQL 1 · Şema envanteri (canlı yamanın tam uygulandığının kanıtı)

```sql
select
  (select count(*) from pg_tables where schemaname = 'public')                       as tablo,
  (select count(*) from pg_views  where schemaname = 'public')                       as gorunum,
  (select count(*) from pg_trigger t join pg_class c on c.oid = t.tgrelid
     join pg_namespace n on n.oid = c.relnamespace
    where not t.tgisinternal and n.nspname = 'public')                              as tetikleyici,
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prorettype = 'trigger'::regtype)                as tetikleyici_fonksiyonu,
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.prorettype <> 'trigger'::regtype)               as fonksiyon_yordam,
  (select count(*) from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and p.proname like 'sp\_%')                           as sp_yordam,
  (select count(*) from pg_policies where schemaname = 'public')                     as rls_politika,
  (select count(*) from pg_indexes  where schemaname = 'public')                     as dizin;
```

Beklenen (PGlite, 17.12): `32 | 7 | 59 | 25 | 58 | 21 | 64 | 99`. Canlıda farklı bir sayı çıkarsa yama eksik
uygulanmış olabilir. Sunumdan önce kontrol edin, sınıfta "aynı" diye iddia etmeyin.

### SQL 2 · Adres normalizasyonu ve trigram benzerliği (pg_trgm)

```sql
select fn_adres_normalize('Büyükdere Mah. Atatürk Cd. No:45')                      as anahtar,
       round(extensions.similarity('ataturk cadde no 5', 'ataturk cadde no 15')::numeric, 2) as trigram_skoru,
       fn_sayilar('ataturk cadde no 5') = fn_sayilar('ataturk cadde no 15')        as rakamlar_ayni_mi;
```

Beklenen: `buyukdere ataturk cadde no 45 | 0.77 | false`. "Mah." gürültü sözcüğü atılır, "Cd." → "cadde" olur.
Metin %77 benzer ama rakamlar farklı olduğu için `fn_benzer_bina_bul` bunu en çok 0,84 sayar, otomatik eşleştirmez.
Veriye bağlı ek gösterim (canlıda bu adreste bina varsa):
`select bina_id, adres_ham, skor, ayni_mi from fn_benzer_bina_bul((select ilce_id from ilce where ilce_adi = 'Odunpazarı'), 'Büyükdere', 'Atatürk Cad.', '145', null);`
→ No 45 binası `0.84 | false`.

### SQL 3 · Süreç sırası: yeni bacaya periyodik kontrol (kesin hata, VT001)

```sql
insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, muayene_tarihi, yapan_personel_id)
select b.baca_id,
       (select musteri_id from musteri order by musteri_id limit 1),
       'PERIYODIK', 'SAHSI', current_date,
       (select personel_id from personel where aktif_mi order by personel_id limit 1)
  from baca b
 where b.baca_statusu = 'YENI' and b.aktif_mi
 order by b.baca_id limit 1;
```

Beklenen: `ERROR: VT001: Periyodik kontrol yalnızca mevcut bacalarda yapılır; yeni bacada önce proje, montaj ve
sızdırmazlık tamamlanmalıdır.` Hiçbir satır yazılmaz. (`INSERT 0 0` çıkarsa canlıda statüsü Yeni olan baca yoktur.
Önce arayüzden bir yeni baca açın.) Aynı sorguda `YENI` yerine `MEVCUT`, `PERIYODIK` yerine `PROJE` yazılırsa: `VT001:
Mevcut bacada proje kontrolü açılamaz; …`. SQL Editor `postgres` rolüyle çalışır, bu tetikleyici yine de çalışır:
kural rol ne olursa olsun geçerlidir.

### SQL 4 · Baca statüsü elle değiştirilemez (VT001, büro kullanıcısı taklidiyle, rollback korumalı)

Önce büro kullanıcısının kimliği alınır (yalnız SELECT):

```sql
select auth_kullanici_id, eposta from kullanici where rol = 'BURO' and durum = 'AKTIF';
```

Sonra `<UUID>` yerine bu değer yazılıp çalıştırılır:

```sql
begin;
set local role authenticated;
set local request.jwt.claim.sub = '<UUID>';
set local request.jwt.claims = '{"sub":"<UUID>","role":"authenticated"}';
update baca set baca_statusu = 'MEVCUT'
 where baca_id = (select baca_id from baca where baca_statusu = 'YENI' and aktif_mi order by baca_id limit 1);
rollback;
```

Beklenen: `ERROR: VT001: Baca durumu elle değiştirilemez; yeni baca, sızdırmazlık raporu onaylanınca kendiliğinden
"mevcut" olur.` (PGlite'ta doğrulandı.) Güvenlik payı: taklit çalışmazsa RLS satır göstermez ve `UPDATE 0` olur.
Hata çıkmazsa sondaki `rollback` her şeyi geri alır. Kural yalnız istemci rolünde (`authenticated`/`anon`) çalışır,
çünkü statüyü sızdırmazlık onayındaki SECURITY DEFINER tetikleyici değiştirir. Bu yüzden taklit gerekir. Supabase
SQL Editor'ün üstündeki **rol seçici** ("Role: postgres" → authenticated + kullanıcı seç) de kullanılabilir. Canlıda
taklidin çalıştığı provada denenmeli (hazırlık H-09).

### SQL 5 · Onaylı rapor kilidi (kesin hata, VT004)

```sql
update rapor
   set veri_goruntusu = veri_goruntusu || '{"deneme": 1}'
 where rapor_id = (select rapor_id from rapor where durum = 'ONAYLANDI' order by rapor_id desc limit 1);
```

Beklenen: `ERROR: VT004: Onaylanmış raporun içeriği değiştirilemez; revizyon açın.` Tablo sahibi `postgres` bile
değiştiremez, çünkü `tg_01_kilit` → `tg_rapor_kilit` rol ayırt etmez.

### SQL 6 · Gelişmiş sorgular: pencere fonksiyonu ve DISTINCT ON

```sql
select x ->> 'kontrol_turu' as tur, (x ->> 'yil')::int as yil, (x ->> 'sira')::int as sira,
       x ->> 'madde_metni' as madde, (x ->> 'uygun_degil')::int as uygun_degil
  from jsonb_array_elements(fn_istatistik() -> 'sik_uygunsuzluk_tur_yil') x
 order by yil desc, tur, sira;
```

ve (ikinci çalıştırma):

```sql
select baca_id, adres, son_kontrol_tarihi, vade, kalan_gun, son_rapor_no
  from fn_yaklasan_periyodik(60);
```

Beklenen: birincisi kontrol türü ve yıl başına en sık "uygun değil" çıkan ilk 5 maddeyi `rank() over (partition by
kontrol_turu, yil …)` sırasıyla verir. İkincisi vadesi 60 gün içinde dolan veya geçmiş bacaları (`kalan_gun` eksi =
gecikmiş) verir. PGlite seed verisinde: `PERIYODIK | 2026 | 1 | (madde 6) | 1` ve iki baca (`-45` gün gecikmiş, `25`
gün kalmış). Canlıda veriye göre değişir. Boş dönerse "veri yok, sorgu çalışıyor" deyin.
İstenirse aynı ekranda: `select * from fn_tamamlanmamis_yeni_baca();` ve `select fn_olasi_mukerrer(10);`.

### Yedek SQL'ler (soru gelirse)

- Anonim kullanıcı tablo okuyamaz, rapor doğrulayabilir:
  `set local role anon; select count(*) from rapor;` → `ERROR: 42501: permission denied for table rapor`.
  `set local role anon; select fn_rapor_dogrula('<doğrulama kodu>');` → `{"bulundu": true, "rapor_no": …, "il":
  "Eskişehir", …}` (müşteri adı ve adres yok).
- İşlem günlüğü değiştirilemez:
  `update islem_logu set tablo_adi = tablo_adi where log_id = (select max(log_id) from islem_logu);` → `VT004:
  İşlem günlüğü değiştirilemez ve silinemez.`
- Rapor numarası sayacı: `select * from rapor_numara_sayaci order by rapor_tipi, yil;` (arşivden gelen eski
  numaraların sayacı ileri aldığı görülür).
