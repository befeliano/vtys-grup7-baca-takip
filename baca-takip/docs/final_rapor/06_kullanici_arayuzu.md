# 6. Kullanıcı Arayüzü

```degisiklik
* v3.1'de (Bölüm 8.2) arayüz yalnız demo modunda (tarayıcı içi PostgreSQL) çalışıyordu; finalde aynı arayüz https://adilmuayeneyonetim.com adresinde canlı Supabase veri tabanına bağlı olarak yayına alınmıştır. Devreye alma adımları (Bölüm 6.4) bu sürümde eklenmiştir.
* Barındırma, v3.1'de planlanan Cloudflare Pages yerine Hostinger olarak değiştirilmiştir. Bu nedenle `.htaccess` dosyası (HTTPS yönlendirmesi, dosya türleri, önbellek) ve demo SQL dosyalarının `.txt` uzantısıyla yayımlanması eklenmiştir.
* Eklenen arayüz özellikleri: 360 px genişliğinde telefon düzeni, çevrimdışı eşitleme hatasının düzeltilmesi, istatistik ekranına yeni kırılımlar (mühendis bazında aylık sayı, çekiş uygunluğu, tamamlanmamış yeni baca süreçleri, olası mükerrer kayıtlar), kullanıcı listesinde Google hesabındaki adın gösterilmesi, aramada adres kısaltmalarının açılması, kontrol aramasında personel ve firma adı, onaylı rapora imzalı PDF bağlantısı ve 1000'er satırlık sayfalı dışa aktarım.
* Arayüzün renk düzeni birinci sunumdaki (02.11.2026) taslaktan lacivert sol menü ve krem/beyaz yazıya geçirilmiş, uygulama simgesi firmanın amblemiyle değiştirilmiştir.
* 17.12.2026'da eklenen: Veri tabanı nesneleri ekranı (ekran sayısı 22 → 23), İşlem günlüğünde "Reddedilen denemeler" sekmesi, Tanımlar'da il bazında açılan ilçe penceresi ve geçici sınıf sunumu kartı, aktarım ekranında Word (.docx) seçimi; bu ekranlar Bölüm 6.2.1'dedir.
```

Bu bölümde arayüzün tasarım ilkeleri, ekranların roller ve gereksinimlerle ilişkisi, saha ihtiyaçlarına karşılık gelen arayüz çözümleri ve sistemin canlı ortamda devreye alınması anlatılmıştır.

## 6.1 Tasarım İlkeleri

Arayüz, çerçeve kullanılmadan HTML, CSS ve JavaScript ile yazılmış tek sayfalık bir web uygulamasıdır (PWA). Ekranlar `web/js/pages` klasöründe birer modül olarak tutulur ve yalnız açıldıklarında yüklenir. Sayfalar arası geçiş adres çubuğundaki `#/panel`, `#/kontrol/15` gibi bağlantılarla yapılır (`web/js/lib/router.js`). Uygulanan ilkeler aşağıda verilmiştir.

* **Kurumsal görünüm:** Sol menü lacivert (`#1F2B45`), menü yazıları krem (`#F3EEE3`) ve beyazdır; içerik alanı krem zemin üzerinde beyaz kartlardan oluşur. Düğme, giriş alanı ve kartların köşe yarıçapı 3–4 px'tir; yuvarlak düğme kullanılmamıştır. Uygulama simgesi ve giriş ekranındaki logo firmanın amblemidir.
* **Rol tabanlı menü:** Menü, oturumdaki kullanıcının rolüne göre oluşturulur; yetkisi olmayan ekran menüde görünmez. Adres çubuğundan açılmaya çalışılırsa "Yetkiniz yok" iletisi gösterilir. Asıl engel arayüzde değil, veri tabanındaki satır düzeyi güvenlik (RLS) kurallarındadır; arayüz yalnız gereksiz düğmeleri gizler.
* **Türkçe biçimler:** Tarih, saat ve sayılar `Intl.DateTimeFormat('tr-TR')` ve `toLocaleString('tr-TR')` ile gösterilir (ör. 17.12.2026, 1.234,5). Veri tabanının Türkçe hata iletileri arayüze aynen aktarılır; kısıt ihlallerinde kısıt adı Türkçe açıklamaya çevrilir.
* **Telefon uyumu:** 960 px'in altında sol menü gizlenip menü düğmesiyle açılır; 560 px'in altında formlar ve araç çubukları tek sütuna iner. Düzen 360 px genişliğinde denetlenmiştir.
* **PWA ve çevrimdışı çalışma:** Uygulama `manifest.webmanifest` ile telefona veya masaüstüne kurulabilir. Service Worker (`sw.js`) uygulama kabuğunu önbelleğe alır; kontrol formundaki kayıtlar internet yokken IndexedDB kuyruğuna yazılır ve bağlantı gelince otomatik gönderilir (Bölüm 6.3).
* **Durum göstergeleri:** Onay bekleyen kullanıcı sayısı, elle eşleştirme bekleyen aktarım satırı ve gönderilmemiş çevrimdışı taslak sayısı menüde rozetle gösterilir. Çevrimdışıyken sayfanın üstünde uyarı şeridi, demo modunda ise "DEMO" şeridi bulunur.

