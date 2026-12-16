# Final Tanıtım Videosu · Sahne Sahne Senaryo (≤ 10 dk, ≤ 20 MB)

Grup 7 · Baca Takip ve Kontrol Sistemi · Teslim adı: `grp_A_7_SunumVideoFinal.mp4` · Teslim 20.12.2026

Hocanın kuralı: video sınıftaki gösterimden ayrıdır. Sunum ağırlıklıdır, uygulama görüntüsü de içerebilir; yaklaşık
10 dakika, en çok 20 MB. Değerlendirme başlıkları sırasıyla sahnelere dağıtıldı: amaç-hedef → veri yapısı ve
revizyonlar → karmaşık sorgular → saklı yordam, tetikleyici, hata ayıklama → arayüz → devreye alma ve entegrasyonlar
→ özdeğerlendirme.

**Hedef süre 9:20** (sınır 10:00; 40 sn pay). Konuşma süresi: Mustafa ≈ 2:20 · Eren ≈ 2:40 · Burak ≈ 2:10 ·
Kıvanç ≈ 2:10. Her üye kendi sahnesinde sesiyle (tercihen kamerasıyla, köşede küçük pencere) yer alır.

Sayıların kaynağı `docs/final_rapor/00_bilgiler.md`. Videoda başka sayı kullanmayın. Kesin olmayan bir şey için
"hazır, canlıda denenmedi" deyin.

---

## Görsel hazırlığı

- Slaytlar sade: lacivert başlık şeridi, krem/beyaz yazı, 3–4 px köşe yarıçapı (uygulamayla aynı dil). Her slaytta
  tek ana mesaj ve en çok 4 madde. Okul logosu `okulLogo.png` yalnız kapakta.
- Hazır görseller: `docs/er/sekil_G.png` (genel E/R), `sekil_C.png` (kontrol), `sekil_D.png` (rapor, aktarım,
  sistem), `docs/rapor/sekil_yasam.png` (süreç ve durum geçişleri), `docs/rapor/sekil_mimari.png`,
  `docs/rapor/ekran_*.png`.
- **Dikkat:** `sekil_mimari.png` 4 Aralık'ta (Cloudflare Pages planlanırken) üretildi. Yayın şimdi Hostinger'da.
  Görselde Cloudflare yazıyorsa `tools/rapor/sekiller.mjs`'te düzeltip yeniden üretin ya da videoda kullanmayın.
  E/R şekilleri 29.11'de üretildi. Tablo (31) ve FK (44) sayısı değişmedi, ama 0012'de `kullanici.ad_soyad` eklendi.
  Güncel olsun diye `node tools/er/sema.mjs && node tools/er/ciz.mjs` ile yeniden üretin.
