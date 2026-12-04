# Final Sunumu · Slayt Taslağı

Grup 7 · ESOGÜ VTYS A · Baca Takip ve Kontrol Sistemi · Final sunumu 21 / 28 Aralık 2026

Biçim, ara sunumdaki (`grp_A_7sun1_sunum_modu.html`) düzeni izler: kapak, gündem, bölüm numaralı başlıklar, her slaytta tek ana mesaj, büyük sayı kutuları. Toplam **17 slayt**; canlı demo (≈12 dk, `demo_senaryosu.md`) slayt 13'te yapılır. Önerilen toplam süre: slaytlar ≈ 13 dk + demo ≈ 12 dk + soru.

Ağırlık veritabanı tasarımındadır (slayt 5–11): E/R, normalizasyon, kısıtlar, dizinler, tetikleyiciler, yordamlar, RLS, yedek.

Görsel dosyaları:

* `docs/rapor/sekil_mimari.png`, `docs/rapor/sekil_yasam.png`
* `docs/er/sekil_G.png` (genel), `sekil_A.png` (adres, kişi, kurum), `sekil_B.png` (baca), `sekil_C.png` (kontrol), `sekil_D.png` (rapor, aktarım, sistem), `sekil_E.png` (e-posta, eşitleme)
* `docs/rapor/ekran_*.png` (uygulamada 22 ekran var; klasörde 19 ekran görüntüsü)