```js
// web/js/main.js (kısaltılmış): menü, kullanıcının rolüne göre süzülür
const MENU = [
  { yol: '/panel', ad: 'Panel', ikon: 'panel' },
  { yol: '/taslaklar', ad: 'Çevrimdışı taslaklar', roller: ['MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'], rozet: 'taslak' },
  { yol: '/aktarim', ad: 'Geçmiş rapor aktarımı', roller: ['YONETICI', 'BURO'], rozet: 'elle' },
  { yol: '/kullanicilar', ad: 'Kullanıcılar', roller: ['YONETICI'], rozet: 'bekleyen' },
  // …
];
const gorunen = MENU.filter(m => !m.roller || m.roller.includes(k.rol));
```

## 6.2 Ekranlar

Uygulamada 23 ekran bulunmaktadır: yönlendiricide tanımlı 20 sayfa ile giriş, onay bekleniyor ve rapor doğrulama ekranları. Ekranların rollerle ilişkisi raporun Tablo 5.17'sindeki (VG-99) rol–erişim matrisine göredir.

Tablo: Ekranlar, Roller ve Karşıladıkları Gereksinimler

| Ekran | Roller | Başlıca gereksinim |
|---|---|---|
| Giriş (Google ile giriş; demo modunda kullanıcı seçimi) | Herkes | FR-19, VG-16, VG-105 |
| Onay bekleniyor / reddedildi / pasif | Onaylanmamış hesap | FR-59 – FR-64 |
| Panel (açık kontroller, onay bekleyen raporlar, geciken vadeler) | Tümü | FR-54 |
| Periyodik takvim (vadesi yaklaşan/geçen bacalar) | Tümü; e-posta kuyruğa alma: Yönetici | FR-54, FR-65 |
| İstatistikler (aylık, personel, firma, talep kaynağı, uygunsuz maddeler) | Tümü | FR-55, VG-85 – VG-90 |
| Müşteri ve bina (arama, ekleme, benzer adres uyarısı) | Tümü | FR-03, VG-03 – VG-05, VG-72, VG-82 |
| Bina ayrıntısı (bacalar, rapor geçmişi, birleştirme) | Tümü; birleştirme: Yönetici | VG-72 |
| Bacalar / Baca ayrıntısı (cihaz, hat, direnç unsurları, süreç adımı) | Tümü | FR-14, VG-12 |
| Kontroller (liste, dönem filtresi, personel/firma araması) | Tümü | VG-83 |
| Yeni kontrol (baca → tür → müşteri → talep sihirbazı) | Muayene mühendisi, Onay mühendisi | FR-22, FR-23, FR-25 |
| Kontrol formu (genel, çekiş hesabı, kontrol listesi, sızdırmazlık, standart/not, ek dosya, özet) | Muayene ve onay mühendisi yazar; diğerleri okur | FR-27, FR-29, FR-38, VG-109 |
| Rapor önizleme (A4, QR, onay, revizyon, yazdır/PDF, JSON/XML) | Tümü; onay: Onay mühendisi | FR-44, FR-56, VG-98 |
| Raporlar ve arşiv (arama, dönem ve talep kaynağı süzgeci, Excel/CSV) | Tümü | FR-53, FR-57, FR-58 |
| Geçmiş rapor aktarımı (Excel, CSV, Word) | Büro (yönetici izler) | FR-49 – FR-52, VG-93, VG-95 – VG-97, VG-111 |
| Firma ve personel (MYK belgeleri, onay yetkisi) | Yönetici, Büro | VG-99 |
| Kullanıcılar (onay, ret, rol, pasife alma) | Yönetici | FR-59 – FR-64 |
| Tanımlar (standartlar, kontrol maddeleri, not şablonları, kısaltmalar, ilçeler, parametreler) | Yönetici | FR-27, FR-38 |
| İşlem günlüğü (değişiklikler, reddedilen denemeler) | Yönetici | NFR-11, VG-38, VG-100 |
| Veri tabanı nesneleri (yordam, fonksiyon ve tetikleyicilerin kullanıldığı yer ve kodu) | Yönetici | Bölüm 5.5 |
| E-posta kayıtları | Yönetici, Büro | FR-65, FR-66 |
| Çevrimdışı taslaklar (bekleyen ve çakışan kayıtlar) | Muayene mühendisi, Onay mühendisi | FR-67 – FR-72, VG-108 |
| Rapor doğrulama (oturumsuz, QR koddan açılır) | Herkes | VG-98 |