- Ekran kayıtları canlı sitede (https://adilmuayeneyonetim.com) yapılır. Canlıda veri yetersizse demo modunda
  (`?demo=…`) kaydedin, köşede sarı DEMO şeridi görüneceği için bunu sesle de söyleyin. Kayıtta e-posta adresleri,
  API anahtarları ve Supabase ayar sayfaları görünmemeli.
- Kayıt aracı: OBS Studio (1280×720 tuval, 30 fps kayıt; sıkıştırma aşağıda) ya da Windows Clipchamp. Ses: kulaklık
  mikrofonu, sessiz oda. Her sahne ayrı dosya kaydedilir, sonra birleştirilir.

---

## Sahneler

### Sahne 1 · Kapak ve ekip (0:00–0:25, Mustafa)

- **Ekranda:** kapak slaytı: "Baca Takip ve Kontrol Sistemi · Final" · ESOGÜ Bilgisayar Mühendisliği · VTYS A ·
  Grup 7 · dört ad ve görevleri · paydaş: Adil Muayene Kontrol ve Eğitim Hizmetleri · okul logosu.
- **Metin:** "Merhaba, biz Grup 7. Ben Mustafa Erdem Solmaz, koordinatör ve iş analistiyim. Ön yüzü Burak Efe Şahin,
  veritabanı ve arka yüzü Eren Karagül, entegrasyonları Kıvanç Erdem Arslan geliştirdi. Projemiz, Adil Muayene
  firması için baca kontrol ve rapor takip sistemi."

### Sahne 2 · Amaç ve hedef (0:25–1:20, Mustafa)

- **Ekranda:** solda "önce": Word raporu, aynı adresin dört farklı yazımı, vade takibi yok. Sağda "şimdi": canlı
  uygulamanın panel görüntüsü (`ekran_panel.png` ya da kayıt). Altta dört rapor tipi: RPR001 proje, RPR002 montaj,
  RPR003 periyodik, RPR004 sızdırmazlık.
- **Metin:** "Firma, bacaların proje, montaj, sızdırmazlık ve periyodik kontrol raporlarını Word'de yazıyordu. Aynı
  bilgi birkaç kez giriliyor, aynı bina farklı yazılıyor, periyodik kontrol vadesi izlenemiyordu. Hedefimiz, verinin
  bir kez girildiği ve kuralların uygulamada değil veritabanında güvenceye alındığı bir sistemdi: yeni bacada proje,
  montaj, sızdırmazlık sırası; onaylı raporun değişmezliği; ikinci göz onayı. Amaç proje boyunca değişmedi.
  Eklenenler Google ile giriş, çevrimdışı çalışma ve geçmiş raporların aktarımı oldu. Uygulama bugün
  adilmuayeneyonetim.com adresinde, Supabase üzerindeki PostgreSQL 17 veritabanıyla canlıda çalışıyor."

### Sahne 3 · Veri yapısı ve revizyonlar (1:20–2:50, Eren)

- **Ekranda (0:00–0:40):** `sekil_G.png` tam ekran, sonra `sekil_C.png` yakınlaştırma: `kontrol` merkezde;
  `onceki_kontrol_id` ve `onceki_rapor_id` öz-ilişkileri; `cekis_yuk_degeri` bileşik anahtarı.
- **Ekranda (0:40–1:30):** sürüm tablosu slaytı:

  | Sürüm | Tarih | Veri yapısı |
  |---|---|---|
  | v1.1–v2.1 | Ekim–Kasım | Gereksinim analizi, ilk E/R taslağı: 29 tablo, 36 ilişki |
  | v3.0 | 06.11 | Veritabanı tasarımı: 31 tablo, 44 yabancı anahtar, `snake_case`, 32 ENUM |
  | v3.1 | 04.12 | Uygulama: 53 tetikleyici, 20 tetikleyici fonksiyonu, 45 fonksiyon/yordam, 95 dizin |
  | Final | 17.12 | 57 tetikleyici, 24 tetikleyici fonksiyonu, 48 fonksiyon/yordam (17 `sp_`), 96 dizin, 63 RLS politikası, 61 CHECK |

- **Metin:** "Diyagramı elle çizmedik. Migrasyonları PostgreSQL'e kurup sistem kataloğundan okuyarak ürettik, bu yüzden
  şema ile şekil aynı. Merkezde kontrol tablosu var. Müşteri binaya değil kontrole bağlı, böylece bina sahibi değişse
  de eski rapor doğru kalıyor. Kontrol ve rapor kendine bağlı: biri süreç zincirini, öbürü revizyon zincirini tutuyor.
  Tasarım üçüncü normal formu hedefliyor. Bilinçli tek istisna, onay anında raporun tüm içeriğinin JSONB olarak
  kopyalanması, çünkü rapor yasal bir belge. Ara sunumdaki 29 tablodan 31 tabloya çıktık. Final döneminde yaptığımız
  bağımsız kapsam denetiminde bazı kuralların doğrudan SQL ile atlatılabildiğini bulduk. 0011 ve 0012
  migrasyonlarıyla kapattık: baca statüsü kilidi, kontrol sonucunun elle yazılamaması, aynı gün aynı tür kontrol
  yasağı, rapor tarih kuralları ve tek aktif hat dizini. Hiçbir tabloda DELETE yok; kayıtlar pasife alınır veya
  geçersiz kılınır."

### Sahne 4 · Karmaşık sorgular (2:50–4:00, Burak)

- **Ekranda (0:00–0:30):** canlı uygulamada İstatistikler ekranının kaydı: "Mühendis bazında aylık kontrol", "Isıl
  güç ve yakıta göre çekiş uygunluğu", "Kontrol türü ve yıla göre en sık uygunsuz maddeler", "Tamamlanmamış yeni
  baca süreçleri", "Olası mükerrer binalar".
- **Ekranda (0:30–1:10):** kod slaytı, `fn_istatistik`'ten (0006/0012) kısaltılmış parça:
  ```sql
  select g.*, rank() over (partition by g.kontrol_turu, g.yil
                           order by g.uygun_degil desc, g.sira_no) sira
    from (select k.kontrol_turu, extract(year from r.rapor_tarihi)::int yil,
                 m.sira_no, m.madde_metni, count(*) uygun_degil
            from r join kontrol k … join kontrol_madde_sonucu s … and s.sonuc = 'UD'
           group by 1, 2, 3, 4) g
  ```
  yanında `fn_benzer_bina_bul` parçası: `similarity(b2.adres_normalize, v_anahtar)`, rakamlar farklıysa
  `least(…, 0.84)`.
- **Metin:** "İstatistik ekranındaki her tablo bir veritabanı fonksiyonundan geliyor. Örneğin en sık uygunsuz çıkan
  maddeleri kontrol türü ve yıl kırılımında, pencere fonksiyonu rank ile her grupta ilk beşe ayırıyoruz. Mühendisin
  muayene ile onay arasındaki ortalama süresini FILTER'lı ortalamayla, her bacanın son onaylı kontrolünü DISTINCT ON
  ile buluyoruz. Periyodik takvim bu sorguyla vade hesaplıyor. İkinci örnek benzer bina araması. Adres kısaltmaları
  açılıp Türkçe karakterler sadeleştiriliyor, pg_trgm benzerliği trigram dizini üzerinden hesaplanıyor. 'No 5' ile
  'No 15' metin olarak benziyor ama rakamlar farklı olduğu için asla aynı bina sayılmıyor."

### Sahne 5 · Saklı yordamlar, tetikleyiciler, hata ayıklama (4:00–5:10, Eren)

- **Ekranda (0:00–0:25):** `sekil_yasam.png`: yeni baca proje → montaj → sızdırmazlık → mevcut; rapor taslak →
  onaylandı → geçersiz.
- **Ekranda (0:25–0:55):** Supabase SQL Editor kaydı: yeni bacaya periyodik kontrol ekleme denemesi → `VT001`;
  onaylı raporu güncelleme denemesi → `VT004` (`sinif_demosu.md` SQL 3 ve SQL 5).
- **Ekranda (0:55–1:10):** terminalde `npm test` çıktısının sonu: 52/52.
- **Metin:** "İş kuralları 57 tetikleyici ve 17 saklı yordamda. Çok tabloya yazan her işlem tek bir yordam, yani tek
  transaction. Örneğin sp_kontrol_kaydet kontrolü ve bütün ayrıntılarını birlikte yazıyor, sp_raporu_onayla ikinci
  göz kuralını denetleyip raporun değişmez kopyasını alıyor. Rapor numarası tek bir INSERT ON CONFLICT RETURNING
  ifadesiyle veriliyor, eşzamanlı onayda bile çakışmıyor. Tetikleyiciler ada göre sırayla çalışıyor: önce kilit,
  sonra denetim, en son işlem günlüğü. Ekranda gördüğünüz gibi arayüzü atlayıp doğrudan SQL yazsak da kural
  çalışıyor. Hata ayıklamayı kendi hata kodlarımızla yaptık: VT001'den VT014'e kadar her kural kendi koduyla dönüyor,
  arayüz bunu Türkçe iletiye çeviriyor. Geçmiş rapor aktarımında her satır kendi savepoint'inde çalışıyor; hatalı
  satır yalnız kendini geri alıyor ve hata iletisi satırın yanına yazılıyor. Her kural otomatik testlerde beklenen
  hata koduyla doğrulanıyor. 52 testin hepsi geçiyor, testler tarayıcı içi PostgreSQL olan PGlite üzerinde
  koşuyor."

### Sahne 6 · Arayüz (5:10–6:10, Burak)

- **Ekranda:** canlı uygulama kaydı (hızlandırılmış kesitler): lacivert sol menü ve rol bazlı menü → kontrol formu
  sekmeleri (Genel, Kontrol listesi, Çekiş hesabı, Özet ve rapor) → U.D. seçip açıklamasız kaydetme ve Türkçe hata →
  rapor önizleme ve QR → telefon görünümü (360 px, `ekran_mobil_liste.png`) → çevrimdışı: Network Offline → Kaydet →
  "Bağlantı yok…" → Online → rozet sıfırlanır.
- **Metin:** "Arayüz çerçevesiz, düz JavaScript'le yazılmış bir PWA; yirmiden fazla ekranı var ve telefona da kurulabiliyor. Menü
  role göre değişiyor, ama asıl yetki veritabanındaki satır düzeyi güvenlik politikalarında. Kontrol formunda sonuç
  hiçbir yerde elle seçilmiyor: maddelerden, çekiş değerlerinden ve test ölçümünden türetiliyor. Uygun değil
  işaretlenen madde açıklamasız kaydedilirse veritabanındaki CHECK kısıtı reddediyor, kullanıcı Türkçe bir ileti
  görüyor. Sahada bağlantı yoksa kayıt cihazda saklanıyor, bağlantı gelince otomatik eşitleniyor. Aynı kayıt iki kez
  gönderilse de kopya oluşmuyor; başka cihazda değiştiyse üzerine yazılmıyor, çakışma ekranı açılıyor. Demo
  modunda uçtan uca 29 adımlık bir tarayıcı senaryosuyla da test ettik."

### Sahne 7 · Devreye alma ve entegrasyonlar (6:10–8:20, Kıvanç)

- **Ekranda (0:00–0:35):** mimari slaytı (Hostinger → PWA; Supabase: PostgreSQL 17, Auth, PostgREST, Storage, Edge
  Function; Google OAuth; Brevo/Mailtrap; GitHub Actions). Tarayıcıda alan adı ve kilit simgesi.
- **Ekranda (0:35–1:05):** kayıt: InPrivate pencerede Google ile giriş → "Onay bekleniyor" → yönetici sekmesinde
  Kullanıcılar → Onayla → yenile → panel. (E-posta adreslerini bulanıklaştırın.)
- **Ekranda (1:05–1:40):** kayıt: Geçmiş rapor aktarımı (uydurma örnek dosya) → başarılı / elle eşleştirme / hatalı
  satırlar. Rapor sayfasında JSON ve XML, listede Excel ve CSV indirme. InPrivate'te QR doğrulama sayfası.
- **Ekranda (1:40–2:10):** dürüst durum slaytı, iki sütun: **Canlıda çalışıyor:** alan adı ve yayın, Google girişi ve
  onay akışı, anonim rapor doğrulama, içe/dışa aktarım. **Hazır, canlıda denenmedi:** Brevo ile e-posta ve günlük
  zamanlama, Storage'a dosya yükleme, şifreli yedek iş akışı. **Yok:** SMS/GSM.
- **Metin:** "Uygulamayı Hostinger'daki alan adımızda yayımladık. Veritabanı Supabase'in Avrupa bölgesinde. İstemci
  veritabanına doğrudan değil, kullanıcının kimlik jetonuyla bağlanıyor. Giriş yalnız Google ile ve bu akış canlıda
  çalışıyor. İlk kez giren kişi 'onay bekleniyor' ekranında kalıyor, yönetici rol verene kadar tek satır veri
  göremiyor. Veri alışverişi için firmanın eski Word raporlarını Excel'e çeviren bir Python dönüştürücü yazdık.
  Excel ve CSV ile aktarıyoruz, Windows-1254 kodlu CSV de okunuyor. Dışa aktarımda listeler Excel ve CSV, tek rapor
  JSON ve XML olarak iniyor. Her raporun QR kodu var; giriş yapmadan doğrulanıyor ve kişisel veri göstermiyor.
  Periyodik vade hatırlatması için e-posta fonksiyonu ve günlük zamanlama betiği hazır, ama gerçek gönderimi canlıda
  henüz denemedik. SMS ücretli olduğu için kapsam dışında bıraktık. Yedekleme iş akışları da yazıldı, gizli
  anahtarlar tanımlanmadığı için ilk gerçek yedek henüz alınmadı."

### Sahne 8 · Özdeğerlendirme ve kapanış (8:20–9:20, Mustafa; son cümle dört kişi)

- **Ekranda:** özdeğerlendirme tablosu (`docs/final_rapor/09_sonuc.md` §9.4), sonra adam-saat özeti (565 adam-saat:
  Burak 152, Eren 153, Mustafa 130, Kıvanç 130), son karede dört kişi ve "Teşekkürler".

  | Başlık | % |
  |---|---|
  | Amaç-hedeflerde değişme | 10 |
  | Veri yapısının isterleri karşılaması | 95 |
  | Karmaşık sorgular | 95 |
  | Saklı yordam, hata ayıklama, tetikleyici | 95 |
  | Arayüz | 90 |
  | Diğer entegrasyonlar | 80 |
  | Tam entegre tamamlanma | 90 |
  | Alanda kullanılabilirlik | 80 |

  (Tablo rapordaki son hâliyle aynı olmalı; rapor değişirse burası da değişir.)
- **Metin:** "Kendimizi şöyle değerlendiriyoruz: veri yapısı, sorgular ve veritabanı kuralları istenenleri büyük
  ölçüde karşılıyor. Entegrasyonlarda puanımız daha düşük, çünkü e-posta gönderimini canlıda denemedik ve SMS yok.
  Alanda kullanım için firmayla gerçek örneklerle kabul testi yapmamız gerekiyor. Toplam 565 adam-saat çalıştık,
  bunun yaklaşık yarısı analiz ve veritabanı tasarımıydı. Dinlediğiniz için teşekkür ederiz." (Dört kişi sırayla
  adını söyler.)

