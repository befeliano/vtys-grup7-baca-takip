# Final Sunumu · Canlı Demo Senaryosu (10–12 dk)

Grup 7 · Baca Takip ve Kontrol Sistemi · Final sunumu 21 / 28 Aralık 2026

Bu belge, finaldeki canlı gösterimin adım adım akışıdır. Her adımda **kim konuşur (öneri)**, **ekranda ne yapılır**, **hangi kullanıcıyla**, **beklenen sonuç**, **olası aksaklık** ve **B planı** verilmiştir.

> **Dürüstlük notu.** Bu belgenin yazıldığı tarihte (4 Aralık 2026) uygulama yalnızca **PGlite demo modunda** (tarayıcı içindeki PostgreSQL) ve Node.js testlerinde çalıştırılmıştır. Gerçek Supabase projesi, Google OAuth, Storage, Brevo/Mailtrap gönderimi, Cron ve Cloudflare Pages yayını **henüz uçtan uca denenmemiştir** (bkz. `hazirlik_listesi.md`). Bu nedenle aşağıdaki her adımda iki sütun vardır: **A planı (canlı Supabase)** hazırlık listesi tamamlanırsa geçerlidir; **B planı (PGlite demo)** her durumda çalışır ve önceden prova edilmiştir. Jüriye hangi modda olduğumuzu açıkça söyleriz (ekranın üstündeki sarı **DEMO** şeridi zaten gösterir).

---

## 0. Ön koşullar (sunumdan 30 dk önce)

| # | Yapılacak | A planı (canlı) | B planı (demo) |
|---|---|---|---|
| 0.1 | Uygulama adresi | Cloudflare Pages adresi (yayın sonrası belli olacak) | Yerelde `npm run build` → `npm start` → `http://localhost:5173` (`web/config.js` içinde `mod: 'demo'` olan kopya) |
| 0.2 | Veri | Supabase'e yüklenmiş anonim deneme verisi (bkz. hazırlık listesi H-08) | Sağ üstteki **Sıfırla** ile `seed.sql` yeniden kurulur |
| 0.3 | Kullanıcılar | 4 ayrı tarayıcı profili, her birinde bir ekip üyesinin Google hesabı ve rolü (aşağıdaki tablo) | Adres çubuğunda `?demo=<kullanıcı>` |
| 0.4 | Supabase uyandırma | Ücretsiz planda proje duraklamış olabilir: panelden açılıp bir sorgu çalıştırılır | Gerekmez |
| 0.5 | Önbellek | Service Worker eski sürüm göstermesin: her profilde bir kez Ctrl+Shift+R | Aynı; ayrıca PGlite ilk açılışta WASM yükler (birkaç saniye) — her sekmeyi önceden aç |
| 0.6 | SQL penceresi | Supabase SQL Editor ayrı sekmede, bölüm 8'deki sorgular yapıştırılmış | Node betiği (bölüm 8.6) bir terminalde hazır |
| 0.7 | Word dönüştürücü | `tools/word_xlsx` içinde `.venv` kurulu; aktarımda yalnız **uydurma** örnek dosya `supabase/tests/veri/word_aktarim_ornek.xlsx` kullanılır | Aynı dosya |
| 0.8 | Ekran | Tarayıcı yakınlaştırma %125, karanlık tema yok, bildirimler kapalı | Aynı |

### Demo kullanıcıları (`supabase/seed.sql`)

| Rol | Demo kullanıcısı (B planı) | Adres çubuğu | Canlıda kimin hesabı (öneri) |
|---|---|---|---|
| Yönetici | Selim Aydın | `?demo=selim.aydin` | Mustafa (koordinatör) |
| Muayene mühendisi | Mehmet Yılmaz (onay yetkisi yok) | `?demo=mehmet.yilmaz` | Burak |
| Onay mühendisi | Ayşe Demir (onay yetkisi var) | `?demo=ayse.demir` | Eren |
| Büro | Can Kaya | `?demo=can.kaya` | Kıvanç |
| Onay bekleyen | Deniz Aksoy (`BEKLIYOR`) | `?demo=yeni.kullanici` | Hiç girilmemiş yeni bir Google hesabı |

`?demo=` parametresi yalnızca demo modunda çalışır (`web/js/data/demo.js`). Canlıda rol değiştirmek için ayrı tarayıcı profilleri kullanılır.

### Seed verisinde demo için kullanılan kayıtlar