Rol ayrımı arayüzde iki örnekle görülebilir. Yönetici, geçmiş rapor aktarımı ekranını açabilir ancak dosya yükleme bölümü ona gösterilmez; ekranda "aktarımı büro rolü yapar" bilgisi ile aktarım geçmişi yer alır. Rapor önizlemede "Raporu onayla" düğmesi yalnız onay yetkisi olan ve raporu hazırlamamış onay mühendisine gösterilir; hazırlayan kişiye "ikinci bir onay mühendisi onaylamalıdır" uyarısı çıkar.

> Şekil 6.1 Giriş ekranı (ekran_giris.png)

> Şekil 6.2 Yönetici onayı bekleyen kullanıcının gördüğü ekran (ekran_bekliyor.png)

> Şekil 6.3 Kullanıcılar ekranı: onay, rol atama ve pasife alma (ekran_kullanicilar.png)

> Şekil 6.4 Ana panel (ekran_panel.png)

> Şekil 6.5 Baca ayrıntısı: süreç adımı, cihazlar, hatlar ve kontrol geçmişi (ekran_baca.png)

> Şekil 6.6 Kontrol listesi (U / U.D. / N.U.); "uygun değil" maddesinde açıklama zorunludur (ekran_kontrol_listesi.png)

> Şekil 6.7 Çekiş hesabı sekmesi ve denetim sonucu (ekran_cekis.png)

> Şekil 6.8 Kontrol özeti ve rapora hazırlık denetimi (ekran_kontrol_ozet.png)

> Şekil 6.9 Taslak raporun onay mühendisi tarafından görünümü (ekran_rapor_taslak.png)

> Şekil 6.10 Onaylanmış rapor (A4, QR kodlu) (ekran_rapor_onayli.png)

> Şekil 6.11 Periyodik takvim (ekran_hatirlatma.png)

> Şekil 6.12 İstatistikler (ekran_istatistik.png)

> Şekil 6.13 İstatistik ekranına finalde eklenen kırılımlar (ekran_istatistik_yeni.png)

> Şekil 6.14 Raporlar ve arşiv ekranı ile dışa aktarım düğmeleri (ekran_arsiv.png)

> Şekil 6.15 Geçmiş rapor aktarımı: sütun eşleme ve önizleme (ekran_aktarim.png)

> Şekil 6.16 İşlem günlüğü (ekran_gunluk.png)

### 6.2.1 17 Aralık'ta Eklenen Ekranlar

