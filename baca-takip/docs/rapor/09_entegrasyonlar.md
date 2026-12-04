# 9. Diğer Entegrasyonlar

Bu bölüm, sistemin dış hizmetlerle ve dosya biçimleriyle bağlantılarını ve veri tabanı hata yönetimini anlatır. v3.0'da planlanan entegrasyonların hepsi geliştirilmiştir (Tablo 9.1). Dış hizmet hesapları (Google Cloud, Supabase, Brevo) açılmış ve hazırlanmıştır; uygulamanın canlı Supabase projesine bağlı uçtan uca denemesi final sunumundan önce yapılacaktır (Bölüm 10.3).

Tablo: Entegrasyonlar

| Entegrasyon | Kullanılan araç | Durum | Karşıladığı gereksinim |
|---|---|---|---|
| Sosyal giriş ve kullanıcı onayı | Google OAuth 2.0, Supabase Auth, tetikleyici + RLS | Geliştirildi; demo modunda örnek kullanıcılarla denendi. Google OAuth istemcisi ve Supabase projesi hazır; canlı uçtan uca deneme final öncesi | FR-19, FR-59 – FR-64, VG-16, VG-102, VG-105 |
| E-posta bildirimi | Supabase Edge Function + Cron, Brevo (test: Mailtrap) | Geliştirildi; kuyruk ve kayıt demoda çalışır. Brevo hesabından API anahtarıyla test e-postası gönderildi; Edge Function ile gönderim final öncesi denenecek | FR-65, FR-66, VG-106, VG-107 |
| Word → Excel dönüştürücü ve XLSX/CSV içe aktarım | Python (python-docx, openpyxl); SheetJS, saklı yordam (satır başına SAVEPOINT) | Geliştirildi | FR-49 – FR-52, VG-93 – VG-97, VG-111 |
| XLSX/CSV ve JSON/XML dışa aktarım | SheetJS (liste), JSON/XML (tek rapor) | Geliştirildi | FR-56 – FR-58, VG-98 |
| Veri tabanı hata yönetimi | `RAISE EXCEPTION … USING ERRCODE`, işlem bütünlüğü, SAVEPOINT, yeniden deneme | Geliştirildi | VG-70, NFR-15 |
| Çevrimdışı çalışma | PWA: Service Worker, IndexedDB | Geliştirildi | FR-67 – FR-72, VG-108 – VG-110 |
| Barındırma ve yedekleme | Cloudflare Pages, GitHub Actions (`pg_dump`, gpg AES-256 şifreleme, geri yükleme denemesi) | İş akışı hazır; henüz GitHub Actions'ta çalıştırılmadı (ilk çalıştırma final öncesi) | NFR-08, NFR-12, NFR-13, VG-104 |

## 9.1 Sosyal Giriş ve Kullanıcı Onayı

Kimlik doğrulama Supabase Auth ve Google ile girişle yapılır. Google hesabı herkese açık olduğundan, hesabın olması erişim hakkı vermez; erişim yönetici onayına bağlıdır:

1. Kullanıcı "Google ile giriş yap" düğmesine basar ve hesabını seçer (Şekil 8.1).
2. Supabase kimlik kaydını oluşturur. `tg_auth_yeni_kullanici` tetikleyicisi `kullanici` tablosunda **BEKLIYOR** durumunda bir satır açar.
3. RLS kuralları bu kullanıcıya hiçbir satır göstermez. Arayüz yalnızca "Onay bekleniyor" ekranını gösterir (Şekil 8.2).
4. Yönetici Kullanıcılar ekranında kişiyi bir personel kaydıyla eşleştirir (gerekirse aynı pencerede yeni personel açar) ve rol verir (Şekil 8.11). Kayıt AKTIF olur; işlem günlüğe yazılır.
5. Pasife alınan kullanıcının erişimi, oturumu açık olsa bile bir sonraki istekte kesilir, çünkü her RLS kuralı `fn_aktif_mi()` ile durumu yeniden denetler.

Sistem parola veya parola özeti saklamaz; `kullanici` tablosunda yalnız kimlik doğrulama hizmetindeki kullanıcı kimliği, ad, e-posta, rol ve onay durumu tutulur (FR-19, VG-16, VG-102). Supabase'de yalnız Google sağlayıcısı açıktır; e-posta/parola ile giriş sağlayıcısı kapatılır, böylece kimlik doğrulama hizmetinde de parola oluşmaz.

