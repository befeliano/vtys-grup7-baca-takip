# 6. Veri Tabanı Tasarımı (E/R Diyagramı)

Bu bölüm, Beşinci Bölüm'deki veri tabanı gereksinimlerinden türetilen ve geliştirilen sistemde **çalışan** veri tabanı tasarımını verir. v3.0'daki taslak tasarım, geliştirme sırasında bu final hâline getirilmiştir. Diyagramlar elle çizilmemiştir: migrasyon dosyaları bir PostgreSQL motoruna kurulmuş, tablo, sütun, tip, anahtar, tekillik ve boş olabilirlik bilgileri sistem kataloğundan (`pg_attribute`, `pg_constraint`) okunmuş ve diyagramlar bu bilgiden üretilmiştir. Böylece şekil ile kod arasında fark kalmaz. Üretici araç proje klasöründedir (`tools/er/`); şema değiştiğinde tek komutla yeniden çizilir.

Final tasarımın özeti: **31 tablo, 305 sütun, 44 yabancı anahtar ilişkisi**.

## 6.1 Gösterim ve Adlandırma

Her kutu bir tablodur. Üst bantta tablo adı, altında sütunlar, sütunun yanında veri tipi yer alır. Rozetlerin anlamları:

* **PK:** birincil anahtar.
* **FK:** yabancı anahtar.
* **U:** tekil (UNIQUE).
* **N:** boş değer alabilir (NULL).
* **G:** veri tabanının hesapladığı sütun (GENERATED); elle yazılamaz.

Eğik yazılan tipler, kapalı değer kümesi olan ENUM tipleridir (ör. `kontrol_turu`, `madde_sonucu`). Çizgi uçları kardinaliteyi gösterir: çatal "çok", çift çizgi "bir (zorunlu)", daire ve çizgi "sıfır ya da bir". Kesik çizgi isteğe bağlı (boş olabilen) yabancı anahtardır. Başka şekilde ayrıntılandırılan tablolar kesik çerçeveli küçük kutu olarak gösterilir.

**Adlandırma.** Tablo ve sütun adları veri tabanındaki hâliyle, küçük harf ve alt çizgiyle (`snake_case`) yazılmıştır (ör. `kontrol_madde_sonucu`, `muayene_tarihi`). PostgreSQL tırnaksız adları küçük harfe çevirdiği için bu biçim, sorgularda tırnak gerektirmeyen tek tutarlı biçimdir. v3.0'daki `KontrolMaddeSonucu` / `muayeneTarihi` gösterimiyle bire bir eşleşir. Türkçe karakter kullanılmamıştır.

Tablo: Tasarımdaki Tablolar ve Grupları

| Grup | Tablolar | Sayı |
|---|---|---|
| Adres, kişi ve kurum (Şekil 6.2) | `il`, `ilce`, `bina`, `adres_kisaltma`, `musteri`, `firma`, `personel`, `kullanici` | 8 |
| Baca ve bileşenler (Şekil 6.3) | `baca`, `yakici_cihaz`, `baca_hatti`, `hat_direnc_unsuru` | 4 |
| Kontrol ve ayrıntılar (Şekil 6.4) | `kontrol`, `cekis_hesabi`, `cekis_yuk_degeri`, `sizdirmazlik_testi`, `kontrol_madde_sonucu`, `kontrol_maddesi`, `kontrol_standart`, `standart` | 8 |
| Rapor, aktarım ve sistem (Şekil 6.5) | `rapor`, `rapor_numara_sayaci`, `kontrol_notu`, `not_sablonu`, `ek_dosya`, `aktarim_kaydi`, `aktarim_satiri`, `sistem_parametresi`, `islem_logu` | 9 |
| v3.0 ile eklenenler (Şekil 6.6) | `esitleme_kaydi`, `eposta_kaydi` | 2 |

## 6.2 Genel Bakış

Şekil 6.1, 31 tablonun tamamını ve 44 ilişkiyi tek sayfada gösterir. Sütunlar yer kaplamasın diye yalnız tablo adları ve sütun sayıları verilmiştir. Kutular, ayrıntılı diyagramlarındaki grupların renkleriyle kümelenmiştir. Tasarımın merkezinde `kontrol` tablosu vardır: bir yanda bina–baca–cihaz zinciri, öbür yanda ayrıntılar (çekiş hesabı, kontrol listesi, sızdırmazlık testi, standart, not, dosya) ve rapor bulunur.