* **Veri tabanı nesneleri.** Saklı yordam, fonksiyon ve tetikleyicileri veri tabanı kataloğundan okuyup nerede kullanıldıklarını ve kodlarını gösterir (Şekil 6.26; Bölüm 5.5).
* **Reddedilen denemeler.** İşlem günlüğünün ikinci sekmesidir; veri tabanının geri çevirdiği işlemleri kullanıcı, işlem, hata kodu ve iletiyle listeler (Şekil 6.25; Bölüm 5.3.6).
* **İlçe penceresi.** Beş ilin 78 ilçesi tek listede uzayacağından Tanımlar → İlçeler sekmesinde her il tek satırdır; "İlçeleri aç" düğmesi o ilin ilçelerini arama kutulu bir pencerede gösterir (Şekil 6.27).
* **Sınıf sunumu kartı (geçici).** Yalnız yöneticiye görünür; uydurma test verisi yükler veya tüm iş verilerini siler. Sıfırlama düğmesi, onay metni tam yazılmadan açılmaz (Şekil 6.28). Kart şirkete teslimden önce kaldırılacaktır.

## 6.3 Saha İhtiyaçlarına Karşılık Gelen Arayüz Çözümleri

Gereksinim analizinde firmanın sahada yaşadığı sorunlar belirlenmişti. Bu sorunların arayüzdeki karşılıkları Tablo 6.2'de özetlenmiş, ardından açıklanmıştır.

Tablo: Saha İhtiyaçları ve Arayüz Çözümleri

| Saha ihtiyacı | Arayüz çözümü | Veri tabanındaki dayanak |
|---|---|---|
| Bodrum ve çatı katlarında internet yok | Çevrimdışı taslak, otomatik eşitleme, çakışma ekranı | `sp_taslak_esitle`, `esitleme_kaydi`, `surum` sütunu |
| Aynı adres her raporda farklı yazılıyor | Yeni binada benzer bina uyarısı; aramada kısaltmaların açılması | `fn_benzer_bina_bul`, trigram dizini, `adres_kisaltma` |
| Cihaz gücü kW ya da kcal/h olarak yazılıyor | Girişte anlık birim çevirisi; raporlarda kcal/h | `isil_guc_kcal_h` hesaplanan sütunu |
| Raporun sahteliği sorgulanabiliyor | Rapordaki QR kodu ve oturumsuz doğrulama sayfası | `fn_rapor_dogrula` |
| Raporu hazırlayan kişi kendi raporunu onaylamamalı | Onay düğmesinin hazırlayana gösterilmemesi | `ck_kontrol_farkli_kisi`, `sp_raporu_onayla` (VT006) |

**İnternetsiz saha.** Kontrol formu bağlantı varken açıldıysa, bağlantı kesildikten sonra da doldurulabilir. Kaydet düğmesine basıldığında ağ yoksa kayıt cihazdaki IndexedDB kuyruğuna alınır; menüde bekleyen taslak sayısı görünür ve sayfanın üstünde "Çevrimdışısınız" şeridi çıkar. Bağlantı geri geldiğinde taslaklar `sp_taslak_esitle` yordamıyla sırayla gönderilir. Her gönderimin kendine ait bir `esitleme_kimligi` vardır; aynı gönderimin tekrarı ikinci kayıt oluşturmaz. 16.12.2026'daki denetimde, aynı kontrolde çevrimdışıyken yapılan ikinci düzenlemenin "zaten gönderildi" sayılıp kaybolduğu bulunmuş; kimliğin kontrol yerine gönderime bağlanmasıyla hata giderilmiştir. Taslak gönderilirken sunucudaki kayıt başka biri tarafından değiştirilmişse kayıt ezilmez, "Çevrimdışı taslaklar" ekranında kullanıcının kararını bekler.

> Şekil 6.17 Çevrimdışı çalışma: uyarı şeridi ve bekleyen taslaklar (ekran_cevrimdisi.png)

**Farklı yazılan adres.** Yeni bina formunda mahalle, sokak ve kapı numarası yazıldıkça `fn_benzer_bina_bul` çağrılır. Benzerlik %60'ı geçen binalar formun altında listelenir. Kullanıcı ya listedeki binayı seçer ya da "farklı bina olduğunu onaylıyorum" kutusunu işaretler. Kapı numaraları farklıysa ("No 5" ile "No 15") benzerlik en çok 0,84 sayılır, böylece iki bina aynı kabul edilmez. Arama kutularında "Cd.", "Sk.", "Mah." gibi kısaltmalar veri tabanındaki kısaltma tablosuyla aynı biçimde açılır (VG-82).