| Kayıt | Durum | Demoda kullanımı |
|---|---|---|
| Kontrol 7 · Sivrihisar, Cumhuriyet Cd. 3 · Kombi bacası · Hasan Çelik | Açık periyodik kontrol, kontrol listesinin 20 maddesinden 6'sı dolu | Çekiş hesabı hazır (24 kW kombi; 1–3 numaralı periyodik kontrollerde de çekiş hesabı var), periyodik kontrolün 5 varsayılan standardı (TS EN 13384-1+A1, TS EN 13384-2+A1, TS EN 15287-1+A1, TS EN 15287-2, TS 7363), kontrol listesi, sonuç türetme, çevrimdışı mod |
| Kontrol 6 · Çınar Residence · B Blok baca | Proje kontrolü, rapor **TASLAK** (B-PR-202600002) | (İsteğe bağlı) proje çekiş hesabı, onay |
| Hoşnudiye Gül Sk. 7 (Tepebaşı) | Periyodik B-PE-202600001 (rapor 06.09.2026), sonuç **Uygun değil** | SQL bölümü 8.3 (değişmez kopya) |
| Çınar Residence · Ana baca (YENI) | Proje (B-PR-202600001) ve montaj (B-M-202600001) onaylı, sızdırmazlık yok | Sızdırmazlık testi; onaydan sonra baca MEVCUT olur |
| Park Sitesi A Blok (Odunpazarı) | Son periyodik B-PE-202500001 (rapor 21.10.2025) → vade 20.10.2026, **geçmiş** (4 Aralık itibarıyla −45 gün) | Periyodik takvim, hatırlatma |
| Zeytin Apt. (Tepebaşı) | Son periyodik B-PE-202500002 (rapor 30.12.2025) → vade 29.12.2026, **yaklaşıyor**; ayrıca arşivden B-PE-202499001 | Hatırlatma, arşiv numarasının korunması |

---

## Zaman planı

| Bölüm | Süre | Konuşmacı (öneri) |
|---|---|---|
| 1. Açılış ve hikâye | 0:30 | Mustafa |
| 2. Büro: Word → Excel → Aktarım | 2:00 | Kıvanç |
| 3. Muayene mühendisi: kontrol, çekiş, sızdırmazlık | 2:45 | Burak |
| 4. Onay mühendisi: onay, QR, revizyon | 1:45 | Eren |
| 5. Yönetici: kullanıcı onayı, istatistik, günlük | 1:15 | Mustafa |
| 6. Periyodik hatırlatma e-postası | 0:45 | Kıvanç |
| 7. Çevrimdışı mod | 0:45 | Burak |
| 8. Veritabanı tarafı (SQL) | 2:00 | Eren |
| **Toplam** | **11:45** | Zaman kalmazsa “(isteğe bağlı)” adımlar atlanır |

---

## 1. Açılış (0:30) — Mustafa

**Söylenecek:** “Firmada raporlar Word'de yazılıyordu; aynı müşteri, adres ve baca bilgisi her raporda yeniden yazılıyor, periyodik vade izlenemiyordu. Şimdi aynı veriyi bir kez girip dört rapor tipinde kullanan bir sistem göstereceğiz. Kuralların hepsi veritabanında; arayüz yalnızca kullanıcıya erken uyarı veriyor.”

**Ekran:** Giriş ekranı (`ekran_giris.png` ile aynı görünüm). Canlıda “Google ile giriş yap” düğmesi, demoda kullanıcı listesi görünür.

---

## 2. Büro: eski Word raporu → Excel → Aktarım (2:00) — Kıvanç

### 2.1 Word dönüştürücü çıktısı (0:40)

| | |
|---|---|
| **Kullanıcı** | Uygulama dışı (Excel) |
| **Ekran** | `supabase/tests/veri/word_aktarim_ornek.xlsx` dosyasını Excel'de aç. Bu dosya `tools/word_xlsx` dönüştürücüsünün **uydurma** (gerçek müşteri içermeyen) Word raporlarından ürettiği çıktıdır: **Veri** (her rapor bir satır; M01–M20 madde sütunları, tek sütunluk **Adres**), **Uyarı Özeti**, **Uyarılar**, **Hatalar** sayfaları. |
| **Beklenen** | Uyarılar sayfasında iki satır: B-PE-202500102 için “1 madde ‘Uygun Değil’; sistem açıklama ister”, B-M-202500007 için “Üst bilgide ‘rapor_tarihi’ bulunamadı”. |
| **Söylenecek** | “Betik tahmin yapmaz; anlayamadığını boş bırakıp uyarı verir. Tek sütundaki adres mahalle / cadde / kapı no olarak ayrıştırılır; iki ‘NO:’ içeren adres gibi belirsiz durumlar kasıtlı olarak hata verir. Büro, aktarımdan önce Uyarı Özeti'ne bakar.” |
| **(İsteğe bağlı)** | Zaman varsa PowerShell'de `python donustur.py` komutunun uydurma örneklerle çalıştırılması. Gerçek müşteri belgesi **hiçbir koşulda** kullanılmaz. |
| **Olası aksaklık** | Excel dosyayı korumalı görünümde açar; “Düzenlemeyi etkinleştir” gerekmez, yalnız gösterilir. |