> Şekil 6.1 Final E/R diyagramı — genel bakış (docs/er/sekil_G.png)

## 6.3 Adres, Kişi ve Kurum Tabloları

Şekil 6.2'de adres zinciri (`il`, `ilce`, `bina`), adres kısaltma tanımı ile müşteri, firma, personel ve kullanıcı tabloları görülür. `bina` tablosunda adres iki biçimde saklanır: `adres_ham` girilen özgün metni, `adres_normalize` ise kısaltmaları açılmış ve Türkçe karakterleri sadeleştirilmiş karşılaştırma anahtarını tutar. (`ilce_id`, `adres_normalize`) çifti tekildir; aynı ilçede aynı adres ikinci kez kaydedilemez. `adres_normalize` tetikleyiciyle üretilir. `musteri.ad_normalize` ve `firma.unvan_normalize` alanları da aynı amaçla tetikleyiciyle doldurulur. `kullanici` tablosunda parola yoktur: Google girişiyle gelen kimlik `auth_kullanici_id` alanında tutulur. `durum` alanı BEKLIYOR / AKTIF / RED değerini alır; `personel_id` ve `rol`, yönetici onaylayana kadar boş kalabilir. CHECK kısıtı, AKTIF bir kullanıcının personel ve rolü olmasını zorunlu kılar.

> Şekil 6.2 Adres, kişi ve kurum tabloları (docs/er/sekil_A.png)

## 6.4 Baca ve Bileşen Tabloları

Şekil 6.3'te baca ve bacaya bağlı cihaz, hat ve direnç unsuru tabloları gösterilmiştir. `baca`; binaya, imalatçı ve montajcı firmaya, MYK Seviye-3 ve Seviye-4 personeline bağlıdır. Firma ve personel bağları, bilgi her zaman bilinmediğinden isteğe bağlıdır. Isıl güç girildiği değer ve birimle saklanır; `isil_guc_kcal_h` hesaplanan sütundur (kW × 859,845). Cihaz ve hat değiştiğinde eski kayıt silinmez, `aktif_mi` false yapılır. (`hat_id`, `unsur_tipi`) tekildir: aynı türdeki dirsekler tek satırda adetle tutulur.

> Şekil 6.3 Baca ve bileşen tabloları (docs/er/sekil_B.png)

## 6.5 Kontrol Tabloları ve Ayrıntıları

Şekil 6.4'te tasarımın merkezindeki `kontrol` tablosu ve ayrıntı tabloları gösterilmiştir. `kontrol`; bacaya, müşteriye, talep eden firmaya, yapan ve onaylayan personele ve kaydı açan kullanıcıya bağlıdır. `onceki_kontrol_id` alanı iki zincir kurar: yeni bacada proje → montaj → sızdırmazlık zinciri ve revizyon zinciri. Bu bağı tetikleyici kendisi doldurur ve denetler.

`cekis_hesabi` ve `sizdirmazlik_testi` tablolarında `kontrol_id` tekildir (1 : 0..1). Hangi ayrıntının hangi kontrol türüne bağlanabileceğini tetikleyici denetler. Kontrol–madde ve kontrol–standart çoka çok ilişkileri `kontrol_madde_sonucu` ve `kontrol_standart` ara tablolarıyla kurulmuştur; madde sonucu (U / UD / NU) ilişkinin üzerindeki alandır.

`cekis_yuk_degeri` tablosunun birincil anahtarı (`hesap_id`, `yuk_durumu`) çiftidir. `basinc_uygun`, `negatif_basinc_uygun` ve `sicaklik_uygun` işaretleri CHECK kısıtlarıyla ölçülen değere bağlanmıştır. `sizdirmazlik_testi.sonuc` ve `cekis_yuk_degeri.nominal_guc_kcal_h` hesaplanan sütunlardır.

