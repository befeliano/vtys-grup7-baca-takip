# 2. Gereksinimler

```degisiklik
* v3.1'e göre: v3.1'in Üçüncü, Dördüncü ve Beşinci Bölüm'ündeki gereksinim metinleri bu bölümde tek satırlık kısa biçimleriyle ve her biri için karşılanma durumu ile verilmiştir. Gereksinimlerin tam metni ve öncelik gerekçeleri v3.1'deki hâliyle geçerlidir; final sürümünde yeni gereksinim kimliği eklenmemiş, hiçbir gereksinim çıkarılmamıştır.
* v3.1'e göre eklenen: "Durum" ve "Nerede" sütunları; 16–17.12.2026 kapsam denetiminde düzeltilen gereksinimler (0011 ve 0012 migrasyonları); karşılanma özeti tablosu (Tablo 2.10).
* v3.1'e göre değişen: VG-111, yalnız UTF-8 yerine UTF-8 ve Windows-1254 (Türkçe Excel CSV'si) kodlamalarını kabul edecek biçimde uygulanmıştır. Başarım, yedekleme ve eşzamanlılık gereksinimleri canlı ortamda ölçülmediği için "Kısmen" veya "Canlıda denenmedi" olarak işaretlenmiştir.
* 17.12.2026 eklemeleriyle karşılanan: VG-33 ve VG-93 (0013, 0014), NFR-11 ve VG-38 (reddedilen denemelerin kaydı), NFR-14 (Türkçe sıralama); VG-06 kapsamı genişletildi (0016). E-posta, zamanlanmış görev ve Storage canlıda denendi.
* 1. sunuma (v2.1) göre: 14 fonksiyonel, 3 fonksiyonel olmayan ve 9 veri tabanı gereksinimi eklenmiş, 6 düşünülmeyen kısıt eklenmiş, tablo sayısı 29'dan 31'e çıkmıştır (Tablo 2.1).
* Çıkarılan: v3.1'deki gereksinim izlenebilirlik tabloları (Tablo 5.18, Tablo 6.4) yinelenmemiş; bunların yerine her gereksinimin karşılandığı tablo, fonksiyon veya ekran "Nerede" sütununda verilmiştir.
```

Bu bölümde önce birinci sunumdan sonra gereksinimlerde yapılan değişiklikler özetlenmiştir. Ardından v3.1'de tanımlanan gereksinimlerin final sürümündeki karşılanma durumu verilmiştir.

## 2.1 Birinci Sunumdan Sonra Eklenenler

Birinci sunum 02.11.2026'da gereksinim analizinin v2.1 sürümüyle yapılmıştır. Sunumdan sonra veri tabanı tasarımı v3.0 (06.11.2026) olarak hazırlanmış, sistem geliştirildikten sonra rapor v3.1 (04.12.2026) olarak güncellenmiştir. Final sürümünde gereksinim kimlikleri değişmemiş; 16–17.12.2026'da yapılan kapsam denetiminde gereksinimler uygulamaya karşı yeniden sınanmış ve bulunan açıklar kapatılmıştır.

Sunumdan sonra yapılan başlıca eklemeler şunlardır:

* **Kısıtlar:** Altı tipte üçer madde olmak üzere 18 kısıt tanımlanmış; düşünülmeyen kısıtlar 8'den 14'e çıkarılmıştır (KD-09 – KD-14: internetsiz saha, kullanıcı onayı, eşzamanlı düzenleme, e-posta, karakter kodlaması, dosya boyutu).
* **Giriş ve yetkilendirme:** Google ile giriş ve yönetici onayı (bekliyor, aktif, red) eklenmiş; sistemde parola ve parola özeti tutulmaması kararlaştırılmıştır (FR-59 – FR-64, VG-105, VG-113; FR-19, NFR-08 ve VG-102 güncellenmiştir).
* **Bildirim:** Vadesi yaklaşan periyodik kontroller için günlük e-posta hatırlatması ve gönderim kaydı eklenmiştir (FR-65, FR-66, NFR-19, VG-106, VG-107).
* **Çevrimdışı çalışma ve eşzamanlılık:** PWA kurulumu, çevrimdışı taslak, tekil istemci kimliğiyle eşitleme ve sürüm numarasıyla çakışma denetimi eklenmiştir (FR-67 – FR-72, NFR-17, VG-108 – VG-110).
* **Aktarım ve dosyalar:** Aktarımda karakter kodlaması (VG-111) ve dosya boyutu/türü sınırı (VG-112) eklenmiş; aktarım kaydı işlem ve satır düzeyine ayrılmıştır (VG-37a, VG-37b).
* **Yedekleme:** Anlık geri dönüş ücretli olduğundan NFR-12 "günlük tam yedek" olarak güncellenmiş, NFR-13 aylık geri yükleme denemesi olarak tanımlanmıştır.
* **Uyumluluk:** Tarayıcı ve 360 piksel telefon ekranı gereksinimi eklenmiştir (NFR-18).
* **v3.1 karşılaştırması:** Gereksinimler uygulamayla madde madde karşılaştırılmış; 15 gereksinimdeki sapma (FR-14, FR-22, FR-23, FR-25, FR-27, FR-29, FR-52 – FR-56, FR-58, FR-65, VG-111, NFR-13) düzeltilmiştir.
* **Final (16–17.12.2026):** Kapsam denetiminde bulunan açıklar 0011_butunluk.sql ve 0012_tamamlama.sql migrasyonlarıyla kapatılmıştır. Baca statüsü kilidi, kontrol sonucu/durumu kilidi, tek aktif hat, rapor tarihi kuralları, aynı gün aynı tür kontrol yasağı, dosya türü sınırı, VG-86 – VG-90 sorguları, imzalı PDF'in onaylı rapora bağlanması ve Google adının saklanması bunlar arasındadır. Uygulama tarafında çevrimdışı eşitleme hatası düzeltilmiş, Windows-1254 CSV desteği, kısaltmalı adres araması, sayfalı dışa aktarım ve cihaz değiştirme eklenmiştir.

Gereksinim sayılarının sürümlere göre değişimi Tablo 2.1'de verilmiştir.

Tablo: Sürümlere Göre Gereksinim Sayıları

| Gereksinim türü | 1. sunum (v2.1) | v3.1 | Final (v4.0) |
|---|---|---|---|
| Fonksiyonel (FR) | 58 | 72 (FR-01 – FR-72) | 72 |
| Fonksiyonel olmayan (NFR) | 16 | 19 (NFR-01 – NFR-19) | 19 |
| Veri tabanı (VG) | 105 | 114 (VG-01 – VG-113, VG-37a/b) | 114 |
| Kısıt (tip kısıtları + düşünülmeyen) | 26 (18 + 8) | 32 (18 + 14) | 32 (18 + 14) |
| Veri tabanı tabloları | 29 | 31 | 32 |