Kurulum için Google Cloud Console'da OAuth istemcisi oluşturulur, Supabase'de Google sağlayıcısı açılır ve yayın adresi yönlendirme listesine eklenir. Adımlar proje klasöründeki `README.md` dosyasındadır. Bu hazırlıklar yapılmıştır: Google Cloud'da OAuth istemcisi oluşturulmuş ve yetkili yönlendirme adresi olarak Supabase'in geri çağırma (callback) adresi tanımlanmıştır; OAuth onay ekranı ile KVKK/gizlilik bilgilendirme sayfası hazırlanmış ve Supabase projesi açılmıştır. Akış bugüne kadar demo modunda örnek kullanıcılarla denenmiştir. Uygulamanın canlı Supabase projesine bağlanarak uçtan uca denenmesi (Google ile giriş → "Onay bekleniyor" ekranı → yönetici onayı) final sunumundan önce yapılacaktır.

## 9.2 E-posta Bildirimi

Periyodik kontrol vadesi yaklaşan veya geçen bacalar için hatırlatma e-postası gönderilir. Alıcılar, o bacanın son kontrolünü yapan **muayene personeli** ve **aktif yöneticilerdir** (FR-65):

1. Günde bir kez çalışan `eposta-gonder` Edge Function önce `sp_hatirlatma_planla` yordamını çağırır. Yordam, vadesi 30 gün içinde dolacak veya geçmiş bacalar için `eposta_kaydi` tablosuna kayıt açar. Gün sayısı sistem parametresidir.
2. (baca, alıcı personel, vade) üçlüsü `UNIQUE NULLS NOT DISTINCT` kısıtıyla tekildir; aynı vade için aynı kişiye ikinci e-posta oluşmaz (VG-107).
3. Fonksiyon bekleyen ve hata almış kayıtları gönderir. Sonucu (gönderildi / hata, hata mesajı, deneme sayısı, gönderim zamanı) aynı satıra yazar. En çok üç deneme yapılır (FR-66).
4. Gönderim Brevo API'si üzerinden yapılır. Geliştirme ve gösterimde Mailtrap seçilir; e-postalar gerçek kişiye gitmez, test kutusunda görülür. SMS/GSM ücretli olduğu için kapsam dışıdır.

Brevo hesabı açılmış ve API anahtarıyla gönderilen test e-postasının alıcıya ulaştığı doğrulanmıştır. Edge Function'ın canlı Supabase projesinde günlük zamanlanmış görevle çalıştırılması ve hatırlatma e-postasının uçtan uca denenmesi final sunumundan önce yapılacaktır. Anahtar ve gönderici bilgileri yalnız Supabase'in gizli değişkenlerinde tutulur; koda ve belgeye yazılmaz.

Yönetici, E-posta kayıtları ekranında kuyruğu ve gönderim durumunu izler. "Yeni hatırlatmaları kuyruğa al" düğmesiyle planlamayı elle de çalıştırabilir.

## 9.3 Geçmiş Raporların Aktarımı (Word → Excel → Veri Tabanı)

Firmanın geçmiş raporları Word (.docx) belgeleri hâlindedir. Bu belgeler dört adımda sisteme alınır: Word → Excel dönüştürme, Excel'in uygulamada önizlenmesi, satır satır `sp_arsiv_satiri_aktar` yordamıyla aktarım ve eşleşmeyen binaların elle eşleştirilmesi (Şekil 8.12). Ayrıştırma, eşleme ve aktarım kuralları 25 otomatik testle denetlenir (Bölüm 8.10).

**Word → Excel dönüştürücü.** `tools/word_xlsx` klasöründeki Python aracı (python-docx, openpyxl) Proje, Montaj, Periyodik ve Sızdırmazlık raporlarını okur ve tek bir aktarım Excel'i üretir. Rapor türü dosya adından değil, rapor numarası ve şablon kodundan belirlenir. Excel dört sayfadan oluşur: **Veri** (her rapor bir satır), **Uyarı Özeti** (uyarıların türlerine göre sayısı), **Uyarılar** (elle bakılması gereken durumlar ve geldikleri rapor) ve **Hatalar** (açılamayan dosyalar). Araç tahmin yapmaz; anlayamadığı değeri boş bırakır, Word'deki hâlini ayrı bir sütunda saklar ve uyarı yazar. Veri sayfasındaki başlıca sütunlar ve uygulamadaki karşılıkları Tablo 9.2'de verilmiştir.