### 2.2 Aktarım ekranı (1:20)

| | |
|---|---|
| **Kullanıcı** | Büro · `?demo=can.kaya` (canlı: Kıvanç'ın profili) |
| **Ekran** | Menü → **Geçmiş rapor aktarımı** → `word_aktarim_ornek.xlsx`'i seç → sütun eşleme ve önizleme → aktar → **Elle eşleştirme bekleyenler** bölümü → **Sistemdeki benzer bina** sütunundaki öneri → **Bu binayla eşleştir** veya **Yeni bina aç** |
| **Beklenen** | Dosyada 5 rapor satırı var. Uyumluluk testinin (`supabase/tests/aktarim_word.test.mjs`) beklentisi: 3 satır **başarılı** (rapor tarihi boş olan Montaj satırı uyarıyla da olsa aktarılır), Zeytin Sk. **NO:15/3** satırı aynı sokaktaki **NO:5**'e otomatik bağlanmaz → **elle eşleştirme bekler**, mahallesi olmayan “Organize Sanayi Bölgesi” adresi **hatalı** (“Adres ayrıştırılamadı … mahalle”). Menüdeki rozet elle eşleştirme bekleyen sayısını gösterir. Sistem biçimindeki eski numaralar (ör. B-PE-202500101) **aynen korunur**. **Hatalı satırları Excel'e indir** ile hata dosyası alınabilir. |
| **Söylenecek** | “Her satır kendi SAVEPOINT'inde işlenir; hatalı satır yalnız kendini geri alır. Adres kısaltmaları açılıp sadeleştirilir, `pg_trgm` benzerliğiyle karşılaştırılır: %85 ve üzeri ve kapı numarası aynıysa aynı bina; %60–85 arası elle karar. Rakamlar farklıysa asla otomatik eşleşmez. Aynı binada birden çok baca varsa tesisat numarası doğru bacayı ayırt eder; tesisat numarası yokken binada birden fazla aktif baca varsa satır HATALI olur (yanlış bacaya bağlanmaz). Tanımlı olmayan bir ilçe yazılmış satır da HATALI kaydedilir.” |
| **Dikkat** | Test bu sonuçları seed'siz veritabanında ölçer. Demo seed'inde zaten Yenibağlar Zeytin Sk. **No:12** binası olduğundan Zeytin Sk. NO:5 satırı da elle eşleştirmeye düşebilir (kapı numarası farklı olduğu için yine otomatik bağlanmaz). Sonuç sayılarını **provada demo verisiyle** kontrol edip konuşmayı ona göre söyleyin. |

**Ek benzer bina örnekleri** (seed verisi üzerinde `fn_benzer_bina_bul` ile ölçüldü; konuşmada kural örneği olarak kullanılabilir):

| Adres (ilçe / mahalle / cadde / no) | Sistemdeki bina | Skor | Sonuç |
|---|---|---|---|
| Tepebaşı / Hosnudiye / Gul Sok / 7 | Hoşnudiye Gül Sk. No:7 | 1,00 | Otomatik eşleşir (Türkçe karakter ve kısaltma farkı yok sayılır) |
| Odunpazarı / Büyükdere Mh. / Atatürk Bulvarı / 45 | Büyükdere Atatürk Cd. No:45 | 0,69 | Elle eşleştirme bekler |
| Tepebaşı / Yenibağlar / Zeytin Sk. / **21** | Yenibağlar Zeytin Sk. No:**12** | 0,82 | Uyarı; rakamlar farklı olduğu için otomatik eşleşmez |

| | |
|---|---|
| **Olası aksaklık** | Dosya seçilemiyor veya önizleme “Zorunlu sütun bulunamadı” diyor (yanlış dosya). |
| **B planı** | **Müşteri ve bina → yeni bina** penceresinde Tepebaşı / Yenibağlar / Zeytin Sokağı / 12 yazılınca çıkan benzer bina uyarısı (uçtan uca testte doğrulanmış akış). |

---

## 3. Muayene mühendisi (2:45) — Burak

### 3.1 Kontrol listesi, çekiş hesabı ve sonuç türetme (1:30)

| | |
|---|---|
| **Kullanıcı** | `?demo=mehmet.yilmaz` (canlı: Burak'ın profili) |
| **Ekran** | **Kontroller** → Sivrihisar periyodik (açık) → **Çekiş hesabı** sekmesi: seed'den hazır gelen 24 kW kombi değerleri (tam yük / kısmi yük; basınç şartı, negatif basınç, sıcaklık farkı, **Denetim sonucu** satırı, **Nominal güç (kcal/h)**) → bir denetim değerini negatife çek: o yükün denetim sonucu ve **Çekiş hesabı sonucu** şeridi canlı olarak “Uygun değil”e döner → değeri geri al → **Kontrol listesi** sekmesi → **Boş olanları U yap** → bir maddeyi **UD** yap → “Uygunsuzluğu açıklayın (zorunlu)” kutusu açılır → açıklama yaz → **Kontrol sonucu** şeridi “Uygun değil”e döner → **Rapora hazırlık** bölümü eksikleri listeler (“Uygun değil” için **Genel** sekmesinde sonuç açıklaması da gerekir) → açıklamayı yaz → **Kaydet ve rapor taslağı oluştur** |
| **Beklenen** | Rapor önizlemesi açılır, üstte **TASLAK — ONAYLANMAMIŞTIR** filigranı, yeni numara `B-PE-2026xxxxx`. |
| **Söylenecek** | “Sonuç elle girilmiyor; madde cevaplarından ve çekiş hesabından türetiliyor. Çekiş hesabının genel sonucu yük satırlarından tetikleyiciyle hesaplanır (`tg_cekis_genel_sonuc`); `basinc_uygun` işareti CHECK ile ölçüme bağlı, tutarsız işaret yazılamaz. kW girilen güç kcal/h'ye hesaplanan sütunla çevrilir (×859,845). Periyodik kontrolde çekiş hesabı zorunlu: yoksa rapor üretilmez (VT011). ‘Uygun değil’ maddede açıklama yoksa CHECK kısıtı reddeder (`ck_madde_aciklama`).” |
| **Olası aksaklık** | Negatife çekilen çekiş değeri geri alınmadan kaydedilirse kontrol sonucu çekişten de “Uygun değil” olur; sorun değil ama anlatımı ona göre yapın. Rapor numarası yıl başına sayaçtan gelir; demo sıfırlanmadıysa numara beklenenden farklı olabilir. |

### 3.2 (İsteğe bağlı) Proje kontrolünde çekiş hesabı (0:25)

| | |
|---|---|
| **Ekran** | **Kontroller** → Çınar Residence B Blok · Proje → **Çekiş hesabı** sekmesi: 120 kW kazan için aynı yük tablosu. |
| **Söylenecek** | “Proje kontrolünde çekiş hesabı raporun özü; aynı tablo ve aynı türetme kuralları.” |
| **Not** | Değişikliği **kaydetmeyin**: bu kontrolün raporu 4. bölümde onaylanacak. |

### 3.3 Sızdırmazlık ve süreç sırası (0:50)

| | |
|---|---|
| **Ekran** | **Kontroller → Yeni kontrol** → “çınar” yaz → Çınar Residence **Ana baca** → yalnızca **Sızdırmazlık** türü seçilebilir → müşteri Çınar İnşaat → **Kontrolü başlat** → Sızdırmazlık testi: cihaz marka/model/seri no, kalibrasyon tarihi (son 1 yıl içinde), test basıncı, çap 250, uzunluk 15,2, izin verilen 1,2, ölçülen 0,8 → kaydet → **Kaydet ve rapor taslağı oluştur** |
| **Beklenen** | Sonuç **SAĞLADI** olarak hesaplanır (hesaplanan sütun). Taslak rapor B-S-2026xxxxx. |
| **Söylenecek** | “Arayüz bu yeni bacada yalnız sızdırmazlığı sunuyor, çünkü proje ve montaj onaylı. Ama asıl engel veritabanında: arayüzü atlayıp periyodik açmaya çalışırsak VT001 alırız — bunu SQL bölümünde göstereceğiz.” |
| **Olası aksaklık** | Kalibrasyon tarihi 365 günden eskiyse **VT007** (“kalibrasyonu 365 günden eskidir”). Bu da gösterilebilir bir kuraldır; tarihi düzeltip devam edin. |
| **(İsteğe bağlı)** | Ölçülen değeri 1,5 yapıp sonucun SAĞLAMADI'ya döndüğünü gösterin, sonra geri alın. |

---

## 4. Onay mühendisi (1:45) — Eren

### 4.1 Onay ve QR'lı rapor (1:00)

| | |
|---|---|
| **Kullanıcı** | `?demo=ayse.demir` (canlı: Eren'in profili) |
| **Ekran** | **Raporlar ve arşiv** → 3.3'te oluşan Çınar Residence sızdırmazlık taslağı → **Raporu onayla** |
| **Beklenen** | Bildirim: “Rapor onaylandı (Uygun)”. Filigran kalkar, QR kod ve **Doğrulama kodu** görünür. **Bacalar** listesinde Ana bacanın statüsü **YENI → MEVCUT** olur (`tg_rapor_onay_sonrasi`). |
| **QR doğrulama** | QR'ı telefonla okutun **veya** gizli pencerede `#/dogrula/<kod>` adresini açın → oturumsuz doğrulama sayfası: rapor no, tür, tarih, sonuç, ilçe; kişisel veri ve açık adres yok (`fn_rapor_dogrula`). |
| **Söylenecek** | “Onay anında raporun tüm içeriği `veri_goruntusu` JSONB sütununa kopyalanır ve kontrol ile ayrıntılar kilitlenir. Onay yalnızca onay yetkili personelle ve hazırlayan kişi dışında biriyle yapılabilir: ikinci göz ilkesi.” |
| **Olası aksaklık** | Canlıda QR, `dogrulamaTabanUrl` / `rapor_dogrulama_url` ayarlanmadıysa localhost'u gösterir; telefon açamaz. |
| **B planı** | Gizli pencerede doğrulama adresini elle açın. JSON / XML düğmeleriyle değişmez içeriği indirip gösterin. |

### 4.2 Revizyon (0:45)

| | |
|---|---|
| **Ekran** | Mehmet'e geç (`?demo=mehmet.yilmaz`) → onaylı bir rapor (ör. Zeytin Apt. B-PE-202500002) → **Revizyon aç** → gerekçe “Cihaz bilgisi düzeltildi” → kontrol formu açılır → kaydet → rapor taslağı. Ayşe'ye geç → **Raporu onayla**. |
| **Beklenen** | Aynı rapor numarası, **Rev.1**. Rapor sayfasında **Revizyon zinciri** görünür; eski sürüm **GECERSIZ** olur ve altında “yeni bir revizyonla geçersiz kılınmıştır” yazar. Eski QR ile doğrulamada “daha yeni sürüm var” bilgisi döner. |
| **Söylenecek** | “Onaylı kayıt düzeltilmez, yeni revizyon açılır. Aynı numaranın yalnızca bir geçerli sürümü olabilir: bunu kısmi benzersiz dizin (`ux_rapor_gecerli_no`) zorlar.” |
| **Kısa yol** | Zaman azsa yalnız **Revizyon aç** düğmesine basıp formun açıldığını gösterin; onayı atlayın. |

---

## 5. Yönetici (1:15) — Mustafa

| Adım | Ekran | Beklenen |
|---|---|---|
| 5.1 Onay bekleyen | `?demo=yeni.kullanici` (canlı: yeni Google hesabı ilk kez giriş yapar) | Yalnız “Onay bekleniyor” ekranı (`ekran_bekliyor.png`). RLS bu kullanıcıya hiçbir satır döndürmez. |
| 5.2 Kullanıcı onayı | `?demo=selim.aydin` → **Kullanıcılar** → Onay bekleyenler: Deniz Aksoy → **Onayla…** → personel eşle (gerekirse yeni personel) + rol (ör. Büro) | Rozet azalır; kullanıcı AKTIF. Tekrar `?demo=yeni.kullanici` ile girilince menü açılır. |
| 5.3 Rol sınırı | Yönetici olarak bir rapor sayfası aç | **Raporu onayla** ve **Revizyon aç** düğmeleri yok: yönetici kontrol ve raporu yalnız okur (VG-99). |
| 5.4 İstatistik | **İstatistikler** → dönem seç | Aylara göre raporlar, talep kaynağı, montajcı firmaya göre uygunsuzluk, **En sık uygunsuz kontrol maddeleri** (`rank()`, `FILTER`). **Excel** ile çok sayfalı dosya. |
| 5.5 İşlem günlüğü | **İşlem günlüğü** | Az önceki onay ve kullanıcı işlemleri; eski / yeni değer sütunları. |

**Söylenecek:** “Günlük 16 tabloda tetikleyiciyle tutulur ve kendisi değiştirilemez: uygulamadan silmeye çalışan hiçbir rolün DELETE yetkisi yok (42501, “yetkiniz yok”); tablo sahibi olarak SQL Editor'den denesek bile tetikleyici VT004 ile durdurur (bölüm 8.3). Son aktif yönetici pasife alınamaz: VT009.”

**Olası aksaklık (canlı):** Google OAuth uygulaması **test modunda** ise yalnız eklenmiş test kullanıcıları girebilir; jüri üyesinin hesabıyla girilmeye çalışılırsa reddedilir. **B planı:** demo modunda 5.1–5.2.

---

## 6. Periyodik hatırlatma e-postası (0:45) — Kıvanç

| | |
|---|---|
| **Kullanıcı** | Yönetici veya büro |
| **Ekran** | **Periyodik takvim** → Park Sitesi A Blok (vadesi geçmiş), Zeytin Apt. (yaklaşıyor) → **Hatırlatma e-postalarını kuyruğa al** → **E-posta kayıtları** |
| **Beklenen** | Kuyrukta BEKLIYOR kayıtları; seed'de bir kayıt GONDERILDI. Aynı düğmeye ikinci kez basınca **yeni kayıt oluşmaz**: (baca, personel, vade) üçlüsü `UNIQUE NULLS NOT DISTINCT`. Alıcılar: son kontrolü yapan muayene personeli ve aktif yöneticiler. |
| **A planı (canlı)** | Edge Function'ı elle tetikle (Supabase panelinden “Invoke” veya Cron'u bekleme) → Mailtrap test kutusunda e-postayı göster → E-posta kayıtları ekranında durum GONDERILDI, deneme sayısı 1. **Bu akış henüz canlıda denenmedi; hazırlık listesindeki H-05 tamamlanmazsa A planı uygulanmaz.** |
| **B planı** | Demo ekranındaki bilgi kutusu: “Demo: e-posta gönderimi yapılmaz; kuyruk kayıtları gösterilir.” Kuyruk ve tekillik kuralını gösterip gönderimin Edge Function + Cron ile yapıldığını `supabase/functions/eposta-gonder/index.ts` üzerinden kısaca anlatın. |

---

## 7. Çevrimdışı mod (0:45) — Burak

| | |
|---|---|
| **Kullanıcı** | `?demo=mehmet.yilmaz` |
| **Ekran** | Sivrihisar periyodik kontrol formu açıkken F12 → **Network** → **Offline** → üstte çevrimdışı şeridi → **Sonuç açıklaması**'na “Sahada çevrimdışı yazıldı” → **Kaydet** → “Bağlantı yok: kontrol bu cihazda saklandı…” bildirimi → menüde **Çevrimdışı taslaklar** rozeti 1 → **Offline**'ı kapat |
| **Beklenen** | Kuyruk otomatik gönderilir, rozet 0 olur, kayıt sunucuda görünür. |
| **Söylenecek** | “Her taslak cihazda üretilen bir `istemci_kimligi` taşır; aynı taslak iki kez gelirse ikinci kayıt açılmaz. Kayıt bu arada başkası tarafından değiştirildiyse `surum` farkı yakalanır ve üzerine yazılmaz; taslak ‘çakışma’ olarak kullanıcıya bırakılır (VT013).” |
| **Olası aksaklık** | Form bağlantı varken açılmamışsa çevrimdışı açılamaz (README “bilinen sınırlar”). Rozet hemen güncellenmezse sayfayı değiştirmeyin, birkaç saniye bekleyin. Canlıda bu akış henüz denenmedi. |
| **B planı** | Demo modunda aynı akış (uçtan uca testte doğrulanmış). |

---

## 8. Veritabanı tarafı (2:00) — Eren

**A planı:** Supabase SQL Editor. **B planı:** Node + PGlite (8.6). Sorgular **seed verisine göre** yazılmıştır; canlıda kendi deneme verinizin kimlikleriyle değiştirin.

Her bloğu **ayrı** çalıştırın ve `rollback` ile bitirin: demo verisi değişmesin, bir blok hata verirse işlem zaten geri alınır.

Canlıda kullanıcı kimliklerini önce alın:

```sql
select eposta, rol, durum, auth_kullanici_id from kullanici order by kullanici_id;
```

Aşağıda `<MUH>` muayene mühendisinin, `<BURO>` büronun, `<BEKLEYEN>` onay bekleyen kullanıcının `auth_kullanici_id` değeridir. Seed'de sırasıyla `00000000-0000-4000-8000-000000000002`, `…0004`, `…0005`.

### 8.1 Süreç sırası tetikleyicisi · VT001 (0:30)

```sql
-- Yeni bacada (B Blok) proje raporu henüz onaylanmadı → montaj açılamaz
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '<MUH>', true);
select sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object(
  'baca_id', 5, 'musteri_id', 4, 'kontrol_turu', 'MONTAJ', 'talep_kaynagi', 'SAHSI',
  'muayene_tarihi', current_date,
  'yapan_personel_id', (select personel_id from personel where soyad = 'Yılmaz'))));
rollback;
```

Beklenen: `VT001 Yeni bacada montaj kontrolünden önce onaylı ve uygun bir proje kontrolü bulunmalıdır.`

```sql
-- Yordamı da atlayıp tabloya doğrudan yazmak: yine tetikleyici yakalar
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '<MUH>', true);
insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, muayene_tarihi, yapan_personel_id)
values (4, 4, 'PERIYODIK', 'SAHSI', current_date, (select personel_id from personel where soyad = 'Yılmaz'));
rollback;
```

Beklenen: `VT001 Periyodik kontrol yalnızca mevcut bacalarda yapılır; …` (3.3'te Ana baca onaylandıysa artık MEVCUT'tur; bu durumda `baca_id` olarak 5'i kullanın.)

**Söylenecek:** “Arayüz bu seçeneği zaten sunmuyor. Ama REST arayüzüne doğrudan istek atan biri olsa bile kural veritabanında çalışıyor: tek doğruluk kaynağı.”

### 8.2 RLS ile rol kısıtı (0:40)

```sql
-- Onay bekleyen kullanıcı: hiçbir satır görmez
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '<BEKLEYEN>', true);
select count(*) from bina;            -- 0
rollback;
```

```sql
-- Büro: kontrol güncelleyemez (RLS satırı süzer → 0 satır), rapora hiç yazamaz (yetki yok)
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '<BURO>', true);
update kontrol set sonuc_aciklamasi = 'x' where kontrol_id = 7;   -- UPDATE 0
update rapor set rapor_tarihi = current_date where rapor_id = 1;  -- 42501 permission denied for table rapor
rollback;
```

```sql
-- Hiçbir rolde DELETE yok; muayene mühendisi rapor onaylayamaz
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '<MUH>', true);
delete from bina where bina_id = 3;   -- 42501 permission denied for table bina
rollback;

begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '<MUH>', true);
select sp_raporu_onayla((select rapor_id from rapor where durum = 'TASLAK' limit 1));
-- VT006 Bu işlem için yetkiniz yok (rol: MUAYENE_MUHENDISI).
rollback;
```

**Söylenecek:** “Her politika `fn_aktif_mi()` ve `fn_rol_var(...)` ile kullanıcının **o anki** durumunu denetler; pasife alınan kişinin oturumu açık olsa da bir sonraki istekte erişimi kesilir. Yordamlar `SECURITY DEFINER` ve ilk satırda `fn_yetki_zorunlu(...)` çağırır.”

### 8.3 `veri_goruntusu` değişmezliği (0:40)

```sql
-- Onaylı raporun anlık kopyasında neler var?
select rapor_no, revizyon_no, durum, jsonb_object_keys(veri_goruntusu) as bolum
  from rapor where rapor_no = 'B-PE-202600001' and revizyon_no = 0;

-- Bir tanım değişse bile rapordaki metin değişmez
begin;
update kontrol_maddesi set madde_metni = madde_metni || ' (YENİ METİN)' where sira_no = 1;
select veri_goruntusu -> 'maddeler' -> 0 ->> 'madde_metni' as rapordaki_metin,
       (select madde_metni from kontrol_maddesi where sira_no = 1) as guncel_tanim
  from rapor where rapor_no = 'B-PE-202600001' and revizyon_no = 0;
rollback;
```

```sql
-- Tablo sahibi olarak bile onaylı içerik değiştirilemez
begin;
update rapor set veri_goruntusu = '{}' where rapor_no = 'B-PE-202600001' and revizyon_no = 0;
-- VT004 Onaylanmış raporun içeriği değiştirilemez; revizyon açın.
rollback;

begin;
update kontrol_madde_sonucu set sonuc = 'UD', aciklama = 'x' where kontrol_id = 1 and madde_id = 1;
-- VT004 Onaylanmış raporun ayrıntıları değiştirilemez; revizyon açın.
rollback;

begin;
delete from islem_logu where log_id = (select min(log_id) from islem_logu);
-- VT004 İşlem günlüğü değiştirilemez ve silinemez.
rollback;
```

> Not: B-PE-202600001 seed'de Hoşnudiye Gül Sk. 7'nin onaylı periyodik raporudur (4.2'deki revizyon Zeytin Apt. B-PE-202500002 üzerinde yapılır, bu sorguları etkilemez). `kontrol_id = 1` Park Sitesi'nin onaylı periyodik kontrolüdür. Sorgular 4 Aralık'ta güncel seed üzerinde PGlite'ta denendi; beklenen VT004 mesajları alındı.

### 8.4 (İsteğe bağlı) Dizin kullanımı

```sql
explain analyze
select * from fn_benzer_bina_bul((select ilce_id from ilce where ilce_adi = 'Odunpazarı'),
                                 'Büyükdere Mh.', 'Atatürk Bulvarı', '45', null);
```

Seed'de satır az olduğu için planlayıcı sıralı taramayı seçebilir; bunu açıkça söyleyin. Gerçek hacimde ölçüm hazırlık listesindeki H-13'tedir.

### 8.5 Olası aksaklıklar

* Supabase SQL Editor varsayılan olarak `postgres` rolüyle çalışır; `set local role authenticated` yetkisi yoksa panelin rol seçicisinden **authenticated** seçip `request.jwt.claim.sub` yerine panelin kullanıcı taklit özelliğini kullanın. **Bu davranış canlıda henüz denenmedi** (H-09).
* `auth.uid()` canlıda `request.jwt.claims` JSON'undan da okunabilir. `set_config('request.jwt.claim.sub', …)` işe yaramazsa: `select set_config('request.jwt.claims', json_build_object('sub','<MUH>','role','authenticated')::text, true);`

### 8.6 B planı: PGlite ile aynı SQL

Demo modundaki veritabanı tarayıcının içindedir ve ayrı bir SQL konsolu yoktur. Aynı migrasyon ve seed ile Node.js'te çalıştırmak için proje kökünde (repoya eklemeden, geçici bir `.mjs` dosyası olarak) şu betik kullanılabilir; bu sunum belgesi hazırlanırken aynı yaklaşımla 8.1–8.3'teki bütün beklenen hata kodları doğrulanmıştır:

```js
// proje kökünden: node gecici_sql.mjs
import { yeniVeritabani } from './tools/db.mjs';
import { readFileSync } from 'node:fs';
const db = await yeniVeritabani();
await db.exec(readFileSync('./supabase/seed.sql', 'utf8'));
const calistir = async (baslik, sql) => {
  try { const r = await db.exec(sql); console.log('✔', baslik, JSON.stringify(r.at(-1)?.rows)); }
  catch (e) { console.log('✖', baslik, e.code, e.message); }
  finally { await db.exec("reset role; select set_config('request.jwt.claim.sub','',false)"); }
};
const olarak = id => `set role authenticated; select set_config('request.jwt.claim.sub','00000000-0000-4000-8000-00000000000${id}',false);`;
await calistir('VT001', olarak(2) + `select sp_kontrol_kaydet(jsonb_build_object('kontrol', jsonb_build_object('baca_id',5,'musteri_id',4,'kontrol_turu','MONTAJ','talep_kaynagi','SAHSI','muayene_tarihi',current_date,'yapan_personel_id',(select personel_id from personel where soyad='Yılmaz'))))`);
await calistir('Bekleyen kullanıcı', olarak(5) + 'select count(*) from bina');
await calistir('Büro rapora yazamaz', olarak(4) + 'update rapor set rapor_tarihi = current_date where rapor_id = 1');
await calistir('Değişmez kopya', "update rapor set veri_goruntusu = '{}' where rapor_id = 1");
```

---

## 9. Genel B planı (her şey aksarsa)

1. Canlı adres açılmıyor / Supabase yanıt vermiyor → **30 saniyede** yerel demo moduna geç (`npm start`, `http://localhost:5173`), jüriye söyle: “Aynı migrasyonlar tarayıcıdaki PostgreSQL'de çalışıyor; RLS ve tetikleyiciler aynen uygulanıyor.”
2. Demo modu da açılmıyor (WASM, port) → hazır ekran görüntüleri: `docs/rapor/ekran_*.png` (sunum dosyasının sonuna yedek slayt olarak eklenmiş olmalı) ve `npm test` çıktısının ekran görüntüsü.
3. Bir adım hata verirse: hatayı okuyun, VT kodunu söyleyin, “bu beklenen bir kural mı?” sorusunu kendiniz cevaplayın; düzeltmeye çalışmadan sıradaki adıma geçin.
4. Ses / projeksiyon sorunu: konuşmacı notları `sunum_taslagi.md`'de; demo sırası bu belgede.