v3.1'den finale gereksinim sayısı değişmemiş, ancak gereksinimleri karşılayan veri tabanı nesneleri artmıştır. Bu değişim Tablo 2.2'de verilmiştir.

Tablo: v3.1'den Finale Veri Tabanı Nesnelerindeki Değişim

| Nesne | v3.1 | Final | Başlıca neden |
|---|---|---|---|
| Tetikleyici (public şeması) | 53 | 59 | Statü kilidi, kontrol bütünlüğü, rapor tarihi, imzalı PDF bağlama, kısaltma → adres anahtarı, hata kaydı koruması |
| Tetikleyici fonksiyonu | 20 | 25 | tg_baca_statu_kilit, tg_kontrol_butunluk, tg_rapor_tarih, tg_imzali_pdf_bagla, tg_kisaltma_degisti |
| Fonksiyon ve saklı yordam | 45 | 58 | fn_tamamlanmamis_yeni_baca, fn_olasi_mukerrer, fn_kontrol_detay_ozeti, sp_hata_kaydet, sp_adres_anahtarlarini_yenile, fn_vt_nesneleri, sınıf sunumu yordamları (geçici) |
| Dizin | 95 | 99 | ux_hat_aktif (tek aktif hat), hata_kaydi dizinleri |
| Migrasyon dosyası | 0001–0010 | 0001–0016 | 0011_butunluk, 0012_tamamlama, 0013_aktarim_alanlari, 0014_sinif_demo_ve_kalite, 0015_vt_nesneleri, 0016_il_ilce |

## 2.2 Final Gereksinim Analizi

Bu başlıkta v3.1'deki gereksinimler kısaltılmış metinleriyle verilmiştir. Öncelik sütununda Y yüksek, O orta, D düşük önceliği gösterir. Durum sütununda dört değer kullanılmıştır:

* **Karşılandı:** Gereksinim veri tabanında veya uygulamada gerçekleştirilmiş; otomatik testlerde ya da demo modunda sınanmıştır.
* **Kısmen:** Gereksinimin bir bölümü karşılanmış; eksik kalan bölüm notta belirtilmiştir.
* **Canlıda denenmedi:** Gerekli kod ve yapılandırma hazırdır, ancak canlı ortamda (Supabase, Brevo, GitHub Actions) uçtan uca denenmemiştir.
* **Gelecek çalışma:** Gereksinim karşılanmamış, sonraki çalışmaya bırakılmıştır.

"Nerede" sütununda tablo adları, `fn_`/`sp_` önekli fonksiyon ve yordamlar, `tg_` önekli tetikleyici fonksiyonları ve arayüz ekranları verilmiştir. Kontrol ayrıntı tabloları için "kilit" ifadesi `tg_kontrol_kilit`, `tg_detay_kilit` ve `tg_rapor_kilit` tetikleyicilerini belirtir.

### 2.2.1 Fonksiyonel gereksinimler

Müşteri, bina, baca ve kişi kayıtlarına ilişkin fonksiyonel gereksinimler Tablo 2.3'te verilmiştir.

Tablo: Fonksiyonel Gereksinimler – Kayıtlar (FR-01 – FR-19)

| Kimlik | Gereksinim (kısa) | Öncelik | Durum | Nerede |
|---|---|---|---|---|
| FR-01 | Müşteri tipi, ad/unvan, telefon, e-posta saklanır | Y | **Karşılandı** | `musteri` |
| FR-02 | Müşteri adı normalize edilmiş alanda da saklanır | Y | **Karşılandı** | `musteri.ad_normalize`, `tg_musteri_normalize` |
| FR-03 | Adres parçalı ve özgün metniyle saklanır | Y | **Karşılandı** | `bina` (`adres_ham`), Binalar ekranı |
| FR-04 | Adres kısaltmaları tablo ile açılır, normalize adres saklanır | Y | **Karşılandı** | `adres_kisaltma`, `fn_adres_normalize`, `tg_bina_normalize` |
| FR-05 | Aynı normalize adresle ikinci bina yok; benzerler listelenir | Y | **Karşılandı** | tekil dizin, `fn_benzer_bina_bul` (pg_trgm) |
| FR-06 | Rakım bina kaydında saklanır | Y | **Karşılandı** | `bina` |
| FR-07 | Binada birden çok baca; tesisat/abone no ve açıklama | Y | **Karşılandı** | `baca` |
| FR-08 | Mükerrer iki bina, bağlı kayıtlarıyla birleştirilir | O | **Karşılandı** | `sp_bina_birlestir`, Bina ayrıntı ekranı |
| FR-09 | Baca türü, konumu, statüsü, firmalar, MYK personeli, montaj tarihi | Y | **Karşılandı** | `baca`, `tg_baca_denetim` |
| FR-10 | Yakıcı cihaz bilgileri saklanır | Y | **Karşılandı** | `yakici_cihaz` |
| FR-11 | Isıl güç birimiyle saklanır; kcal/h otomatik hesaplanır | Y | **Karşılandı** | hesaplanan sütun `isil_guc_kcal_h`, `fn_kw_kcal` |
| FR-12 | Yatay ve dikey hat ölçüleri saklanır | Y | **Karşılandı** | `baca_hatti` |
| FR-13 | Direnç unsurları tür ve adetle ayrı satırda | Y | **Karşılandı** | `hat_direnc_unsuru` |
| FR-14 | Cihaz/hat değişince eski kayıt pasife alınır | Y | **Karşılandı** | `aktif_mi`, Baca ayrıntı ekranında "cihaz değiştir" (eski cihaz geçmişte) |
| FR-15 | Baca bileşenleri kontrollerde yeniden girilmez | Y | **Karşılandı** | Kontrol formu bacadan okur, `fn_rapor_goruntusu` |
| FR-16 | Firmalar unvan, tür, vergi no, iletişim ile saklanır | Y | **Karşılandı** | `firma` |
| FR-17 | Personel, MYK seviyesi, belge no ve geçerlilik | Y | **Karşılandı** | `personel` |
| FR-18 | Onay yetkisi ayrı alanda tutulur | Y | **Karşılandı** | `personel` (onay yetkisi alanı) |
| FR-19 | Google ile giriş; parola yok; kullanıcı personele bağlı | Y | **Karşılandı** | `kullanici` (`ad_soyad` Google adından, 0012), `tg_auth_yeni_kullanici` |