Tablo: Dönüştürücü Sütunlarının Veri Tabanı Karşılıkları

| Dönüştürücü sütunu | Veri tabanı alanı | Not |
|---|---|---|
| Rapor No | `rapor.rapor_no` | Sistem biçimindeyse aynen korunur (VG-95) |
| Rapor Tipi | `rapor.rapor_tipi`, `kontrol.kontrol_turu` | Proje / Montaj / Periyodik / Sızdırmazlık → RPR001–RPR004 |
| Rapor Tarihi | `rapor.rapor_tarihi` | Raporun esas tarihi |
| Muayene Tarihi | `kontrol.muayene_tarihi` | Ayrı alandır; rapor tarihi boşsa uyarıyla yedek olarak kullanılır. Rapor tarihinden sonraysa satır reddedilir; yinelenen kayıt denetimi bu tarihe göre yapılır |
| Müşteri Adı, Müşteri Telefon, Müşteri E-posta | `musteri.ad_unvan`, `telefon`, `eposta` | Telefon ve e-posta tetikleyiciyle normalize edilir |
| Tesisat No | `baca.tesisat_no` | Aynı binadaki bacaları ayırt eder: aynı tesisat no'lu aktif baca kullanılır; yoksa tesisat no'su boş tek aktif baca kullanılır ve numarası doldurulur; o da yoksa yeni baca açılır. Tesisat no yokken binada birden fazla aktif baca varsa satır HATALI olur |
| İl, İlçe | `il`, `ilce` tabloları (`bina.ilce_id`) | Adlar aksan duyarsız eşlenir; tanınmayan il veya ilçe adı satırı HATALI yapar (yeni ilçe açılmaz) |
| Adres | `bina.mahalle`, `cadde_sokak`, `dis_kapi_no`, `ic_kapi_no` | Tek sütun adres parçalarına ayrıştırılır |
| Yakma Tertibatı, Baca Konumu | `baca.yakma_tertibati`, `baca.baca_konumu` | Yeni açılan bacaya yazılır |
| Sonuç | `kontrol.sonuc` | "UYGUN"/"Uygun"/"U" → UYGUN; "UYGUN DEĞİL"/"U.D."/"UD" → UYGUN_DEGIL; boşsa uyarıyla UYGUN; tanınmayan değer hata |
| Muayeneyi Yapan, Onaylayan, Standartlar, notlar, kontrol listesi cevapları (M01–M20) | `rapor.veri_goruntusu` (JSONB) | Arşiv raporunun değişmez içeriğinde saklanır; atılmaz |

**Uygulamada aktarım.**