> Şekil 6.18 Yeni bina eklerken benzer adres uyarısı (ekran_benzer_bina.png)

**kW / kcal/h.** Cihaz formunda ısıl güç değeri ve birimi girilir; formun altında diğer birimdeki karşılığı anlık gösterilir (1 kW = 859,845 kcal/h). Değer veri tabanında girildiği birimle saklanır; kcal/h karşılığı hesaplanan sütunda tutulur. Baca ayrıntısında toplam ısıl güç iki birimde, rapor listesinin dışa aktarımında kcal/h olarak verilir (FR-57).

**QR doğrulama.** Onaylı raporda doğrulama kodu ve bu koda giden QR kodu bulunur. QR okutulduğunda oturum gerektirmeyen doğrulama sayfası açılır. Sayfa raporun numarasını, türünü, tarihini, revizyonunu, sonucunu ve geçerli olup olmadığını gösterir; müşteri adı ve açık adres gösterilmez. Rapor yeni bir revizyonla geçersiz kılınmışsa sayfa bunu belirtir.

> Şekil 6.19 Herkese açık rapor doğrulama sayfası (ekran_dogrulama.png)

**İkinci göz onayı.** Rapor taslağını muayene mühendisi üretir, onayı ise başka bir onay mühendisi verir. Arayüz onay düğmesini yalnız uygun kişiye gösterir; düğme bir şekilde çağrılsa bile `sp_raporu_onayla` yordamı ve `ck_kontrol_farkli_kisi` kısıtı aynı kişinin onayını reddeder. Onaydan sonra rapor ve kontrolü kilitlenir; düzeltme yalnız revizyonla yapılır.

> Şekil 6.20 Telefon görünümü (ekran_mobil.png)

> Şekil 6.21 Veri tabanı kuralının arayüzde Türkçe hata iletisi olarak gösterilmesi (ekran_hata.png)

## 6.4 Devreye Alma

Sistem, 16.12.2026 tarihinde https://adilmuayeneyonetim.com adresinde canlı Supabase veri tabanıyla yayına alınmıştır. Devreye alma dört parçadan oluşur: web dosyalarının yayımlanması, veri tabanının kurulması, Google ile girişin ayarlanması ve ilk yöneticinin atanması.

Tablo: Devreye Alma Adımları ve Durumları

| Adım | Yapılan iş | Durum |
|---|---|---|
| Web yayını | `web/` klasörü Hostinger `public_html` dizinine yüklendi; `.htaccess` ile HTTPS ve önbellek ayarı | Canlıda doğrulandı |
| Veri tabanı | `kurulum_tek_dosya.sql` (o tarihte 0001–0010) Supabase SQL Editor'de çalıştırıldı (31 tablo) | Canlıda doğrulandı |
| Güncelleme yaması 1 (0011, 0012) | `2026-12-17_canli_guncelleme.sql` eski şemaya tek işlem olarak uygulanır | Yama PGlite'ta eski şema üzerinde sınandı; canlı veri tabanına 17.12.2026'da uygulandı |
| Güncelleme yaması 2 (0013–0016) | `2026-12-18_canli_guncelleme_2.sql` tek işlem olarak uygulanır | PGlite'ta iki kez art arda sınandı; canlı veri tabanına 17.12.2026'da uygulandı |
| İstemci ayarı | `config.js` içinde Supabase adresi ve publishable anahtar | Canlıda doğrulandı |
| Google ile giriş | Google Cloud OAuth istemcisi, Supabase yönlendirme adresleri | Canlıda doğrulandı |
| İlk yönetici | `sp_ilk_yonetici_ata` ile ilk yönetici; diğer kullanıcılar uygulamadan onaylanır | Canlıda doğrulandı |
| Demo modu | `?demo=` ile tarayıcı içi veri tabanı | Canlı adreste çalışıyor |

### 6.4.1 Web Dosyalarının Yayımlanması

Uygulama derleme gerektirmez. `npm run build` komutu yalnız kullanılan kütüphaneleri (supabase-js, SheetJS, QR üreteci, PGlite) `web/vendor` klasörüne, demo için SQL dosyalarını `web/demo-sql` klasörüne kopyalar ve tek dosyalık kurulum betiğini üretir. Ardından `web/` klasörünün içeriği Hostinger'daki `public_html` dizinine yüklenir.