Kontrol kayıtları, çekiş hesabı, kontrol listesi ve sızdırmazlık testi gereksinimleri Tablo 2.4'te verilmiştir.

Tablo: Fonksiyonel Gereksinimler – Kontrol ve Ölçümler (FR-20 – FR-41)

| Kimlik | Gereksinim (kısa) | Öncelik | Durum | Nerede |
|---|---|---|---|---|
| FR-20 | Dört kontrol türü (RPR001–RPR004) | Y | **Karşılandı** | ENUM `kontrol_turu`, `fn_rapor_tipi_of` |
| FR-21 | Kontrolün talep, tarih, personel, sonuç ve durum bilgileri | Y | **Karşılandı** | `kontrol` |
| FR-22 | Yeni baca sırası: proje → montaj → sızdırmazlık, zincir bağı | Y | **Karşılandı** | `tg_kontrol_denetim`, `onceki_kontrol_id`; statü kilidi `tg_baca_statu_kilit` (0011) |
| FR-23 | Uygun onaylı proje olmadan montaj, onaylı montaj olmadan sızdırmazlık onayı yok | Y | **Karşılandı** | `tg_kontrol_denetim`, `tg_rapor_denetim`, `tg_baca_statu_kilit` |
| FR-24 | Sızdırmazlık "sağladı" onayında baca "mevcut" olur | O | **Karşılandı** | `tg_rapor_onay_sonrasi` |
| FR-25 | Periyodik yalnız mevcut bacada, aktif bileşenlerle | Y | **Karşılandı** | `tg_kontrol_denetim`, `tg_baca_statu_kilit` (statü elle değiştirilemez) |
| FR-26 | Notlar şablondan veya serbest, sıra numarasıyla | O | **Karşılandı** | `kontrol_notu`, `not_sablonu` |
| FR-27 | Kontrol standartları; türe göre varsayılanlar otomatik | Y | **Karşılandı** | `kontrol_standart`, `standart`, `sp_kontrol_kaydet` |
| FR-28 | Ek dosyalar konum, tür, boyut, özetle; dosya veri tabanı dışında | O | **Karşılandı** | `ek_dosya`, Supabase Storage (`ek-dosyalar` deposu); canlıda PDF yükleme ve imzalı bağlantı üretimi 17.12.2026'da denendi |
| FR-29 | Çekiş hesabı girdi/sonuçları saklanır; periyodikte zorunlu | Y | **Karşılandı** | `cekis_hesabi`, `tg_rapor_denetim` (arşiv muaf) |
| FR-30 | Yazılım, standart, tesisat, güzergâh, zeta vb. | Y | **Karşılandı** | `cekis_hesabi` |
| FR-31 | Çevre koşulları ve kabul edilen sıcaklıklar | Y | **Karşılandı** | `cekis_hesabi` |
| FR-32 | Tam/kısmi yük değerleri ayrı satırda | Y | **Karşılandı** | `cekis_yuk_degeri` |
| FR-33 | Basınç, sıcaklık, hız şartları ve sağlanma bilgisi | Y | **Karşılandı** | `cekis_yuk_degeri` |
| FR-34 | Simülasyon genel kararı ve uyarı metni | Y | **Karşılandı** | `cekis_hesabi.genel_sonuc`, `tg_cekis_genel_sonuc` |
| FR-35 | Kontrol listesi maddeleri sıra ve grupla tanım tablosunda | Y | **Karşılandı** | `kontrol_maddesi` (20 madde) |
| FR-36 | Her madde için U / U.D. / NU | Y | **Karşılandı** | `kontrol_madde_sonucu`, ENUM |
| FR-37 | U.D. maddede açıklama zorunlu | Y | **Karşılandı** | CHECK kısıtı (`kontrol_madde_sonucu`) |
| FR-38 | Liste maddeleri silinmez, pasife alınır | O | **Karşılandı** | `kontrol_maddesi.aktif_mi`, `tg_madde_aktif_denetim`, `veri_goruntusu` |
| FR-39 | Test cihazı marka, model, seri no, kalibrasyon | Y | **Karşılandı** | `sizdirmazlik_testi` |
| FR-40 | Test yöntemi, basınç, çap, uzunluk, kaçak değerleri | Y | **Karşılandı** | `sizdirmazlik_testi` |
| FR-41 | Test sonucu veri tabanında hesaplanır, elle değişmez | Y | **Karşılandı** | hesaplanan sütun `sizdirmazlik_testi.sonuc` |

Rapor, aktarım, sorgulama, yetkilendirme, bildirim ve çevrimdışı çalışma gereksinimleri Tablo 2.5'te verilmiştir.

Tablo: Fonksiyonel Gereksinimler – Rapor, Aktarım, Sorgu ve Entegrasyonlar (FR-42 – FR-72)