---

## Süre ve denge özeti

| Sahne | Başlık | Süre | Konuşan |
|---|---|---|---|
| 1 | Kapak | 0:25 | Mustafa |
| 2 | Amaç-hedef | 0:55 | Mustafa |
| 3 | Veri yapısı ve revizyonlar | 1:30 | Eren |
| 4 | Karmaşık sorgular | 1:10 | Burak |
| 5 | SP, tetikleyici, hata ayıklama | 1:10 | Eren |
| 6 | Arayüz | 1:00 | Burak |
| 7 | Devreye alma ve entegrasyonlar | 2:10 | Kıvanç |
| 8 | Özdeğerlendirme | 1:00 | Mustafa |
| | **Toplam** | **9:20** | Mustafa 2:20 · Eren 2:40 · Burak 2:10 · Kıvanç 2:10 |

Metinler yavaş okunursa her sahne yaklaşık 10 sn uzar. Toplam 10:00'ı geçerse önce sahne 7'deki aktarım kesiti
kısaltılır.

---

## 20 MB sınırı için sıkıştırma

Hesap: 20 MB ≈ 160 Mbit. Güvenlik payıyla 19 MB hedeflenir: `toplam_kbps ≈ 19 × 8192 / süre_sn`. 9:20 (560 sn) için
≈ 278 kbps, 10:00 (600 sn) için ≈ 259 kbps. Ses 48 kbps mono AAC olursa video için **≈ 200 kbps** kalır.
Ekran kaydı ve slayt çoğunlukla durağan olduğundan 1280×720, 15 fps ve iki geçişli H.264 bu bit hızında okunaklı
kalır. Kamera penceresi varsa küçük tutun (hareket bit yer).

