# 3. Veri Yapısı

```degisiklik
* v3.1'deki Altıncı Bölüm (E/R diyagramı) ile Sekizinci Bölüm'ün tablo, kısıt, dizin, görünüm ve satır düzeyi güvenlik kısımları bu bölümde birleştirilmiş ve final şemaya göre güncellenmiştir.
* Eklenen: 0011_butunluk.sql ile tek aktif hat dizini (ux_hat_aktif) ve ek dosya türü kısıtı (ck_ek_dosya_tur); 0012_tamamlama.sql ile kullanici.ad_soyad sütunu (Google hesabındaki ad) ve RLS politikalarının sorgu başına bir kez çalışan (select fn_aktif_mi()) biçimine alınması.
* 17.12.2026'da eklenen: 0014 ile `hata_kaydi` tablosu (reddedilen denemeler), ad/adres sütunlarında ICU `tr_siralama` harmanlaması (Türkçe sıralama), kısaltma değişince adres anahtarını yenileyen tetikleyici; 0016 ile Ankara, Afyonkarahisar, Bilecik ve Kütahya ilçeleri (toplam 78 ilçe).
* Değişen sayılar (v3.1 → final, 0012 itibarıyla): sütun 305 → 306, dizin 95 → 96; 0013–0016 sonrası sayılar Tablo 3.1'dedir. Tablo (31), görünüm (7), ENUM (32), yabancı anahtar (44) ve RLS politikası (63) sayıları değişmemiştir. Adres–kişi–kurum diyagramı ile genel bakış diyagramı yeni sütunla yeniden üretilmiştir.
* v3.0'a ve birinci sunuma göre: taslak tasarımdaki camelCase adlar snake_case'e, varchar ile tutulan değer kümeleri 32 ENUM tipine çevrilmiş; hesaplanan sütunlar, revizyon ve süreç zinciri alanları ile üç yeni ilişki (41 → 44) eklenmiştir. Tablo sayısı v3.0'dan beri 31'dir.
```

Bu bölümde veri tabanının final hâli verilmiştir. Sayılar ve diyagramlar elle hazırlanmamış, 0001–0016 migrasyon dosyaları boş bir PostgreSQL motoruna kurularak sistem kataloğundan (`pg_class`, `pg_constraint`, `pg_indexes`, `pg_trigger`, `pg_policies`) okunmuştur. Böylece raporla kod arasında fark kalmaması amaçlanmıştır.

## 3.1 Veri Tabanı Teknolojisi

Sistemin veri tabanı PostgreSQL'dir. Üretim ortamında Supabase'in yönettiği PostgreSQL 17 (Avrupa bölgesi) kullanılmaktadır. Aynı migrasyon dosyaları, test ve demo ortamlarında PGlite ile çalıştırılmaktadır. PGlite, PostgreSQL'in WebAssembly'ye derlenmiş ve Node.js ile tarayıcı içinde çalışan sürümüdür (PostgreSQL 18.6). Migrasyonlarda iki sürümde de çalışan sözdizimi kullanılmıştır; PostgreSQL 15 ile gelen `UNIQUE NULLS NOT DISTINCT` en yeni özelliktir.

Tablo: Veri Tabanının Çalıştığı Ortamlar

| Ortam | Motor | Kullanım |
|---|---|---|
| Üretim | Supabase PostgreSQL 17 | Canlı uygulama (adilmuayeneyonetim.com); Google ile giriş, RLS, Storage |
| Test | PGlite (PostgreSQL 18.6), Node.js içinde, bellekte | `npm test` ile 69 otomatik test |
| Demo | PGlite (PostgreSQL 18.6), tarayıcı içinde, IndexedDB'de kalıcı | Giriş gerektirmeyen demo modu (`?demo=`), uçtan uca tarayıcı senaryosu |

Kullanılan eklentiler `extensions` şemasına kurulmuştur: `pg_trgm` (trigram benzerliği ve GIN dizini) ile `unaccent` (aksan sadeleştirme). Supabase'e özgü `auth` şeması ve `anon`/`authenticated` rolleri, test ve demo ortamında küçük bir taklit betiğiyle (`supabase/demo_taklit.sql`) oluşturulmaktadır; böylece RLS kuralları üç ortamda da aynı biçimde sınanabilmektedir.

## 3.2 Şemanın Özeti

Tablo: Veri Tabanı Nesnelerinin Sayıları