Çevrimdışı çalışma için `istemci_kimligi` (tekil), eşzamanlı düzenleme denetimi için `surum` alanları kullanılır.

> Şekil 6.4 Kontrol tablosu ve ayrıntıları (docs/er/sekil_C.png)

## 6.6 Rapor, Aktarım ve Sistem Tabloları

Şekil 6.5'te rapor, aktarım ve sistem tabloları gösterilmiştir. `rapor` kontrole bire bir bağlıdır (`kontrol_id` tekil). (`rapor_no`, `revizyon_no`) çifti tekildir; `onceki_rapor_id` revizyon zincirini kurar. Aynı numaranın yalnızca bir onaylı sürümü olabilir; bu kural kısmi benzersiz dizinle sağlanır. Onayda `veri_goruntusu` (JSONB) alanına o anki tüm bilgilerin değişmez kopyası yazılır. `imzali_pdf_dosya_id` elektronik imzalı rapor PDF'ine (`ek_dosya`) bağlanır. Rapor numaraları `rapor_numara_sayaci` tablosundan, rapor tipi ve yıl başına çakışmasız verilir. `aktarim_kaydi` bir yükleme işlemini, `aktarim_satiri` her satırın sonucunu, eşleştirilen binayı ve oluşturulan kontrolü tutar. `islem_logu` her ekleme, güncelleme ve silme denemesini eski ve yeni değerle kaydeder; kendisi değiştirilemez.

> Şekil 6.5 Rapor, aktarım ve sistem tabloları (docs/er/sekil_D.png)

## 6.7 v3.0 ile Eklenen Tablolar

Şekil 6.6'da yeni gereksinimlerle eklenen iki tablo gösterilmiştir. `eposta_kaydi` her e-postanın alıcısını, durumunu, hata mesajını ve deneme sayısını saklar. (`baca_id`, `personel_id`, `planlanan_vade`) üçlüsü `UNIQUE NULLS NOT DISTINCT` ile tekildir; aynı vade için aynı kişiye ikinci kayıt açılamaz (VG-106, VG-107). `esitleme_kaydi` çevrimdışı taslakların gönderim sonucunu tutar; `istemci_kimligi` tekil olduğundan aynı taslak iki kez işlenmez (VG-108, VG-110).

> Şekil 6.6 v3.0 ile eklenen bildirim ve eşitleme tabloları (docs/er/sekil_E.png)

## 6.8 v3.0 Taslağından Final Tasarıma Değişiklikler

v3.0 raporundaki taslak tasarım, geliştirme sırasında Tablo 6.2'deki değişikliklerle final hâline getirilmiştir. Tablo sayısı (31) değişmemiş; değişiklikler sütun, tip ve ilişki düzeyinde kalmıştır.

Tablo: v3.0 Taslağından Final Tasarıma Değişiklikler