Önerilen ayarlar: **1280×720, 15 fps, H.264 (libx264, preset slow), 2 geçiş, 200 kbps video, AAC 48 kbps mono,
`+faststart`.**

PowerShell (Windows; ffmpeg PATH'te):

```powershell
ffmpeg -y -i ham.mp4 -vf "scale=1280:720:flags=lanczos,fps=15" -c:v libx264 -preset slow -b:v 200k -pass 1 -an -f mp4 NUL
ffmpeg -i ham.mp4 -vf "scale=1280:720:flags=lanczos,fps=15" -c:v libx264 -preset slow -b:v 200k -pass 2 -c:a aac -b:a 48k -ac 1 -movflags +faststart grp_A_7_SunumVideoFinal.mp4
```

Git Bash'te birinci satırdaki `NUL` yerine `/dev/null` yazın. İki geçiş `ffmpeg2pass-0.log*` dosyaları bırakır,
sonra silin.

Kontrol:

```powershell
ffprobe -v error -show_entries format=duration,size -of default=nw=1 grp_A_7_SunumVideoFinal.mp4
```

`size` 20 971 520 baytı (20 MB) geçiyorsa `-b:v` değerini 170k'ya indirip yeniden sıkıştırın. Okunaklılık
düşerse önce fps 12'ye inin, çözünürlüğü düşürmeyin: kod ve tablo yazıları 720p'nin altında okunmaz.
Alternatif (tek geçiş, boyut daha az kesin): `-c:v libx264 -preset slow -crf 30 -maxrate 260k -bufsize 520k`.

Yükleme öncesi: dosyanın sesi ve görüntüsü baştan sona izlenir. Sürenin ≤ 10:00, boyutun ≤ 20 MB, adın tam olarak
`grp_A_7_SunumVideoFinal.mp4` olduğu kontrol edilir. Ekranda e-posta adresi, anahtar veya gerçek müşteri belgesi
görünmediğinden emin olunur.