| Nesne | v3.1 (04.12.2026) | Final (17.12.2026) | Tanımlandığı migrasyon |
|---|---|---|---|
| Tablo | 31 | 32 | 0002, 0014 (`hata_kaydi`) |
| Sütun | 305 | 313 | 0002, 0012, 0014 |
| Görünüm | 7 | 7 | 0008, 0012 (yeniden tanım) |
| ENUM tipi | 32 | 32 | 0001 |
| Yabancı anahtar | 44 | 45 | 0002, 0014 |
| CHECK kısıtı | 60 | 61 | 0002, 0003, 0011 |
| UNIQUE kısıtı | 23 | 23 | 0002 |
| Dizin (PK ve UNIQUE dizinleri dahil) | 95 | 99 | 0002, 0003, 0011, 0014 |
| Tetikleyici (public şeması) | 53 | 59 (+1 `auth.users` üzerinde) | 0005, 0011, 0012, 0014 |
| Tetikleyici fonksiyonu | 20 | 25 | 0005, 0011, 0012, 0014 |
| Fonksiyon ve saklı yordam | 45 | 58 (21'i `sp_` yordamı) | 0004, 0006, 0012, 0014, 0015 |
| RLS politikası | 63 (+2 Storage) | 64 (+2 Storage) | 0007, 0010, 0014 |
| Uygulamaya özgü hata kodu | VT001–VT014 | VT001–VT015 | 0004, 0014 |

v3.1'deki CHECK sayısı, final sayısından 0011'de eklenen `ck_ek_dosya_tur` kısıtı çıkarılarak verilmiştir. Final sütunundaki sayılar 0001–0016 migrasyonlarına göredir. Bunlara sınıf sunumu için eklenen ve şirkete teslimden önce kaldırılacak beş geçici fonksiyon (`sp_test_verisi_yukle`, `sp_tum_verileri_sifirla` ve üç yardımcı `fn_test_…` fonksiyonu) dahildir; kaldırıldıktan sonra fonksiyon sayısı 53, `sp_` yordamı 19 olur.

0014 ile eklenen `hata_kaydi` tablosu (`hata_id`, `kullanici_id`, `islem`, `sqlstate`, `ileti`, `ayrinti` jsonb, `hata_zamani`) hata verip geri alınan işlem denemelerini tutar. Tek yabancı anahtarı `kullanici` tablosunadır; iki dizini (zamana ve kullanıcıya göre), yalnız yöneticinin okuduğu bir RLS politikası ve güncelleme/silmeyi engelleyen `tg_log_degistirilemez` tetikleyicisi vardır. Doğrudan yazma yetkisi yoktur; kayıt yalnız `sp_hata_kaydet` yordamıyla yazılır (Bölüm 5.3.6). E/R diyagramları 0012 itibarıyla üretilmiştir ve bu tabloyu içermez.

## 3.3 E/R Diyagramları

E/R diyagramları, şema kataloğundan otomatik üretilmiştir (`tools/er/sema.mjs` şemayı JSON'a döker, `tools/er/ciz.mjs` çizer). Her kutu bir tablodur; sütunun yanında veri tipi, eğik yazıyla ENUM tipi gösterilir. Rozetler: **PK** birincil anahtar, **FK** yabancı anahtar, **U** tekil, **N** boş olabilir, **G** hesaplanan sütun. Çizgi uçları kardinaliteyi gösterir: çatal "çok", çift çizgi "bir (zorunlu)", daire ve çizgi "sıfır ya da bir"; kesik çizgi boş olabilen yabancı anahtardır. Başka şekilde ayrıntılandırılan tablolar kesik çerçeveli küçük kutu olarak gösterilmiştir.

Şekil 3.1'de 31 tablonun tamamı ve 44 ilişki tek sayfada, sütun sayılarıyla verilmiştir. Tasarımın merkezinde `kontrol` tablosu bulunur: bir yanda bina–baca–cihaz zinciri, öbür yanda kontrol ayrıntıları (çekiş hesabı, kontrol listesi, sızdırmazlık testi, standart, not, ek dosya) ve rapor yer alır.

> Şekil 3.1 Final E/R diyagramı: genel bakış (er_sekil_G.png)

Şekil 3.2'de adres zinciri (`il`, `ilce`, `bina`), adres kısaltmaları, müşteri, firma, personel ve kullanıcı tabloları görülmektedir. 0012 ile eklenen `kullanici.ad_soyad` sütunu bu şekilde yer alır.

> Şekil 3.2 Adres, kişi ve kurum tabloları (er_sekil_A.png)

> Şekil 3.3 Baca ve bileşen tabloları (sekil_B.png)

> Şekil 3.4 Kontrol tablosu ve ayrıntıları (sekil_C.png)

> Şekil 3.5 Rapor, aktarım ve sistem tabloları (sekil_D.png)

> Şekil 3.6 Bildirim ve çevrimdışı eşitleme tabloları (sekil_E.png)

## 3.4 Tablolar

Tablo adları ve sütunlar veri tabanındaki hâliyle, küçük harf ve alt çizgiyle (`snake_case`) yazılmıştır; Türkçe karakter kullanılmamıştır. Tüm vekil anahtarlar `GENERATED ALWAYS AS IDENTITY` ile üretilir; elle değer verilemez. Hiçbir tabloda kayıt silinmez: kayıtlar `aktif_mi`, `IPTAL` veya `GECERSIZ` durumlarıyla kapatılır.

Tablo: Tablolar, Amaçları ve Anahtarları

| Tablo | Sütun | Amaç | Birincil anahtar | Diğer tekil anahtarlar |
|---|---|---|---|---|
| `il` | 2 | 81 il | `il_id` | `il_adi` |
| `ilce` | 3 | İlçeler (başlangıçta Eskişehir) | `ilce_id` | (`il_id`, `ilce_adi`) |
| `bina` | 13 | Bina ve adresi; özgün ve sadeleştirilmiş adres | `bina_id` | (`ilce_id`, `adres_normalize`) |
| `adres_kisaltma` | 4 | "sk., cd., mah." gibi kısaltmaların açık hâli | `kisaltma_id` | `kisaltma` |
| `musteri` | 9 | Şahıs veya kurum müşteri | `musteri_id` | (`ad_normalize`, telefon) ifade dizini |
| `firma` | 11 | Muayene, imalat, montaj ve gaz dağıtım firmaları | `firma_id` | `unvan_normalize`, `vergi_no` |
| `personel` | 14 | Firma çalışanları, MYK belgesi, onay yetkisi | `personel_id` | — |
| `kullanici` | 13 | Google kimliğiyle giriş yapan hesap, rol ve onay durumu | `kullanici_id` | `auth_kullanici_id`, `eposta`, `personel_id` |
| `baca` | 17 | Baca; statü (YENI/MEVCUT), firma ve MYK bağları | `baca_id` | — |
| `yakici_cihaz` | 18 | Bacaya bağlı cihazlar ve ısıl güç | `cihaz_id` | — |
| `baca_hatti` | 16 | Yatay ve dikey hat ölçüleri | `hat_id` | (`baca_id`, `hat_tipi`) aktif hatlarda (kısmi dizin) |
| `hat_direnc_unsuru` | 5 | Dirsek, T parçası vb. ve adetleri | `direnc_id` | (`hat_id`, `unsur_tipi`) |
| `kontrol` | 20 | Proje, montaj, periyodik veya sızdırmazlık kontrolü | `kontrol_id` | `istemci_kimligi` |
| `cekis_hesabi` | 24 | EN 13384 çekiş hesabının genel verileri | `hesap_id` | `kontrol_id` |
| `cekis_yuk_degeri` | 19 | Tam yük ve kısmi yük değerleri | (`hesap_id`, `yuk_durumu`) | — |
| `sizdirmazlik_testi` | 14 | Sızdırmazlık ölçümü ve kalibrasyon | `test_id` | `kontrol_id` |
| `kontrol_madde_sonucu` | 4 | Kontrol listesindeki maddelerin U / UD / NU sonucu | (`kontrol_id`, `madde_id`) | — |
| `kontrol_maddesi` | 6 | 20 maddelik kontrol listesi tanımı | `madde_id` | — |
| `kontrol_standart` | 2 | Kontrolde esas alınan standartlar (çoka çok) | (`kontrol_id`, `standart_id`) | — |
| `standart` | 8 | Standart tanımları ve türe göre varsayılanlar | `standart_id` | `standart_kodu` |
| `rapor` | 16 | Rapor, revizyonu ve onay anındaki değişmez kopya | `rapor_id` | `kontrol_id`, (`rapor_no`, `revizyon_no`), `dogrulama_kodu` |
| `rapor_numara_sayaci` | 3 | Tip ve yıl başına sıra numarası | (`rapor_tipi`, `yil`) | — |
| `kontrol_notu` | 5 | Rapora eklenen şablon veya serbest notlar | `kayit_id` | (`kontrol_id`, `sira_no`) |
| `not_sablonu` | 4 | Hazır not metinleri | `not_id` | `not_metni` |
| `ek_dosya` | 9 | Hesap dökümü, fotoğraf, imzalı rapor vb. | `dosya_id` | `dosya_yolu` |
| `aktarim_kaydi` | 4 | Geçmiş rapor aktarımının dosya başlığı | `aktarim_id` | — |
| `aktarim_satiri` | 9 | Aktarılan her satırın sonucu ve eşleştiği bina | `satir_id` | (`aktarim_id`, `satir_no`) |
| `sistem_parametresi` | 5 | Eşik ve süre gibi ayarlar | `parametre_adi` | — |
| `islem_logu` | 8 | Ekleme, güncelleme ve silme denemelerinin günlüğü | `log_id` | — |
| `eposta_kaydi` | 12 | Hatırlatma e-postası kuyruğu ve sonucu | `eposta_id` | (`baca_id`, `personel_id`, `planlanan_vade`) NULLS NOT DISTINCT |
| `esitleme_kaydi` | 9 | Çevrimdışı gönderimlerin sonucu | `esitleme_id` | `istemci_kimligi` |

Toplam sütun sayısı 306'dır. `musteri` için tekillik bir kısıt değil, ifade üzerinde kurulmuş benzersiz dizindir (`ux_musteri_ad_tel`); `baca_hatti` için tekillik yalnız aktif hatlarda geçerli olan kısmi benzersiz dizindir (`ux_hat_aktif`).

## 3.5 İlişkiler

Şemada 45 yabancı anahtar bulunmaktadır. Silme kuralı, işlem günlüğünün kullanıcı bağı (`ON DELETE SET NULL`) dışında her ilişkide `RESTRICT`'tir. Uygulamada hiçbir role DELETE yetkisi verilmediğinden bu kurallar ikinci bir güvencedir. İlişkiler aşağıdaki tabloda ana tabloya göre gruplanmıştır; kardinalite belirtilmeyenler 1 : N'dir.

Tablo: Yabancı Anahtar İlişkileri (Ana Tabloya Göre)

| Ana tablo | Çocuk tablo (yabancı anahtar sütunu) | Sayı |
|---|---|---|
| `il` | `ilce` (`il_id`) | 1 |
| `ilce` | `bina` (`ilce_id`) | 1 |
| `bina` | `baca` (`bina_id`); `aktarim_satiri` (`bina_id`, isteğe bağlı) | 2 |
| `firma` | `personel` (`firma_id`); `baca` (`imalatci_firma_id`, `montajci_firma_id`); `baca_hatti` (`uretici_firma_id`); `kontrol` (`talep_eden_firma_id`) — firma bağlarının personel dışındakileri isteğe bağlı | 5 |
| `personel` | `baca` (`myk3_personel_id`, `myk4_personel_id`); `kontrol` (`yapan_personel_id`, `onaylayan_personel_id`); `kullanici` (`personel_id`, 1 : 0..1); `eposta_kaydi` (`personel_id`) | 6 |
| `kullanici` | `kullanici` (`onaylayan_id`, kendine bağ); `kontrol` (`olusturan_kullanici_id`); `ek_dosya` (`yukleyen_id`); `aktarim_kaydi` (`kullanici_id`); `esitleme_kaydi` (`kullanici_id`); `islem_logu` (`kullanici_id`, SET NULL) | 6 |
| `musteri` | `kontrol` (`musteri_id`) | 1 |
| `baca` | `yakici_cihaz`, `baca_hatti`, `kontrol` (`baca_id`); `eposta_kaydi` (`baca_id`, isteğe bağlı) | 4 |
| `baca_hatti` | `hat_direnc_unsuru` (`hat_id`) | 1 |
| `kontrol` | `kontrol` (`onceki_kontrol_id`, kendine bağ); `cekis_hesabi`, `sizdirmazlik_testi`, `rapor` (`kontrol_id`, 1 : 0..1); `kontrol_madde_sonucu`, `kontrol_standart`, `kontrol_notu`, `ek_dosya` (`kontrol_id`); `esitleme_kaydi` (`kontrol_id`); `aktarim_satiri` (`olusturulan_kontrol_id`) | 10 |
| `cekis_hesabi` | `cekis_yuk_degeri` (`hesap_id`) | 1 |
| `kontrol_maddesi` | `kontrol_madde_sonucu` (`madde_id`) | 1 |
| `standart` | `kontrol_standart` (`standart_id`) | 1 |
| `not_sablonu` | `kontrol_notu` (`not_id`, isteğe bağlı) | 1 |
| `rapor` | `rapor` (`onceki_rapor_id`, revizyon zinciri) | 1 |
| `ek_dosya` | `rapor` (`imzali_pdf_dosya_id`) | 1 |
| `aktarim_kaydi` | `aktarim_satiri` (`aktarim_id`) | 1 |
| Toplam | | 44 |

Üç tasarım kararı ilişkilerde belirgindir:

* **Müşteri binaya değil kontrole bağlıdır.** Bina sahibi değişse de geçmiş kontroller doğru müşteride kalır.
* **Kontrol kendine bağlanır.** `onceki_kontrol_id`, yeni bacadaki proje → montaj → sızdırmazlık zincirini ve revizyon zincirini kurar. Bağı tetikleyici kendisi doldurur ve denetler (bkz. Bölüm 5.2).
* **Rapor kendine bağlanır.** Onaylı rapor değiştirilemez; düzeltme aynı numaranın bir sonraki revizyonuyla yapılır ve `onceki_rapor_id` ile önceki sürüme bağlanır.

## 3.6 ENUM Tipleri

Kapalı değer kümeleri 32 ENUM tipiyle tanımlanmıştır (`0001_temel.sql`). Böylece geçersiz bir değer veri tabanına hiç giremez; arayüzdeki seçim listeleri de bu kümelerle sınırlıdır.

Tablo: ENUM Tipleri

| Grup | ENUM tipleri |
|---|---|
| Kişi ve kurum | `musteri_tipi` (SAHIS, KURUM), `firma_turu`, `myk_seviye` (YOK, SEVIYE_3, SEVIYE_4), `kullanici_rol` (YONETICI, MUAYENE_MUHENDISI, ONAY_MUHENDISI, BURO), `kullanici_durum` (BEKLIYOR, AKTIF, RED) |
| Baca ve cihaz | `yakma_tertibati`, `baca_konumu`, `baca_statusu` (YENI, MEVCUT), `yakit_turu`, `isil_guc_birim` (KW, KCAL_H), `brulor_tipi`, `hat_tipi`, `direnc_tipi` |
| Kontrol | `kontrol_turu` (PROJE, MONTAJ, PERIYODIK, SIZDIRMAZLIK), `talep_kaynagi`, `kontrol_sonucu` (UYGUN, UYGUN_DEGIL), `kontrol_durumu` (ACIK, TAMAMLANDI, IPTAL), `hesap_standardi`, `guzergah`, `yuk_durumu`, `madde_sonucu` (U, UD, NU), `madde_grubu`, `kacak_birimi` |
| Rapor ve dosya | `rapor_tipi` (RPR001–RPR004), `rapor_durumu` (TASLAK, ONAYLANDI, GECERSIZ), `rapor_kaynagi` (SISTEM, ARSIV), `dosya_turu` |
| Sistem | `aktarim_durumu`, `islem_turu`, `parametre_tipi`, `eposta_durumu`, `esitleme_sonucu` (BASARILI, CAKISMA, HATA) |

## 3.7 Kısıtlar ve Hesaplanan Sütunlar

Satır düzeyindeki iş kuralları 61 CHECK kısıtıyla yazılmıştır. Bunların 17'si adlandırılmış (`ck_...`), kalan 44'ü sütun tanımına yazılmış adsız aralık ve biçim denetimleridir (ör. `cap between 50 and 2000`). Adsız kısıtların hata iletisi uygulamada sütun adından Türkçeye çevrilir (bkz. Bölüm 5.3). Örnekler:

```sql
-- kontrol: talep şahsi değilse firma zorunlu; yapan ile onaylayan aynı kişi olamaz
constraint ck_kontrol_talep_firma check (talep_kaynagi = 'SAHSI' or talep_eden_firma_id is not null),
constraint ck_kontrol_farkli_kisi check (onaylayan_personel_id is null or onaylayan_personel_id <> yapan_personel_id),
-- "uygun değil" işaretlenen maddede açıklama zorunlu
constraint ck_madde_aciklama check (sonuc <> 'UD' or aciklama is not null),
-- rapor numarası biçimi ve tipe uygun önek (B-PR-, B-M-, B-PE-, B-S-)
constraint ck_rapor_no_bicim check (rapor_no ~ '^B-(PR|M|PE|S)-[0-9]{9}$'),
-- onaylı raporda onay zamanı ve değişmez kopya bulunmalı
constraint ck_rapor_onayli check (durum <> 'ONAYLANDI' or (onay_zamani is not null and veri_goruntusu is not null)),
-- AKTIF kullanıcının personeli ve rolü olmalı
constraint ck_kullanici_aktif_alanlar check (durum <> 'AKTIF' or (personel_id is not null and rol is not null)),
-- çekiş hesabındaki "uygun" işaretleri ölçülen değerden türer (0003)
alter table cekis_yuk_degeri add constraint ck_yuk_basinc check (basinc_uygun = (basinc_sarti >= 0)),
-- ek dosya yalnız PDF, JPG veya PNG (0011)
alter table ek_dosya add constraint ck_ek_dosya_tur check (lower(dosya_adi) ~ '\.(pdf|jpe?g|png)$');
```

23 UNIQUE kısıtının yanında, `eposta_kaydi` tablosunda PostgreSQL 15 ile gelen `UNIQUE NULLS NOT DISTINCT` kullanılmıştır. Böylece alanlardan biri boş olsa bile aynı baca, alıcı ve vade için ikinci hatırlatma kaydı açılamaz:

```sql
constraint uq_eposta_vade unique nulls not distinct (baca_id, personel_id, planlanan_vade)
```

Elle girilmemesi gereken üç değer `GENERATED ALWAYS … STORED` hesaplanan sütunudur: cihazın ve çekiş yükünün kcal/h karşılığı (1 kW = 859,845 kcal/h) ile sızdırmazlık testinin sonucu. Bu sütunlara yazma girişimi veri tabanınca reddedilir.

```sql
isil_guc_kcal_h numeric(12,2) generated always as (
  case when isil_guc_birim = 'KW' then round(isil_guc_deger * 859.845, 2) else isil_guc_deger end) stored,

sonuc varchar(10) generated always as (
  case when olculen_kacak <= izin_verilen_kacak then 'SAGLADI' else 'SAGLAMADI' end) stored,
```

Çekiş hesabının genel sonucu ve kontrolün sonucu da elle girilmez; bunlar sırasıyla tetikleyici ve rapor yordamları tarafından ölçümlerden türetilir (bkz. Bölüm 5).

## 3.8 Dizinler

Şemada 99 dizin bulunmaktadır: 32'si birincil anahtar, 23'ü UNIQUE kısıtı dizinidir; 44 dizin açıkça tanımlanmıştır (`0003_dizinler.sql`'de 41, `0011_butunluk.sql`'de 1, `0014_sinif_demo_ve_kalite.sql`'de 2). PostgreSQL yabancı anahtarlar için dizini kendisi kurmadığından, sık birleştirilen yabancı anahtar sütunları ayrıca dizinlenmiştir. Açık dizinlerin 17'si kısmi (`WHERE` koşullu) dizindir.

Tablo: Dizin Türleri

| Tür | Sayı | Örnek | Hızlandırdığı veya zorladığı iş |
|---|---|---|---|
| Trigram GIN | 3 | `ix_bina_adres_trgm on bina using gin (adres_normalize gin_trgm_ops)` | Benzer bina, müşteri ve firma araması |
| Kısmi benzersiz (iş kuralı) | 4 | `ux_rapor_gecerli_no on rapor (rapor_no) where durum = 'ONAYLANDI'` | Aynı numaranın tek geçerli sürümü |
| | | `ux_rapor_tek_revizyon on rapor (onceki_rapor_id) where onceki_rapor_id is not null and durum <> 'GECERSIZ'` | Bir rapora aynı anda tek açık revizyon |
| | | `ux_kontrol_tek_acik on kontrol (baca_id, kontrol_turu) where durum = 'ACIK'` | Aynı baca ve türde tek açık kontrol |
| | | `ux_hat_aktif on baca_hatti (baca_id, hat_tipi) where aktif_mi` | Bacada aynı tipte tek aktif hat (0011) |
| İfade üzerinde benzersiz | 1 | `ux_musteri_ad_tel on musteri (ad_normalize, coalesce(telefon, ''))` | Aynı ad ve telefonla yinelenen müşteri |
| Bileşik B-tree | 7 | `ix_kontrol_baca_tarih on kontrol (baca_id, muayene_tarihi desc)` | Bir bacanın kontrol geçmişi, son muayene |
| Kısmi B-tree | 13 | `ix_kontrol_acik on kontrol (kontrol_turu, muayene_tarihi) where durum = 'ACIK'` | Paneldeki açık işler; boş olabilen yabancı anahtarlar |
| Tek sütunlu B-tree | 14 | `ix_baca_bina`, `ix_cihaz_baca`, `ix_rapor_tarih` | Birleştirmeler, tarih aralığı |
| PK ve UNIQUE kısıt dizinleri | 54 | otomatik | Anahtar erişimi ve tekillik |

Kısmi benzersiz dizinler, bir iş kuralını tetikleyici yazmadan ve eşzamanlı işlemlerde de güvenle zorlamak için kullanılmıştır. Örneğin iki kullanıcı aynı anda aynı bacaya aynı türde kontrol açmaya çalışırsa ikinci işlem `ux_kontrol_tek_acik` dizinine takılır (SQLSTATE 23505).

## 3.9 Görünümler

Liste ekranları ve dışa aktarım için 7 görünüm tanımlanmıştır (`0008_gorunumler.sql`). Görünümlerin tümü `security_invoker = true` ile oluşturulmuştur; bu nedenle görünüm, sahibinin değil çağıran kullanıcının RLS kurallarıyla çalışır. Listelerde aksan ve büyük/küçük harf duyarsız arama için birleştirilmiş, sadeleştirilmiş bir `ara` sütunu üretilir.

Tablo: Görünümler

| Görünüm | İçerik | Kullanıldığı ekran |
|---|---|---|
| `v_bina_ozet` | Bina, ilçe/il, aktif baca sayısı, son onaylı rapor tarihi | Müşteri ve bina, bina ayrıntısı |
| `v_baca_ozet` | Baca, adres, cihaz sayısı, toplam ısıl güç (kcal/h), son rapor | Bacalar, yeni kontrol sihirbazı |
| `v_kontrol_liste` | Kontrol, adres, müşteri, yapan/onaylayan, rapor; personel ve firma adıyla arama (0012) | Kontroller, panel, baca ayrıntısı |
| `v_rapor_liste` | Rapor, adres, müşteri, tesisat, personel, talep eden ve montajcı firma | Raporlar ve arşiv |
| `v_kullanici_liste` | Kullanıcı, Google adı (0012), personel, firma, onaylayan | Kullanıcılar |
| `v_personel_liste` | Personel, firma, MYK belgesi süresi dolmuş işareti | Firma ve personel |
| `v_disa_aktarim_rapor` | Türkçe sütun başlıklı düz rapor listesi | Excel/CSV dışa aktarım |

## 3.10 Normalizasyon

Tablolar birinci, ikinci ve üçüncü normal form koşulları denetlenerek tasarlanmış ve Boyce–Codd normal formuna (BCNF) uygun hâle getirilmiştir.

* **1NF:** Tekrarlayan gruplar ayrı tablolara alınmıştır. Hattın direnç unsurları `hat_direnc_unsuru`, çekiş hesabının yük değerleri `cekis_yuk_degeri`, kontrol listesinin sonuçları `kontrol_madde_sonucu` tablosunda satır olarak tutulur; madde sayısı değiştiğinde şema değişmez.
* **2NF:** Bileşik anahtarlı tablolarda anahtar dışı her sütun anahtarın tamamına bağlıdır. `kontrol_madde_sonucu` (`kontrol_id`, `madde_id`) tablosunda `sonuc` ve `aciklama` iki anahtara birden bağlıdır; madde metni yalnız maddeye bağlı olduğundan `kontrol_maddesi` tablosundadır.
* **3NF ve BCNF:** Geçişli bağımlılık yoktur. Adres il → ilçe → bina zinciriyle ayrılmıştır; personelin firma unvanı `firma` tablosunda tutulur. Her tablodaki belirleyiciler birincil veya aday anahtardır. Örnek: `bina` tablosunda `bina_id` → adres alanları; (`ilce_id`, `adres_normalize`) → `bina_id`.

Bilinçli olarak yapılan denormalizasyonlar şunlardır:

* `rapor.veri_goruntusu` (JSONB): Onay anındaki tüm bilgilerin kopyasıdır. Onaylı rapor resmî belge olduğundan, sonradan değişen tanımlar (madde metni, firma unvanı, adres) eski raporu etkilememelidir.
* Hesaplanan sütunlar: Kaynak sütunlardan türetilir, ancak elle yazılamadıkları için tutarsız olamazlar.
* Sadeleştirilmiş arama sütunları (`bina.adres_normalize`, `musteri.ad_normalize`, `firma.unvan_normalize`): Tetikleyiciyle üretilir; trigram dizini ve tekillik kısıtı bu sütunlar üzerinde çalışır.

## 3.11 Satır Düzeyi Güvenlik ve Rol Matrisi

Tüm tablolarda satır düzeyi güvenlik (RLS) açıktır. `public` şemasında 64 politika tanımlıdır; ek dosya deposu için `storage.objects` tablosuna 2 politika daha eklenir. İstemci veri tabanına PostgREST üzerinden, oturumdaki JWT'ye göre `anon` veya `authenticated` rolüyle bağlanır. Politikalar, kullanıcının onay durumunu ve rolünü `fn_aktif_mi()`, `fn_rol_var(...)` ve `fn_yonetici_mi()` yardımcı fonksiyonlarıyla denetler. Onay bekleyen kullanıcı için okuma politikaları hiçbir satır döndürmez.

Tablo: RLS Politikalarının Dağılımı

| Politika grubu | Tablolar | Politika sayısı |
|---|---|---|
| Okuma (aktif kullanıcı) | 24 tanım ve iş tablosu | 24 |
| Tanım tablolarına ekleme/güncelleme (yalnız yönetici) | `adres_kisaltma`, `standart`, `kontrol_maddesi`, `not_sablonu`, `sistem_parametresi`, `ilce` | 12 |
| Müşteri, bina, baca ve bileşenlerine ekleme/güncelleme (tüm aktif roller) | `bina`, `musteri`, `baca`, `yakici_cihaz`, `baca_hatti`, `hat_direnc_unsuru` | 12 |
| Firma ve personel (ekleme yönetici ve büro, güncelleme yönetici) | `firma`, `personel` | 4 |
| Kontrol (yalnız mühendisler, yalnız açık kayıt) ve ek dosya | `kontrol`, `ek_dosya` | 3 |
| Kullanıcı, günlük, e-posta, aktarım, eşitleme, sayaç (okuma ve aktarım başlığı) | 7 tablo | 8 |
| Toplam | | 63 |

Rol yetkileri, gereksinim raporundaki rol–erişim matrisine (VG-99) göredir. Matris hem RLS politikalarıyla hem de yordamların ilk satırındaki `fn_yetki_zorunlu(...)` denetimiyle uygulanır; hiçbir role DELETE yetkisi verilmemiştir.

Tablo: Rol–Erişim Matrisinin Özeti (VG-99)

| Rol | Okuma | Yazma |
|---|---|---|
| Yönetici | Tümü (işlem günlüğü dahil) | Kullanıcı onayı ve rolleri, tanımlar, firma ve personel, müşteri/bina/baca, bina birleştirme. Kontrol ve raporu yalnız okur |
| Muayene mühendisi | Tümü; işlem günlüğü, kullanıcı hesapları, aktarım ve e-posta kayıtları hariç | Müşteri, bina, baca; açık kontrol ve ayrıntıları; rapor taslağı; revizyon |
| Onay mühendisi | Muayene mühendisiyle aynı | Muayene mühendisinin yapabildikleri ve rapor onayı (hazırladığı rapor hariç) |
| Büro personeli | Tümü; işlem günlüğü ve kullanıcı hesapları hariç | Müşteri, bina, baca; firma ve personel ekleme; geçmiş rapor aktarımı |
| anon (oturumsuz) | Hiçbir tablo | Yalnız `fn_rapor_dogrula` fonksiyonu |

`rapor`, `kullanici`, `rapor_numara_sayaci`, `islem_logu`, `aktarim_satiri`, `esitleme_kaydi` ve `eposta_kaydi` tablolarına istemcinin doğrudan yazma hakkı yoktur; bu tablolara yalnız `SECURITY DEFINER` yordamlar yazar. 0012 ile tüm politikalardaki yardımcı fonksiyon çağrıları `(select ...)` içine alınmıştır. PostgreSQL bu biçimi satır başına değil sorgu başına bir kez hesaplanan alt plan (InitPlan) olarak çalıştırır:

```sql
create policy kontrol_guncelle on kontrol for update to authenticated
  using ((select fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI')) and durum = 'ACIK')
  with check ((select fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI')));
create policy log_oku on islem_logu for select to authenticated using (fn_yonetici_mi());
```

Kapsam denetimi sırasında PGlite üzerinde yapılan ölçümde filtresiz bir sayım sorgusunun süresi bu değişiklikle yaklaşık 13 saniyeden 1 saniyeye inmiştir. Canlı Supabase veri tabanında büyük veriyle başarım ölçümü henüz yapılmamıştır.