| Değişiklik | Gerekçe |
|---|---|
| Adlar `snake_case` olarak yazıldı | PostgreSQL'in tırnaksız ad kuralına uyum |
| Kapalı değer kümeleri `varchar` yerine 32 ENUM tipi oldu | Geçersiz değerin veri tabanına hiç girememesi |
| Hesaplanan sütunlar eklendi: `isil_guc_kcal_h`, `nominal_guc_kcal_h`, `sizdirmazlik_testi.sonuc` | Elle girilmemesi gereken değerlerin tutarlılığı (FR-11, FR-41) |
| `cekis_yuk_degeri` tablosuna `atesleme_guc_kw`, `yanma_havasi_debisi`, `hava_ihtiyaci`, sevk basınçları ile negatif basınç ve sıcaklık işaretleri eklendi | FR-32 ve FR-33'teki tüm yük değerlerinin karşılanması |
| `kontrol.revizyon_mu` ve `kontrol.olusturan_kullanici_id` eklendi | Revizyon ile süreç zincirinin ayrılması; kaydı açanın izlenmesi |
| `rapor.imzali_pdf_dosya_id`, `aktarim_satiri.olusturulan_kontrol_id` eklendi | İmzalı rapor dosyasına ve aktarılan satırın oluşturduğu kontrole bağ (FR-44, FR-52) |
| İlişki sayısı 41'den 44'e çıktı | Yukarıdaki üç yeni bağ (Tablo 6.3'te * ile işaretli) |

## 6.9 İlişkiler ve Kardinaliteler

Final tasarımdaki 44 yabancı anahtar Tablo 6.3'te listelenmiştir. Kardinalite, ana tablodaki bir kayda bağlanabilen çocuk kayıt sayısını gösterir. Bağ sütunu, çocuk kaydın ana kayıt olmadan var olup olamayacağını belirtir. Silme kuralı her ilişkide RESTRICT'tir; yalnızca işlem günlüğünün kullanıcı bağı SET NULL'dur. Pratikte kayıt silinmez (bkz. Bölüm 8.9).

Tablo: Yabancı Anahtar İlişkileri

| No | Çocuk tablo (alan) | Ana tablo | Kardinalite | Bağ | Silme |
|---|---|---|---|---|---|
| 1 | `aktarim_kaydi` (`kullanici_id`) | `kullanici` | 1 : N | Zorunlu | RESTRICT |
| 2 | `aktarim_satiri` (`aktarim_id`) | `aktarim_kaydi` | 1 : N | Zorunlu | RESTRICT |
| 3 | `aktarim_satiri` (`bina_id`) | `bina` | 1 : N | İsteğe bağlı | RESTRICT |
| 4 | `aktarim_satiri` (`olusturulan_kontrol_id`) * | `kontrol` | 1 : N | İsteğe bağlı | RESTRICT |
| 5 | `baca` (`bina_id`) | `bina` | 1 : N | Zorunlu | RESTRICT |
| 6 | `baca` (`imalatci_firma_id`) | `firma` | 1 : N | İsteğe bağlı | RESTRICT |
| 7 | `baca` (`montajci_firma_id`) | `firma` | 1 : N | İsteğe bağlı | RESTRICT |
| 8 | `baca` (`myk3_personel_id`) | `personel` | 1 : N | İsteğe bağlı | RESTRICT |
| 9 | `baca` (`myk4_personel_id`) | `personel` | 1 : N | İsteğe bağlı | RESTRICT |
| 10 | `baca_hatti` (`baca_id`) | `baca` | 1 : N | Zorunlu | RESTRICT |
| 11 | `baca_hatti` (`uretici_firma_id`) | `firma` | 1 : N | İsteğe bağlı | RESTRICT |
| 12 | `bina` (`ilce_id`) | `ilce` | 1 : N | Zorunlu | RESTRICT |
| 13 | `cekis_hesabi` (`kontrol_id`) | `kontrol` | 1 : 0..1 | Zorunlu | RESTRICT |
| 14 | `cekis_yuk_degeri` (`hesap_id`) | `cekis_hesabi` | 1 : N | Zorunlu | RESTRICT |
| 15 | `ek_dosya` (`kontrol_id`) | `kontrol` | 1 : N | Zorunlu | RESTRICT |
| 16 | `ek_dosya` (`yukleyen_id`) | `kullanici` | 1 : N | Zorunlu | RESTRICT |
| 17 | `eposta_kaydi` (`baca_id`) | `baca` | 1 : N | İsteğe bağlı | RESTRICT |
| 18 | `eposta_kaydi` (`personel_id`) | `personel` | 1 : N | İsteğe bağlı | RESTRICT |
| 19 | `esitleme_kaydi` (`kontrol_id`) | `kontrol` | 1 : N | İsteğe bağlı | RESTRICT |
| 20 | `esitleme_kaydi` (`kullanici_id`) | `kullanici` | 1 : N | Zorunlu | RESTRICT |
| 21 | `hat_direnc_unsuru` (`hat_id`) | `baca_hatti` | 1 : N | Zorunlu | RESTRICT |
| 22 | `ilce` (`il_id`) | `il` | 1 : N | Zorunlu | RESTRICT |
| 23 | `islem_logu` (`kullanici_id`) | `kullanici` | 1 : N | İsteğe bağlı | SET NULL |
| 24 | `kontrol` (`baca_id`) | `baca` | 1 : N | Zorunlu | RESTRICT |
| 25 | `kontrol` (`musteri_id`) | `musteri` | 1 : N | Zorunlu | RESTRICT |
| 26 | `kontrol` (`olusturan_kullanici_id`) * | `kullanici` | 1 : N | İsteğe bağlı | RESTRICT |
| 27 | `kontrol` (`onaylayan_personel_id`) | `personel` | 1 : N | İsteğe bağlı | RESTRICT |
| 28 | `kontrol` (`onceki_kontrol_id`) | `kontrol` | 1 : N | İsteğe bağlı | RESTRICT |
| 29 | `kontrol` (`talep_eden_firma_id`) | `firma` | 1 : N | İsteğe bağlı | RESTRICT |
| 30 | `kontrol` (`yapan_personel_id`) | `personel` | 1 : N | Zorunlu | RESTRICT |
| 31 | `kontrol_madde_sonucu` (`kontrol_id`) | `kontrol` | 1 : N | Zorunlu | RESTRICT |
| 32 | `kontrol_madde_sonucu` (`madde_id`) | `kontrol_maddesi` | 1 : N | Zorunlu | RESTRICT |
| 33 | `kontrol_notu` (`kontrol_id`) | `kontrol` | 1 : N | Zorunlu | RESTRICT |
| 34 | `kontrol_notu` (`not_id`) | `not_sablonu` | 1 : N | İsteğe bağlı | RESTRICT |
| 35 | `kontrol_standart` (`kontrol_id`) | `kontrol` | 1 : N | Zorunlu | RESTRICT |
| 36 | `kontrol_standart` (`standart_id`) | `standart` | 1 : N | Zorunlu | RESTRICT |
| 37 | `kullanici` (`onaylayan_id`) | `kullanici` | 1 : N | İsteğe bağlı | RESTRICT |
| 38 | `kullanici` (`personel_id`) | `personel` | 1 : 0..1 | İsteğe bağlı | RESTRICT |
| 39 | `personel` (`firma_id`) | `firma` | 1 : N | Zorunlu | RESTRICT |
| 40 | `rapor` (`imzali_pdf_dosya_id`) * | `ek_dosya` | 1 : N | İsteğe bağlı | RESTRICT |
| 41 | `rapor` (`kontrol_id`) | `kontrol` | 1 : 0..1 | Zorunlu | RESTRICT |
| 42 | `rapor` (`onceki_rapor_id`) | `rapor` | 1 : N | İsteğe bağlı | RESTRICT |
| 43 | `sizdirmazlik_testi` (`kontrol_id`) | `kontrol` | 1 : 0..1 | Zorunlu | RESTRICT |
| 44 | `yakici_cihaz` (`baca_id`) | `baca` | 1 : N | Zorunlu | RESTRICT |

## 6.10 Gereksinim ve Tasarım Eşleşmesi

Her tablonun dayandığı veri tabanı gereksinimleri Tablo 6.4'te verilmiştir. Bütünlük, kalite, geçmiş ve güvenlik gereksinimleri (VG-50 – VG-104) ayrı tablolar yerine anahtarlar, tekillik ve CHECK kısıtları, tetikleyiciler, saklı yordamlar ve satır düzeyi güvenlik olarak uygulanmıştır (bkz. Bölüm 8).

Tablo: Tabloların Dayandığı Veri Tabanı Gereksinimleri

| Tablo | Grup | Sütun | Veri tabanı gereksinimleri |
|---|---|---|---|
| `il` | Adres, kişi ve kurum | 2 | VG-06 · VG-39 |
| `ilce` | Adres, kişi ve kurum | 3 | VG-06 · VG-39 |
| `bina` | Adres, kişi ve kurum | 13 | VG-03 – VG-05 · VG-40 · VG-71 |
| `adres_kisaltma` | Adres, kişi ve kurum | 4 | VG-33 |
| `musteri` | Adres, kişi ve kurum | 9 | VG-01 · VG-02 · VG-44 |
| `firma` | Adres, kişi ve kurum | 11 | VG-13 · VG-17 |
| `personel` | Adres, kişi ve kurum | 14 | VG-07 · VG-14 · VG-15 · VG-60 · VG-65 |
| `kullanici` | Adres, kişi ve kurum | 12 | VG-16 · VG-99 · VG-105 · VG-113 |
| `baca` | Baca ve bileşenler | 17 | VG-07 · VG-12 · VG-56 |
| `yakici_cihaz` | Baca ve bileşenler | 18 | VG-08 · VG-09 · VG-41 |
| `baca_hatti` | Baca ve bileşenler | 16 | VG-10 · VG-42 |
| `hat_direnc_unsuru` | Baca ve bileşenler | 5 | VG-11 |
| `kontrol` | Kontrol ve ayrıntılar | 20 | VG-17 · VG-18 · VG-43 · VG-108 · VG-109 |
| `cekis_hesabi` | Kontrol ve ayrıntılar | 24 | VG-22 · VG-23 · VG-26 |
| `cekis_yuk_degeri` | Kontrol ve ayrıntılar | 19 | VG-24 · VG-25 |
| `sizdirmazlik_testi` | Kontrol ve ayrıntılar | 14 | VG-29 · VG-58 |
| `kontrol_madde_sonucu` | Kontrol ve ayrıntılar | 4 | VG-28 · VG-59 |
| `kontrol_maddesi` | Kontrol ve ayrıntılar | 6 | VG-27 |
| `kontrol_standart` | Kontrol ve ayrıntılar | 2 | VG-19 · VG-48 |
| `standart` | Kontrol ve ayrıntılar | 8 | VG-19 · VG-34 |
| `rapor` | Rapor, aktarım ve sistem | 16 | VG-30 · VG-31 · VG-45 · VG-109 |
| `rapor_numara_sayaci` | Rapor, aktarım ve sistem | 3 | VG-32 · VG-52 |
| `kontrol_notu` | Rapor, aktarım ve sistem | 5 | VG-20 |
| `not_sablonu` | Rapor, aktarım ve sistem | 4 | VG-35 |
| `ek_dosya` | Rapor, aktarım ve sistem | 9 | VG-21 · VG-112 |
| `aktarim_kaydi` | Rapor, aktarım ve sistem | 4 | VG-37a |
| `aktarim_satiri` | Rapor, aktarım ve sistem | 9 | VG-37b · VG-93 – VG-97 · VG-111 |
| `sistem_parametresi` | Rapor, aktarım ve sistem | 5 | VG-36 |
| `islem_logu` | Rapor, aktarım ve sistem | 8 | VG-38 · VG-81 |
| `esitleme_kaydi` | v3.0 ile eklenenler | 9 | VG-108 · VG-110 |
| `eposta_kaydi` | v3.0 ile eklenenler | 12 | VG-106 · VG-107 |

## 6.11 Tasarım Kararları

* **Müşteri binaya değil kontrole bağlıdır.** Bina sahibi değişse bile geçmiş kontroller doğru müşteride kalır (VG-43, VG-44).
* **Kontrol kendine bağlanır.** Yeni bacadaki süreç sırası ve revizyon zinciri `onceki_kontrol_id` ile kurulur; tetikleyici her iki zinciri de denetler (VG-18, VG-47, VG-55).
* **Rapor kendine bağlanır.** Onaylı rapor kilitlenir; düzeltme aynı numaranın artan revizyonuyla yapılır (VG-45, VG-50, VG-62).
* **Çoka çok ilişkiler ara tablolarla kurulur:** `kontrol_madde_sonucu` ve `kontrol_standart` (VG-28, VG-48).
* **Türetilebilen değer saklanmaz ya da hesaplanan sütun olur.** kcal/h karşılığı, sızdırmazlık sonucu ve çekiş hesabının genel sonucu elle girilmez.
* **Kurallar dizinle de zorlanır.** Tek geçerli rapor, tek açık kontrol ve tek açık revizyon kuralları kısmi benzersiz dizinlerle sağlanır.
* **Onay anında veri görüntüsü saklanır.** Rapor, onaylandığı andaki bilgilerin değişmez kopyasını tutar (VG-31, VG-78).
* **Kimlik doğrulama dışarıdadır.** Parola uygulama veri tabanında tutulmaz; kullanıcı Supabase Auth kimliğine bağlanır ve onay durumuyla yetkilendirilir (VG-105).

## 6.12 Normalizasyon

Tasarım, tabloların her biri için birinci, ikinci ve üçüncü normal form (1NF, 2NF, 3NF) koşulları denetlenerek oluşturulmuş ve Boyce–Codd normal formuna (BCNF) uygun hâle getirilmiştir. Bilinçli olarak yapılan birkaç denormalizasyon gerekçeleriyle aşağıda verilmiştir.

**Birinci normal form.** Her sütun tek bir atomik değer taşır; tekrarlayan gruplar ayrı tablolara alınmıştır. Bir hattın direnç unsurları `hat_direnc_unsuru`, çekiş hesabının tam yük ve kısmi yük değerleri `cekis_yuk_degeri`, kontrol listesinin madde sonuçları `kontrol_madde_sonucu` tablosunda satır olarak tutulur. Böylece "madde1, madde2, …" gibi sütun dizileri oluşmaz ve madde sayısı değiştiğinde şema değişmez.

**İkinci normal form.** Bileşik birincil anahtarlı tablolarda anahtar dışı her sütun anahtarın tamamına bağlıdır. `kontrol_madde_sonucu` (`kontrol_id`, `madde_id`) anahtarına sahiptir; `sonuc` ve `aciklama` hem kontrole hem maddeye bağlıdır, madde metni ise yalnız maddeye bağlı olduğundan `kontrol_maddesi` tablosundadır. `cekis_yuk_degeri` (`hesap_id`, `yuk_durumu`) anahtarına sahiptir ve her satır bir yük durumunun değerlerini taşır. `kontrol_standart` (`kontrol_id`, `standart_id`) yalnızca anahtar sütunlarından oluşur; standardın adı ve kodu `standart` tablosundadır.

**Üçüncü normal form ve BCNF.** Anahtar dışı sütunlar arasında geçişli bağımlılık yoktur. Adres il → ilçe → bina zinciriyle ayrılmıştır: bina yalnız `ilce_id` tutar, il adı ilçe üzerinden bulunur. Personelin çalıştığı firmanın unvanı ve türü personel tablosunda değil `firma` tablosunda tutulur. Müşteri bilgisi binaya değil kontrole bağlıdır. Her tablodaki belirleyiciler (determinant) birincil anahtar veya tekil anahtardır; bu nedenle tablolar BCNF'dedir.

Örnek fonksiyonel bağımlılıklar:

* `ilce`: `ilce_id` → `il_id`, `ilce_adi`; (`il_id`, `ilce_adi`) → `ilce_id` (aday anahtar).
* `bina`: `bina_id` → `ilce_id`, `mahalle`, `cadde_sokak`, `dis_kapi_no`, `ic_kapi_no`, `adres_ham`; (`ilce_id`, `adres_normalize`) → `bina_id` (aday anahtar).
* `kontrol_madde_sonucu`: (`kontrol_id`, `madde_id`) → `sonuc`, `aciklama`; `madde_id` → `madde_metni` bağımlılığı `kontrol_maddesi` tablosunda tutulur.

**Bilinçli denormalizasyonlar.**

* `rapor.veri_goruntusu` (JSONB): Onay anındaki tüm bilgilerin kopyasıdır. Aynı veri ilişkisel tablolarda da bulunur; ancak onaylı rapor resmi belge olduğundan, sonradan değişen tanımlar (madde metni, firma unvanı, adres) eski raporu etkilememelidir (VG-31, VG-78).
* Hesaplanan sütunlar (`isil_guc_kcal_h`, `nominal_guc_kcal_h`, `sizdirmazlik_testi.sonuc`): Başka sütunlardan türetilir, ancak `GENERATED ALWAYS … STORED` olarak tanımlandıkları için elle yazılamaz ve kaynaklarıyla tutarsız olamaz; sorgularda ve dizinlerde hazır değer olarak kullanılır.
* Sadeleştirilmiş arama sütunları (`adres_normalize`, `musteri.ad_normalize`, `firma.unvan_normalize`): Özgün metinden tetikleyiciyle üretilir. Dizinlenebilir olmaları sayesinde benzerlik araması ve tekillik kısıtı bu sütunlar üzerinden hızlı çalışır.