1. Dosya tarayıcıda SheetJS ile okunur. Sütun başlıkları eş anlamlı adlarla eşlenir ("Müşteri", "Ad Soyad", "Unvan" → müşteri adı). Zorunlu sütun yoksa aktarım başlamaz. Kullanıcı, ilk 12 satırın önizlemesini ve satır bazındaki sorunları görür. İndirilebilir bir şablon vardır.
2. Dönüştürücünün ürettiği başlıklar da eş anlamlılarla tanınır. Eşleme sütun sırasına bağlı değildir; bir başlığın birebir eş anlamlısı, genel karşılıklardan önce gelir. Bu sayede "Muayene Tarihi" sütunu önde olsa bile "Rapor Tarihi" rapor tarihi olarak alınır.
3. Dosyada Mahalle sütunu yoksa tek sütun adres, kurallarla parçalarına ayrılır. Örneğin "ÖRNEK MH. LALE SK. NO:12/4 TEPEBAŞI/ESKİŞEHİR" adresinde sondaki "İLÇE/İL" (veya "İLÇE - İL") ilçe ve il olur; MH./MAH./MAHALLESİ öncesi mahalle, CAD./CD./SK./SOK./BLV./ÇIKMAZI/YOLU ile biten parça cadde-sokak olur. NO:12 dış kapı numarasıdır; NO:12/4 dış ve iç kapı numarasına bölünür, D:4 veya DAİRE 4 iç kapı numarasıdır. UAVT biçimindeki "DIŞ KAPI NO" ve "İÇ KAPI NO" yazımları da tanınır. APT./SİTESİ/BLOK içeren parça bina adına alınır.
4. Ayrıştırıcı tahmin yapmaz. Mahalle bulunamazsa, birden fazla "NO:" varsa veya mahalle dışında hiçbir parça çıkmazsa satır **hatalı** sayılır; aktarılmaz ve HATALI olarak kaydedilir. Kapı numarası veya sokak türü yoksa ya da ayrıştırılamayan metin artarsa satır aktarılır ama önizlemede **uyarıyla** gösterilir.
5. Rapor türü ("Periyodik", "RPR003"…), tarih ("10.03.2024", "2024-03-10") ve sonuç ("Uygun değil", "U.D.", "UD") yazımları sadeleştirilir. Tanınmayan sonuç değeri hata verir; daha önce bu değerler sessizce "uygun değil" sayılıyordu.
6. CSV yalnızca **UTF-8** olarak okunur. Başka kodlamayla kaydedilmiş dosyada bozulan karakterler sunucuda yakalanır; satır "karakter kodlaması bozuk" mesajıyla HATALI kaydedilir (VG-111).
7. Her satır `sp_arsiv_satiri_aktar` yordamına gönderilir. Yordam satırı kendi alt işleminde (SAVEPOINT) işler. Hatalı satır yalnız kendi değişikliklerini geri alır ve hata mesajıyla `aktarim_satiri` tablosuna yazılır; aktarım sonraki satırla sürer (VG-97).
8. Adres sadeleştirilip mevcut binalarla karşılaştırılır. Benzerlik %85 ve üzeri ve kapı numaraları aynıysa mevcut binaya bağlanır. %60–85 arasındaysa "elle eşleştirme bekliyor" durumuna düşer ve kullanıcı "bu binayla eşleştir" ya da "yeni bina aç" kararı verir. %60'ın altındaysa yeni bina açılır (FR-50).
9. Aktarılan raporlar ARSIV kaynaklı ve onaylı kaydedilir. Sistem biçimindeki eski numara (ör. B-PE-202699001) **aynen korunur**; o tip ve yılın sayacı bu numaranın devamından sürer, yeni raporlar çakışmaz (VG-95, VG-96). Biçime uymayan eski numaralara yeni numara verilir, eski numara rapor içinde saklanır.

Akış, firmanın gerçek bir eski Word raporuyla denenmiştir. Dönüştürücü raporu uyarısız ve hatasız okumuş, uygulamadaki eşlemede tüm zorunlu alanlar dolmuştur. Raporun adres metninde iki ayrı "NO:" bulunduğundan ayrıştırıcı hangisinin kapı numarası olduğunu tahmin etmemiş, satırı HATALI olarak işaretlemiştir. Adres elle düzeltildikten sonra satır BAŞARILI olarak aktarılmıştır. Bu deneme, ayrıştırıcının belirsiz durumda tahmin yerine kullanıcı kararı istediğini göstermektedir. Gizlilik nedeniyle gerçek adres ve rapor numarası belgeye alınmamıştır.

## 9.4 Dışa Aktarım

* **Listeler:** Bina, baca, müşteri, kontrol, rapor, personel, firma listeleri ve periyodik takvim, ekrandaki arama ve filtrelerle birlikte **XLSX** veya **CSV** olarak indirilir. CSV, Türkçe Excel'in doğru açması için `;` ayraçlı ve UTF-8 BOM'ludur. Rapor listesinde bacanın toplam ısıl gücü **kcal/h** cinsinden verilir (FR-57).
* **Esgaz dönemsel listesi:** Arşiv ekranında talep kaynağı "gaz dağıtım şirketi" ve dönem seçilip Excel'e aktarılarak hazırlanır (FR-58).
* **İstatistikler:** Aylık, personel, firma, talep kaynağı ve sık uygunsuzluk tabloları tek bir çok sayfalı Excel dosyası olarak indirilir.
* **Tek rapor:** Rapor sayfasındaki **JSON** ve **XML** düğmeleri, onay anında saklanan değişmez içeriği indirir (FR-56, VG-98). XML'de rapor numarası, revizyon, tip, durum ve doğrulama kodu kök öğenin nitelikleridir; içerik iç içe öğeler hâlindedir. Isıl güç hem girildiği birimle hem kcal/h olarak bulunur.

## 9.5 Veri Tabanı Hata Yönetimi

