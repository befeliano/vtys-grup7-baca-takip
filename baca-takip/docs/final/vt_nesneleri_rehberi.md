# Veri Tabanı Nesneleri Sunum Rehberi (saklı yordam · fonksiyon · tetikleyici)

Grup 7 · Baca Takip · Hazırlanma 17.12.2026 · Ekip içi belge (rapora girmez)

Hoca "şu tetikleyici nerede çalışıyor, kodunu göster" dediğinde bu belgeye bakın. Her nesne için üç gösterim yolu
vardır:

1. **Uygulamada işlem → sonuç.** Nesneyi çalıştıran düğmeye basılır, sonuç ya da hata ekranda görülür.
2. **Veri tabanı nesneleri ekranı.** Sol menü **Yönetim → Veri tabanı nesneleri** (yalnız yönetici). Nesne aranır,
   satıra tıklanır, kodu açılır. Kod dosyadan değil, veri tabanı kataloğundan canlı okunur.
3. **Supabase SQL Editor'de tek satır** (gerekirse). Kalıplar 3. bölümde.

Nesne adları ve ekran adları `supabase/migrations/0001…0012, 0015` ve `web/js/pages/*.js` dosyalarından alındı.
Ayrıntılı demo akışı `sinif_demosu.md` dosyasındadır; bu belge o akışın "soru gelirse" ekidir.

> **Dürüstlük notu.** Veri tabanı nesneleri ekranı ve `0015_vt_nesneleri.sql` 17.12.2026'da yalnız demo modunda
> (PGlite) ve `npm test` ile denendi. Canlıda kullanmak için sunumdan önce 0015'in Supabase SQL Editor'de
> çalıştırılması ve `web/` klasörünün Hostinger'a yeniden yüklenmesi gerekir (7. bölüm). Bu yapılmadıysa
> sınıfta ekranı demo modunda açın (`?demo=selim.aydin`) ve bunu söyleyin.

---

## 1. Hızlı başvuru: "Hoca X sorarsa → şunu aç"

Ekran adresleri aynı sekmede yazılabilir. `ara=` bir nesneye tam uyarsa kodu açık gelir.

