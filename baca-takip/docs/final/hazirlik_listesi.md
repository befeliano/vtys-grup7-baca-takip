# Final Hazırlık Listesi ve Muhtemel Jüri Soruları

Grup 7 · Baca Takip ve Kontrol Sistemi · Hazırlanma: 4 Aralık 2026

Takvim: **final belgesi, kod arşivi ve tanıtım videosu 20 Aralık**, **sunum 21 / 28 Aralık 2026**.

Durum özeti (4 Aralık itibarıyla): Uygulama PGlite demo modunda ve Node testlerinde çalışıyor. Bu belge hazırlanırken seed verisi üzerinde VT001, VT004, VT006, VT007, RLS süzmesi, 42501 yetki hataları, ikinci göz kuralı, benzer bina skorları ve `veri_goruntusu` değişmezliği yeniden denendi. **Gerçek Supabase projesi, Google OAuth, Storage, Edge Function + Cron, Brevo/Mailtrap gönderimi, Cloudflare Pages yayını ve GitHub Actions yedeği henüz uçtan uca denenmedi.** Aşağıdaki maddelerin hepsi bu yüzden “yapılacak”tır.

Sorumlular **öneridir**; ekip toplantısında kesinleştirin. Tarih, o maddenin en geç bitmesi gereken gündür.

---

## 1. Kontrol listesi

### Altyapı (canlı ortam)