Kural ihlalleri veri tabanında `RAISE EXCEPTION … USING ERRCODE = 'VT0xx'` ile kullanıcı tanımlı kodlarla bildirilir. Mesajlar Türkçedir ve arayüze aynen iletilir (NFR-15). Diğer hata türleri arayüzde şöyle ele alınır:

* **Kısıt ihlalleri** (23505 benzersizlik, 23503 yabancı anahtar, 23514 CHECK, 23502 boş geçilemez, 22001 uzunluk): Hata metnindeki kısıt adı okunup Türkçe açıklamaya çevrilir. Örnek: `ux_kontrol_tek_acik` → "Bu baca için aynı türde açık bir kontrol zaten var."
* **Yetki ihlalleri** (42501 veya RLS): "Bu işlem için yetkiniz yok."
* **Ağ hataları:** Kullanıcıya bağlantı uyarısı verilir; kontrol formunda kayıt çevrimdışı kuyruğa alınır.
* **Eşzamanlılık:** Serileştirme (40001) ve kilitlenme (40P01) hatalarında yordam (rpc) çağrısı, ilk deneme dahil en fazla üç kez gönderilir; yeniden denemeler arasında 150 ms ve 300 ms beklenir. Diğer hatalar hemen gösterilir, sessizce yutulmaz.
* **İşlem bütünlüğü:** Birden çok tabloya yazan her işlem tek bir yordam çağrısıdır ve tek işlem (transaction) olarak çalışır. Bir adım hata verirse tamamı geri alınır. Toplu aktarımda her satır ayrı bir SAVEPOINT'tir.

Tablo: Kullanıcı Tanımlı Hata Kodları

| Kod | Durum | Örnek mesaj |
|---|---|---|
| VT001 | Süreç sırası ihlali veya değiştirilemez alan | Yeni bacada montaj kontrolünden önce onaylı ve uygun bir proje kontrolü bulunmalıdır. |
| VT002 | Tarih tutarsızlığı | Muayene tarihi gelecekte olamaz. |
| VT003 | Sonuç–açıklama tutarsızlığı | "Uygun değil" sonuçlar için sonuç açıklaması zorunludur. |
| VT004 | Onaylı kayıt değiştirilmeye çalışıldı | Onaylanmış raporun içeriği değiştirilemez; revizyon açın. |
| VT005 | Rapor tipi ile kontrol türü uyuşmuyor | Rapor tipi (RPR001) kontrol türüyle (PERIYODIK) uyuşmuyor. |
| VT006 | Yetki, MYK veya ikinci göz ihlali | Raporu hazırlayan kişi aynı raporu onaylayamaz (ikinci göz ilkesi). |
| VT007 | Kalibrasyon geçersiz | Ölçüm cihazının kalibrasyonu 365 günden eskidir. |
| VT008 | Ayrıntı kaydı kontrol türüne uygun değil | Sızdırmazlık testi yalnızca sızdırmazlık kontrolüne eklenebilir. |
| VT009 | Son yönetici korunur | Sistemdeki son aktif yönetici pasife alınamaz veya rolü değiştirilemez. |
| VT010 | Bina birleştirme hatası | Kaynak ve hedef bina aynı olamaz. |
| VT011 | Rapor için eksik veri | Kontrol listesinde 3 madde işaretlenmemiş. |
| VT012 | Revizyon kuralı ihlali | Bu raporun açık bir revizyonu zaten var. |
| VT013 | Kayıt başkası tarafından değiştirilmiş | Kayıt siz düzenlerken başka biri tarafından değiştirildi. Sayfayı yenileyin. |
| VT014 | Onaylanmamış kullanıcı | Hesabınız henüz yönetici tarafından onaylanmadı. |

Not: v3.0 raporundaki hata kodu tablosu (Tablo 8.2) tasarım aşamasındaki kod listesiydi. Geliştirmede kodlar ilgili kuralların gruplandığı yere göre yeniden numaralandırılmıştır; geçerli liste yukarıdakidir.

## 9.6 Çevrimdışı Çalışma (PWA)

Uygulama telefona veya masaüstüne kurulabilen bir PWA'dır (manifest, simgeler, Service Worker). Service Worker uygulama kabuğunu önbelleğe alır, böylece uygulama internet yokken açılır. Çevrimdışı akış Bölüm 7.6'da anlatılmıştır. Uygulanan kurallar:

