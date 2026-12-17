-- =====================================================================
-- 0015_vt_nesneleri.sql  |  Veri tabanı nesnelerinin açıklamaları ve "Veri tabanı nesneleri" ekranı (17.12.2026)
-- 1) Her saklı yordam, fonksiyon, tetikleyici fonksiyonu ve tetikleyici için COMMENT ON ile Türkçe açıklama:
--    "<amaç>. Kullanıldığı yer: <ekran> → <işlem>. Gereksinim: <FR/VG/NFR>."
--    Açıklamalar veri tabanı kataloğunda (pg_description) durur; \df+ , Supabase Studio ve uygulamadaki
--    "Veri tabanı nesneleri" ekranı aynı metni gösterir.
-- 2) fn_vt_nesneleri(): yordam/fonksiyon/tetikleyici listesi, kodları (pg_get_functiondef / pg_get_triggerdef) ve
--    şema özet sayıları. fn_vt_nesne_kullanim(): son N günde işlem günlüğüne düşen satırlar (tetikleyicilerin
--    gerçekten çalıştığını göstermek için).
-- Açıklamalar ada göre yazılır: aynı adlı bütün imzalara uygulanır, veri tabanında olmayan ad (ör. henüz
-- kurulmamış bir migrasyonun nesnesi) sessizce atlanır. Migrasyon tekrar çalıştırılabilir.
-- =====================================================================