| # | Yapılacak | Sorumlu (öneri) | Son tarih | Bitti mi? |
|---|---|---|---|---|
| H-01 | **Supabase projesi** (Avrupa bölgesi) açılır; `supabase/migrations/0001…0010` sırayla çalıştırılır (SQL Editor veya `supabase db push`). `seed.sql` ve `demo_taklit.sql` **çalıştırılmaz**. Her dosyadan sonra hata olup olmadığı not edilir (PGlite PG18.6, Supabase PG17 olduğundan fark çıkarsa raporlanır). | Eren | 9 Ara | ☐ |
| H-02 | **Migrasyonların canlı PostgreSQL 17'de denenmesi** (testler PGlite = PG18.6 üzerinde koştu; sürüm farkı olabilir) ve canlı veritabanında doğrulama: tablo / tetikleyici / dizin / politika sayıları (31 / 53 / 95 / 63) katalogdan sayılır; `pg_trgm`, `unaccent` eklentileri ve `extensions` şeması kullanım izni kontrol edilir. İş kuralı testlerinin canlıda nasıl koşturulacağına karar verilir (en azından `demo_senaryosu.md` §8'deki SQL'ler elle). | Eren | 10 Ara | ☐ |
| H-03 | İlk kurulum: `firma` kaydı, koordinatörün Google ile ilk girişi, `sp_ilk_yonetici_ata(...)` (README adım 3). `web/config.js`'e `supabaseUrl` ve **anon** anahtar girilir. | Eren + Mustafa | 11 Ara | ☐ |
| H-04 | **Google OAuth:** Google Cloud Console'da OAuth istemcisi; Supabase → Authentication → Providers → Google; yönlendirme adresleri (Supabase callback, Cloudflare Pages adresi, gerekirse `http://localhost:5173`). Onay ekranı test modundaysa 4 ekip hesabı + 1 “onay bekleyen” deneme hesabı test kullanıcısı olarak eklenir; yayın moduna alma kararı verilir. Supabase → Authentication → Providers'ta **Email sağlayıcısı kapatılır** (yalnız Google ile giriş). | Kıvanç | 11 Ara | ☐ |
| H-05 | **E-posta:** `supabase functions deploy eposta-gonder`; secret'lar `EPOSTA_SAGLAYICI`, `MAILTRAP_TOKEN` (sunum için Mailtrap önerilir) veya `BREVO_API_KEY` + `GONDEREN_EPOSTA` (+ isteğe bağlı `GONDEREN_AD`) — `supabase secrets set` ile, **repoya yazılmadan**. Brevo seçilirse gönderici doğrulaması. Fonksiyon elle bir kez tetiklenir; `eposta_kaydi`'nda durum, deneme sayısı ve Mailtrap kutusu kontrol edilir. Ardından **Cron** (Dashboard → Integrations → Cron) günde bir kez. | Kıvanç | 13 Ara | ☐ |
| H-06 | **Cloudflare Pages:** yerelde `npm run build`; `web/vendor` dosyalarının depoda olduğu doğrulanır; `web/` klasörü yayımlanır (derleme komutu yok). QR'ın doğru adrese gitmesi için `web/config.js` → `dogrulamaTabanUrl` ve/veya `sistem_parametresi.rapor_dogrulama_url` yayın adresine ayarlanır. Telefonla QR okutma denenir. | Burak (yayın) + Kıvanç (alan adı / URL ayarları) | 13 Ara | ☐ |
| H-07 | **Yedek:** iş akışları depo kökündeki tek `.github/workflows/yedek.yml` dosyasında **birleştirildi** (günlük şifreli `pg_dump` → gpg AES256, 30 gün saklama; her ayın 1'inde ve elle tetiklemede geri yükleme denemesi). Zamanlanmış çalıştırmada `SUPABASE_DB_URL` yoksa iş **başarısız olur**; secret'lar girilmeden günlük iş kırmızı görünür. Kalan: GitHub deposuna `SUPABASE_DB_URL` (Session pooler bağlantı dizesi) ve `YEDEK_PAROLASI` secret'larının girilmesi (parola depo dışında da güvenli saklanır; kaybolursa yedekler açılamaz) ve **ilk gerçek Actions çalıştırması** (`workflow_dispatch`); yedek artifact'ı ve geri yükleme denemesinin sonucu ekran görüntüsüyle saklanır. | Kıvanç | 14 Ara | ☐ |
| H-08 | **Canlı deneme verisi:** gerçek müşteri verisi yüklenmez (KVKK, KP-03). Anonim veri uygulama arayüzünden veya `seed.sql`'den uyarlanan, `auth.users`'a dokunmayan bir betikle girilir. Demo senaryosundaki durumlar canlıda da hazırlanır: açık bir periyodik kontrol, onay bekleyen bir proje raporu, proje + montajı onaylı bir yeni baca, vadesi geçmiş ve yaklaşan periyodik bacalar, benzer bina testi için Odunpazarı / Büyükdere / Atatürk Cd. 45 benzeri bir bina. 4 ekip hesabına roller verilir: yönetici (Mustafa), muayene mühendisi (Burak, onay yetkisi yok), onay mühendisi (Eren, onay yetkisi var), büro (Kıvanç). | Mustafa + Eren | 15 Ara | ☐ |
| H-09 | Supabase SQL Editor'de rol taklidinin (`set local role authenticated` + `request.jwt.claim.sub` / `request.jwt.claims`) çalıştığı denenir; çalışmazsa §8 sorguları panelin rol seçicisine göre uyarlanır. | Eren | 15 Ara | ☐ |
| H-10 | **Storage** (ek dosya yükleme, 20 MB sınırı) canlıda denenir; demo modunda dosya yüklenmediği için bu akış hiç denenmedi. | Burak | 15 Ara | ☐ |
| H-11 | Çevrimdışı akış canlıda denenir (DevTools → Offline → kaydet → online → eşitleme; `esitleme_kaydi` kontrolü). | Burak | 16 Ara | ☐ |

### Veri, aktarım ve belge

| # | Yapılacak | Sorumlu (öneri) | Son tarih | Bitti mi? |
|---|---|---|---|---|
| H-12 | **Word → Excel → Aktarım** uyumu **yapıldı**: dönüştürücü çıktısının sütunları aktarım ekranında eşleniyor, tek sütunluk adres mahalle / cadde / kapı no olarak ayrıştırılıyor, iki “NO:” içeren adres kasıtlı olarak hata veriyor. Demo dosyası: uydurma örnek `supabase/tests/veri/word_aktarim_ornek.xlsx` (gerçek müşteri belgesi kullanılmaz). Kalan: bu dosyanın demo seed verisiyle bir kez aktarılıp satır sonuçlarının `demo_senaryosu.md` §2.2'yle karşılaştırılması. | Kıvanç | 16 Ara | ☐ |
| H-13 | Büyük veriyle sorgu ölçümü: birkaç bin bina / kontrol üreten bir betikle `EXPLAIN ANALYZE` (benzer bina, arşiv araması, vadesi yaklaşan bacalar); sonuçlar final dokümanına tablo olarak. Gerekirse dizin eklenir. | Eren | 18 Ara | ☐ |
| H-14 | **Normalizasyon** başlığı final dokümanına eklenir: fonksiyonel bağımlılık örnekleri, 3NF gerekçesi, bilinçli istisnalar (`veri_goruntusu`, normalize anahtarlar, hesaplanan sütunlar). | Eren + Mustafa | 18 Ara | ☐ |
| H-15 | `npm test` (49 test: 24 iş kuralı + 20 aktarım eşleme + 5 Word aktarım) ve `npm run e2e` (28 adım) yeniden koşturulur; çıktının ekran görüntüsü sunuma eklenir. Sayılar değiştiyse sunum ve doküman güncellenir. | Burak | 19 Ara | ☐ |
| H-16 | Sunum dosyası (`sunum_taslagi.md`'den, ara sunum HTML biçiminde) ve konuşma metni; yedek slaytlara ekran görüntüleri. | Burak (slayt) + herkes kendi bölümü | 19 Ara | ☐ |
| H-17 | **Teslim (20 Ara):** final dokümanı, kod arşivi (secret içermediği kontrol edilerek: `web/config.js`'te yalnız anon anahtar; service role anahtarı, Brevo / Mailtrap anahtarları ve DB URL hiçbir dosyada yok; `tools/word_xlsx/girdi` ve `cikti` arşive girmez), tanıtım videosu, değerlendirme tabloları. | Tüm ekip (Mustafa koordine eder) | 20 Ara | ☐ |

### Prova ve sunum günü

| # | Yapılacak | Sorumlu (öneri) | Tarih | Bitti mi? |
|---|---|---|---|---|
| H-18 | **Prova 1** (tam süre, kronometreyle): A planı canlı, sonra B planı demo moduna geçiş provası (hedef: 30 sn). Süre aşan adımlar “isteğe bağlı”ya alınır. | Tüm ekip | 17 Ara | ☐ |
| H-19 | **Prova 2** (jüri soruları dahil, §3'teki sorular birbirine sorulur). | Tüm ekip | Sunumdan 1–2 gün önce (19 veya 26 Ara) | ☐ |
| H-20 | Sunum sabahı: Supabase projesini uyandır; 4 tarayıcı profiline giriş yap; Ctrl+Shift+R; demo modunu (`npm start`) ayrı sekmede aç ve **Sıfırla**; SQL Editor sekmesini ve Node B planı betiğini hazırla; telefon QR okuyucusu; şarj, HDMI / USB-C dönüştürücü; internet yoksa telefon paylaşımı. | Burak (makine) + Eren (SQL) | Sunum günü | ☐ |
| H-21 | Slayt 16 (“bilinen sınırlar”) son durumla güncellenir: tamamlanmayan maddeler açıkça yazılır. | Mustafa | Sunumdan 1 gün önce | ☐ |

### Gizli bilgi kuralları

* Secret adları: Supabase tarafında `EPOSTA_SAGLAYICI`, `BREVO_API_KEY`, `GONDEREN_EPOSTA`, `GONDEREN_AD`, `MAILTRAP_TOKEN` (Edge Function `SUPABASE_URL` ve `SUPABASE_SERVICE_ROLE_KEY`'i ortamdan alır); GitHub tarafında `SUPABASE_DB_URL`, `YEDEK_PAROLASI`. Değerleri yalnız ilgili panellere girilir; belgeye, slayta, sohbete, ekran görüntüsüne yazılmaz.
* Sunumda Supabase panelini gösterirken **API Keys**, **Database → Connection string** ve **Edge Functions → Secrets** sayfaları açılmaz.
* `web/config.js`'teki anon anahtar herkese açık olabilir; güvenlik RLS'tedir. Service role anahtarı istemciye asla konmaz.

---

## 2. Sorumluluk özeti

| Kişi | Ana maddeler |
|---|---|
| Mustafa Erdem SOLMAZ | H-03, H-08, H-14, H-17 koordinasyonu, H-21; açılış, yönetici demosu |
| Burak Efe ŞAHİN | H-06 (yayın), H-10, H-11, H-15, H-16, H-20; muayene mühendisi ve çevrimdışı demosu |
| Eren KARAGÜL | H-01, H-02, H-03, H-08, H-09, H-13, H-14; onay mühendisi ve SQL demosu |
| Kıvanç Erdem ARSLAN | H-04, H-05, H-06 (URL ayarları), H-07, H-12; büro ve hatırlatma demosu |

---

## 3. Muhtemel jüri soruları ve kısa cevaplar

**1. Neden iş kurallarını uygulamada değil veritabanında yazdınız?**
Tek doğruluk kaynağı ve atlatılamazlık: istemci PostgREST'e doğrudan istek atsa bile tetikleyici ve kısıt çalışır. Arayüz yalnız erken uyarı verir. Bunu VT001 örneğinde, arayüzün sunmadığı bir işlemi SQL'den deneyerek gösteriyoruz. (Eren)

**2. Tasarımınız hangi normal formda? Bilinçli olarak bozduğunuz yer var mı?**
3NF hedefli: adres `il → ilce → bina` zinciri, çoka çok ilişkiler ara tablolarda. İstisnalar bilinçli: `veri_goruntusu` onay anının yasal kopyası; `adres_normalize` tetikleyiciyle üretilen arama anahtarı; kcal/h ve sızdırmazlık sonucu GENERATED sütun, elle yazılamadığı için anomali üretmez. (Eren)

**3. `veri_goruntusu` JSONB tekrar eden veri değil mi?**
Evet, bilerek. Rapor resmi belgedir; madde metni, cihaz veya müşteri bilgisi sonradan değişse de onaylı rapor aynı kalmalıdır. Tablo sahibi bile bu sütunu değiştiremez (`tg_rapor_kilit`, VT004). Düzeltme revizyonla yapılır. (Eren)

**4. Benzer binayı nasıl buluyorsunuz? “No 5” ile “No 15” karışmaz mı?**
Adres kısaltmaları açılıp Türkçe karakterler sadeleştirilir, `pg_trgm` `similarity()` ile aynı ilçedeki binalarla karşılaştırılır (trigram GIN dizini). ≥ 0,85 ve rakamlar aynıysa aynı bina; 0,60–0,85 kullanıcıya sorulur. Rakamlar farklıysa skor 0,84'e kırpılır, otomatik eşleşme olmaz. Eşikler `sistem_parametresi` tablosunda. (Eren / Kıvanç)

**5. İki kişi aynı anda onay verirse aynı rapor numarası çıkar mı?**
Hayır. Numara `rapor_numara_sayaci` üzerinde tek bir `INSERT … ON CONFLICT DO UPDATE … RETURNING` ifadesiyle alınır; satır kilidi sayesinde iki işlem aynı sırayı alamaz. Ayrıca `ux_rapor_gecerli_no` aynı numaranın tek geçerli sürümünü zorlar. (Eren)

**6. RLS nasıl çalışıyor, uygulama tarafındaki menü gizlemeden farkı ne?**
Her istek JWT ile `authenticated` rolüyle çalışır; politikalar `fn_aktif_mi()` ve `fn_rol_var()` ile her sorguda kullanıcının **o anki** durumunu denetler. Menü gizleme yalnız kolaylık; asıl engel politika ve yetki. Onay bekleyen kullanıcı `select count(*) from bina` ile 0 görür; büronun rapora yazma girişimi 42501 alır. (Kıvanç / Eren)

**7. `SECURITY DEFINER` yordamlar RLS'i atlamıyor mu? Bu güvenlik açığı değil mi?**
Atlar; bu yüzden her yordamın ilk satırı `fn_yetki_zorunlu(...)` ile çağıranın onaylı ve yetkili olduğunu denetler, `search_path` sabitlenmiştir. Rapor, kullanıcı, sayaç ve günlük tablolarına doğrudan yazma yetkisi yoktur; yalnız yordam yazar. (Eren)

**8. Neden hiç DELETE yok? Yanlış girilen kayıt ne olacak?**
Denetim izi ve yasal belge zorunluluğu. Kayıt `aktif_mi = false`, kontrol `IPTAL` (gerekçe zorunlu), rapor `GECERSIZ` olur. Yinelenen bina `sp_bina_birlestir` ile birleştirilir. Tüm FK'ler RESTRICT. (Eren)

**9. Dizinlerin gerçekten işe yaradığını nasıl biliyorsunuz?**
Her dizin hangi sorgu için kurulduğuyla `0003_dizinler.sql`'de belgeli; bazıları (kısmi benzersiz dizinler) doğrudan iş kuralıdır. Performans ölçümü: büyük veriyle `EXPLAIN ANALYZE` (H-13). Ölçüm yapılmadıysa “küçük veride planlayıcı sıralı taramayı seçebilir, ölçümü büyük veride yapıyoruz” deriz; ölçülmemiş hızlanma iddia etmeyiz. (Eren)

**10. Tetikleyici sayısı çok değil mi (53)? Performansı etkilemez mi?**
Çoğu satır başına hafif denetim (normalizasyon, güncelleme zamanı, günlük). Aynı tetikleyici fonksiyonu birden çok tabloda kullanılır (20 fonksiyon). Toplu aktarım dışında yazma hacmi düşük; aktarımda her satır kendi SAVEPOINT'inde. Büyük veri ölçümü H-13 kapsamında. (Eren)

**11. Çevrimdışı iki cihazdan aynı kayıt düzenlenirse ne olur?**
İyimser eşzamanlılık: her kayıtta `surum` var; eski sürümle gelen güncelleme reddedilir (VT013), taslak “çakışma” olarak kullanıcıya bırakılır, üzerine yazılmaz. Aynı taslak iki kez gönderilirse tekil `istemci_kimligi` ikinci kaydı engeller (idempotent eşitleme). Onaylı kayıt hiçbir durumda değişmez. (Burak)

**12. Onaylı raporda hata varsa?**
Revizyon: `sp_revizyon_ac` kontrolü ve ayrıntılarını kopyalar, aynı numaranın `revizyon_no + 1` taslağını açar; onaylanınca önceki sürüm `GECERSIZ` olur. Bir rapora aynı anda tek açık revizyon (`ux_rapor_tek_revizyon`). Eski QR ile doğrulamada “daha yeni sürüm var” bilgisi döner. (Eren)

**13. İkinci göz ilkesi nerede zorlanıyor?**
İki katmanda: `sp_raporu_onayla` hazırlayan personel ile onaylayanı karşılaştırır (VT006), ayrıca `ck_kontrol_farkli_kisi` CHECK kısıtı aynı kişinin hem yapan hem onaylayan olmasını engeller. Onaylayanın personel kaydında `onay_yetkisi` işaretli olmalıdır. (Eren)

**14. Parolalar nerede tutuluyor? Google hesabı olan herkes girebilir mi?**
Parola tutulmaz; kimlik Supabase Auth + Google. İlk girişte `tg_auth_yeni_kullanici` kullanıcıyı `BEKLIYOR` açar; yönetici personel eşleyip rol verene kadar RLS hiç veri döndürmez. Son aktif yönetici pasife alınamaz (VT009). (Kıvanç)

**15. Demo modu (PGlite) ile gerçek Supabase arasında fark var mı? Gerçekte çalıştığını nasıl biliyoruz?**
Aynı migrasyon dosyaları; PGlite (0.5.15) gerçek bir PostgreSQL motorudur, ancak **PostgreSQL 18.6**; Supabase ise **PostgreSQL 17**. RLS ve tetikleyiciler aynen uygulanır, fakat sürüm farkı nedeniyle migrasyonlar canlı PG17'de ayrıca denenecek (H-02). Supabase'e özgü kısımlar (`auth` şeması, roller) testte `demo_taklit.sql` ile taklit edilir. Fark riski bu yüzden Auth, Storage, Edge Function, Cron gibi dış bileşenlerde; bunların canlı denemesinin durumunu açıkça söylüyoruz (H-01…H-11). (Eren / Kıvanç)

**16. Yedekleme ve geri dönüş planınız nedir?**
GitHub Actions ile günlük `pg_dump` (30 gün saklama) ve aylık (ve elle tetiklenebilen) boş bir PostgreSQL 17'ye geri yükleme denemesi; tablo ve rapor sayıları karşılaştırılır, fark varsa iş akışı başarısız olur. Yedekler `YEDEK_PAROLASI` ile şifrelenir; parola yoksa iş şifresiz yedek almak yerine hata verir, zamanlanmış çalıştırmada `SUPABASE_DB_URL` yoksa da başarısız olur. İş akışları tek dosyada birleştirildi; secret'ların girilmesi ve ilk gerçek çalıştırma H-07. (Kıvanç)

**17. KVKK açısından müşteri verisi yurt dışında (Supabase) tutulabilir mi?**
Ders kapsamında yalnız anonim veri kullanılıyor (KP-03); proje Avrupa bölgesinde. Gerçek veri için firmanın açık onayı ve hukuki değerlendirme gerekir; bunu riskler tablosunda yazdık. Doğrulama sayfası kişisel veri ve açık adres döndürmez. (Mustafa)

**18. Isıl güç neden iki biçimde? kW mı kcal/h mi?**
Firma raporlarında ikisi de geçiyor. Girilen değer ve birim saklanır; `isil_guc_kcal_h` GENERATED sütun (kW × 859,845). Listeler ve dışa aktarım kcal/h verir; karşılaştırma her zaman aynı birimde. (Mustafa / Eren)

**19. Geçmiş Word raporlarını nasıl aldınız, hatalı satır tüm aktarımı bozmaz mı?**
Word → Excel dönüştürücü (`tools/word_xlsx`) tahmin yapmaz, anlamadığını `_ham` sütununda saklayıp uyarı verir. Aktarımda her satır `BEGIN … EXCEPTION` bloğunda (SAVEPOINT) işlenir; hatalı satır yalnız kendini geri alır ve `aktarim_satiri`'na hata mesajıyla yazılır. Sistem biçimindeki eski numara korunur, sayaç devamından sürer. Aynı binadaki bacalar tesisat numarasıyla ayrılır; tesisat numarası yokken binada birden fazla aktif baca varsa satır HATALI olur; tanımsız ilçe yazılmış satır HATALI kaydedilir. CSV yalnız UTF-8; bozuk kodlama satır bazında yakalanır. (Kıvanç)

**20. Hatırlatma e-postası aynı kişiye her gün tekrar gitmez mi?**
Gitmez: (baca, personel, vade) üçlüsü `UNIQUE NULLS NOT DISTINCT` ile tekil, planlama yordamı aynı vade için ikinci kayıt açamaz. Gönderim sonucu, hata mesajı ve deneme sayısı (en çok 3) aynı satıra yazılır. (Kıvanç)

**21. E/R diyagramınız koddan farklılaşırsa?**
Farklılaşamaz: diyagram migrasyonlar kurulup sistem kataloğundan okunarak üretiliyor (`tools/er/sema.mjs`, `ciz.mjs`); şema değişince tek komutla yeniden çizilir. (Eren)

**22. Ara sunumdaki tasarımdan neler değişti?**
29 → 31 tablo (e-posta ve eşitleme tabloları), 36 → 44 ilişki, adlar `snake_case`, kapalı kümeler 32 ENUM, hesaplanan sütunlar, çekiş yük değerlerinin tamamı, revizyon ile süreç zincirinin ayrılması. Gereksinimlerle karşılaştırmada 15 sapma bulunup düzeltildi. (Mustafa)

**23. Bir yöneticinin yanlışlıkla bir raporu değiştirmesi mümkün mü?**
Hayır: yönetici kontrol ve raporu yalnız okur (VG-99); onaylı rapor ve ayrıntıları ise rol fark etmeksizin tetikleyiciyle kilitlidir. Gerçekleşen her değişiklik `islem_logu`'na eski / yeni değerle yazılır ve günlük değiştirilemez. (Eren)