| Kimlik | Gereksinim (kısa) | Öncelik | Durum | Nerede |
|---|---|---|---|---|
| FR-42 | Rapor numarası veri tabanında: önek + yıl + 5 hane | Y | **Karşılandı** | `sp_rapor_no_uret` |
| FR-43 | Sıra tip/yıl bazında; eşzamanlı işlemde çakışma/atlama yok | Y | **Canlıda denenmedi** | `rapor_numara_sayaci` (satır kilidi ile artırım); eşzamanlı yük testi yapılmadı |
| FR-44 | Rapor no, tip, tarih, revizyon, durum, QR kodu, imzalı PDF, kaynak | Y | **Karşılandı** | `rapor`; imzalı PDF onaylı rapora otomatik bağlanır (`tg_imzali_pdf_bagla`, 0012) |
| FR-45 | Onay anındaki verilerin değişmez kopyası | Y | **Karşılandı** | `rapor.veri_goruntusu`, `fn_rapor_goruntusu` |
| FR-46 | Onaylı rapor değişmez; düzeltme revizyonla, eski revizyon geçersiz | Y | **Karşılandı** | kilit tetikleyicileri, `sp_revizyon_ac` |
| FR-47 | Yapan ≠ onaylayan; onaylayan yetkili ve aktif | Y | **Karşılandı** | `tg_kontrol_denetim`, `sp_raporu_onayla` |
| FR-48 | Doğrulama koduyla rapor geçerliliği sorgulanır | O | **Karşılandı** | `fn_rapor_dogrula` (anonim, canlıda denendi), Doğrula ekranı |
| FR-49 | Geçmiş raporlar CSV/XLSX şablonuyla toplu aktarılır | Y | **Karşılandı** | `sp_arsiv_satiri_aktar`, Aktarım ekranı |
| FR-50 | Aktarımda adres benzerliğine göre otomatik/elle/yeni eşleşme | Y | **Karşılandı** | `fn_benzer_bina_bul`, `sp_arsiv_elle_esle` |
| FR-51 | Farklı yazılmış aynı adres tek binada; geçmiş tek sorguda | Y | **Karşılandı** | `fn_bina_anahtar`, `fn_bina_gecmisi` |
| FR-52 | Arşiv kaynağı, özgün numara, satır sonucu ve hata mesajı | Y | **Karşılandı** | `aktarim_kaydi`, `aktarim_satiri` |
| FR-53 | Kontroller müşteri, adres, no, tarih, tür, sonuç, firma, personele göre aranır | Y | **Karşılandı** | `v_kontrol_liste` (personel/firma 0012), kısaltmalı arama, Kontroller ekranı |
| FR-54 | Vadesi yaklaşan/geçen bacalar listelenir | O | **Karşılandı** | `fn_yaklasan_periyodik`, Hatırlatma ekranı |
| FR-55 | Firma, personel, dönem, sonuç bazında istatistik | O | **Karşılandı** | `fn_istatistik`, İstatistik ekranı |
| FR-56 | Sorgu sonucu XLSX/CSV, tek rapor JSON/XML | O | **Karşılandı** | `lib/xlsx-io.js`, `lib/liste.js` (1000'er satırlık sayfalı dışa aktarım) |
| FR-57 | Dışa aktarımda ısıl güç kcal/h, isteğe bağlı kW | O | **Karşılandı** | `isil_guc_kcal_h`, dışa aktarım sütunları |
| FR-58 | Esgaz için talep kaynağına göre dönemsel liste | D | **Karşılandı** | Kontroller ekranı filtresi; arşivde talep kaynağı/firma eşleşmesi |
| FR-59 | Google hesabıyla giriş | Y | **Karşılandı** | Supabase Auth, Giriş ekranı (canlıda denendi) |
| FR-60 | İlk girişte "bekliyor" kaydı; veri gösterilmez | Y | **Karşılandı** | `tg_auth_yeni_kullanici`, `fn_aktif_mi`, RLS (canlıda denendi) |
| FR-61 | Yönetici onaylar (personel + rol) veya reddeder | Y | **Karşılandı** | `sp_kullanici_onayla`, `sp_kullanici_reddet`, Kullanıcılar ekranı |
| FR-62 | Yetkilendirme veri tabanı düzeyinde | Y | **Karşılandı** | 64 RLS politikası, `fn_yetki_zorunlu` |
| FR-63 | Pasif kullanıcının erişimi derhal kesilir | O | **Karşılandı** | `sp_kullanici_durum_ayarla`, `fn_aktif_mi` |
| FR-64 | Onay, red, rol, personel bağlama günlükte | Y | **Karşılandı** | `islem_logu` (`tg_islem_logu`) |
| FR-65 | Vadesi yaklaşan bacalar için günlük e-posta | O | **Karşılandı** | `sp_hatirlatma_planla`, Edge Function `eposta-gonder`, pg_cron; Brevo ile gönderim canlıda doğrulandı |
| FR-66 | Gönderim kaydı, yeniden deneme, aynı vadeye tek e-posta | O | **Karşılandı** | `eposta_kaydi` (tekillik kısıtı, çift gönderim kilidi); kayıt demoda çalışır |
| FR-67 | PWA olarak kurulabilir | O | **Karşılandı** | `manifest.webmanifest`, service worker |
| FR-68 | Çevrimdışı taslak; liste, ölçü, notlar cihazda | Y | **Karşılandı** | `lib/offline.js` (IndexedDB), Taslaklar ekranı |
| FR-69 | Bağlantı gelince otomatik gönderim; tekil kimlik, mükerrer yok | Y | **Karşılandı** | `sp_taslak_esitle`, `uq_kontrol_istemci`, `uq_esitleme_istemci` |
| FR-70 | Onaylı/değişmiş kayıtla çakışmada uyarı, taslak kaybolmaz | O | **Karşılandı** | `sp_kontrol_kaydet` (CAKISMA yanıtı), `esitleme_kaydi` |
| FR-71 | Eşzamanlı düzenlemede sonraki kaydeden uyarılır | O | **Karşılandı** | `kontrol.surum`, `tg_surum_denetimi` (VT013) |
| FR-72 | Bekleyen taslak sayısı görünür | D | **Karşılandı** | sol menü sayacı, Taslaklar ekranı |

### 2.2.2 Fonksiyonel olmayan gereksinimler

Fonksiyonel olmayan gereksinimlerin karşılanma durumu Tablo 2.6'da verilmiştir. Başarım ölçümleri yalnız PGlite (PostgreSQL 18.6) üzerinde, 50.000 bina ve 150.000 kontrol kaydıyla yapılmıştır; canlı Supabase veri tabanında başarım ölçülmemiştir.

Tablo: Fonksiyonel Olmayan Gereksinimler

| Kimlik | Gereksinim (kısa) | Öncelik | Durum | Nerede / not |
|---|---|---|---|---|
| NFR-01 | Tek rapor sorgusu ≤ 0,5 s (150.000 kontrol) | – | **Kısmen** | PGlite'ta doğrulama sorgusu 3 ms; canlıda ölçülmedi |
| NFR-02 | Benzer adres araması ≤ 2 s (50.000 adres) | – | **Kısmen** | trigram dizini; PGlite'ta metin araması saniyeler düzeyinde; canlıda ölçülmedi |
| NFR-03 | Geçmiş kontrol sorguları ≤ 2 s | – | **Kısmen** | PGlite'ta tarih aralığı 129 ms, bina geçmişi 2 ms; tam sayım RLS iyileştirmesiyle 13 s'den ~1 s'ye indi (0012); canlıda ölçülmedi |
| NFR-04 | 10 yıllık veri (150.000 kontrol) başarım kaybı olmadan | – | **Kısmen** | 99 dizin; yalnız PGlite'ta 150.000 kontrolle denendi |
| NFR-05 | 10 eşzamanlı kullanıcı, mükerrer numara 0 | – | **Canlıda denenmedi** | sayaç satır kilidi ve `surum` hazır; çok kullanıcılı deneme yapılmadı |
| NFR-06 | Bütünlük kuralları veri tabanı düzeyinde | – | **Karşılandı** | 61 CHECK, 23 UNIQUE, 45 yabancı anahtar, 59 tetikleyici; 69 otomatik test |
| NFR-07 | Çok adımlı işlemler bölünmez | – | **Karşılandı** | `sp_` yordamları tek işlemde; aktarımda satır başına SAVEPOINT |
| NFR-08 | Parola saklanmaz; bağlantı ve yedek şifreli | – | **Kısmen** | parola yok, bağlantı TLS; gpg ile şifreli yedek iş akışı canlıda çalıştırılmadı |
| NFR-09 | Her rol yalnız Tablo 5.17'deki erişime sahip | – | **Karşılandı** | RLS politikaları, `fn_rol_var`; yetki testleri |
| NFR-10 | KVKK: TC kimlik no yok; günlük yalnız yöneticiye açık | – | **Karşılandı** | şemada TC kimlik alanı yok; `islem_logu` RLS |
| NFR-11 | Her değişiklik kullanıcı, zaman, önceki/sonraki hâliyle kayıtlı | – | **Karşılandı** | `tg_islem_logu` (satır günlüğü), kontrol ayrıntısı özet satırı; hata verip geri alınan denemeler `hata_kaydi` tablosuna `sp_hata_kaydet` ile ayrıca yazılır (0014; İşlem günlüğü → Reddedilen denemeler) |
| NFR-12 | Günlük tam yedek, 30 gün saklama | – | **Canlıda denenmedi** | GitHub Actions iş akışı hazır; sırlar tanımlanmadı |
| NFR-13 | Aylık geri yükleme denemesi | – | **Canlıda denenmedi** | aylık geri yükleme iş akışı hazır; çalıştırılmadı |
| NFR-14 | Türkçe saklama, sıralama, büyük/küçük harf; GG.AA.YYYY, virgül | – | **Karşılandı** | UTF-8 saklama, `fn_tr_sade`, ad/adres sütunlarında ICU `tr_siralama` harmanlaması (0014, canlıda kuruldu); arayüzde GG.AA.YYYY ve virgül; makine okuması için JSON/XML dışa aktarımda tarih ISO biçimindedir |
| NFR-15 | Hata iletileri Türkçe ve açıklayıcı | – | **Karşılandı** | VT001–VT015 kodları; tüm CHECK kısıtları için Türkçe ileti |
| NFR-16 | Betiklerle boş sunucuya kurulum | – | **Karşılandı** | 0001–0016 migrasyonları; canlı Supabase'e kurulum ve iki güncelleme yapıldı |
| NFR-17 | Çevrimdışı taslak kopma/kapanmada kaybolmaz | – | **Karşılandı** | IndexedDB; her gönderim kendi `esitleme_kimligi` ile (aynı kontrolde ikinci düzenleme hatası düzeltildi); e2e senaryosu |
| NFR-18 | Chrome, Edge, Safari; masaüstü ve 360 px telefon | – | **Kısmen** | 360 px düzeni var; Edge ve Chromium tabanlı tarayıcılarla sınandı, Safari denenmedi |
| NFR-19 | Günde bir zamanlı görev, vade başına tek e-posta | – | **Karşılandı** | pg_cron işi (her gün 09.00) canlıda kuruldu ve çağrının başarılı döndüğü doğrulandı; aynı vadeye tek e-posta tekillik kısıtıyla |

### 2.2.3 Veri tabanı gereksinimleri

Saklanması gereken verilere ilişkin veri tabanı gereksinimleri Tablo 2.7'de verilmiştir.

Tablo: Veri Tabanı Gereksinimleri – Saklanacak Veriler (VG-01 – VG-38)

| Kimlik | Gereksinim (kısa) | Öncelik | Durum | Nerede |
|---|---|---|---|---|
| VG-01 | Müşteri tipi, ad/unvan, telefon, e-posta | Y | **Karşılandı** | `musteri` |
| VG-02 | Müşteri adının karşılaştırma biçimi | Y | **Karşılandı** | `musteri.ad_normalize` |
| VG-03 | Adres parçaları ve rakım | Y | **Karşılandı** | `bina` |
| VG-04 | Özgün adres metni değiştirilmeden | Y | **Karşılandı** | `bina.adres_ham` |
| VG-05 | Kısaltmaları açılmış standart adres | Y | **Karşılandı** | `bina.adres_normalize`, `fn_bina_anahtar` |
| VG-06 | Türkiye il/ilçe listesi hazır | Y | **Kısmen** | `il` (81 il); `ilce` Eskişehir ve komşu dört ilin (Ankara, Afyonkarahisar, Bilecik, Kütahya) 78 ilçesi (0016); diğer illerin ilçeleri Tanımlar → İlçeler ekranından eklenir |
| VG-07 | Baca bilgileri (yapı, tanım, tesisat, tür, konum, statü, firmalar, MYK) | Y | **Karşılandı** | `baca` |
| VG-08 | Yakıcı cihaz bilgileri | Y | **Karşılandı** | `yakici_cihaz` |
| VG-09 | Isıl güç birimiyle; kcal/h otomatik | Y | **Karşılandı** | hesaplanan sütun `isil_guc_kcal_h` |
| VG-10 | Yatay/dikey hat ölçüleri | Y | **Karşılandı** | `baca_hatti` |
| VG-11 | Hat direnç unsurları tür ve adetle | Y | **Karşılandı** | `hat_direnc_unsuru` |
| VG-12 | Değişen cihaz/hat geçmiş olarak korunur | Y | **Karşılandı** | `aktif_mi`; cihaz değiştirme (Baca ayrıntı ekranı) |
| VG-13 | Firma bilgileri; bir firma hem imalatçı hem montajcı | Y | **Karşılandı** | `firma` |
| VG-14 | Personel bilgileri ve MYK belgesi | Y | **Karşılandı** | `personel` |
| VG-15 | Onay yetkisi | Y | **Karşılandı** | `personel` |
| VG-16 | Kullanıcı: personel, ad, auth kimliği, e-posta, onay, rol, aktiflik, son giriş | Y | **Karşılandı** | `kullanici` (`ad_soyad` 0012), `sp_giris` |
| VG-17 | Kontrol bilgileri (talep, tarih, personel, sonuç, durum) | Y | **Karşılandı** | `kontrol` |
| VG-18 | Yeni baca sürecinde önceki kontrol bağı | Y | **Karşılandı** | `kontrol.onceki_kontrol_id` |
| VG-19 | Kontrolde uygulanan standartlar | Y | **Karşılandı** | `kontrol_standart` |
| VG-20 | Notlar sırasıyla; şablon veya serbest | O | **Karşılandı** | `kontrol_notu`, `not_sablonu` |
| VG-21 | Ek dosya üst verisi; dosya veri tabanı dışında | O | **Karşılandı** | `ek_dosya` (Storage'a yükleme canlıda denenmedi, bkz. FR-28) |
| VG-22 | Çekiş hesabı genel bilgileri | Y | **Karşılandı** | `cekis_hesabi` |
| VG-23 | Çevre koşulları | Y | **Karşılandı** | `cekis_hesabi` |
| VG-24 | Tam/kısmi yük değerleri | Y | **Karşılandı** | `cekis_yuk_degeri` |
| VG-25 | Yük durumuna göre hesap sonuçları ve şartlar | Y | **Karşılandı** | `cekis_yuk_degeri` |
| VG-26 | Genel karar, uyarı, hesap dökümü dosyası | Y | **Karşılandı** | `cekis_hesabi`, `ek_dosya` |
| VG-27 | Kontrol maddeleri sıra, metin, bölüm, başlangıç tarihi | Y | **Karşılandı** | `kontrol_maddesi` |
| VG-28 | Madde sonuçları ve U.D. açıklaması | Y | **Karşılandı** | `kontrol_madde_sonucu` |
| VG-29 | Sızdırmazlık testi cihazı, ölçümleri ve sonucu | Y | **Karşılandı** | `sizdirmazlik_testi` |
| VG-30 | Rapor no, tip, tarih, revizyon, durum, QR, imzalı dosya, kaynak | Y | **Karşılandı** | `rapor`, `tg_imzali_pdf_bagla` (0012) |
| VG-31 | Onay anındaki değişmez kopya | Y | **Karşılandı** | `rapor.veri_goruntusu` |
| VG-32 | Tip ve yıl başına son sıra numarası | Y | **Karşılandı** | `rapor_numara_sayaci` |
| VG-33 | Adres kısaltmaları genişletilebilir liste | Y | **Karşılandı** | `adres_kisaltma`, Tanımlar ekranı; kısaltma eklenince/değişince `tg_95_anahtar_yenile` var olan binaların adres anahtarını yeniden hesaplar, çakışanı mükerrer adayı olarak bildirir (0014) |
| VG-34 | Standartlar ve varsayılan oldukları türler | Y | **Karşılandı** | `standart` |
| VG-35 | Hazır not metinleri | O | **Karşılandı** | `not_sablonu` |
| VG-36 | Ayarlanabilir sistem değerleri (periyot, hatırlatma, eşikler, kalibrasyon) | O | **Karşılandı** | `sistem_parametresi`, `fn_param_sayi` |
| VG-37a | Aktarım işlemi başına dosya, kullanıcı, zaman | Y | **Karşılandı** | `aktarim_kaydi` |
| VG-37b | Aktarım satırı sonucu, hata, eşleşen bina, benzerlik | Y | **Karşılandı** | `aktarim_satiri` |
| VG-38 | Her değişikliğin önceki/sonraki hâli, kullanıcı ve zaman | Y | **Karşılandı** | `islem_logu`; kontrol ayrıntısı özet satırı; reddedilen denemeler `hata_kaydi` (bkz. NFR-11) |

İlişki, bütünlük, veri kalitesi ve veri geçmişi gereksinimleri Tablo 2.8'de verilmiştir.

Tablo: Veri Tabanı Gereksinimleri – İlişkiler, Bütünlük ve Veri Geçmişi (VG-39 – VG-81)

| Kimlik | Gereksinim (kısa) | Öncelik | Durum | Nerede |
|---|---|---|---|---|
| VG-39 | İlçe ile, adres ilçeye bağlı | Y | **Karşılandı** | yabancı anahtarlar `ilce.il_id`, `bina.ilce_id` |
| VG-40 | Yapıda çok baca; baca tek yapıda | Y | **Karşılandı** | `baca.bina_id` |
| VG-41 | Bacaya birden çok cihaz | Y | **Karşılandı** | `yakici_cihaz.baca_id` |
| VG-42 | Bacada tek güncel yatay ve dikey hat; hatta çok direnç unsuru | Y | **Karşılandı** | kısmi tekil dizin `ux_hat_aktif` (0011) |
| VG-43 | Bacada çok kontrol; kontrol tek baca ve müşteride | Y | **Karşılandı** | `kontrol.baca_id`, `kontrol.musteri_id` |
| VG-44 | Müşteri kontrole bağlı | Y | **Karşılandı** | `kontrol.musteri_id` |
| VG-45 | Kontrolde tek geçerli rapor; revizyon önceki rapora bağlı | Y | **Karşılandı** | `rapor.onceki_rapor_id`, kısmi tekil dizin |
| VG-46 | Ayrıntı tablosu türüne uygun kontrolde | Y | **Karşılandı** | `tg_detay_tur_denetim` (VT008) |
| VG-47 | Bir projeye birden çok montaj kontrolü | O | **Karşılandı** | `onceki_kontrol_id` (tekil değil) |
| VG-48 | Kontrol–standart çoka çok | Y | **Karşılandı** | `kontrol_standart` |
| VG-49 | Personel firmaya, kullanıcı personele bağlı | Y | **Karşılandı** | `personel.firma_id`, `kullanici.personel_id` |
| VG-50 | Rapor no tekil; aynı no yalnız revizyonlarda, tek geçerli revizyon | Y | **Karşılandı** | UNIQUE (`rapor_no`, `revizyon_no`), kısmi tekil dizin |
| VG-51 | Numara biçimi ve önek–tip uyumu | Y | **Karşılandı** | CHECK, `sp_rapor_no_uret` |
| VG-52 | Numara veri tabanında; eşzamanlıda tekrar/atlama yok; yıllık sıfırlanır | Y | **Canlıda denenmedi** | `sp_rapor_no_uret` (`INSERT … ON CONFLICT DO UPDATE` satır kilidi); eşzamanlılık testi yok |
| VG-53 | Rapor tipi–kontrol türü uyumu | Y | **Karşılandı** | `tg_rapor_denetim` (VT005) |
| VG-54 | Talep ≤ muayene ≤ rapor ≤ bugün | Y | **Karşılandı** | `tg_kontrol_butunluk`, `tg_rapor_tarih` (0011, arşiv dahil) |
| VG-55 | Yeni baca süreç sırası | Y | **Karşılandı** | `tg_kontrol_denetim`, `tg_baca_statu_kilit` (0011) |
| VG-56 | Türün baca statüsüne uygunluğu; sızdırmazlık onayında "mevcut" | Y | **Karşılandı** | `tg_kontrol_denetim`, `tg_rapor_onay_sonrasi`, `tg_baca_statu_kilit` |
| VG-57 | Sonuçlar çelişmez (U.D. madde, çekiş, test) | Y | **Karşılandı** | `fn_kontrol_sonuc_hesapla` (istemciye kapalı), `tg_kontrol_butunluk` (0011) |
| VG-58 | Test sonucu otomatik | Y | **Karşılandı** | hesaplanan sütun `sizdirmazlik_testi.sonuc` |
| VG-59 | U.D. maddede açıklama zorunlu | Y | **Karşılandı** | CHECK kısıtı |
| VG-60 | Yapan ≠ onaylayan; onaylayan yetkili ve aktif | Y | **Karşılandı** | `tg_kontrol_denetim` (VT006) |
| VG-61 | Zorunlu bilgiler tamamlanmadan onay yok | Y | **Karşılandı** | `tg_rapor_denetim` (VT011) |
| VG-62 | Onaylı rapor ve bağlı veri değişmez; düzeltme revizyonla | Y | **Karşılandı** | `tg_rapor_kilit`, `tg_kontrol_kilit`, `tg_detay_kilit`, `sp_revizyon_ac` |
| VG-63 | Aynı gün aynı türde ikinci kontrol yok; türde tek açık kontrol | Y | **Karşılandı** | `tg_kontrol_butunluk` (0011), kısmi tekil dizin |
| VG-64 | Ölçüler pozitif ve makul aralıkta; uzunluk ≥ etkili yükseklik | Y | **Karşılandı** | CHECK kısıtları |
| VG-65 | MYK seviyesi varsa belge no zorunlu; bacadaki MYK personeli uygun seviyede | Y | **Karşılandı** | CHECK, `tg_baca_denetim` |
| VG-66 | Kalibrasyonu geçersiz cihazla test kaydedilmez | Y | **Karşılandı** | `tg_detay_tur_denetim` / kalibrasyon denetimi (VT007), `kalibrasyon_gecerlilik_gun` |
| VG-67 | Şahsi talep değilse talep eden firma zorunlu | Y | **Karşılandı** | CHECK (`kontrol`) |
| VG-68 | Telefon 0 ile 11 hane; e-posta biçimi | O | **Karşılandı** | CHECK kısıtları |
| VG-69 | Kapalı değer kümeleri | Y | **Karşılandı** | 32 ENUM tipi |
| VG-70 | İhlalde tam geri alma ve Türkçe ileti | Y | **Karşılandı** | VT001–VT015, CHECK iletileri |
| VG-71 | Aynı standart adresle ikinci bina yok | Y | **Karşılandı** | tekil dizin (`adres_normalize`) |
| VG-72 | Benzer adresler olası mükerrer olarak listelenir | Y | **Karşılandı** | `fn_benzer_bina_bul`, yeni bina formu uyarısı |
| VG-73 | Aynı müşteri/firmanın farklı yazımı engellenir veya uyarılır | O | **Karşılandı** | `ad_normalize`, `tg_firma_normalize`, `fn_olasi_mukerrer` (0012) |
| VG-74 | Mükerrer adresler bağlı kayıtlarla birleştirilir, günlüğe yazılır | O | **Karşılandı** | `sp_bina_birlestir` (VT010), `islem_logu` |
| VG-75 | Isıl güç birimsiz kaydedilmez | Y | **Karşılandı** | NOT NULL / CHECK |
| VG-76 | Telefon tek biçime temizlenir | O | **Karşılandı** | `fn_telefon_duzelt` |
| VG-77 | Kalıcı silme yok; pasife alma, iptal | Y | **Karşılandı** | DELETE yetkisi yok, `sp_kontrol_iptal` |
| VG-78 | Onaylı rapor onay anındaki bilgileri gösterir | Y | **Karşılandı** | `rapor.veri_goruntusu` |
| VG-79 | Madde/standart değişince eski raporlar korunur | O | **Karşılandı** | `aktif_mi`, `veri_goruntusu` |
| VG-80 | Raporlar saklama süresince silinemez | Y | **Karşılandı** | DELETE yok, kilit tetikleyicileri |
| VG-81 | Değişiklik kayıtları yalnız yöneticiye açık, değiştirilemez | Y | **Karşılandı** | `islem_logu` RLS, `tg_log_degistirilemez` |

Sorgulama, aktarım, güvenlik ve v3.0 ile eklenen veri gereksinimleri Tablo 2.9'da verilmiştir.

Tablo: Veri Tabanı Gereksinimleri – Sorgu, Aktarım, Güvenlik ve Eklenenler (VG-82 – VG-113)

| Kimlik | Gereksinim (kısa) | Öncelik | Durum | Nerede |
|---|---|---|---|---|
| VG-82 | Bir adresin tüm kontrolleri (farklı yazımlar dahil) tarih sırasıyla | Y | **Karşılandı** | `fn_bina_gecmisi`; aramada kısaltmalar açılır |
| VG-83 | Kontroller müşteri, adres, no, tarih, tür, sonuç, firma, personele göre aranır | Y | **Karşılandı** | `v_kontrol_liste` (personel/firma 0012) |
| VG-84 | Periyodu geçmiş/dolacak bacalar | O | **Karşılandı** | `fn_yaklasan_periyodik` |
| VG-85 | Montaj firması bazında uygun/uygun değil oranları | O | **Karşılandı** | `fn_istatistik` (`montajci_firma`) |
| VG-86 | En sık U.D. maddeler, tür ve yıl bazında | O | **Karşılandı** | `fn_istatistik` (`sik_uygunsuzluk_tur_yil`) |
| VG-87 | Mühendis bazında aylık kontrol ve ortalama onay süresi | D | **Karşılandı** | `fn_istatistik` (`muhendis_aylik`) |
| VG-88 | Tamamlanmamış yeni baca süreçleri (90 gün) | O | **Karşılandı** | `fn_tamamlanmamis_yeni_baca` (0012), `yeni_baca_bekleme_gun` |
| VG-89 | Isıl güç aralığı ve yakıta göre çekiş uygunluk oranı | D | **Karşılandı** | `fn_istatistik` (`cekis_uygunluk`) |
| VG-90 | Olası mükerrer adres ve müşteri kayıtları | O | **Karşılandı** | `fn_olasi_mukerrer` (0012) |
| VG-91 | Doğrulama koduyla geçerlilik ve özet | O | **Karşılandı** | `fn_rapor_dogrula` |
| VG-92 | Gaz dağıtım şirketi talepli, dönemde onaylanan kontroller | D | **Karşılandı** | Kontroller ekranı filtresi, `fn_istatistik` (`talep_kaynagi`); arşivde talep kaynağı/firma |
| VG-93 | Aktarım şablonunda en az belirtilen alanlar | Y | **Karşılandı** | `aktarim_satiri`, `sp_arsiv_satiri_aktar`; Excel/CSV şablonu ve doğrudan Word (.docx) aktarımı cihaz, hat ölçüsü, rakım ve imalatçı/montajcı firmayı da yazar (0013) |
| VG-94 | Benzerlik eşiklerine göre bağla/elle onay/yeni adres | Y | **Karşılandı** | `sp_arsiv_satiri_aktar`, `benzerlik_ayni_esigi`, `benzerlik_uyari_esigi` |
| VG-95 | Arşiv raporu onaylı ve arşiv kaynaklı; özgün no korunur | Y | **Karşılandı** | `rapor.kaynak = 'ARSIV'` |
| VG-96 | Aktarım sonrası sıra arşivdeki en büyük numaradan devam eder | Y | **Karşılandı** | `rapor_numara_sayaci` (`greatest`) |
| VG-97 | Hatalı satır aktarımı durdurmaz | Y | **Karşılandı** | satır başına SAVEPOINT |
| VG-98 | XLSX/CSV liste, JSON/XML tek rapor; ısıl güç kcal/h | O | **Karşılandı** | `lib/xlsx-io.js`, `lib/liste.js` (sayfalı dışa aktarım) |
| VG-99 | Rol tabanlı erişim (Tablo 5.17) | Y | **Karşılandı** | 64 RLS politikası (+2 Storage) |
| VG-100 | Hiçbir rolde silme yetkisi yok | Y | **Karşılandı** | DELETE politikası ve yetkisi yok |
| VG-101 | Onay, revizyon, arşiv aktarımı yalnız yetkili rolde ve kurallarla | Y | **Karşılandı** | `sp_raporu_onayla`, `sp_revizyon_ac`, `sp_arsiv_satiri_aktar`, `fn_yetki_zorunlu` |
| VG-102 | Google ile giriş, parola yok; bağlantı ve yedek şifreli | Y | **Kısmen** | parola yok, TLS bağlantı; şifreli yedek canlıda çalıştırılmadı |
| VG-103 | TC kimlik no yok; kişisel veriler yalnız yetkili rollerde | Y | **Karşılandı** | şema, RLS |
| VG-104 | Günlük yedek, 30 gün saklama, aylık geri yükleme | Y | **Canlıda denenmedi** | GitHub Actions iş akışları hazır; sırlar tanımlanmadı |
| VG-105 | Onay durumu, onaylayan, zaman; onaysız kullanıcıya veri yok | Y | **Karşılandı** | `kullanici`, `fn_aktif_mi`; `fn_kontrol_sonuc_hesapla` istemciye kapalı (0011) |
| VG-106 | E-posta gönderim kaydı (alıcı, konu, vade, durum, hata, deneme) | O | **Karşılandı** | `eposta_kaydi`; gönderim canlıda doğrulandı |
| VG-107 | Aynı baca, alıcı ve vadeye tek e-posta kaydı | O | **Karşılandı** | `eposta_kaydi` tekillik kısıtı, çift gönderim kilidi |
| VG-108 | Çevrimdışı taslakta tekil istemci kimliği | Y | **Karşılandı** | `uq_kontrol_istemci`, `uq_esitleme_istemci` |
| VG-109 | Kontrol ve raporda sürüm numarası; uyuşmazlıkta red | O | **Karşılandı** | `surum`, `tg_surum_denetimi` (VT013) |
| VG-110 | Eşitleme denemesi sonucu ve ayrıntıları | D | **Karşılandı** | `esitleme_kaydi` |
| VG-111 | Aktarımda karakter kodlaması denetimi; bozuk satır HATALI | O | **Karşılandı** | `lib/xlsx-io.js`: UTF-8 ve Windows-1254 kabul edilir (gereksinimden genişletilmiştir) |
| VG-112 | Ek dosya ≤ 20 MB; yalnız PDF, JPG, PNG | O | **Karşılandı** | CHECK `boyut_bayt`, `ck_ek_dosya_tur` (0011), Storage MIME sınırı |
| VG-113 | Kullanıcı onay, red, rol, personel değişiklikleri günlükte | Y | **Karşılandı** | `islem_logu` (`kullanici` tablosu) |

## 2.3 Karşılanma Özeti

Tablo 2.3 – Tablo 2.9'daki durumların gereksinim türüne göre dağılımı Tablo 2.10'da verilmiştir.

Tablo: Gereksinimlerin Karşılanma Durumu Özeti

| Gereksinim türü | Karşılandı | Kısmen | Canlıda denenmedi | Gelecek çalışma | Toplam |
|---|---|---|---|---|---|
| Fonksiyonel (FR) | 71 | 0 | 1 | 0 | 72 |
| Fonksiyonel olmayan (NFR) | 10 | 6 | 3 | 0 | 19 |
| Veri tabanı (VG) | 110 | 2 | 2 | 0 | 114 |
| Toplam | 191 | 8 | 6 | 0 | 205 |

Gereksinimlerin 191'i (%93,2) karşılanmıştır. "Kısmen" olarak işaretlenen 8 gereksinimin beşi ölçüm gerektiren fonksiyonel olmayan gereksinimlerdir: başarım hedefleri (NFR-01–NFR-04) yalnız PGlite üzerinde, tarayıcı uyumluluğu (NFR-18) yalnız Edge ve Chromium tabanlı tarayıcılarla sınanmıştır. NFR-08 ve VG-102'de şifreli yedek iş akışı hazırdır, canlıda çalıştırılmamıştır. VG-06'da 81 il ile Eskişehir ve komşu dört ilin ilçeleri tanımlıdır; diğer illerin ilçeleri Tanımlar ekranından eklenir.

"Canlıda denenmedi" olarak işaretlenen 6 gereksinim iki gruptadır: yedekleme ve geri yükleme (NFR-12, NFR-13, VG-104) ile eşzamanlı rapor numarası üretimi (FR-43, NFR-05, VG-52). Yedekleme iş akışları GitHub gizli değişkenleri tanımlanınca çalışır; eşzamanlılık için sayaç satır kilidi kullanılmaktadır, ancak çok kullanıcılı yük testi yapılmamıştır. E-posta bildirimi (FR-65, FR-66, NFR-19, VG-106, VG-107) ve Storage'a dosya yükleme (FR-28) 17.12.2026'da canlıda denenerek "Karşılandı" durumuna alınmıştır.