-- ---------- 1) açıklama sözlüğü ----------
-- sablon: aynı fonksiyonu kullanan tetikleyicinin açıklaması (%1$s = tablo adı); boşsa fonksiyon açıklaması kullanılır.
-- Sözlük geçici tabloda değil, tek bir DO bloğunun içinde jsonb olarak tutulur (Supabase SQL Editor'de
-- geçici tablo sonraki bloklarda görünmeyebildiği için).
do $vt$
declare d jsonb; r record; p record; t record; v_metin text;
begin
  select jsonb_object_agg(ad, jsonb_build_object('aciklama', aciklama, 'sablon', sablon)) into d
    from (values
-- ===== saklı yordamlar (sp_) =====
('sp_giris', $c$Oturum açan kullanıcının durumunu (AKTIF, BEKLIYOR, RED, PASIF), rolünü ve personel bilgisini döndürür, son giriş zamanını yazar. Kullanıldığı yer: Giriş → Google ile giriş sonrası her açılış; "Onay bekleniyor" ekranı bu sonuca göre gösterilir. Gereksinim: FR-19, FR-60, VG-16.$c$, null),
('sp_ilk_yonetici_ata', $c$Kurulumda ilk yöneticiyi atar (personel kaydı açar, rol YONETICI); sistemde aktif yönetici varsa VT009 ile reddeder. Kullanıldığı yer: yalnız Supabase SQL Editor'de kurulumda bir kez (service_role). Gereksinim: FR-61.$c$, null),
('sp_kullanici_onayla', $c$Onay bekleyen kullanıcıyı bir personele bağlayıp rol vererek etkinleştirir. Kullanıldığı yer: Kullanıcılar → Onayla. Gereksinim: FR-61, VG-105.$c$, null),
('sp_kullanici_reddet', $c$Onay bekleyen kullanıcının başvurusunu reddeder; kişi sisteme giremez. Kullanıldığı yer: Kullanıcılar → Reddet. Gereksinim: FR-61.$c$, null),
('sp_kullanici_durum_ayarla', $c$Aktif kullanıcıyı pasife alır veya yeniden etkinleştirir; pasif kullanıcının erişimi RLS ile hemen kesilir. Kullanıldığı yer: Kullanıcılar → Pasife al / Etkinleştir. Gereksinim: FR-63.$c$, null),
('sp_kullanici_rol_degistir', $c$Aktif kullanıcının rolünü değiştirir (son yönetici tg_kullanici_denetim ile korunur). Kullanıldığı yer: Kullanıcılar → rol seçimi. Gereksinim: FR-61, VG-99.$c$, null),
('sp_bina_birlestir', $c$Mükerrer binanın bacalarını ve aktarım satırlarını hedef binaya taşır, kaynak binayı silmeden pasife alır (VT010). Kullanıldığı yer: Müşteri ve bina → bina ayrıntısı → Başka binayla birleştir. Gereksinim: FR-08, VG-74.$c$, null),
('sp_kontrol_kaydet', $c$Kontrolü ve bütün ayrıntılarını (madde sonuçları, çekiş hesabı ve yükleri, sızdırmazlık testi, standartlar, notlar) tek işlemde ekler veya günceller; sürüm farklıysa üzerine yazmaz, CAKISMA döndürür. Kullanıldığı yer: Yeni kontrol → Kontrolü başlat; Kontrol formu → Kaydet. Gereksinim: FR-27, FR-70, VG-38, VG-99.$c$, null),
('sp_taslak_esitle', $c$Çevrimdışı kaydedilen kontrol taslağını sunucuya işler; aynı eşitleme kimliğiyle tekrar gönderimde kopya açmaz, hatayı SAVEPOINT ile yakalayıp esitleme_kaydi tablosuna yazar. Kullanıldığı yer: bağlantı gelince otomatik (Çevrimdışı taslaklar ekranı). Gereksinim: FR-69, FR-70, VG-108, VG-109.$c$, null),
('sp_rapor_olustur', $c$Açık kontrolden TASLAK rapor üretir: rapora hazırlığı denetler, sonucu ölçümlerden hesaplar, rapor numarası ve doğrulama kodu verir. Kullanıldığı yer: Kontrol formu → Özet ve rapor → Kaydet ve rapor taslağı oluştur. Gereksinim: FR-42, VG-30, VG-61.$c$, null),
('sp_rapor_no_uret', $c$Rapor tipi ve yıl başına kesintisiz rapor numarası üretir (ör. B-PR-202600001); tek INSERT … ON CONFLICT DO UPDATE satır kilidi kullandığı için eşzamanlı iki istek aynı numarayı alamaz. Kullanıldığı yer: sp_rapor_olustur ve arşiv aktarımı içinden (Kaydet ve rapor taslağı oluştur). Gereksinim: FR-42, VG-51, VG-52.$c$, null),
('sp_raporu_onayla', $c$Taslak raporu onay mühendisi onaylar: hazırlayan kişi onaylayamaz (ikinci göz), sonuç yeniden hesaplanır, onay anındaki veri değişmez kopya (veri_goruntusu) olarak saklanır, revizyonsa eski sürüm GECERSIZ olur. Kullanıldığı yer: Rapor önizleme → Raporu onayla. Gereksinim: FR-45, FR-46, FR-47, VG-31, VG-60.$c$, null),
('sp_revizyon_ac', $c$Onaylı rapor için kontrolü ve ayrıntılarını kopyalar, aynı rapor numarasının sonraki revizyonunu TASLAK açar; açık revizyon varsa VT012. Kullanıldığı yer: Rapor önizleme → Revizyon aç. Gereksinim: FR-46, VG-62.$c$, null),
('sp_kontrol_iptal', $c$Açık kontrolü gerekçesiyle iptal eder (silmez, durum IPTAL), varsa taslak raporunu geçersiz kılar. Kullanıldığı yer: Kontrol formu → Kontrolü iptal et. Gereksinim: VG-77.$c$, null),
('sp_arsiv_satiri_aktar', $c$Eski raporun Excel/CSV satırını ya da tarayıcıda okunan Word (.docx) raporunu aktarır: adresi var olan binayla eşler veya bina açar, müşteri, baca, kontrol ve onaylı ARSIV raporu oluşturur; boşsa cihaz, hat, rakım ve imalatçı/montajcı firmayı da yazar (var olanı ezmez); her satır kendi SAVEPOINT'inde (BEGIN … EXCEPTION) çalışır, hatalı satır diğerlerini bozmaz. Kullanıldığı yer: Geçmiş rapor aktarımı → n satırı aktar. Gereksinim: FR-49, FR-50, VG-93, VG-94, VG-95, VG-96.$c$, null),
('sp_arsiv_elle_esle', $c$Elle eşleştirme bekleyen aktarım satırını seçilen binaya bağlayarak ya da yeni bina açarak yeniden aktarır. Kullanıldığı yer: Geçmiş rapor aktarımı → bekleyen satırda binaya bağla / yeni bina. Gereksinim: FR-50, VG-94.$c$, null),
('sp_hatirlatma_planla', $c$Vadesi yaklaşan veya geçen bacalar için ilgili muayene personeline ve yöneticilere hatırlatma e-postalarını kuyruğa alır; aynı vade için aynı kişiye ikinci e-posta oluşmaz. Kullanıldığı yer: Periyodik takvim → Hatırlatma e-postalarını kuyruğa al; E-posta kayıtları → Yeni hatırlatmaları kuyruğa al; günlük zamanlanmış görev. Gereksinim: FR-65, FR-66, VG-107.$c$, null),
-- 0013 / 0014 ile gelebilecek yordamlar (yoksa atlanır)
('sp_test_verisi_yukle', $c$GEÇİCİ (sınıf sunumu): uydurma test verisini (@ornek.test) iş kurallarından geçirerek yükler; yalnız aktif yönetici, veri zaten yüklüyse VT015. Kullanıldığı yer: Tanımlar ekranı (şirkete teslimden önce kaldırılacak). Gereksinim: sunum aracı.$c$, null),
('sp_tum_verileri_sifirla', $c$GEÇİCİ (sınıf sunumu): iş tablolarını boşaltır, kullanıcıları ve tanımları korur; yalnız aktif yönetici ve tam onay metniyle ("TÜM VERİLERİ SİL", yoksa VT015). Kullanıldığı yer: Tanımlar ekranı (şirkete teslimden önce kaldırılacak). Gereksinim: sunum aracı.$c$, null),
('sp_hata_kaydet', $c$Reddedilen (hata verip geri alınan) işlem denemesini kullanıcı, işlem adı, SQLSTATE ve iletiyle hata_kaydi tablosuna yazar; dakikada en çok 60 kayıt. Kullanıldığı yer: istemci bir veri tabanı kuralı hatası aldığında otomatik; yönetici İşlem günlüğünde görür. Gereksinim: NFR-11, VG-38.$c$, null),
('sp_adres_anahtarlarini_yenile', $c$Kısaltma tablosu değişince var olan binaların adres anahtarlarını yeniden hesaplar ve başka binayla çakışanları (birleştirme adayı) listeler; yalnız yönetici. Kullanıldığı yer: Tanımlar → Adres kısaltmaları → Kaydet sonrası. Gereksinim: VG-33.$c$, null),

-- ===== fonksiyonlar (fn_) =====
('fn_tr_sade', $c$Metni Türkçe karakter ve noktalamadan arındırıp küçük harfe çevirir (aksan duyarsız karşılaştırma için). Kullanıldığı yer: arka planda; ad/adres normalizasyonu ve arşiv aktarımında ilçe adı eşleştirme. Gereksinim: FR-04, NFR-14.$c$, null),
('fn_ad_normalize', $c$Müşteri, firma ve personel adını karşılaştırma için sadeleştirir. Kullanıldığı yer: müşteri/firma normalizasyon tetikleyicileri; Kontroller → arama (v_kontrol_liste). Gereksinim: FR-02, VG-73.$c$, null),
('fn_adres_normalize', $c$Adres kısaltmalarını adres_kisaltma tablosuna göre açar (ör. "gül sk. no:5" → "gul sokak no 5"). Kullanıldığı yer: Müşteri ve bina → bina kaydı (tg_bina_normalize üzerinden). Gereksinim: FR-04, VG-05.$c$, null),
('fn_bina_anahtar', $c$Mahalle, cadde, dış ve iç kapı numarasından binanın karşılaştırma anahtarını (adres_normalize) üretir. Kullanıldığı yer: tg_bina_normalize ve fn_benzer_bina_bul (bina kaydı, benzer bina uyarısı). Gereksinim: FR-51, VG-05.$c$, null),
('fn_sayilar', $c$Adres anahtarındaki sayıları sırayla döndürür; "No 5" ile "No 15" aynı bina sayılmasın diye benzerlik puanını sınırlar. Kullanıldığı yer: fn_benzer_bina_bul (benzer bina uyarısı). Gereksinim: FR-05, VG-72.$c$, null),
('fn_telefon_duzelt', $c$Telefon numarasını tek biçime (0 ile başlayan 11 hane) çevirir. Kullanıldığı yer: müşteri, firma ve personel kaydında normalizasyon tetikleyicileri. Gereksinim: VG-76.$c$, null),
('fn_kw_kcal', $c$kW değerini kcal/h'ye çevirir (1 kW = 859,845 kcal/h). Kullanıldığı yer: istemciye açık birim dönüşüm yardımcısı; ısıl güç hesaplanan sütunu aynı katsayıyı kullanır. Gereksinim: FR-11, VG-09, VG-25.$c$, null),
('fn_kcal_kw', $c$kcal/h değerini kW'a çevirir. Kullanıldığı yer: istemciye açık birim dönüşüm yardımcısı. Gereksinim: FR-11, VG-25.$c$, null),
('fn_param', $c$sistem_parametresi tablosundan bir ayarı metin olarak okur. Kullanıldığı yer: yordamların içinden; değerler Tanımlar → Sistem parametreleri ekranından değiştirilir. Gereksinim: VG-36.$c$, null),
('fn_param_sayi', $c$Sistem parametresini sayı olarak okur, yoksa varsayılanı döndürür (periyot ayı, hatırlatma günü, benzerlik eşikleri, kalibrasyon süresi). Kullanıldığı yer: fn_yaklasan_periyodik, fn_benzer_bina_bul, tg_detay_tur_denetim vb. Gereksinim: VG-36.$c$, null),
('fn_kullanici_id', $c$Oturumdaki Supabase kullanıcısının kullanici_id değerini verir. Kullanıldığı yer: RLS politikaları (ek dosya, aktarım, eşitleme) ve işlem günlüğü tetikleyicisi. Gereksinim: FR-62, VG-100.$c$, null),
('fn_aktif_mi', $c$Oturumdaki kullanıcı onaylı ve aktif mi? Kullanıldığı yer: bütün tabloların okuma RLS politikaları; onay bekleyen kullanıcı hiçbir veri göremez. Gereksinim: FR-60, FR-63, VG-105.$c$, null),
('fn_rol', $c$Oturumdaki aktif kullanıcının rolünü döndürür. Kullanıldığı yer: fn_rol_var ve fn_yonetici_mi üzerinden RLS politikaları. Gereksinim: FR-62, VG-99.$c$, null),
('fn_rol_var', $c$Kullanıcının verilen rollerden birine sahip olup olmadığını döndürür. Kullanıldığı yer: RLS politikaları (kontrolü yalnız mühendis yazar, firma/personeli yönetici ve büro ekler vb.). Gereksinim: VG-99, NFR-09.$c$, null),
('fn_yonetici_mi', $c$Kullanıcı yönetici mi? Kullanıldığı yer: tanım tablolarının, kullanıcı listesinin ve işlem günlüğünün RLS politikaları; sp_hatirlatma_planla. Gereksinim: VG-81, VG-99.$c$, null),
('fn_personel_id', $c$Oturumdaki kullanıcının bağlı olduğu personel kimliğini verir. Kullanıldığı yer: sp_raporu_onayla (ikinci göz denetimi). Gereksinim: FR-47.$c$, null),
('fn_yetki_zorunlu', $c$Yordamların ilk satırında çağrılır: kullanıcı onaysızsa VT014, rolü yetkisizse VT006 hatası verir; yetkiliyse kullanici_id döndürür. Kullanıldığı yer: bütün sp_ yordamları. Gereksinim: FR-62, VG-101.$c$, null),
('fn_dogrulama_kodu', $c$Rapor için 16 karakterlik rastgele doğrulama (QR) kodu üretir. Kullanıldığı yer: sp_rapor_olustur, sp_revizyon_ac ve arşiv aktarımı içinden. Gereksinim: FR-48, VG-91.$c$, null),
('fn_rapor_tipi_of', $c$Kontrol türünden rapor tipini verir (PROJE → RPR001 … SIZDIRMAZLIK → RPR004). Kullanıldığı yer: sp_rapor_olustur ve tg_rapor_denetim (tip–tür uyumu). Gereksinim: FR-20, VG-53.$c$, null),
('fn_benzer_bina_bul', $c$Aynı ilçede adresi benzeyen binaları pg_trgm benzerlik puanıyla (ix_bina_adres_trgm dizini) listeler. Kullanıldığı yer: Müşteri ve bina → yeni bina formu (benzer bina uyarısı); Geçmiş rapor aktarımı (sp_arsiv_satiri_aktar). Gereksinim: FR-05, FR-50, VG-72.$c$, null),
('fn_kontrol_detay_ozeti', $c$Kontrolün ayrıntı tablolarını tek JSON özetine çevirir; sp_kontrol_kaydet kayıttan önce ve sonra karşılaştırıp işlem günlüğüne tek "kontrol_ayrinti" satırı yazar. Kullanıldığı yer: Kontrol formu → Kaydet (yordamın içinden). Gereksinim: VG-38, NFR-11.$c$, null),
('fn_kontrol_sonuc_hesapla', $c$Rapora hazırlığı denetler ve kontrol sonucunu ölçümlerden türetir (UYGUN / UYGUN_DEGIL); eksik veride VT011, açıklamasız "uygun değil"de VT003. İstemciye kapalıdır. Kullanıldığı yer: sp_rapor_olustur ve sp_raporu_onayla içinden. Gereksinim: VG-57, VG-58, VG-61.$c$, null),
('fn_rapor_goruntusu', $c$Rapordaki bütün bilgileri (bina, baca, cihaz, hat, çekiş, madde, standart, not, kişiler) iç içe JSONB olarak tek sorguda toplar; onayda değişmez kopya olarak saklanır. Kullanıldığı yer: sp_raporu_onayla ve fn_rapor_onizleme. Gereksinim: FR-15, FR-45, VG-31.$c$, null),
('fn_rapor_onizleme', $c$Taslak raporun A4 önizlemesi için verileri döndürür (yalnız aktif kullanıcı). Kullanıldığı yer: Rapor önizleme ekranı (taslak rapor açılınca). Gereksinim: FR-45.$c$, null),
('fn_bina_gecmisi', $c$Bir binanın bütün bacalarındaki raporları tarih sırasıyla listeler. Kullanıldığı yer: Müşteri ve bina → bina ayrıntısı → rapor geçmişi. Gereksinim: FR-51, VG-82.$c$, null),
('fn_yaklasan_periyodik', $c$Son onaylı periyodik veya sızdırmazlık kontrolünden itibaren periyodu dolan ya da dolmak üzere olan bacaları listeler (CTE + DISTINCT ON + make_interval). Kullanıldığı yer: Panel; Periyodik takvim; sp_hatirlatma_planla. Gereksinim: FR-54, VG-84.$c$, null),
('fn_istatistik', $c$Onaylı raporlardan dönem, ay, personel, montajcı firma, talep kaynağı, en sık uygunsuz madde, mühendis bazında aylık sayı ve çekiş uygunluk kırılımlarını tek JSON'da döndürür. Kullanıldığı yer: İstatistikler ekranı (dönem seçimi, Excel). Gereksinim: FR-55, VG-85, VG-86, VG-87, VG-89.$c$, null),
('fn_rapor_dogrula', $c$Doğrulama (QR) koduyla raporun geçerliliğini giriş yapmamış kişiye gösterir; kişisel veri ve tam adres döndürmez. Kullanıldığı yer: QR okutulunca açılan Rapor doğrulama sayfası (anonim). Gereksinim: FR-48, VG-91.$c$, null),
('fn_panel_ozeti', $c$Panel sayaçlarını (açık kontrol, onay bekleyen rapor, yaklaşan/geciken periyodik, bekleyen kullanıcı, elle eşleştirme) tek çağrıda döndürür. Kullanıldığı yer: Panel; sol menü rozetleri. Gereksinim: FR-54.$c$, null),
('fn_tamamlanmamis_yeni_baca', $c$Projesi veya montajı onaylanmış ama sonraki adımı belirlenen süreyi (varsayılan 90 gün) aşan yeni bacaları listeler. Kullanıldığı yer: İstatistikler → Tamamlanmamış yeni baca süreçleri. Gereksinim: VG-88.$c$, null),
('fn_olasi_mukerrer', $c$Benzer adresli binaları (pg_trgm) ve aynı ad ya da telefonlu müşterileri olası mükerrer olarak listeler. Kullanıldığı yer: İstatistikler → Olası mükerrer kayıtlar. Gereksinim: VG-73, VG-90.$c$, null),
('fn_vt_nesneleri', $c$Veri tabanındaki saklı yordam, fonksiyon ve tetikleyicileri açıklamaları ve kodlarıyla, şema özet sayılarıyla birlikte döndürür (yalnız aktif yönetici ve mühendis). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri. Gereksinim: sunum/dokümantasyon.$c$, null),
('fn_vt_nesne_kullanim', $c$Son N günde işlem günlüğüne tablo bazında düşen ekleme/güncelleme/silme sayılarını döndürür; tetikleyicilerin çalıştığını gösterir (yalnız yönetici). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri → Tetikleyiciler. Gereksinim: VG-100.$c$, null),

-- ===== tetikleyici fonksiyonları (tg_) ve bağlı tetikleyiciler =====
('tg_guncelleme_zamani', $c$Satır güncellenince guncelleme_zamani sütununu şimdiki zamana ayarlar. Kullanıldığı yer: 11 tabloda her güncellemede (BEFORE UPDATE). Gereksinim: NFR-11.$c$,
 $c$%1$s satırı güncellenince guncelleme_zamani alanını yeniler. Kullanıldığı yer: %1$s kaydını düzenleyen her ekran → Kaydet. Gereksinim: NFR-11.$c$),
('tg_surum_denetimi', $c$İstemcinin okuduğu sürüm sunucudakinden farklıysa güncellemeyi VT013 ile reddeder, değilse sürümü bir artırır (iyimser kilitleme). Kullanıldığı yer: Kontrol formu → Kaydet; Rapor önizleme → Raporu onayla. Gereksinim: FR-71, VG-109.$c$,
 $c$%1$s tablosunda eşzamanlı düzenlemeyi yakalar: okunan sürüm değişmişse VT013, değilse surum + 1. Kullanıldığı yer: %1$s kaydını güncelleyen ekran (Kontrol formu → Kaydet, Raporu onayla). Gereksinim: FR-71, VG-109.$c$),
('tg_bina_normalize', $c$Bina adres parçalarını temizler, karşılaştırma anahtarını (adres_normalize) hesaplar ve özgün adres metnini gerekirse yeniden kurar. Kullanıldığı yer: Müşteri ve bina → bina ekle/düzenle; arşiv aktarımı. Gereksinim: FR-04, VG-05.$c$, null),
('tg_musteri_normalize', $c$Müşteri adını sadeleştirir (ad_normalize), telefonu tek biçime, e-postayı küçük harfe çevirir. Kullanıldığı yer: Müşteri ve bina → müşteri ekle/düzenle; Yeni kontrol sihirbazı; arşiv aktarımı. Gereksinim: FR-02, VG-76.$c$, null),
('tg_firma_normalize', $c$Firma unvanını sadeleştirir (unvan_normalize, tekil dizin), telefon ve e-postayı tek biçime çevirir. Kullanıldığı yer: Firma ve personel → firma ekle/düzenle. Gereksinim: VG-73, VG-76.$c$, null),
('tg_personel_normalize', $c$Personel adını, telefonunu ve e-postasını temizler. Kullanıldığı yer: Firma ve personel → personel ekle/düzenle; Kullanıcılar → onaylarken yeni personel. Gereksinim: VG-76.$c$, null),
('tg_baca_denetim', $c$Montaj tarihi gelecekte olamaz; bacaya yazılan MYK Seviye 3/4 personelinin belgesi uygun seviyede ve montaj tarihinde geçerli olmalıdır (VT002, VT006). Kullanıldığı yer: Bacalar → baca ekle/düzenle. Gereksinim: FR-09, VG-65.$c$, null),
('tg_kontrol_denetim', $c$Süreç sırasını zorlar (yeni bacada proje → montaj → sızdırmazlık; periyodik yalnız mevcut bacada), önceki kontrole zincir bağını kendiliğinden kurar; tarih, yapan/onaylayan ve revizyon kurallarını denetler (VT001, VT002, VT006, VT012). Kullanıldığı yer: Yeni kontrol → Kontrolü başlat. Gereksinim: FR-22, FR-23, FR-25, VG-55, VG-60.$c$, null),
('tg_detay_tur_denetim', $c$Ayrıntı satırının kontrol türüne uygunluğunu (ör. sızdırmazlık kontrolüne çekiş hesabı eklenemez, VT008) ve ölçüm cihazı kalibrasyonunun geçerliliğini (VT007) denetler. Kullanıldığı yer: Kontrol formu → Çekiş hesabı / Kontrol listesi / Sızdırmazlık testi → Kaydet. Gereksinim: VG-46, VG-66.$c$,
 $c$%1$s satırının bağlı olduğu kontrolün türüne uygun olmasını (VT008), sızdırmazlık testinde kalibrasyonun geçerli olmasını (VT007) denetler. Kullanıldığı yer: Kontrol formu → ilgili sekme → Kaydet. Gereksinim: VG-46, VG-66.$c$),
('tg_madde_aktif_denetim', $c$Kullanımdan kaldırılmış (pasif) kontrol maddesinin yeni kontrolde işaretlenmesini engeller (VT008). Kullanıldığı yer: Kontrol formu → Kontrol listesi → Kaydet. Gereksinim: FR-38.$c$, null),
('tg_cekis_genel_sonuc', $c$Çekiş hesabının genel sonucunu yük satırlarındaki basınç, negatif basınç ve sıcaklık işaretlerinden türetir; sonuç elle girilemez (AFTER). Kullanıldığı yer: Kontrol formu → Çekiş hesabı → Kaydet. Gereksinim: FR-34, VG-58.$c$, null),
('tg_kontrol_kilit', $c$Onaylı (veya geçersiz) raporu olan kontrol satırının değiştirilmesini ve silinmesini engeller (VT004). Kullanıldığı yer: onaylı raporun kontrol formu salt okunur açılır; REST ile doğrudan deneme de reddedilir. Gereksinim: FR-46, VG-62.$c$, null),
('tg_detay_kilit', $c$Onaylı raporun ayrıntı satırlarının (çekiş, yük, madde, sızdırmazlık, standart, not) eklenmesini, değiştirilmesini ve silinmesini engeller (VT004). Kullanıldığı yer: onaylı kontrolün formu; düzeltme yalnız Revizyon aç ile. Gereksinim: FR-46, VG-62.$c$,
 $c$Onaylı raporun %1$s satırlarını kilitler: ekleme, güncelleme ve silme VT004 ile reddedilir. Kullanıldığı yer: onaylı kontrolün formu; düzeltme yalnız Rapor önizleme → Revizyon aç ile. Gereksinim: FR-46, VG-62.$c$),
('tg_rapor_kilit', $c$Onaylı raporun içeriğini kilitler; yalnız durum (GECERSIZ) ve imzalı PDF bağlantısı değişebilir, onaylı/geçersiz rapor silinemez (VT004). Kullanıldığı yer: Rapor önizleme (onaylı rapor). Gereksinim: FR-46, VG-31, VG-62.$c$, null),
('tg_rapor_denetim', $c$Rapor tipi–kontrol türü uyumunu (VT005) ve revizyon numarası kurallarını (VT012) denetler; raporun yalnız onay yordamıyla (işlem içi vt.onay bayrağı) onaylanmasına izin verir (VT004). Kullanıldığı yer: Kaydet ve rapor taslağı oluştur; Raporu onayla; Revizyon aç. Gereksinim: FR-46, VG-53, VG-61.$c$, null),
('tg_rapor_onay_sonrasi', $c$Rapor onaylanınca önceki revizyonu GECERSIZ yapar; "uygun" sızdırmazlık raporunda bacayı YENI'den MEVCUT'a çevirir (AFTER, SECURITY DEFINER). Kullanıldığı yer: Rapor önizleme → Raporu onayla. Gereksinim: FR-24, VG-56.$c$, null),
('tg_kullanici_denetim', $c$Sistemdeki son aktif yöneticinin pasife alınmasını, reddedilmesini veya rolünün değiştirilmesini engeller (VT009). Kullanıldığı yer: Kullanıcılar → rol değiştir / pasife al. Gereksinim: FR-61.$c$, null),
('tg_auth_yeni_kullanici', $c$Google ile ilk girişte Supabase auth.users kaydına karşılık kullanici satırını BEKLIYOR durumunda ve Google adıyla açar. Kullanıldığı yer: Giriş → Google ile giriş (ilk kez) → "Onay bekleniyor". Gereksinim: FR-19, FR-60, VG-105.$c$, null),
('tg_islem_logu', $c$Her ekleme, güncelleme ve silmeyi eski ve yeni değerleriyle (JSONB), kullanıcı ve zamanla işlem günlüğüne yazar (AFTER, SECURITY DEFINER). Kullanıldığı yer: İşlem günlüğü ekranı (yönetici). Gereksinim: FR-64, VG-100, NFR-11.$c$,
 $c$%1$s tablosundaki her ekleme, güncelleme ve silmeyi eski/yeni değerleriyle islem_logu tablosuna yazar. Kullanıldığı yer: %1$s kaydını değiştiren her ekran; sonuç İşlem günlüğü → Tablo: %1$s süzgeciyle görülür. Gereksinim: FR-64, VG-100, NFR-11.$c$),
('tg_log_degistirilemez', $c$Günlük satırlarının (işlem günlüğü, hata kaydı) güncellenmesini ve silinmesini engeller (VT004). Kullanıldığı yer: islem_logu ve hata_kaydi tabloları; SQL ile bile değiştirme denemesi reddedilir. Gereksinim: VG-81.$c$,
 $c$%1$s satırlarının güncellenmesini ve silinmesini engeller (VT004). Kullanıldığı yer: %1$s tablosu; SQL ile bile değiştirme denemesi reddedilir. Gereksinim: VG-81.$c$),
('tg_baca_statu_kilit', $c$Baca statüsünün (YENI / MEVCUT) uygulama kullanıcısı tarafından elle değiştirilmesini engeller (VT001); statü yalnız uygun sızdırmazlık onayıyla değişir. Kullanıldığı yer: Bacalar → baca düzenle. Gereksinim: FR-22, VG-55, VG-56.$c$, null),
('tg_kontrol_butunluk', $c$Kontrolün sonucunun ve durumunun istemcice yazılmasını, aynı bacaya aynı gün aynı türde ikinci kontrolü ve gelecek tarihli muayeneyi engeller (VT001, VT002, VT004). Kullanıldığı yer: Yeni kontrol → Kontrolü başlat; Kontrol formu → Kaydet; arşiv aktarımı. Gereksinim: VG-54, VG-57, VG-63.$c$, null),
('tg_rapor_tarih', $c$Rapor tarihinin gelecekte veya muayene tarihinden önce olmasını engeller (VT002), arşiv aktarımı dahil. Kullanıldığı yer: Kaydet ve rapor taslağı oluştur; Geçmiş rapor aktarımı. Gereksinim: VG-54.$c$, null),
('tg_imzali_pdf_bagla', $c$Kontrole "imzalı rapor" türünde dosya eklenince onu geçerli onaylı rapora bağlar; dosya onaydan önce yüklendiyse onay anında bağlar. Kullanıldığı yer: Kontrol formu → ek dosya yükleme; Rapor önizleme → Raporu onayla. Gereksinim: FR-44, VG-30.$c$,
 $c$%1$s üzerinde: imzalı rapor PDF'ini kontrolün onaylı raporuna bağlar (ek_dosya eklenince veya rapor onaylanınca). Kullanıldığı yer: ek dosya yükleme; Raporu onayla. Gereksinim: FR-44, VG-30.$c$)
  ) v(ad, aciklama, sablon);

  -- fonksiyon açıklamaları (aynı adlı bütün imzalara)
  for r in select key as ad, value->>'aciklama' as aciklama from jsonb_each(d) loop
    for p in select pr.oid::regprocedure as imza from pg_proc pr
              where pr.proname = r.ad and pr.pronamespace = 'public'::regnamespace loop
      execute format('comment on function %s is %L', p.imza, r.aciklama);
    end loop;
  end loop;

  -- tetikleyici açıklamaları: tetikleyicinin fonksiyonuna göre (şablon varsa tablo adıyla)
  for t in select tg.tgname, tg.tgrelid::regclass as tablo, tg.tgfoid, c.relname, n.nspname, pr.proname
             from pg_trigger tg join pg_class c on c.oid = tg.tgrelid join pg_namespace n on n.oid = c.relnamespace
             join pg_proc pr on pr.oid = tg.tgfoid
            where not tg.tgisinternal and pr.pronamespace = 'public'::regnamespace loop
    v_metin := case when d ? t.proname then coalesce(format(d->t.proname->>'sablon', t.relname), d->t.proname->>'aciklama') end;
    -- sözlükte yoksa (ör. kendi açıklamasını yazan sonraki migrasyon) tetikleyici fonksiyonunun açıklaması
    v_metin := coalesce(v_metin, obj_description(t.tgfoid, 'pg_proc'));
    continue when v_metin is null;
    begin
      execute format('comment on trigger %I on %s is %L', t.tgname, t.tablo, v_metin);
    exception when insufficient_privilege then
      -- Supabase'de auth.users tablosunun sahibi supabase_auth_admin'dir; açıklama yazılamazsa fonksiyon açıklaması yeter.
      raise notice 'Tetikleyici açıklaması atlandı: % (%): %', t.tgname, t.tablo, sqlerrm;
    end;
  end loop;
end $vt$;

-- ---------- 2) fn_vt_nesneleri: ekran için katalog okuması ----------
create or replace function fn_vt_nesneleri() returns jsonb
language plpgsql stable security definer set search_path = public, pg_catalog as $$
declare v jsonb;
begin
  if not fn_aktif_mi() then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not fn_rol_var('YONETICI', 'MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') then
    raise exception 'Bu ekran yalnız yönetici ve mühendislere açıktır.' using errcode = 'VT006';
  end if;

  with fonk as (   -- eklentiye ait olmayan public fonksiyonları
    select p.oid, p.proname, p.prosecdef, p.prorettype, l.lanname,
           p.prorettype = 'trigger'::regtype as tetikleyici_mi
      from pg_proc p join pg_language l on l.oid = p.prolang
     where p.pronamespace = 'public'::regnamespace and p.prokind in ('f', 'p')
       and not exists (select 1 from pg_depend d where d.classid = 'pg_proc'::regclass and d.objid = p.oid and d.deptype = 'e')),
  tet as (
    select t.oid, t.tgname, t.tgtype::int as tip, t.tgfoid, t.tgenabled, n.nspname, c.relname
      from pg_trigger t join pg_class c on c.oid = t.tgrelid join pg_namespace n on n.oid = c.relnamespace
     where not t.tgisinternal and t.tgfoid in (select oid from fonk where tetikleyici_mi))
  select jsonb_build_object(
    'yordamlar', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', f.proname,
          'tur', case when f.proname like 'sp\_%' then 'yordam' else 'fonksiyon' end,
          'argumanlar', pg_get_function_arguments(f.oid),
          'donus', pg_get_function_result(f.oid),
          'dil', f.lanname,
          'guvenlik', case when f.prosecdef then 'definer' else 'invoker' end,
          'istemci', has_function_privilege('authenticated', f.oid, 'EXECUTE'),
          'anonim', has_function_privilege('anon', f.oid, 'EXECUTE'),
          'aciklama', obj_description(f.oid, 'pg_proc'),
          'kod', pg_get_functiondef(f.oid)) order by f.proname, f.oid)
        from fonk f where not f.tetikleyici_mi), '[]'::jsonb),
    'tetikleyici_fonksiyonlari', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', f.proname,
          'guvenlik', case when f.prosecdef then 'definer' else 'invoker' end,
          'tetikleyici_sayisi', (select count(*) from tet where tet.tgfoid = f.oid),
          'aciklama', obj_description(f.oid, 'pg_proc'),
          'kod', pg_get_functiondef(f.oid)) order by f.proname)
        from fonk f where f.tetikleyici_mi), '[]'::jsonb),
    'tetikleyiciler', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', t.tgname,
          'tablo', case when t.nspname = 'public' then t.relname else t.nspname || '.' || t.relname end,
          'zaman', case when t.tip & 2 <> 0 then 'BEFORE' when t.tip & 64 <> 0 then 'INSTEAD OF' else 'AFTER' end,
          'olaylar', array_remove(array[case when t.tip & 4 <> 0 then 'INSERT' end, case when t.tip & 16 <> 0 then 'UPDATE' end,
                                        case when t.tip & 8 <> 0 then 'DELETE' end, case when t.tip & 32 <> 0 then 'TRUNCATE' end], null),
          'satir', t.tip & 1 <> 0,
          'etkin', t.tgenabled <> 'D',
          'fonksiyon', (select proname from pg_proc where oid = t.tgfoid),
          'aciklama', coalesce(obj_description(t.oid, 'pg_trigger'), obj_description(t.tgfoid, 'pg_proc')),
          'kod', pg_get_triggerdef(t.oid, true)) order by t.nspname <> 'public', t.relname, t.tgname)
        from tet t), '[]'::jsonb),
    'ozet', jsonb_build_object(
      'tablo', (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind in ('r', 'p')),
      'gorunum', (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind in ('v', 'm')),
      'tetikleyici', (select count(*) from tet where nspname = 'public'),
      'tetikleyici_diger_sema', (select count(*) from tet where nspname <> 'public'),
      'tetikleyici_fonksiyonu', (select count(*) from fonk where tetikleyici_mi),
      'fonksiyon', (select count(*) from fonk where not tetikleyici_mi),
      'yordam', (select count(*) from fonk where not tetikleyici_mi and proname like 'sp\_%'),
      'politika', (select count(*) from pg_policies where schemaname = 'public'),
      'dizin', (select count(*) from pg_indexes where schemaname = 'public'),
      'aciklamali', (select count(*) from fonk where obj_description(fonk.oid, 'pg_proc') is not null)))
  into v;
  return v;