* Taslak, cihazda üretilen tekil `istemci_kimligi` ile gönderilir. Tekrar gönderimde ikinci kayıt oluşmaz (FR-69, VG-108).
* Taslağın dayandığı sürüm sunucudakinden eskiyse güncelleme reddedilir ve sonuç "çakışma" olarak döner. Çakışan taslak silinmez; "Çevrimdışı taslaklar" ekranında kullanıcının kararını bekler. Onaylı kayıt hiçbir durumda değişmez (FR-70, FR-71).
* Bekleyen taslak sayısı menüde rozet olarak görünür. Çevrimdışıyken sayfanın üstünde uyarı şeridi çıkar (FR-72).
* Rapor üretimi, onay, kullanıcı onayı ve aktarım yalnızca çevrimiçi yapılır.

Bu akış, tarayıcı senaryosunda ağ kesilerek denenmiştir: kayıt kuyruğa alınmış, ağ gelince otomatik gönderilmiş ve veri tabanında doğrulanmıştır (demo modu).

## 9.7 Barındırma ve Yedekleme

Web uygulaması `web/` klasörünün Cloudflare Pages'e verilmesiyle yayınlanır. Paketleme veya derleme yapılmaz; `npm run build` yalnızca kullanılan kütüphaneleri `web/vendor` klasörüne kopyalar. Veri tabanı için Avrupa bölgesinde bir Supabase projesi açılmıştır; migrasyonlar final öncesi bu projede çalıştırılacaktır. Supabase'in ücretsiz planında otomatik yedek bulunmadığından yedekleme, depo kökündeki GitHub Actions iş akışıyla yapılır:

* **Günlük şifreli yedek (NFR-12):** Her gün 01:30 UTC'de (04:30 TSİ) `pg_dump` ile özel (custom) biçimde yedek alınır. Döküm `public` ve `auth` şemalarını kapsar; Supabase'in iç şemaları ve `storage` şeması dışarıda kalır (PDF dosyaları Supabase Storage'da ayrıca durur). Yedek, gpg ile AES-256 simetrik şifrelemeyle şifrelenir; şifresiz dosya silinir ve şifreli yedek 30 gün saklanır. Şifreleme parolası GitHub'ın gizli değişkeninde (`YEDEK_PAROLASI`) tutulur. Parola tanımlı değilse iş hata vererek durur, şifresiz yedek alınmaz; böylece kişisel veri içeren yedek açık hâlde saklanmaz (NFR-08, KVKK).
* **Aylık geri yükleme denemesi (NFR-13):** Her ayın 1'inde 03:00 UTC'de veya elle çalıştırmada `islem: yedek_ve_geri_yukleme` seçildiğinde, aynı çalıştırmada alınan şifreli yedek indirilir ve şifresi çözülür. RLS politikalarının bağlı olduğu Supabase rolleri (`anon`, `authenticated`, `service_role`) oluşturulur; `extensions` şeması ile `pg_trgm` ve `unaccent` eklentileri önceden kurulur ve yedek `pg_restore` ile boş bir PostgreSQL 17 (`postgres:17`) veri tabanına geri yüklenir. `pg_restore` hataları iş özetine yazılır. Geri yüklenen `public` tablo sayısı ve `rapor` satır sayısı, yedeğin içindeki sayılarla karşılaştırılır; uyuşmazlık varsa iş başarısız olur ve ekip bildirim alır.
* **Test modu:** Test modu yalnız elle çalıştırmada kullanılır: veri tabanı bağlantı adresi (`SUPABASE_DB_URL`) tanımlı değilse iş akışı, uydurma örnek verili bir deneme veri tabanı üzerinde aynı adımları çalıştırır. Zamanlanmış çalıştırmada bağlantı adresi yoksa iş başarısız olur; böylece yedeğin alınmadığı sessizce gözden kaçmaz.

İş akışı hazırdır, ancak henüz gerçek GitHub Actions ortamında çalıştırılmamıştır. Depo GitHub'a aktarıldıktan sonra gizli değişkenler tanımlanacak, ilk şifreli yedek ve geri yükleme denemesi final sunumundan önce çalıştırılacaktır (Bölüm 10.3).

Ders kapsamında gerçek müşteri verisi yerine anonim örnek veri kullanılır (KP-03).