Hostinger, Apache uyumlu bir sunucu kullandığından ayarlar `web/.htaccess` dosyasıyla yapılmıştır:

* HTTP istekleri HTTPS'ye, `www` ile başlayan adres alan adının kendisine yönlendirilir; dizin listeleme kapatılmıştır.
* PGlite'ın çalışması için `.wasm`, `.data`, `.mjs` ve `.webmanifest` dosyalarına doğru içerik türü tanımlanmıştır. Eklenti paketlerinin (`.tar.gz`) tarayıcı tarafından açılmaya çalışılmaması için sıkıştırma kodlaması kaldırılmıştır.
* **Önbellek:** İlk yayında yapılan düzeltmelerin kullanıcıların tarayıcısında görünmediği fark edilmiştir. Bunun üzerine `html`, `js`, `css`, `json`, `webmanifest` ve `txt` dosyaları için `Cache-Control: no-cache` başlığı eklenmiştir; tarayıcı her açılışta sunucuya sorar, dosya değişmediyse kısa bir 304 yanıtı alır. Service Worker da ağ öncelikli çalışır: önce sunucudaki güncel dosyayı ister, ağ yoksa önbellekteki kopyayı kullanır. Önbellek adı (`baca-takip-v10`) her sürümde değiştirilerek eski kopyalar silinir.
* **`.sql` dosyalarının 403 hatası:** Demo modu, migrasyon dosyalarını sunucudan indirip tarayıcıdaki PostgreSQL'de çalıştırır. Hostinger, `.sql` uzantılı dosyalara dışarıdan erişimi güvenlik gereği 403 hatasıyla engellediği için demo modu canlı adreste açılamamıştır. Sorun sunucu ayarıyla değil, yayımlanan dosyanın uzantısıyla çözülmüştür: derleme betiği SQL dosyalarını `.txt` uzantısıyla kopyalar ve bir dizin dosyası (`index.json`) üretir; demo istemcisi dosya adlarını bu dizinden okur.

```js
// tools/build-web.mjs (kısaltılmış)
// Dosyalar .txt uzantısıyla yayımlanır: Hostinger gibi barındırma hizmetleri dışarıdan .sql erişimini 403 ile engeller.
const txt = f => f.replace(/\.sql$/, '.txt');
for (const f of mig) cpSync(join(kok, 'supabase/migrations', f), join(demo, txt(f)));
writeFileSync(join(demo, 'index.json'),
  JSON.stringify({ taklit: 'taklit.txt', migrasyonlar: mig.map(txt), tohum: 'seed.txt', uretim: Date.now() }));
```

### 6.4.2 Veri Tabanının Kurulması

Canlı veri tabanı Supabase'in Avrupa bölgesindeki bir PostgreSQL 17 projesidir. Kurulumda migrasyon dosyalarını sırayla çalıştırmak yerine, derleme betiğinin ürettiği `supabase/kurulum_tek_dosya.sql` dosyası kullanılmıştır. Dosya, migrasyonları ve yönetici atamak için gereken ilk firma kaydını tek bir `BEGIN … COMMIT` bloğunda içerir; bir adım hata verirse hiçbir değişiklik kalmaz. Demo verisi (`seed.sql`) ve test ortamı için yazılmış `demo_taklit.sql` canlıda çalıştırılmaz. Dosyanın sonundaki denetim sorgusu tablo, tetikleyici, dizin ve politika sayılarını verir; canlıda 31 tablo görülmüştür. Dosya her derlemede yeniden üretildiğinden bugünkü hâli 0001–0016 migrasyonlarının tamamını içerir; yeni bir kurulum yalnız bu dosyayla yapılabilir.