end $$;

-- ---------- fn_vt_nesne_kullanim: tetikleyicilerin günlüğe yazdığı satırlar ----------
create or replace function fn_vt_nesne_kullanim(p_gun int default 30) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not fn_aktif_mi() then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not fn_yonetici_mi() then
    raise exception 'İşlem günlüğü yalnız yöneticiye açıktır.' using errcode = 'VT006';
  end if;
  select jsonb_build_object(
    'gun', p_gun,
    'toplam', coalesce(sum(x.toplam), 0),
    'tablolar', coalesce(jsonb_agg(to_jsonb(x) order by x.toplam desc, x.tablo), '[]'::jsonb))
    into v
    from (select l.tablo_adi as tablo,
                 count(*) filter (where l.islem_turu = 'INSERT') as ekleme,
                 count(*) filter (where l.islem_turu = 'UPDATE') as guncelleme,
                 count(*) filter (where l.islem_turu = 'DELETE') as silme,
                 count(*) as toplam, max(l.islem_zamani) as son_islem
            from islem_logu l
           where l.islem_zamani >= now() - make_interval(days => greatest(coalesce(p_gun, 30), 1))
           group by l.tablo_adi) x;
  return v;
end $$;

revoke all on function fn_vt_nesneleri(), fn_vt_nesne_kullanim(int) from public, anon;
grant execute on function fn_vt_nesneleri(), fn_vt_nesne_kullanim(int) to authenticated;

-- yeni iki fonksiyonun açıklaması (yukarıdaki döngü bunlar oluşturulmadan çalıştı)
comment on function fn_vt_nesneleri() is $c$Veri tabanındaki saklı yordam, fonksiyon ve tetikleyicileri açıklamaları ve kodlarıyla, şema özet sayılarıyla birlikte döndürür (yalnız aktif yönetici ve mühendis). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri. Gereksinim: sunum/dokümantasyon.$c$;
comment on function fn_vt_nesne_kullanim(int) is $c$Son N günde işlem günlüğüne tablo bazında düşen ekleme/güncelleme/silme sayılarını döndürür; tetikleyicilerin çalıştığını gösterir (yalnız yönetici). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri → Tetikleyiciler. Gereksinim: VG-100.$c$;