Sayılar (kaynak: `docs/rapor/08_gelistirmeler.md`; tetikleyici, dizin ve politika sayıları 4 Aralık'ta PGlite kataloğundan yeniden sayılıp doğrulandı): **31 tablo, 305 sütun, 32 ENUM, 44 yabancı anahtar, 95 dizin, 53 tetikleyici, 63 RLS politikası, 7 görünüm, 14 hata kodu (VT001–VT014), 22 ekran, 49 otomatik test (24 iş kuralı + 20 aktarım eşleme + 5 Word aktarım), 28 adımlık tarayıcı senaryosu.**

---

## Slayt 1 · Kapak

* **Başlık:** Baca Takip ve Kontrol Sistemi — Final Sunumu
* **Alt başlık:** ESOGÜ Mühendislik Mimarlık Fakültesi · Bilgisayar Mühendisliği · VTYS A Şubesi · Grup 7
* **Ekip:** Mustafa Erdem SOLMAZ (koordinatör, iş analizi) · Burak Efe ŞAHİN (ön yüz) · Eren KARAGÜL (arka yüz, veritabanı) · Kıvanç Erdem ARSLAN (entegrasyon)
* **Ders öğretmeni:** Prof. Dr. Ahmet YAZICI · **Paydaş:** Adil Muayene Kontrol ve Eğitim Hizmetleri
* **Görsel:** okul logosu (`okulLogo.png`, ara sunumdaki gibi)
* **Konuşmacı (Mustafa, 15 sn):** Kendimizi ve paydaş firmayı tanıtırız; “Bugün çalışan sistemi ve özellikle veritabanı tasarımını göstereceğiz.”

## Slayt 2 · Gündem

* **Ana mesaj:** Problem → mimari → veritabanı tasarımı (ağırlıklı) → canlı demo → test ve kalanlar.
* **Görsel:** numaralı 6 maddelik liste (ara sunumdaki gündem kartları).
* **Konuşmacı (Mustafa, 15 sn):** Süreyi söyleriz: yarıdan fazlası veritabanı ve demo.

## Slayt 3 · Problem ve hedef

* **Ana mesaj:** Word'de yazılan raporlar → aynı veri üç kez yazılıyor, adres dört farklı biçimde, periyodik vade izlenemiyor. Hedef: veri bir kez girilir, kurallar veritabanında güvencededir.
* **Görsel:** ara sunumdaki “3× / 4 / kW / #” kutuları + adres yazımları örneği (“Cumhuriyet Cad. No:15 …” → `cumhuriyet cadde no 15`).
* **Konuşmacı (Mustafa, 45 sn):** Firmanın iki süreci: mevcut bacada periyodik kontrol; yeni bacada proje → montaj → sızdırmazlık. Dört rapor tipi RPR001–RPR004. Ara sunumdan bu yana neyin değiştiğini tek cümleyle söyleriz: tasarım çalışan sisteme dönüştü.

## Slayt 4 · Mimari

* **Ana mesaj:** Üç katman: PWA istemci → Supabase (PostgreSQL 17, Auth, PostgREST, Storage, Edge Function) → dış servisler (Cloudflare Pages, Brevo/Mailtrap, GitHub Actions). İstemci veritabanına doğrudan değil, JWT ile PostgREST üzerinden bağlanır.
* **Görsel:** `docs/rapor/sekil_mimari.png`
* **Konuşmacı (Kıvanç, 45 sn):** Aynı SQL migrasyonları üç ortamda çalışır: test (Node + PGlite), demo (tarayıcıda PGlite), üretim (Supabase). Dürüst durum: üretim ortamının kurulumu hazırlık listesinde; bugünkü demo hangi modda yapılıyorsa onu söyleriz.

## Slayt 5 · E/R diyagramı — genel bakış

* **Ana mesaj:** 31 tablo, 44 ilişki; merkezde `kontrol`. Bir yanda bina–baca–cihaz zinciri, öbür yanda ayrıntılar ve rapor.
* **Görsel:** `docs/er/sekil_G.png` (tam sayfa)
* **Konuşmacı (Eren, 60 sn):** Diyagram elle çizilmedi: migrasyonlar PostgreSQL'e kurulup `pg_attribute` / `pg_constraint` kataloğundan okundu, `tools/er/` ile çizildi; şema ile şekil arasında fark yok. Ara sunumdaki taslak 29 tablo / 36 ilişkiydi; final 31 tablo / 44 ilişki (e-posta ve eşitleme tabloları, üç yeni bağ). Tasarım kararları: müşteri binaya değil kontrole bağlı (bina sahibi değişse de geçmiş doğru kalır); kontrol ve rapor kendine bağlı (süreç zinciri ve revizyon zinciri).

## Slayt 6 · E/R ayrıntı — kontrol ve rapor

* **Ana mesaj:** 1 : 0..1 ayrıntılar (`cekis_hesabi`, `sizdirmazlik_testi`), çoka çok ara tablolar (`kontrol_madde_sonucu`, `kontrol_standart`), kendine bağlı `onceki_kontrol_id` ve `onceki_rapor_id`.
* **Görsel:** solda `docs/er/sekil_C.png`, sağda `docs/er/sekil_D.png` (gerekirse iki slayta bölün; yedek: `sekil_A.png`, `sekil_B.png`, `sekil_E.png`)
* **Konuşmacı (Eren, 45 sn):** `cekis_yuk_degeri` için bileşik birincil anahtar (`hesap_id`, `yuk_durumu`). Madde sonucu U / UD / NU ilişkinin üzerindeki öznitelik. `rapor (rapor_no, revizyon_no)` tekil.

## Slayt 7 · Normalizasyon

* **Ana mesaj:** Tasarım 3NF'yi hedefler; tekrar eden bilgi ayrı tablolara alınmış, türetilebilen değer ya hiç saklanmaz ya da hesaplanan sütundur. Bilinçli istisnalar gerekçeleriyle bellidir.
* **Görsel:** iki sütunlu tablo — sol “ayrıştırılanlar”, sağ “bilinçli istisnalar”.
  * Ayrıştırılanlar: adres zinciri `il → ilce → bina` (bina il bilgisini değil yalnız `ilce_id`'yi tutar); kontrol ↔ madde ve kontrol ↔ standart çoka çok ilişkileri ara tablolarda; dirsek türleri `hat_direnc_unsuru`'nda (`hat_id`, `unsur_tipi`) tekil, adetle; rapor numarası sayacı ayrı tabloda.
  * İstisnalar: `rapor.veri_goruntusu` (JSONB) onay anının **bilerek** kopyalanmış değişmez görüntüsüdür (yasal belge; sonradan tanım değişse de rapor değişmez); `adres_normalize`, `ad_normalize` tetikleyiciyle üretilen arama anahtarlarıdır (tekillik ve trigram dizini için); `isil_guc_kcal_h`, `nominal_guc_kcal_h`, `sizdirmazlik_testi.sonuc` **GENERATED** sütun olduğundan güncelleme anomalisi oluşturamaz.
* **Konuşmacı (Eren, 60 sn):** Fonksiyonel bağımlılık örneği: `ilce_id → il_id`; bunu `bina`'da tutsaydık geçişli bağımlılık olurdu. Kontrol sonucu madde cevaplarından türer; elle yazılmaz.
* **Not:** Normalizasyon gerekçesi rapor bölümlerinde henüz ayrı başlık olarak yok; final dokümanına eklenecek (hazırlık listesi H-14).

## Slayt 8 · Kısıtlar ve hesaplanan sütunlar

* **Ana mesaj:** Geçersiz veri veritabanına giremez: 32 ENUM, CHECK, kısmi benzersiz dizin, GENERATED sütun.
* **Görsel:** kod kutusu (`docs/rapor/08_gelistirmeler.md` §8.3'ten):
  * `ck_madde_aciklama check (sonuc <> 'UD' or aciklama is not null)`
  * `ck_kontrol_farkli_kisi check (onaylayan_personel_id is null or onaylayan_personel_id <> yapan_personel_id)`
  * `ck_yuk_basinc check (basinc_uygun = (basinc_sarti >= 0))`
  * `sonuc generated always as (case when olculen_kacak <= izin_verilen_kacak then 'SAGLADI' else 'SAGLAMADI' end) stored`
  * `uq_eposta_vade unique nulls not distinct (baca_id, personel_id, planlanan_vade)`
* **Konuşmacı (Eren, 45 sn):** Hiçbir tabloda DELETE yetkisi yok; kayıtlar `aktif_mi`, `IPTAL`, `GECERSIZ` ile kapanır. Silme kuralı her FK'de RESTRICT (yalnız günlüğün kullanıcı bağı SET NULL).

## Slayt 9 · Dizinler

* **Ana mesaj:** 95 dizin; her biri hangi sorguyu hızlandırdığıyla birlikte `0003_dizinler.sql`'de. Bazı dizinler iş kuralı da taşır.
* **Görsel:** tablo (§8.4'ten): trigram GIN `ix_bina_adres_trgm` → benzer bina; bileşik `ix_kontrol_baca_tarih` → bacanın geçmişi; kısmi `ix_kontrol_acik` → paneldeki açık işler; kısmi benzersiz `ux_rapor_gecerli_no`, `ux_kontrol_tek_acik`, `ux_rapor_tek_revizyon` → kural; FK dizinleri.
* **Konuşmacı (Eren, 45 sn):** PostgreSQL FK sütunlarına kendiliğinden dizin kurmaz, biz kurduk. Benzer bina sorgusu: `similarity()` ≥ 0,85 ve rakamlar aynıysa aynı bina; rakamlar farklıysa skor 0,84'e kırpılır, “No 5” ile “No 15” asla otomatik eşleşmez. Ölçüm: büyük veride `EXPLAIN ANALYZE` sonuçları hazırlık listesinde (H-13); ölçülmeden “hızlandı” demeyiz.

## Slayt 10 · Tetikleyiciler ve saklı yordamlar

* **Ana mesaj:** İş kuralları veritabanında: 53 tetikleyici + yordamlar; arayüz atlansa da kural çalışır. Hatalar `VT001–VT014` koduyla Türkçe döner.
* **Görsel:** solda `docs/rapor/sekil_yasam.png` (süreç sırası ve durum geçişleri); sağda VT kodu tablosu (VT001 süreç sırası, VT004 onaylı kayıt, VT006 yetki / ikinci göz, VT007 kalibrasyon, VT012 revizyon, VT013 sürüm çakışması).
* **Konuşmacı (Eren, 60 sn):** `tg_kontrol_denetim` süreç sırasını ve zincir bağını kurar; `tg_rapor_kilit` onaylı raporun içeriğini JSONB karşılaştırmasıyla kilitler; `tg_islem_logu` 16 tabloda eski / yeni değeri yazar, günlük kendisi değiştirilemez. Çok tabloya yazan her işlem tek yordam = tek transaction (`sp_kontrol_kaydet`, `sp_raporu_onayla`). Rapor numarası `INSERT … ON CONFLICT … RETURNING` ile eşzamanlı onayda bile çakışmaz. Aktarımda her satır `BEGIN … EXCEPTION` = SAVEPOINT.

## Slayt 11 · Güvenlik: RLS, roller, yedek

* **Ana mesaj:** 63 RLS politikası; onay bekleyen kullanıcı tek satır göremez; yönetici kontrol ve raporu yalnız okur; rapora yalnız yordam yazar. Yedek: günlük `pg_dump`.
* **Görsel:** rol–erişim matrisi (README “Roller” tablosu / rapor Tablo 7.x) + kod kutusu:
  * `create policy kontrol_guncelle on kontrol for update to authenticated using (fn_rol_var('MUAYENE_MUHENDISI','ONAY_MUHENDISI') and durum = 'ACIK');`
  * küçük görsel: `docs/rapor/ekran_bekliyor.png`
* **Konuşmacı (Kıvanç, 60 sn):** Parola veritabanında yok; Google ile giriş, ilk girişte `BEKLIYOR`. Görünümler `security_invoker = true`, RLS görünümde de geçerli. Anonim kullanıcı yalnız `fn_rapor_dogrula`'yı çalıştırır; kişisel veri dönmez. Yedek: GitHub Actions ile günlük `pg_dump`, 30 gün saklama, yedek `YEDEK_PAROLASI` ile şifreli; aylık ve elle tetiklenen geri yükleme denemesi — hepsi tek `.github/workflows/yedek.yml`'de birleştirildi. **Secret'ların girilmesi ve ilk gerçek çalıştırma hazırlık listesinde** (H-07).

## Slayt 12 · Entegrasyonlar

* **Ana mesaj:** Google girişi, e-posta hatırlatma (Edge Function + Cron, Brevo / Mailtrap), XLSX/CSV içe–dışa aktarım, Word → Excel dönüştürücü, JSON/XML rapor, PWA çevrimdışı.
* **Görsel:** 2×3 kart; küçük ekranlar `ekran_aktarim.png`, `ekran_hatirlatma.png`, `ekran_istatistik.png`
* **Konuşmacı (Kıvanç, 45 sn):** Word dönüştürücü (`tools/word_xlsx`) tahmin yapmaz, anlamadığını `_ham` sütununda saklar. Aktarımda eski numara korunur, sayaç devamından sürer. Gönderim tarafının canlı durumu: hangi adımın denendiğini açıkça söyleriz.

## Slayt 13 · Canlı demo

* **Ana mesaj:** Dört rolle bir bacanın hikâyesi + veritabanı tarafında kuralların kanıtı.
* **Görsel:** yalnız başlık ve rol sırası: Büro → Muayene mühendisi → Onay mühendisi → Yönetici → Hatırlatma → Çevrimdışı → SQL. Yedek görseller: `ekran_kontrol_listesi.png`, `ekran_cekis_hesabi.png`, `ekran_rapor_onayli.png`.
* **Konuşmacı:** `demo_senaryosu.md`'ye göre (≈12 dk).

## Slayt 14 · Test ve doğrulama

* **Ana mesaj:** 49 otomatik test (24 iş kuralı + 20 aktarım eşleme + 5 Word aktarım) ve 28 adımlık tarayıcı senaryosu; testler gerçek hatalar yakaladı.
* **Görsel:** iki büyük sayı kutusu (49 / 28) + `npm test` çıktısının ekran görüntüsü (sunumdan önce yeniden alınacak; H-15).
* **Konuşmacı (Burak, 45 sn):** Yakalanan hatalar: `+90 532 …` telefonun normalizasyondan önce uzunluk kısıtına takılması; `extensions` şeması kullanım izni; yeni bina formunda ilçenin sessizce ilk seçeneğe düşmesi. Gereksinimlerle madde madde karşılaştırma: 15 gereksinimde sapma bulundu ve düzeltildi. Sınır: testler PGlite'ta; Supabase'de koşturma hazırlık listesinde.

## Slayt 15 · Ekip ve emek

* **Ana mesaj:** 441 adam-saat (6 Aralık raporu itibarıyla); görev dağılımı.
* **Görsel:** `docs/rapor/10_gorevler.md` Tablo 10.1 ve 10.2'den özet; finale kadarki saatler eklenecek.
* **Konuşmacı (Mustafa, 30 sn):** Herkes kendi alanını bir cümleyle söyler.

## Slayt 16 · Bilinen sınırlar ve sonraki adımlar

* **Ana mesaj:** Neyin bitmediğini açıkça söyleriz.
* **Görsel:** madde listesi (README “Bilinen sınırlar” + hazırlık listesinin kalanları): canlı Supabase’de uçtan uca deneme durumu; PDF tarayıcının “PDF olarak kaydet”iyle; çevrimdışı mod formun önceden açılmış olmasını ister; kontrol listesi metinleri Esgaz formuyla son eşitleme; kurumsal antetli şablon; firma kabul testi.
* **Konuşmacı (Mustafa, 30 sn):** “Sunum gününe kadar tamamlananları bu slaytta güncelleyeceğiz.” (Slaytın son hâli prova gecesi güncellenir.)

## Slayt 17 · Teşekkür ve sorular

* **Ana mesaj:** Teşekkürler — sorular.
* **Görsel:** QR (rapor doğrulama sayfasına veya yayın adresine; canlı adres yoksa koymayın), ekip adları.
* **Konuşmacı:** Sorulara rol dağılımı: veritabanı → Eren; arayüz, PWA → Burak; entegrasyon, yedek, güvenlik → Kıvanç; iş süreci, gereksinim → Mustafa. Hazır cevaplar `hazirlik_listesi.md` §3'te.

---

## Yedek slaytlar (sunum dosyasının sonunda, gösterilmez)

* Y1 · `docs/er/sekil_A.png`, `sekil_B.png`, `sekil_E.png` (E/R ayrıntıları)
* Y2 · 44 FK ilişki tablosu (`06_veritabani_tasarimi.md` §6.9)
* Y3 · Örnek sorgular: `DISTINCT ON` ile vadesi yaklaşan bacalar, `rank() over` + `FILTER` ile sık uygunsuz maddeler (§8.8)
* Y4 · Demo aksarsa ekran görüntüleri sırasıyla: `ekran_giris`, `ekran_aktarim`, `ekran_benzer_bina`, `ekran_kontrol_listesi`, `ekran_cekis_hesabi`, `ekran_rapor_taslak`, `ekran_rapor_onayli`, `ekran_dogrulama`, `ekran_kullanicilar`, `ekran_istatistik`, `ekran_gunluk`, `ekran_hatirlatma`, `ekran_mobil_liste`
* Y5 · VT001–VT014 hata kodlarının tam tablosu (`09_entegrasyonlar.md` §9.5)