Canlı kurulum 16.12.2026'da, o günkü denetimden önce 0001–0010 migrasyonlarıyla yapılmıştır. Sonraki değişiklikler (çevrimdışı eşitleme düzeltmesi, 0011 bütünlük kuralları, 0012 tamamlamaları) mevcut veri silinmeden uygulanabilmesi için ayrı bir yama dosyasında toplanmıştır: `supabase/guncellemeler/2026-12-17_canli_guncelleme.sql`. Yama da tek işlemdir ve SQL Editor'de bir kez çalıştırılır. Yamanın eski şemaya uygulandığında sıfırdan kurulumla aynı tablo, sütun, tetikleyici, dizin, politika ve fonksiyon sayılarını verdiği PGlite üzerinde denetlenmiş, yama 17.12.2026'da canlı veri tabanında çalıştırılmıştır.

Aynı gün 0013–0016 migrasyonları ikinci bir yamayla (`2026-12-18_canli_guncelleme_2.sql`) uygulanmıştır. İlk çalıştırma, 0015'teki geçici tablonun SQL Editor'de sonraki blokta bulunamaması nedeniyle 42P01 hatası vermiştir. Açıklama sözlüğü geçici tablo yerine tek bir `DO` bloğunun içinde tutulacak biçimde düzeltilmiş, yama ikinci denemede hatasız tamamlanmıştır. Sondaki denetim sorgusu canlıda `hata_kaydi` tablosunu, dört yeni yordamı, `tr_siralama` harmanlamasını, yedi görünümün yedisinin de okunabildiğini ve 78 ilçeyi göstermiştir.

### 6.4.3 İstemci Ayarı ve Anahtarlar

Uygulamanın hangi veri tabanına bağlanacağı `web/config.js` dosyasında belirtilir. Dosyada Supabase proje adresi ile **publishable** (eski adıyla anon) anahtar bulunur. Bu anahtar tarayıcıya gönderildiği için gizli değildir; Supabase de bu anahtarın herkese açık olabileceğini belirtir. Anahtarla yapılabilecek her şey RLS kurallarıyla sınırlıdır: oturumsuz bir istek yalnız rapor doğrulama fonksiyonunu çağırabilir, hiçbir tabloyu okuyamaz. Bu davranış canlı ortamda denenmiştir. Tüm yetkilere sahip `service_role` anahtarı istemcide hiçbir yerde bulunmaz; yalnız Supabase'in kendi ortamında çalışan e-posta fonksiyonu tarafından ortam değişkeni olarak kullanılır.

```js
// web/config.js (anahtar değeri bu belgeye alınmamıştır)
window.APP_CONFIG = {
  supabaseUrl: 'https://<proje>.supabase.co',
  supabaseAnonKey: 'sb_publishable_…',   // herkese açık olabilir; güvenlik RLS'tedir
  mod: 'otomatik',                       // adres ve anahtar doluysa gerçek mod, değilse demo
  dogrulamaTabanUrl: 'https://adilmuayeneyonetim.com/'
};
```

### 6.4.4 Google ile Girişin Ayarlanması ve İlk Yönetici

Google ile giriş için aşağıdaki ayarlar yapılmıştır:

* Google Cloud Console'da bir OAuth istemcisi oluşturulmuş, yetkili yönlendirme adresi olarak Supabase'in geri çağırma adresi (`https://<proje>.supabase.co/auth/v1/callback`) girilmiştir. OAuth onay ekranında uygulamanın gizlilik sayfası (`gizlilik.html`) gösterilir.
* Supabase'de Google sağlayıcısı açılmış, e-posta/parola ile giriş kapatılmıştır. "URL Configuration" bölümünde site adresi `https://adilmuayeneyonetim.com` olarak tanımlanmış ve yönlendirme listesine eklenmiştir. Uygulama girişten sonra kullanıcıyı açıldığı adrese (`location.origin + location.pathname`) geri döndürür; oturum PKCE akışıyla alınır.

İlk yönetici atanmadan kimse uygulamayı kullanamaz, çünkü kullanıcıları yönetici onaylar. Bu döngü `sp_ilk_yonetici_ata` yordamıyla kırılmıştır. Yönetici olacak kişi önce Google ile bir kez giriş yapar ve "Onay bekleniyor" ekranını görür. Ardından SQL Editor'de yordam çağrılır; yordam kişi için personel kaydı açar ve kullanıcıyı AKTIF yönetici yapar. Sistemde aktif bir yönetici varsa yordam hata verir (VT009), yani yalnız bir kez kullanılabilir.