| Hoca sorarsa | Uygulamada göster (1) | Kodu aç (2): adres | Kim |
|---|---|---|---|
| "Saklı yordamlarınız neler?" | — | `#/vt-nesneleri` (Saklı yordamlar sekmesi; 0012'ye kadar 17, 0014 ile 21) | Eren |
| "Kaç tetikleyici var, hangi tabloda?" | — | `#/vt-nesneleri?sekme=tetikleyici` (üstte sayılar; 2. bölüm) | Eren |
| "Sınıf test verisi / sıfırlama nasıl?" | Tanımlar → test verisi / sıfırlama (geçici) | `?ara=sp_test_verisi_yukle`, `?ara=sp_tum_verileri_sifirla` | Mustafa |
| "Rapor onayı nasıl çalışıyor? İkinci göz?" | Rapor önizleme → **Raporu onayla** (kendi raporunda sarı uyarı) | `#/vt-nesneleri?ara=sp_raporu_onayla` | Eren |
| "Onaylı rapor değişmez dediniz, nerede?" | Onaylı rapor → **Kontrol kaydı** (salt okunur) | `#/vt-nesneleri?ara=tg_rapor_kilit` ve `?sekme=tetikleyici&ara=tg_01_kilit` | Eren |
| "Rapor numarası nasıl üretiliyor, çakışmaz mı?" | Kontrol formu → **Kaydet ve rapor taslağı oluştur** → B-PE-2026… | `#/vt-nesneleri?ara=sp_rapor_no_uret` | Burak |
| "Kontrol nasıl kaydediliyor, transaction?" | Kontrol formu → **Kaydet** | `#/vt-nesneleri?ara=sp_kontrol_kaydet` | Burak |
| "Sonucu kim belirliyor?" | Çekiş hesabı → Kaydet: genel sonuç kendiliğinden | `?ara=fn_kontrol_sonuc_hesapla`, `?ara=tg_cekis_genel_sonuc` | Burak |
| "Süreç sırası (proje → montaj → sızdırmazlık)?" | Yeni kontrol sihirbazı: yalnız sıradaki tür çıkar | `#/vt-nesneleri?ara=tg_kontrol_denetim` + SQL 3 (`sinif_demosu.md`) | Eren |
| "Baca statüsünü elle değiştirebilir miyim?" | Baca düzenle: alan yok | `?ara=tg_baca_statu_kilit` + SQL 4 | Eren |
| "Çevrimdışı eşitleme, çakışma?" | F12 → Offline → Kaydet → Online | `?ara=sp_taslak_esitle`, `?ara=tg_surum_denetimi` | Burak |
| "Geçmiş raporlar nasıl aktarılıyor? SAVEPOINT?" | Geçmiş rapor aktarımı → **n satırı aktar** | `#/vt-nesneleri?ara=sp_arsiv_satiri_aktar` | Kıvanç |
| "Google ile giren kullanıcı ne oluyor?" | InPrivate → Google ile giriş → "Onay bekleniyor" | `?sekme=tetikleyici&ara=tg_auth_yeni_kullanici` | Kıvanç |
| "Benzer adres nasıl bulunuyor?" | Müşteri ve bina → **+ Bina** → adres yaz | `?ara=fn_benzer_bina_bul` | Kıvanç |
| "QR doğrulama, anonim erişim?" | InPrivate → `#/dogrula/<kod>` | `?ara=fn_rapor_dogrula` (Güvenlik sütunu: "anonim + oturum") | Kıvanç |
| "Değişiklik kaydı (log) nerede?" | **İşlem günlüğü** → satıra tıkla | `?sekme=tetikleyici&ara=tg_99_log` (altta son 30 gün sayıları) | Mustafa |
| "Günlüğü silebilir misiniz?" | — | `?ara=tg_log_degistirilemez` + yedek SQL (günlük güncelleme → VT004) | Mustafa |
| "İstatistikler hangi sorgudan?" | **İstatistikler** | `?ara=fn_istatistik`, `?ara=fn_tamamlanmamis_yeni_baca`, `?ara=fn_olasi_mukerrer` | Mustafa |
| "Panel sayıları?" | **Panel** | `?ara=fn_panel_ozeti`, `?ara=fn_yaklasan_periyodik` | Mustafa |
| "Kullanıcı onayı / rol nerede?" | **Kullanıcılar** → Onayla | `?ara=sp_kullanici_onayla`, `?ara=fn_yetki_zorunlu` | Mustafa |
| "RLS nerede? Yetki nasıl?" | Büro menüsünde Kullanıcılar yok | `?ara=fn_aktif_mi`, `?ara=fn_rol_var` (açıklamalarda hangi politikalar) | Eren |
| "Bu açıklamaları nereye yazdınız?" | — | Ekrandaki her açıklama `COMMENT ON` ile veri tabanında; SQL: `select obj_description('sp_raporu_onayla'::regproc, 'pg_proc');` | Eren |

Tam adres örneği (canlı): `https://adilmuayeneyonetim.com/#/vt-nesneleri?ara=sp_raporu_onayla`.
Demo: `https://adilmuayeneyonetim.com/?demo=selim.aydin#/vt-nesneleri?ara=sp_raporu_onayla`.

---

## 2. Veri tabanı nesneleri ekranı nasıl kullanılır

- **Açmak:** yönetici hesabıyla sol menü **Yönetim → Veri tabanı nesneleri**. Diğer rollerin menüsünde yoktur.
- **Üstteki sayılar:** tablo, görünüm, saklı yordam (`sp_`), fonksiyon (`fn_`), tetikleyici fonksiyonu,
  tetikleyici, RLS politikası, dizin. Sayılar her açılışta katalogdan hesaplanır, elle yazılmaz.
  Demo modunda 17.12.2026 (0001–0015): 32 · 7 · 21 · 37 · 25 · 59 (+1 auth.users) · 64 · 99. Rapordaki sayılar
  (31 tablo, 48 fonksiyon/yordam, 17 `sp_`, 57 tetikleyici, 63 politika, 96 dizin) 0012 sonundaki durumdur; 0014
  `hata_kaydi` tablosu, 4 yordam (`sp_test_verisi_yukle`, `sp_tum_verileri_sifirla`, `sp_hata_kaydet`,
  `sp_adres_anahtarlarini_yenile`), yardımcı fonksiyonlar ve 2 tetikleyici, 0015 iki fonksiyon ekler. Hoca sayı
  sorarsa ekrandakini söyleyin ve farkın bu migrasyonlardan geldiğini belirtin. 0014 değişirse sayılar da değişir.
- **Sekmeler:** Saklı yordamlar · Fonksiyonlar · Tetikleyiciler. Arama kutusu ada, açıklamaya, ekran adına, tabloya
  ve gereksinim koduna göre süzer (ör. "onayla", "rapor", "VG-31").
- **Satır:** ad ve parametreleri, güvenlik türü, açıklama, **Kullanıldığı yer** (ekran → düğme), gereksinim kodu.
  - `DEFINER` (turuncu): `SECURITY DEFINER`, sahibinin yetkisiyle çalışır, yetkiyi ilk satırda kendisi denetler.
  - `INVOKER`: çağıranın yetkisiyle çalışır, RLS aynen geçerlidir.
  - Altındaki not: "uygulamadan çağrılır" (authenticated EXECUTE yetkisi var), "anonim + oturum"
    (yalnız `fn_rapor_dogrula`), "yalnız içeriden" (istemciye kapalı, yalnız başka yordam/tetikleyici çağırır).
- **Tetikleyici satırı:** tetikleyici adı → bağlı fonksiyon, tablo, zaman (BEFORE mavi, AFTER yeşil), olaylar.
  Tıklanınca önce `CREATE TRIGGER …` tanımı, altında tetikleyici fonksiyonunun kodu açılır.
- **Kopyala:** kod panoya alınır (SQL Editor'e yapıştırmak için).
- **Son 30 gün kartı** (yalnız Tetikleyiciler sekmesinde): `tg_99_log` tetikleyicisinin işlem günlüğüne yazdığı satır
  sayıları, tablo tablo. "Tetikleyici gerçekten çalışıyor mu?" sorusunun cevabıdır. Tablo adına tıklayınca İşlem
  günlüğü açılır.
- **Arkada çalışan:** `fn_vt_nesneleri()` (0015, SECURITY DEFINER; yalnız aktif yönetici ve mühendis, diğerleri
  VT006/VT014, anonim 42501) ve `fn_vt_nesne_kullanim(30)` (yalnız yönetici). Kod `pg_get_functiondef` ve
  `pg_get_triggerdef`, açıklama `obj_description` ile okunur.

---

## 3. SQL Editor'de tek satır kalıpları

Hepsi yalnız okur. Her birini ayrı çalıştırın.

```sql
-- bir yordamın açıklaması ve kodu
select obj_description('sp_raporu_onayla'::regproc, 'pg_proc') as aciklama;
select pg_get_functiondef('sp_raporu_onayla'::regproc);

-- bir tablodaki tetikleyiciler, çalışma sırası ve açıklamaları
select tgname, pg_get_triggerdef(oid, true) as tanim, obj_description(oid, 'pg_trigger') as aciklama
  from pg_trigger where tgrelid = 'rapor'::regclass and not tgisinternal order by tgname;

-- bir tetikleyici fonksiyonunun bağlı olduğu bütün tablolar
select tgrelid::regclass as tablo, tgname from pg_trigger
 where tgfoid = 'tg_islem_logu'::regproc order by 1;

-- tüm yordamların listesi ve güvenlik türü
select proname, prosecdef as security_definer, obj_description(oid, 'pg_proc') as aciklama
  from pg_proc where pronamespace = 'public'::regnamespace and proname like 'sp\_%' order by proname;
```

Kural ihlali gösterimleri (kesin hata, veri değişmez) `sinif_demosu.md` 6. bölümdedir: SQL 3 süreç sırası (VT001),
SQL 4 statü kilidi (VT001), SQL 5 onaylı rapor kilidi (VT004), yedek: günlük değiştirilemez (VT004).

---

## 4. Ortak kavramlar (her soruda işe yarar)

- **Saklı yordam (`sp_`) ile fonksiyon (`fn_`) farkı bizde:** PostgreSQL'de ikisi de `CREATE FUNCTION` ile yazılır
  (Supabase/PostgREST `rpc()` ile fonksiyon çağırır). Adlandırma kuralımız: birden çok tabloya **yazan** iş akışı
  `sp_`, yalnız **okuyan** ya da hesaplayan `fn_`. Tetikleyici fonksiyonları `tg_` önekli ve `RETURNS trigger`.
- **Neden uygulamada değil de veri tabanında?** Kural veri tabanında olursa arayüz atlanıp REST'e doğrudan istek
  gönderilse de, SQL Editor'den yazılsa da, ileride başka bir uygulama bağlansa da çalışır. Arayüz aynı kuralı
  kullanıcıya erken göstermek için tekrar edebilir ama asıl engel veri tabanındadır.
- **Tek işlem (transaction):** bir yordamın bütün adımları tek işlemdir. Bir adım hata verirse hepsi geri alınır.
  Örnek: `sp_kontrol_kaydet` 20 madde yazarken birinde U.D. açıklaması eksikse hiçbiri yazılmaz.
- **SAVEPOINT:** PL/pgSQL'de `BEGIN … EXCEPTION … END` bloğu alt işlemdir. `sp_arsiv_satiri_aktar` ve
  `sp_taslak_esitle` bunu kullanır: hatalı satır yalnız kendini geri alır, hata iletisi tabloya yazılır.
- **SECURITY DEFINER:** istemci `rapor`, `kullanici`, `islem_logu`, sayaç gibi tablolara doğrudan yazamaz (0007'de
  INSERT/UPDATE geri alındı). Yalnız yordamlar yazar; bu yüzden sahibinin yetkisiyle çalışırlar ve ilk satırda
  `fn_yetki_zorunlu(...)` ile çağıranın onaylı ve yetkili olduğunu denetlerler. `set search_path = public` ile başka
  şemadaki aynı adlı nesnenin araya girmesi önlenir.
- **BEFORE / AFTER:** BEFORE tetikleyicisi satır yazılmadan önce çalışır; satırı değiştirebilir (normalizasyon) ya da
  hata atıp reddedebilir (kilit, denetim). AFTER tetikleyicisi yazıldıktan sonra çalışır; başka tabloya yazar
  (günlük, türetilen sonuç, önceki revizyonu geçersiz yapma).
- **Ad sırası:** PostgreSQL aynı olaydaki tetikleyicileri ada göre sıralar. Bu yüzden `tg_01_` kilit, `tg_02_`
  sürüm, `tg_03_` iş kuralı, `tg_04_` normalizasyon/bütünlük, `tg_05_/06_` alan güncelleme, `tg_9x_` AFTER,
  `tg_99_log` en son.
- **Hata kodları:** iş kuralı hataları `RAISE EXCEPTION … USING ERRCODE = 'VT0xx'` ile atılır (VT001–VT014, liste
  `0004_fonksiyonlar.sql` başında). `web/js/data/api.js` kodu tanır ve Türkçe iletiyi gösterir.
- **İşlem içi bayraklar:** `set_config('vt.onay', 'on', true)` yalnız `sp_raporu_onayla` içinde açılır;
  `tg_rapor_denetim` bu bayrak yoksa onayı reddeder. `vt.arsiv` arşiv aktarımında süreç sırasını eski raporlar
  için kapatır (tarih kuralları yine çalışır). `true` parametresi bayrağın yalnız o işlem için geçerli olduğu anlamına
  gelir.

---

## 5. Nesne nesne anlatım

Her kartta: **Ne yapar** · **Neden veri tabanında** · **Ekran → tıklama** · **Nasıl gösterilir (1/2/3)** · **Olası
soru → kısa cevap**. Dosya adı parantez içinde.

### 5.1 Saklı yordamlar (0012'ye kadar 17 `sp_`; 0014 ile 21)

#### sp_kontrol_kaydet (0006) — Burak
- **Ne yapar:** kontrolü ve bütün ayrıntılarını (madde sonuçları, çekiş hesabı ve yükleri, sızdırmazlık testi,
  standartlar, notlar) tek çağrıda ekler veya günceller. Yeni kontrolde türe göre varsayılan standartları ekler.
  Ayrıntılar değiştiyse günlüğe tek bir `kontrol_ayrinti` satırı yazar (`fn_kontrol_detay_ozeti` önce/sonra).
- **Neden yordam:** 6 tabloya yazıyor; yarım kalırsa kontrol tutarsız olur. Tek işlem = ya hepsi ya hiçbiri.
  Aynı yordamı çevrimdışı eşitleme de kullanıyor, kural iki yerde yazılmıyor.
- **Ekran:** Yeni kontrol → **Kontrolü başlat**; Kontrol formu (her sekme) → **Kaydet**.
- **Göster:** (1) Kontrol listesinde bir maddeyi U.D. yap, açıklama boş → Kaydet → "Uygun değil olarak işaretlenen
  maddede açıklama zorunludur." (2) `#/vt-nesneleri?ara=sp_kontrol_kaydet`, kodda `beklenen_surum` ve
  `CAKISMA` satırlarını göster.
- **Soru:** "Hata olursa yarısı kaydedilir mi?" → Hayır, yordam tek işlem; CHECK kısıtı hata verince bütün kayıt
  geri alınır. "Neden sil-yeniden ekle?" → Ayrıntı satırları kontrolle birlikte gelir; her ekleme yine kilit ve tür
  tetikleyicilerinden geçer, onaylı kontrolde `tg_detay_kilit` reddeder.

#### sp_taslak_esitle (0006) — Burak
- **Ne yapar:** IndexedDB'de bekleyen çevrimdışı kaydı sunucuya işler. Aynı `esitleme_kimligi` daha önce işlendiyse
  tekrar yazmaz (`{"tekrar": true}`), sürüm farklıysa `CAKISMA`, kural hatasında `HATA` döner; sonucu
  `esitleme_kaydi` tablosuna yazar. İçeride `sp_kontrol_kaydet`'i SAVEPOINT bloğunda çağırır.
- **Neden yordam:** bağlantı yanıt gelmeden koparsa istemci aynı isteği yeniden gönderir; kopya kaydı veri tabanı
  engellemeli (idempotent).
- **Ekran:** otomatik (tarayıcının `online` olayı); durum **Çevrimdışı taslaklar** ekranında.
- **Göster:** (1) `sinif_demosu.md` Adım 10. (2) `?ara=sp_taslak_esitle`, `exception when others` bloğu.
- **Soru:** "Aynı kayıt iki kez gelirse?" → `esitleme_kaydi.istemci_kimligi` tekil; ikinci gelişte önceki başarılı
  sonuç döner, yeni satır açılmaz. "Final öncesi bulduğunuz hata?" → aynı kontrolde ikinci çevrimdışı düzenleme
  kayboluyordu; artık her gönderimin kendi eşitleme kimliği var (test 15 ve e2e 29. adım).

#### sp_rapor_olustur (0006) ve sp_rapor_no_uret (0004) — Burak
- **Ne yapar:** açık kontrolden TASLAK rapor üretir: `fn_kontrol_sonuc_hesapla` ile hazırlığı denetler ve sonucu
  türetir, `fn_rapor_tipi_of` ile tipi, `sp_rapor_no_uret` ile numarayı, `fn_dogrulama_kodu` ile QR kodunu verir.
  Numara tek ifadeyle: `INSERT … ON CONFLICT (rapor_tipi, yil) DO UPDATE SET son_sira = son_sira + 1 RETURNING`.
- **Neden veri tabanında:** numara kesintisiz ve tekil olmalı. Uygulamada "en büyük numara + 1" yapılırsa aynı anda
  gelen iki istek aynı numarayı alır. Upsert satırı kilitler, ikinci işlem bekler.
- **Ekran:** Kontrol formu → Özet ve rapor → **Kaydet ve rapor taslağı oluştur**.
- **Göster:** (1) düğme → rapor önizleme `B-PE-2026xxxxx`, "Taslak". (2) `?ara=sp_rapor_no_uret`. (3)
  `select * from rapor_numara_sayaci order by rapor_tipi, yil;`
- **Soru:** "Yıl değişince?" → anahtar (tip, yıl); yeni yılda ilk upsert 1'den başlar. "Eşzamanlılığı test ettiniz
  mi?" → kod satır kilidine dayanıyor, ama çok kullanıcılı eşzamanlı test yapılmadı (raporda "canlıda denenmedi").

#### sp_raporu_onayla (0006) — Eren
- **Ne yapar:** taslak raporu onaylar. Sırasıyla: `fn_yetki_zorunlu('ONAY_MUHENDISI')`, rapor ve kontrol satırlarını
  `FOR UPDATE` kilitler, personelin `onay_yetkisi` var mı, hazırlayan ≠ onaylayan (ikinci göz), sonucu yeniden
  hesaplar, kontrolü `TAMAMLANDI` yapar, `fn_rapor_goruntusu` ile değişmez kopyayı `veri_goruntusu`'na yazar,
  `vt.onay` bayrağıyla raporu ONAYLANDI yapar.
- **Neden yordam:** onay yasal imza yerine geçiyor; kural arayüzde kalırsa REST'e doğrudan istekle atlanabilir.
  `FOR UPDATE` iki onay mühendisinin aynı anda onaylamasını önler.
- **Ekran:** Rapor önizleme → **Raporu onayla** (yalnız onay mühendisinde görünür).
- **Göster:** (1) Ayşe'nin kendi taslağı: sarı uyarı; başka taslak → onay → "Onaylandı" ve QR. (2)
  `?ara=sp_raporu_onayla` (ekran görüntüsü: `docs/final_rapor/img/ekran_vt_nesneleri.png`), "ikinci göz" satırı.
- **Soru:** "Muayene mühendisi REST ile çağırırsa?" → ilk satır VT006 verir (test 8 ve 25). "Neden değişmez kopya?"
  → tanımlar (madde metni, standart) sonradan değişse de onaylı rapor onay anındaki hâliyle kalır.

#### sp_revizyon_ac (0006) — Eren
- **Ne yapar:** onaylı rapor için kontrolü ve bütün ayrıntılarını kopyalar, aynı rapor numarasıyla `revizyon_no + 1`
  TASLAK açar. Açık revizyon varsa VT012 (`ux_rapor_tek_revizyon` dizini de korur). Yeni revizyon onaylanınca
  `tg_rapor_onay_sonrasi` eskisini GECERSIZ yapar.
- **Ekran:** Rapor önizleme → **Revizyon aç** → gerekçe.
- **Göster:** (1) Rev.1 ve "Revizyon zinciri". (2) `?ara=sp_revizyon_ac`.
- **Soru:** "Eski sürüm silinir mi?" → Hayır, GECERSIZ olur; QR ile doğrulamada "daha yeni sürüm var" görünür.

#### sp_kontrol_iptal (0006) — Burak
- **Ne yapar:** açık kontrolü gerekçesiyle IPTAL yapar (silmez), taslak raporunu GECERSIZ yapar. Gerekçe boşsa VT003.
- **Ekran:** Kontrol formu → **Kontrolü iptal et**.
- **Soru:** "Silme var mı?" → Hiçbir tabloda DELETE yetkisi yok (0007); iptal ve pasife alma var.

#### sp_arsiv_satiri_aktar ve sp_arsiv_elle_esle (0006) — Kıvanç
- **Ne yapar:** eski Word/Excel raporunun bir satırını aktarır: ilçeyi bulur, adresi `fn_benzer_bina_bul` ile eşler
  (eşik `benzerlik_ayni_esigi` 0,85 üstü otomatik, `benzerlik_uyari_esigi` 0,60 üstü elle eşleştirme bekler, altı
  yeni bina), müşteri, baca, kontrol ve onaylı ARSIV raporu açar; eski rapor numarasını korur, sayacı ileri alır.
  Satır `BEGIN … EXCEPTION` (SAVEPOINT) içinde: hata olursa o satırın bina/müşteri kayıtları da geri alınır, ileti
  `aktarim_satiri.hata_mesaji`'na yazılır. `sp_arsiv_elle_esle` bekleyen satırı seçilen binaya bağlayıp yeniden
  aktarır.
- **Neden yordam:** yüzlerce satırlık dosyada bir satır bozuk diye her şeyin geri alınmaması, ama bozuk satırın da
  yarım kayıt bırakmaması gerekiyor. Bunu yalnız veri tabanı alt işlemi sağlar.
- **Ekran:** Geçmiş rapor aktarımı → dosya seç → sütun eşleme → **n satırı aktar**; sonuç tablosunda bekleyen satır.
- **Göster:** (1) `sinif_demosu.md` Adım 8. (2) `?ara=sp_arsiv_satiri_aktar`, `exception when others` bölümü.
- **Soru:** "Gelecek tarihli satır?" → tetikleyici (`tg_kontrol_butunluk`) reddeder, satır HATALI olur, diğerleri
  etkilenmez. "Aynı dosya iki kez yüklenirse?" → eski numaralar zaten kayıtlı olduğu için o satırlar HATALI olur.

#### sp_giris (0006) — Kıvanç
- **Ne yapar:** açılışta kullanıcının durumunu (AKTIF / BEKLIYOR / RED / PASIF), rolünü ve personelini döndürür,
  `son_giris_zamani`'nı yazar. Uygulama "Onay bekleniyor" ekranına buna göre karar verir.
- **Göster:** InPrivate Google girişi → "Onay bekleniyor". `?ara=sp_giris`.

#### sp_kullanici_onayla, sp_kullanici_reddet, sp_kullanici_rol_degistir, sp_kullanici_durum_ayarla (0006) — Mustafa
- **Ne yapar:** yönetici bekleyen kullanıcıyı personele bağlayıp rol verir / reddeder / rol değiştirir / pasife alır.
  Hepsi `fn_yetki_zorunlu('YONETICI')` ile başlar. Son aktif yöneticiyi `tg_kullanici_denetim` korur (VT009).
- **Neden yordam:** istemcinin `kullanici` tablosuna yazma yetkisi yok (0007); rol değişikliği ancak bu yordamlarla.
- **Ekran:** Kullanıcılar → **Onayla** / **Reddet** / rol seçimi / pasife al.
- **Soru:** "Pasif kullanıcı ne olur?" → `fn_aktif_mi()` yanlış döner, RLS hemen hiçbir satır göstermez.

#### sp_ilk_yonetici_ata (0006) — Mustafa
- Kurulumda bir kez SQL Editor'den (service_role). Sistemde aktif yönetici varsa VT009. İstemciye kapalı.

#### sp_bina_birlestir (0006) — Kıvanç
- **Ne yapar:** mükerrer binanın bacalarını ve aktarım satırlarını hedef binaya taşır, kaynak binayı pasife alır
  (silmez). Aynı bina ise VT010.
- **Ekran:** Müşteri ve bina → bina ayrıntısı → **Başka binayla birleştir**. Adaylar İstatistikler → Olası mükerrer
  listesinden bulunur.

#### sp_hatirlatma_planla (0006) — Mustafa
- **Ne yapar:** `fn_yaklasan_periyodik` sonucundaki her baca için ilgili muayene personeline ve aktif yöneticilere
  e-posta kaydı kuyruğa alır; `(baca, personel, vade)` tekil olduğundan aynı vade için ikinci e-posta oluşmaz.
- **Ekran:** Periyodik takvim → **Hatırlatma e-postalarını kuyruğa al**; E-posta kayıtları → **Yeni hatırlatmaları
  kuyruğa al**. Gönderimi Edge Function `eposta-gonder` yapar.
- **Soru:** "Mail gidiyor mu?" → Ekip testinde gönderim yapıldı; günlük zamanlama ve büyük hacim canlıda henüz
  denenmedi (00_bilgiler.md dürüstlük listesine göre söyleyin).

#### 0014 ile gelenler: sp_test_verisi_yukle, sp_tum_verileri_sifirla, sp_hata_kaydet, sp_adres_anahtarlarini_yenile
Bu dört yordam ve `tg_95_anahtar_yenile` tetikleyicisi 17.12.2026'da paralel olarak eklendi; ayrıntı ve ekran adları
için `0014_sinif_demo_ve_kalite.sql` başındaki açıklamaya bakın (o dosyanın sahibi ekip arkadaşı/ajan, bu belge
yalnız özetler). Arayüz bağlantıları bu belge yazılırken henüz kodda değildi; sunumdan önce ekranda deneyin.
- `sp_test_verisi_yukle` / `sp_tum_verileri_sifirla`: **geçici** sınıf sunumu araçları, yalnız aktif yönetici. Test
  verisi iş kurallarından (tetikleyiciler) geçerek yüklenir; sıfırlama tam onay metni ister (VT015), kullanıcıları ve
  tanımları korur. Hocaya: "Firmaya teslimden önce bu iki yordam ve düğme kaldırılacak; kaldırma betiği hazır."
- `sp_hata_kaydet`: reddedilen (geri alınan) denemeyi `hata_kaydi` tablosuna yazar; böylece "başarısız denemeler
  günlükte yok" sınırlılığı kapanır. `hata_kaydi` da `tg_01_degistirilemez` ile değiştirilemez.
- `sp_adres_anahtarlarini_yenile` ve `tg_95_anahtar_yenile` (adres_kisaltma, AFTER, deyim düzeyinde): kısaltma
  tablosu değişince eski binaların adres anahtarı yeniden hesaplanır; çakışanlar birleştirme adayı olarak döner.

### 5.2 Önemli fonksiyonlar (`fn_`)

| Fonksiyon | Ne yapar | Ekran | Göster / cevap |
|---|---|---|---|
| `fn_yetki_zorunlu` (0004) | Her yordamın ilk satırı: onaysızsa VT014, rol uymazsa VT006 | tüm yordamlar | "Yetki iki katman: RLS tablo düzeyinde, bu fonksiyon yordam düzeyinde." |
| `fn_aktif_mi`, `fn_rol_var`, `fn_yonetici_mi` (0004) | RLS politikalarının koşulu | tüm listeler | 0012'de `(select fn_aktif_mi())` biçimine alındı: sorgu başına bir kez hesaplanır (InitPlan); PGlite ölçümünde 13 s → 1 s |
| `fn_kontrol_sonuc_hesapla` (0006) | Sonucu maddelerden, çekişten, testten türetir; VT011 eksik, VT003 açıklamasız U.D. | Kaydet ve rapor taslağı oluştur | İstemciye kapalı (0011): onay bekleyen kişi bile çağıramaz |
| `fn_rapor_goruntusu`, `fn_rapor_onizleme` (0006) | Raporun bütün verisi iç içe JSONB | Rapor önizleme | Onaylı raporun JSON/XML dışa aktarımı bu kopyadan |
| `fn_benzer_bina_bul` (0006) | pg_trgm `similarity()` + rakam kuralı; trigram GIN dizini `ix_bina_adres_trgm` | + Bina formu | "No 45 ile No 145 aynı bina değil: skor 0,84'e kırpılır" (SQL 2) |
| `fn_tr_sade`, `fn_adres_normalize`, `fn_bina_anahtar`, `fn_sayilar` (0004) | Türkçe karakter, kısaltma açma, anahtar | bina kaydı | `select fn_adres_normalize('Büyükdere Mah. Atatürk Cd. No:45');` |
| `fn_rapor_dogrula` (0006) | Anonim QR doğrulama; kişisel veri dönmez | `#/dogrula/<kod>` | Anonim role yalnız bu fonksiyon açık; ekranda "anonim + oturum" |
| `fn_yaklasan_periyodik` (0006) | CTE + `DISTINCT ON` + `make_interval` ile vade | Panel, Periyodik takvim | SQL 6 ikinci sorgu |
| `fn_panel_ozeti` (0006) | Panel sayaçları tek çağrıda | Panel, menü rozetleri | — |
| `fn_istatistik` (0006) | Ortak CTE, `count(*) FILTER`, `rank() OVER (PARTITION BY …)` | İstatistikler | SQL 6 birinci sorgu |
| `fn_tamamlanmamis_yeni_baca`, `fn_olasi_mukerrer` (0012) | VG-88, VG-90 | İstatistikler alt kartları | boşsa "veri yok, sorgu çalışıyor" |
| `fn_bina_gecmisi` (0006) | Binanın bütün raporları | bina ayrıntısı | — |
| `fn_param_sayi` (0004) | Eşik ve süreler `sistem_parametresi`'nden | Tanımlar → parametreler | "Eşikleri koda gömmedik, yönetici değiştirebilir." |
| `fn_vt_nesneleri`, `fn_vt_nesne_kullanim` (0015) | Bu ekranın verisi | Veri tabanı nesneleri | "Bu ekranın kendisi de bir fonksiyon; katalog tablolarını okuyor." |

### 5.3 Tetikleyiciler (0012'ye kadar 57 + 1 ve 24 tetikleyici fonksiyonu; 0014 ile 59 + 1 ve 25)

#### Süreç sırası: tg_03_denetim → tg_kontrol_denetim (kontrol, BEFORE INSERT/UPDATE) — Eren
- **Ne yapar:** yeni bacada periyodik açılamaz; montaj için onaylı ve uygun proje, sızdırmazlık için onaylı ve uygun
  montaj aranır, bulunursa `onceki_kontrol_id` kendiliğinden bağlanır; mevcut bacada proje/montaj açılamaz (VT001).
  Bacası ve türü sonradan değiştirilemez.
- **Neden tetikleyici:** kural hangi yoldan (yordam, REST, SQL, arşiv) satır eklenirse eklensin çalışmalı.
- **Göster:** (1) Yeni kontrol sihirbazında yalnız sıradaki tür. (2) `?ara=tg_kontrol_denetim`. (3) SQL 3 → VT001.
- **Soru:** "Arayüz zaten engelliyor, neden tetikleyici?" → arayüz kullanıcıya kolaylık; SQL 3'te arayüz yokken de
  reddediliyor. "Arşiv aktarımında?" → `vt.arsiv` bayrağıyla eski raporlar sıra denetiminden muaf.

#### Statü ve bütünlük (0011): tg_04_statu_kilit, tg_04_butunluk, tg_04_tarih — Eren
- `tg_baca_statu_kilit` (baca, BEFORE UPDATE): istemci rolü (`authenticated`/`anon`) statüyü değiştiremez (VT001).
  Statüyü yalnız `tg_rapor_onay_sonrasi` (SECURITY DEFINER, sahibinin rolüyle) değiştirir. Göster: SQL 4.
- `tg_kontrol_butunluk` (kontrol): sonuç/durum istemcice yazılamaz, aynı bacaya aynı gün aynı türde ikinci kontrol
  yok, gelecek tarihli muayene yok.
- `tg_rapor_tarih` (rapor, BEFORE INSERT): rapor tarihi gelecekte veya muayeneden önce olamaz (arşiv dahil).
- **Soru:** "Bu açığı nasıl buldunuz?" → kapsam denetiminde statü elle MEVCUT yapılarak süreç sırasının
  atlanabildiği görüldü; 0011 ile kapatıldı ve test 26 eklendi.

#### Onaylı kayıt kilidi: tg_01_kilit (8 tablo) → tg_rapor_kilit / tg_kontrol_kilit / tg_detay_kilit — Eren
- **Ne yapar:** onaylı raporun içeriği, kontrolü ve 6 ayrıntı tablosundaki satırlar değişemez ve silinemez (VT004).
  Rapor kilidi eski ve yeni satırı JSONB'ye çevirip `durum`, `imzali_pdf_dosya_id`, `surum`, `guncelleme_zamani`
  dışındaki alanları karşılaştırır. `tg_detay_kilit` tek fonksiyon, argümanla (`'kontrol'`/`'hesap'`) 6 tabloya bağlı.
- **Neden tetikleyici:** tablo sahibi `postgres` bile değiştiremesin (tetikleyici rol ayırt etmez).
- **Göster:** (1) onaylı raporda **Kontrol kaydı** salt okunur. (2) `?sekme=tetikleyici&ara=tg_01_kilit` (8 satır,
  tablo tablo). (3) SQL 5 → VT004.
- **Soru:** "Hata varsa nasıl düzelteceksiniz?" → Revizyon aç; aynı numaranın Rev.1'i.

#### Onay sonrası: tg_92_onay_sonrasi → tg_rapor_onay_sonrasi (rapor, AFTER) ve tg_rapor_denetim (BEFORE) — Eren
- `tg_rapor_denetim`: tip–tür uyumu (VT005), revizyon numarası (VT012), onay yalnız `vt.onay` bayrağıyla (VT004).
- `tg_rapor_onay_sonrasi`: önceki revizyon GECERSIZ; uygun sızdırmazlık raporunda baca YENI → MEVCUT.
- **Göster:** sızdırmazlık raporu onaylanınca baca ayrıntısında etiket "Mevcut" olur.

#### Türetme ve tür uyumu: tg_93_genel_sonuc, tg_03_tur_uyumu, tg_03_madde_aktif — Burak
- `tg_cekis_genel_sonuc` (cekis_yuk_degeri, AFTER): çekiş hesabının genel sonucunu yük satırlarından hesaplar;
  sonuç elle girilemez.
- `tg_detay_tur_denetim` (3 tablo): sızdırmazlığa çekiş eklenemez (VT008), kalibrasyon 365 günden eski olamaz (VT007).
- `tg_madde_aktif_denetim`: kullanımdan kaldırılmış madde seçilemez.
- **Göster:** Çekiş hesabı → Kaydet → genel sonuç kendiliğinden "Uygun".

#### Sürüm denetimi: tg_02_surum → tg_surum_denetimi (kontrol, rapor; BEFORE UPDATE) — Burak
- İstemci okuduğu sürümü gönderir; sunucudaki farklıysa VT013, değilse `surum + 1` (iyimser kilitleme).
- **Soru:** "İki kişi aynı kontrolü düzenlerse?" → ikinci kaydeden "Kayıt siz düzenlerken başka biri tarafından
  değiştirildi" uyarısı alır, üzerine yazılmaz.

#### Normalizasyon: tg_04_normalize (bina, müşteri, firma, personel) — Kıvanç
- Adres anahtarı, ad sadeleştirme, telefon (`+90 532 …` → `0532…`) ve e-posta küçük harf. Tekil dizinler bu
  sütunlar üzerinde olduğu için farklı yazımla mükerrer kayıt açılamaz.

#### Google girişi: tg_auth_yeni_kullanici (auth.users, AFTER INSERT) — Kıvanç
- Supabase Auth'a ilk kez giren Google hesabı için `kullanici` satırını BEKLIYOR ve Google adıyla açar.
- Ekranda "+1" olarak sayılır (public dışında, `auth` şemasında). Supabase'de `auth.users` tablosunun sahibi biz
  olmadığımız için bu tetikleyicinin kendi açıklaması yazılamayabilir; ekran o durumda fonksiyonun açıklamasını
  gösterir.

#### İşlem günlüğü: tg_99_log → tg_islem_logu (16 tablo, AFTER) ve tg_01_degistirilemez — Mustafa
- Her ekleme/güncelleme/silme eski ve yeni değerleriyle (JSONB), kullanıcı ve zamanla `islem_logu`'na. Yalnız
  sürüm/zaman değiştiyse yazmaz. Raporun büyük `veri_goruntusu` alanı günlüğe yazılmaz.
- `tg_log_degistirilemez`: günlük satırı güncellenemez ve silinemez (VT004).
- **Göster:** (1) İşlem günlüğü → satır → eski/yeni. (2) Tetikleyiciler sekmesinin altındaki "son 30 gün" kartı.
- **Soru:** "Başarısız denemeler günlükte mi?" → Hayır; hata alan işlem günlük satırıyla birlikte geri alınır
  (raporda NFR-11 "kısmen" olarak yazıldı).

#### Diğer: tg_05_guncelleme (11 tablo), tg_03_denetim (baca: MYK belgesi), tg_03_denetim (kullanici: son yönetici), tg_93/06_imzali_pdf
- `tg_imzali_pdf_bagla`: "imzalı rapor" türünde ek dosya yüklenince onaylı rapora bağlar. PGlite testinde sınandı;
  Storage'a gerçek yükleme canlıda denenmedi.

---

## 6. Kişi bazında dağılım

`sinif_demosu.md` akışıyla aynıdır. Her kişi kendi nesnelerinin kartını (5. bölüm) ve hızlı başvuru satırlarını
ezberlemeli; ekranı açan kişi her zaman yönetici sekmesini kullanır (Veri tabanı nesneleri yalnız yönetici menüsünde).

| Kişi | Anlatacağı nesneler | Demo adımı |
|---|---|---|
| **Mustafa** (koordinatör) | `fn_panel_ozeti`, `fn_yaklasan_periyodik`, `sp_kullanici_onayla/reddet/rol_degistir/durum_ayarla`, `sp_ilk_yonetici_ata`, `tg_kullanici_denetim`, `sp_hatirlatma_planla`, `fn_istatistik`, `fn_tamamlanmamis_yeni_baca`, `fn_olasi_mukerrer`, `tg_islem_logu`, `tg_log_degistirilemez`, `sp_hata_kaydet`; geçici `sp_test_verisi_yukle` / `sp_tum_verileri_sifirla`; Veri tabanı nesneleri ekranının tanıtımı ve "son 30 gün" kartı | 1, 2, 11, 12 |
| **Burak** (ön yüz) | `sp_kontrol_kaydet`, `fn_kontrol_detay_ozeti`, `sp_rapor_olustur`, `sp_rapor_no_uret`, `fn_dogrulama_kodu`, `fn_rapor_tipi_of`, `fn_kontrol_sonuc_hesapla`, `tg_cekis_genel_sonuc`, `tg_detay_tur_denetim`, `tg_madde_aktif_denetim`, `sp_kontrol_iptal`, `sp_taslak_esitle`, `tg_surum_denetimi`; dışa aktarım (`fn_rapor_goruntusu` kopyası) | 5, 9, 10 |
| **Eren** (arka yüz, veri tabanı) | `tg_kontrol_denetim`, `tg_baca_statu_kilit`, `tg_kontrol_butunluk`, `tg_rapor_tarih`, `sp_raporu_onayla`, `fn_rapor_goruntusu`, `tg_rapor_denetim`, `tg_rapor_onay_sonrasi`, `tg_rapor_kilit`, `tg_kontrol_kilit`, `tg_detay_kilit`, `sp_revizyon_ac`, `fn_yetki_zorunlu`, `fn_aktif_mi`/`fn_rol_var` (RLS), `tg_baca_denetim`, hata kodları; SQL Editor gösterimleri (SQL 1, 3, 4, 5, 3. bölüm kalıpları) ve "Bu açıklamalar nerede?" sorusu | 4, 6, SQL |
| **Kıvanç** (entegrasyon) | `tg_auth_yeni_kullanici`, `sp_giris`, `fn_benzer_bina_bul`, `fn_tr_sade`/`fn_adres_normalize`/`fn_bina_anahtar`/`fn_sayilar`, normalizasyon tetikleyicileri, `fn_rapor_dogrula`, `sp_arsiv_satiri_aktar`, `sp_arsiv_elle_esle`, `sp_bina_birlestir`, `tg_imzali_pdf_bagla`; e-posta Edge Function | 2, 3, 7, 8 |

Bir soru başkasının alanına düşerse cevabı o kişi verir, ekranı yönetici sekmesindeki kişi `#/vt-nesneleri?ara=<ad>`
ile açar.

---

## 7. Sunumdan önce yapılacaklar (bu ekran için)

1. **Canlı veri tabanı:** Supabase SQL Editor → `supabase/migrations/0015_vt_nesneleri.sql` dosyasının tamamını
   yapıştır → Run (0013 ve 0014 de canlıya alınacaksa önce onlar). Ardından kontrol:
   `select count(*) filter (where obj_description(oid, 'pg_proc') is not null) as aciklamali, count(*) as toplam from pg_proc where pronamespace = 'public'::regnamespace;`
   iki sayı eşit olmalı (0013/0014 kendi açıklamasını yazmadıysa onların nesneleri hariç). `auth.users` tetikleyicisinin
   açıklaması için "atlandı" bildirimi çıkabilir; hata değildir.
2. **Arayüz:** `npm run build`, sonra `web/` içeriğini Hostinger'a yükle (`js/pages/vt_nesneleri.js`, `js/main.js`,
   `js/lib/router.js`, `js/lib/ui.js`, `css/app.css` değişti). Service worker ağ öncelikli olduğu için sayfayı bir kez
   yenilemek yeter.
3. **Prova:** yönetici hesabıyla menüde **Veri tabanı nesneleri** görünmeli; `?ara=sp_raporu_onayla` kodu açık
   gelmeli; Tetikleyiciler sekmesinde "son 30 gün" kartı dolu olmalı. Sayıları SQL 1 ile karşılaştır.
4. Canlıda uygulanmadıysa: sınıfta demo modunda göster ve "bu ekran demo modunda, canlıya henüz yüklenmedi" de.

Doğrulama (17.12.2026, demo modu ve PGlite): `npm test` içinde `supabase/tests/vt_nesneleri.test.mjs` 4 test —
yönetici ve mühendis görür, büro VT006, onay bekleyen VT014, anonim 42501; özet sayılar katalogla aynı ve
00_bilgiler.md taban sayılarından az değil; 0001–0012 ve 0015'teki her yordam, fonksiyon ve tetikleyicinin
açıklamasında "Kullanıldığı yer" var; işlem günlüğü sayımı doğru. Ekran görüntüsü:
`docs/final_rapor/img/ekran_vt_nesneleri.png`.