```sql
select sp_ilk_yonetici_ata('<yonetici-eposta>', '<Ad>', '<Soyad>',
       (select firma_id from firma where firma_turu = 'MUAYENE' limit 1));
```

Bundan sonraki kullanıcılar uygulama içinden onaylanır: kişi Google ile giriş yapar, "Onay bekleniyor" ekranını görür; yönetici Kullanıcılar ekranında kişiyi bir personel kaydıyla eşleştirip rol verir. Bu akışın tamamı (Google ile giriş → onay bekleniyor → `sp_ilk_yonetici_ata` → panel) canlı ortamda denenmiştir. Ayrıntısı Bölüm 7.1'dedir.

### 6.4.5 Demo Modu

Aynı uygulama, adrese `?demo=` eklenerek giriş yapmadan da çalıştırılabilir (ör. `https://adilmuayeneyonetim.com/?demo=selim.aydin`). Bu modda canlı veri tabanına hiç bağlanılmaz; migrasyonlar ve uydurma örnek veri tarayıcı içindeki PostgreSQL'de (PGlite) kurulur ve veriler yalnız o tarayıcıda kalır. Demo kullanıcıları selim.aydin (yönetici), mehmet.yilmaz (muayene mühendisi), ayse.demir (onay mühendisi) ve can.kaya (büro) olup sayfanın üstündeki şeritten kullanıcı değiştirilebilir veya veriler sıfırlanabilir. Demo modu sunumda rolleri sırayla göstermek ve 29 adımlık tarayıcı senaryosunu çalıştırmak için kullanılmıştır.

```js
// web/js/data/client.js (kısaltılmış)
const demoIstendi = new URLSearchParams(location.search).has('demo');
const gercek = !demoIstendi && (cfg.mod === 'supabase' || (cfg.mod !== 'demo' && cfg.supabaseUrl && cfg.supabaseAnonKey));
if (!gercek) return (await import('./demo.js')).demoIstemciOlustur(ilerleme);
```

### 6.4.6 Canlı Ortamdan Görüntüler

Aşağıdaki görüntüler 17.12.2026'da https://adilmuayeneyonetim.com adresinden, Google ile giriş yapılmış yönetici hesabıyla alınmıştır. Görüntüler test verisi yüklenmeden önce alındığından sayaçlar sıfırdır; önceki şekillerdeki dolu ekranlar aynı uygulamanın demo verisiyle çalışan hâlidir. Kullanıcılar ekranında e-posta adresi gizlilik nedeniyle maskelenmiştir.

> Şekil 6.22 Canlı ortamda yönetici paneli (ekran_canli_panel.png)
> Şekil 6.23 Canlı ortamda kullanıcılar ve onay ekranı; Google ile ilk giren yönetici, sp_ilk_yonetici_ata ile atanmıştır (ekran_canli_kullanicilar.png)
> Şekil 6.24 Canlı ortamda herkese açık rapor doğrulama; kayıtlı olmayan bir kod için kişisel veri göstermeden "bulunamadı" yanıtı (ekran_canli_dogrulama.png)

Aynı gün canlı veri tabanına sınıf sunumu için uydurma test verisi yüklenmiştir. Panelde 3 açık kontrol, 2 onay bekleyen rapor, 30 gün içinde vadesi dolan 2 ve vadesi geçmiş 2 baca ile son 12 ayda onaylanan 15 rapor görülmüştür.

### 6.4.7 17 Aralık'ta Eklenen Ekranların Görüntüleri

Aşağıdaki görüntüler demo modunda alınmıştır.

> Şekil 6.25 İşlem günlüğünde reddedilen denemeler: gelecek tarihli muayene VT002 ile reddedilmiştir (ekran_reddedilen.png)

> Şekil 6.26 Veri tabanı nesneleri ekranı: sp_raporu_onayla yordamının kullanıldığı yer ve kodu (ekran_vt_nesneleri.png)

> Şekil 6.27 Tanımlar ekranında ilçe penceresi (ekran_ilceler.png)

> Şekil 6.28 Sınıf sunumu için geçici test verisi ve sıfırlama kartı (ekran_sinif_sunumu.png)
