# 7. Diğer Entegrasyonlar

```degisiklik
* v3.1'de (Bölüm 9) Google ile giriş yalnız demo modunda örnek kullanıcılarla denenmişti; finalde canlı Supabase projesinde Google ile giriş → "Onay bekleniyor" → ilk yönetici ataması → panel akışı doğrulanmıştır.
* Eklenen: Google hesabındaki adın `kullanici.ad_soyad` sütununa yazılması (0012), e-posta gönderiminde aynı satırın iki kez gönderilmesini önleyen satır sahiplenme, günlük zamanlama için pg_cron şablonu (`eposta_zamanlama.sql`), dışa aktarımın 1000'er satırlık sayfalarla tamamını alması, istatistiklerin on bir sayfalı Excel dosyası, Windows-1254 kodlu CSV'nin okunması, arşiv aktarımında muayeneyi yapan personel ve talep kaynağı eşleşmesi.
* Değişen: v3.1'de CSV yalnız UTF-8 okunuyordu; Türkçe Excel'in varsayılan CSV kaydı (Windows-1254) da okunur hâle getirilmiştir. Barındırma Cloudflare Pages yerine Hostinger'dır (Bölüm 6.4).
* Çıkarılan: v3.1'deki "final öncesi denenecek" ifadeleri, denenenler için sonuçla, denenmeyenler için "canlıda denenmedi" ifadesiyle değiştirilmiştir. Birinci sunumda (02.11.2026) seçenek olarak anılan GSM/SMS bildirimi kapsam dışında bırakılmıştır.
* 17.12.2026'da eklenen: Word (.docx) raporlarının uygulamaya doğrudan yüklenmesi (tarayıcıda okuma, `web/js/lib/word-oku.js`); aktarımda cihaz, hat ölçüsü, rakım ve imalatçı/montajcı firmanın da yazılması (0013, VG-93). Storage'a dosya yükleme canlıda denendi; yedekleme için iki dosyalı iş akışı seti tutuldu.
* Veri tabanı hata yönetimi ve çevrimdışı çalışma, v3.1'de bu bölümdeydi; finalde sırasıyla Beşinci ve Altıncı Bölüm'de anlatılmıştır.
```

Bu bölümde sistemin dış hizmetlerle ve dosya biçimleriyle bağlantıları; her biri için amaç, kod ve uygulama yönünden anlatılmıştır. Her alt başlığın sonunda o entegrasyonun durumu verilmiştir. Durum sütunundaki ifadelerin anlamı şöyledir: **hazır**, kodun yazılıp otomatik testlerden veya demo modundan geçtiğini; **canlıda doğrulandı**, https://adilmuayeneyonetim.com üzerinde gerçek Supabase projesiyle denendiğini; **canlıda denenmedi**, gerçek ortamda henüz çalıştırılmadığını belirtir.

Tablo: Entegrasyonların Genel Durumu

| Entegrasyon | Araç | Durum |
|---|---|---|
| Google ile giriş ve kullanıcı onayı | Supabase Auth, Google OAuth 2.0, tetikleyici, RLS | Canlıda doğrulandı |
| E-posta hatırlatması | `sp_hatirlatma_planla`, Edge Function, Brevo, pg_cron | Canlıda gönderim doğrulandı |
| GSM/SMS | — | Kapsam dışı |
| JSON / XML / XLSX / CSV dışa aktarım | SheetJS, tarayıcı | Hazır; demo ve canlı arayüzde çalışıyor |
| Geçmiş rapor içe aktarımı (Word, Excel, CSV) | SheetJS, `word-oku.js`, `sp_arsiv_satiri_aktar` | Hazır; 34 otomatik test, canlıda toplu aktarım yapılmadı |
| QR ile rapor doğrulama | `fn_rapor_dogrula`, QR üreteci | Doğrulama fonksiyonu canlıda doğrulandı |
| Ek dosyalar | Supabase Storage | Canlıda yükleme denendi |
| Yedekleme | GitHub Actions, `pg_dump`, gpg | Hazır; gizli değişkenler tanımlanınca çalışır |

## 7.1 Sosyal Medya Hesabıyla Giriş (Google)

**Amaç.** Firmada her çalışanın bir Google hesabı vardır. Ayrı bir parola sistemi kurmak yerine Google ile giriş seçilmiştir; böylece sistem parola saklamaz, parola sıfırlama ve parola sızıntısı riski ortadan kalkar (FR-19, VG-16). Google hesabı herkese açık olduğundan hesabın olması erişim hakkı vermez; erişim yönetici onayına bağlıdır (FR-59 – FR-64, VG-105).

**Akış.**

1. Kullanıcı giriş ekranında "Google ile giriş yap" düğmesine basar. Arayüz Supabase Auth'un `signInWithOAuth` çağrısıyla Google'a yönlendirir; dönüşte oturum PKCE akışıyla alınır.
2. Supabase, ilk girişte `auth.users` tablosuna kullanıcıyı ekler. Bu tablodaki `tg_auth_yeni_kullanici` tetikleyicisi uygulamanın `kullanici` tablosunda **BEKLIYOR** durumunda bir satır açar. Google'ın gönderdiği ad (`full_name` ya da `name`) `ad_soyad` sütununa yazılır; yönetici kullanıcıyı bu adla tanır.
3. Arayüz `sp_giris` yordamını çağırır. Durum AKTIF değilse yalnız "Onay bekleniyor" (ya da "reddedildi", "pasif") ekranı gösterilir. Arayüzü atlayıp doğrudan sorgu gönderilse bile RLS kuralları bu kullanıcıya hiçbir satır döndürmez.
4. Yönetici, Kullanıcılar ekranında kişiyi bir personel kaydıyla eşleştirir, rol verir ve onaylar (`sp_kullanici_onayla`). Kayıt AKTIF olur, işlem günlüğe yazılır.
5. Her RLS politikası `fn_aktif_mi()` fonksiyonuyla kullanıcının durumunu her istekte yeniden denetler. Pasife alınan kullanıcının erişimi, oturumu açık olsa bile bir sonraki istekte kesilir. 0012 migrasyonunda bu çağrılar `(select fn_aktif_mi())` biçimine alınmıştır; böylece fonksiyon satır başına değil sorgu başına bir kez çalışır.

```sql
-- 0012_tamamlama.sql: Google ile ilk girişte kullanıcı satırı (BEKLIYOR varsayılandır)
create or replace function tg_auth_yeni_kullanici() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into kullanici (auth_kullanici_id, eposta, ad_soyad)
  values (new.id, lower(new.email),
          nullif(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', '')), ''))
  on conflict do nothing;
  return new;
end $$;
create trigger tg_auth_yeni_kullanici after insert on auth.users
  for each row execute function tg_auth_yeni_kullanici();
```

```js
// web/js/pages/giris.js
const { error } = await durum.istemci.auth.signInWithOAuth({
  provider: 'google', options: { redirectTo: location.origin + location.pathname } });
```

`kullanici` tablosunda parola ya da parola özeti yoktur; yalnız kimlik doğrulama hizmetindeki kullanıcı kimliği, e-posta, ad, rol ve onay durumu tutulur. Supabase'de e-posta/parola sağlayıcısı kapatıldığından kimlik doğrulama hizmetinde de parola oluşmaz. Google Cloud ve Supabase tarafındaki ayarlar Bölüm 6.4.4'te verilmiştir.

**Uygulama.** Akış canlı ortamda uçtan uca denenmiştir: Google hesabıyla girilmiş, "Onay bekleniyor" ekranı görülmüş, `sp_ilk_yonetici_ata` ile ilk yönetici atanmış ve panel açılmıştır. Onay bekleyen kullanıcının veri görememesi ve oturumsuz kullanıcının tabloları okuyamaması ayrıca canlıda denetlenmiştir. Birden çok gerçek kullanıcının aynı anda çalışması canlıda denenmemiştir.

Tablo: Google ile Giriş Durumu

| Parça | Durum |
|---|---|
| Google OAuth istemcisi, Supabase sağlayıcı ve yönlendirme adresleri | Canlıda doğrulandı |
| İlk girişte BEKLIYOR kullanıcı satırı ve "Onay bekleniyor" ekranı | Canlıda doğrulandı |
| `sp_ilk_yonetici_ata` ile ilk yönetici ve panel | Canlıda doğrulandı |
| Onaysız ve oturumsuz kullanıcının veri görememesi (RLS) | Canlıda doğrulandı; ayrıca otomatik testte |
| Uygulama içinden ikinci kullanıcının onaylanması | Demo modunda ve testte doğrulandı |

Giriş ve onay bekleme ekranları Şekil 6.1 ve Şekil 6.2'de, kullanıcı onay ekranı Şekil 6.3'te verilmiştir.

## 7.2 E-posta ve GSM Bildirimi

**Amaç.** Periyodik kontrolün vadesi yaklaşan veya geçen bacalar için hatırlatma e-postası gönderilmesi istenmiştir (FR-65, FR-66). Alıcılar, o bacanın son kontrolünü yapan personel ile aktif yöneticilerdir.

**Kod.** Hatırlatma üç parçadan oluşur:

1. **Kuyruk (veri tabanı).** `sp_hatirlatma_planla` yordamı, `fn_yaklasan_periyodik` fonksiyonundan vadesi belirli gün içinde dolacak bacaları alır (gün sayısı `hatirlatma_gun` parametresidir, varsayılan 30) ve her alıcı için `eposta_kaydi` tablosuna BEKLIYOR durumunda satır açar. (baca, alıcı personel, vade) üçlüsü `UNIQUE NULLS NOT DISTINCT` kısıtıyla tekildir; ekleme `ON CONFLICT DO NOTHING` ile yapıldığından yordam kaç kez çalışırsa çalışsın aynı vade için aynı kişiye ikinci kayıt oluşmaz (VG-107). Yordamı oturum açmış kullanıcılardan yalnız yönetici çalıştırabilir; Periyodik takvim ekranındaki "Hatırlatma e-postalarını kuyruğa al" düğmesi bu yordamı çağırır.
2. **Gönderim (Edge Function).** `supabase/functions/eposta-gonder/index.ts` Supabase'in sunucu tarafında (Deno) çalışır. Önce yordamı çağırıp kuyruğu günceller, sonra BEKLIYOR veya HATA durumundaki ve üçten az denenmiş kayıtları Brevo API'siyle gönderir; sonucu (gönderildi/hata, hata iletisi, gönderim zamanı) aynı satıra yazar. Deneme ve gösterim için Mailtrap seçilebilir; bu durumda e-postalar gerçek kişiye gitmez.
3. **Zamanlama (pg_cron).** `supabase/guncellemeler/eposta_zamanlama.sql` dosyası, pg_cron ve pg_net eklentileriyle fonksiyonu her gün 06:00 UTC'de (09:00 TSİ) çağıran bir şablondur. Alternatif olarak Supabase panelindeki Cron ekranı kullanılabilir.

Fonksiyonun aynı anda iki kez çalışması (ör. zamanlanmış çağrı ile elle çağrının çakışması) aynı e-postanın iki kez gitmesine yol açabilirdi. Bu, satır sahiplenmeyle önlenmiştir: fonksiyon bir satırı göndermeden önce deneme sayısını yalnız okuduğu değerdeyse artırır. İkinci çağrı aynı satırı güncelleyemez ve o satırı atlar.

```js
// eposta-gonder/index.ts (kısaltılmış): satırı sahiplen, sonra gönder
const { data: alindi } = await sb.from('eposta_kaydi')
  .update({ deneme_sayisi: k.deneme_sayisi + 1 })
  .eq('eposta_id', k.eposta_id).eq('deneme_sayisi', k.deneme_sayisi)
  .in('durum', ['BEKLIYOR', 'HATA']).select('eposta_id');
if (!alindi?.length) continue;          // başka bir çağrı bu satırı aldı
await gonder(k.alici_adresi, k.konu, metin);
await sb.from('eposta_kaydi').update({ durum: 'GONDERILDI', gonderim_zamani: new Date().toISOString() })
  .eq('eposta_id', k.eposta_id);
```

```sql
-- eposta_zamanlama.sql (şablon; <ANAHTAR> yerine publishable/anon anahtar yazılır)
select cron.schedule('baca-takip-hatirlatma', '0 6 * * *',
  $$ select net.http_post(
       url     := 'https://<proje>.supabase.co/functions/v1/eposta-gonder',
       headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer <ANAHTAR>'),
       body    := '{}'::jsonb) $$);
```

Brevo API anahtarı, gönderici adresi ve Mailtrap belirteci yalnız Supabase'in gizli değişkenlerinde (`supabase secrets set`) tutulur; koda, depoya ve bu belgeye yazılmamıştır. Fonksiyonun veri tabanına yazmak için kullandığı `service_role` anahtarını Supabase, fonksiyonun ortamına kendisi verir; bu anahtar istemciye hiçbir zaman gönderilmez.

**GSM/SMS.** SMS gönderimi, Türkiye'de ileti başına ücretli bir operatör veya toplu SMS hizmeti ve gönderici başlığı onayı gerektirdiğinden kapsam dışında bırakılmıştır. Firmanın hatırlatma ihtiyacı e-postayla ve uygulamadaki Periyodik takvim ekranıyla karşılanmaktadır. Müşteriye doğrudan bildirim de kapsamda değildir; hatırlatmalar firma çalışanlarına gider.

**Uygulama.** Kuyruk oluşturma, tekrar eklememe ve alıcıların belirlenmesi otomatik testlerde ve demo modunda doğrulanmıştır; yönetici E-posta kayıtları ekranında kuyruğu ve gönderim durumunu izleyebilir. Edge Function canlı Supabase projesine yayımlanmış, gönderici bilgileri gizli değişken olarak tanımlanmış ve canlı ortamdan e-posta gönderimi denenerek alıcıya ulaştığı doğrulanmıştır. Günlük zamanlama Supabase Cron (pg_cron + pg_net) ile her gün 09.00'da (06.00 UTC) fonksiyonu çağıracak biçimde kurulmuş; elle tetiklenen çağrı HTTP 200 ve `{"yeni_kuyruk":0,"gonderilen":0,"hatali":0}` yanıtını döndürmüştür (17.12.2026; canlı veri tabanında o gün vadesi yaklaşan baca yoktu).

Tablo: E-posta Bildirimi Durumu

| Parça | Durum |
|---|---|
| `sp_hatirlatma_planla`, `eposta_kaydi`, tekrar eklememe kısıtı | Hazır; testte ve demoda doğrulandı |
| E-posta kayıtları ekranı ve elle kuyruğa alma | Hazır; demoda doğrulandı |
| Edge Function `eposta-gonder` (Brevo/Mailtrap, satır sahiplenme, üç deneme) | Canlıda doğrulandı |
| pg_cron günlük zamanlaması | Şablon hazır; canlıda kurulmadı |
| GSM/SMS | Kapsam dışı |

Hatırlatmaların kuyruğa alındığı Periyodik takvim ekranı Şekil 6.11'de verilmiştir.

## 7.3 JSON, XML, XLS Dışa ve İçe Aktarım

### 7.3.1 Dışa Aktarım

**Amaç.** Firmanın raporları gaz dağıtım şirketine dönemsel liste olarak vermesi, verilerini Excel'de incelemesi ve tek bir raporu başka sistemlere makinece okunabilir biçimde aktarabilmesi istenmiştir (FR-56 – FR-58, VG-98).

**Kod ve uygulama.** Dışa aktarım tamamen tarayıcıda, SheetJS kütüphanesiyle yapılır; sunucuda dosya üretilmez.

* **Listeler (XLSX/CSV).** Bina, baca, müşteri, kontrol, rapor, personel ve firma listeleri, ekrandaki arama ve süzgeçlerle birlikte Excel veya CSV olarak indirilir. Supabase bir istekte en çok 1000 satır döndürdüğü için dışa aktarım, son sayfa 1000 satırdan az gelene kadar listeyi 1000'er satırlık sayfalarla ister; böylece ekranda 25 satır görünse de seçilen kayıtların tamamı dosyaya yazılır. CSV, Türkçe Excel'in doğru açması için `;` ayraçlı ve UTF-8 BOM'ludur. Rapor listesinde bacanın toplam ısıl gücü kcal/h olarak verilir (FR-57).
* **Gaz dağıtım şirketi listesi.** Raporlar ve arşiv ekranında talep kaynağı "gaz dağıtım" ve dönem seçilip Excel'e aktarılarak hazırlanır (FR-58).
* **Periyodik takvim.** Vadesi yaklaşan ve geçen bacalar XLSX veya CSV olarak indirilir.
* **İstatistikler.** İstatistik ekranındaki tablolar tek bir çok sayfalı Excel dosyasına yazılır. Dosyada on bir sayfa bulunur: aylık, personel, montajcı firma, sık uygunsuzluk, talep kaynağı, mühendis aylık, çekiş uygunluğu, uygunsuz tür-yıl, yeni baca süreçleri, mükerrer bina ve mükerrer müşteri.
* **Tek rapor (JSON/XML).** Rapor sayfasındaki JSON ve XML düğmeleri, onay anında `rapor.veri_goruntusu` sütununa yazılan değişmez içeriği indirir. Böylece dışa verilen dosya, sonradan değişen tanımlardan etkilenmez. XML'de rapor numarası, revizyon, tip, tarih, durum ve doğrulama kodu kök öğenin nitelikleri; içerik iç içe öğelerdir.

```js
// web/js/lib/liste.js: dışa aktarımda tüm kayıtlar 1000'er satırlık sayfalarla alınır
const satirlar = [];
for (let sayfa = 0; sayfa < 100; sayfa++) {
  const p = await listeGetir(kaynak, { filtre: filtreUygula, limit: 1000, sayfa, say: false });
  satirlar.push(...p.satirlar); if (p.satirlar.length < 1000) break;
}
dosyayaYaz(satirlar.map(ayar.disaAktar.satir), `${ayar.disaAktar.ad}-${bugun}`, bicim);

// web/js/lib/xlsx-io.js: CSV, Türkçe Excel için ; ayraçlı ve BOM'lu
const csv = '﻿' + X.utils.sheet_to_csv(ws, { FS: ';' });
```

Dışa aktarımlarda tarihler ISO biçiminde (YYYY-AA-GG) ve bazı değerler kod biçiminde (ör. `PERIYODIK`) yazılmaktadır; bu sınırlılık Dokuzuncu Bölüm'de belirtilmiştir.

Liste dışa aktarım düğmeleri Şekil 6.14'te, JSON ve XML düğmelerinin bulunduğu onaylı rapor sayfası Şekil 6.10'da görülmektedir.

### 7.3.2 İçe Aktarım: Geçmiş Raporlar

**Amaç.** Firmanın sistemden önce düzenlediği raporlar Word belgeleri ve dağınık Excel dosyaları hâlindedir. Bu raporların sisteme alınması, bina geçmişinin ve periyodik vadelerin baştan doğru hesaplanması için gereklidir (FR-49 – FR-52, VG-93 – VG-97, VG-111). Aktarımı büro personeli yapar; yönetici yalnız izler.

**Word raporlarının doğrudan aktarımı.** Aktarım ekranındaki dosya seçici bir veya birden çok Word (.docx) raporu kabul eder. Dosyalar sunucuya gönderilmeden tarayıcıda okunur (`web/js/lib/word-oku.js`): .docx bir zip arşivi olduğundan SheetJS'in zip okuyucusuyla açılır, gövde, üst bilgi ve alt bilgi XML'i ayrıştırılır; birleştirilmiş hücreler, köprü içindeki metin ve önceki bölümden devralınan üst bilgi de okunur. Rapor türü dosya adından değil, rapor içeriğinden (rapor numarası öneki veya şablon kodu) belirlenir. Her rapor bir satıra çevrilir ve Excel dosyasıyla aynı önizleme, eşleme ve aktarım akışına girer. Okunamayan dosyalar ve değer uyarıları ("Word:" önekiyle) ekranda gösterilir; okunan satırlar istenirse Excel olarak indirilebilir. Okuyucu tahmin yapmaz; anlayamadığı değeri boş bırakıp uyarı yazar. Eski .doc biçimi desteklenmez.

Okuyucu, ekipteki entegrasyon sorumlusunun yazdığı Python dönüştürücünün (`tools/word_xlsx`, python-docx ve openpyxl) kurallarının JavaScript'e aktarılmış hâlidir. İki uygulamanın aynı belgeler için alan alan aynı sonucu ürettiği otomatik testle denetlenir. Python aracı çok sayıda belgeyi toplu olarak tek bir Excel'e çevirmek için kullanılmaya devam edebilir.

**Aktarılan alanlar (VG-93).** Müşteri, adres, rapor numarası ve tarihleri, sonuç ve kontrol listesinin yanında cihaz (marka, model, yakıt, ısıl güç, atık gaz sıcaklığı, çıkış çapı, brülör tipi, seri no), yatay ve dikey hat (üretici, çap, etkili yükseklik, toplam uzunluk), rakım ve imalatçı/montajcı firma da yazılır. Uzunluk birimleri çevrilir (çapta cm → mm; rakım ve hat uzunluğunda cm ve mm → m); ısıl güç, girilen birimiyle (kW veya kcal/h) saklanır, birimi okunamazsa uyarı verilir. Yordam var olan bilgiyi ezmez: cihaz yalnız bacada aktif cihaz yoksa, hat yalnız o tipte aktif hat yoksa, rakım ve firmalar yalnız boşsa yazılır. Bozuk veya eksik isteğe bağlı bir değer satırı düşürmez; satır başarılı sayılır ve durum "Not: …" olarak satırın açıklamasına yazılır. Firma unvanı sadeleştirilerek sistemdeki firmalarla eşlenir, bulunamazsa açılır.

**Uygulamada aktarım.**

1. **Dosya okuma.** XLSX ve CSV dosyaları tarayıcıda SheetJS ile, Word dosyaları yukarıda anlatılan okuyucuyla okunur. CSV önce UTF-8 olarak çözülür; geçersiz bayt dizisi varsa Türkçe Excel'in varsayılan "CSV" kaydı olan Windows-1254 kodlamasıyla yeniden okunur. Çözülemeyen bozuk karakterler sunucuda yakalanır ve satır HATALI kaydedilir (VG-111).
2. **Sütun eşleme.** Başlıklar eş anlamlı adlarla eşlenir ("Müşteri", "Ad Soyad", "Unvan" → müşteri adı); dönüştürücünün başlıkları da tanınır. Eşleme sütun sırasına bağlı değildir. Zorunlu sütun yoksa aktarım başlamaz. Kullanıcı ilk 12 satırın önizlemesini ve satır bazında hata/uyarıları görür; indirilebilir bir şablon vardır.
3. **Adres ayrıştırma.** Mahalle sütunu yoksa tek sütun adres kurallarla mahalle, cadde-sokak, dış ve iç kapı numarası, bina adı, ilçe ve il parçalarına ayrılır (`web/js/lib/adres.js`). Mahalle bulunamazsa veya birden fazla "NO:" varsa ayrıştırıcı tahmin yapmaz; satır HATALI olur.
4. **Satır satır aktarım.** Her satır `sp_arsiv_satiri_aktar` yordamına gönderilir. Yordam satırı bir `BEGIN … EXCEPTION` bloğunda işler; PL/pgSQL bu bloğu SAVEPOINT olarak çalıştırır. Hatalı satır yalnız kendi değişikliklerini geri alır, hata iletisiyle `aktarim_satiri` tablosuna yazılır ve aktarım sonraki satırla sürer (VG-97).
5. **Bina benzerliği.** Adres sadeleştirilip aynı ilçedeki binalarla trigram benzerliğiyle karşılaştırılır. Benzerlik %85 ve üzeri ve kapı numaraları aynıysa mevcut binaya bağlanır; %60–85 arasındaysa satır "elle eşleştirme bekliyor" durumuna düşer; %60'ın altındaysa yeni bina açılır (FR-50).
6. **Elle eşleştirme.** Bekleyen satırlar aktarım ekranında dosyadaki adres ile sistemdeki benzer bina yan yana gösterilerek listelenir. Büro personeli "Bu binayla eşleştir" ya da "Yeni bina aç" kararını verir (`sp_arsiv_elle_esle`). Bekleyen satır sayısı menüde rozetle görünür.
7. **Muayeneyi yapan ve talep kaynağı.** Dosyadaki "Muayeneyi yapan" adı sistemdeki bir personelin adıyla (Türkçe karakter ve büyük/küçük harf duyarsız) eşleşirse kontrol o personele yazılır; böylece istatistikler ve hatırlatmalar doğru kişiye gider. Eşleşmezse aktarımı yapan kişi kaydedilir, özgün ad rapor içeriğinde saklanır. "Talep kaynağı" sütunu "gaz/Esgaz" içeriyorsa gaz dağıtım, "montaj/firma" içeriyorsa montaj firması, aksi hâlde şahsi olarak alınır; talep eden firma adı sistemdeki firmalarla eşlenir (FR-58).
8. **Numara ve kayıt.** Aktarılan raporlar ARSIV kaynaklı ve onaylı kaydedilir. Sistem biçimindeki eski numara aynen korunur ve sayaç bu numaranın devamından sürer (VG-95, VG-96). Aynı baca, tür ve tarihte arşiv raporu zaten aktarılmışsa satır reddedilir.

```sql
-- 0006_yordamlar.sql, sp_arsiv_satiri_aktar (kısaltılmış): her satır kendi alt işleminde
begin
  -- adres ayrıştırma, bina benzerliği, müşteri/baca bulma, kontrol ve rapor ekleme …
  select coalesce((select p.personel_id from personel p
                    where fn_ad_normalize(p.ad || ' ' || p.soyad) = fn_ad_normalize(coalesce(p_ham ->> 'muayeneyi_yapan', ''))
                    order by p.aktif_mi desc, p.personel_id limit 1), v_per) into v_yapan;
  v_talep := case when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'gaz' then 'GAZ_DAGITIM'
                  when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'montaj|firma' then 'MONTAJ_FIRMASI'
                  else 'SAHSI' end::talep_kaynagi;
  …
exception when others then          -- yalnız bu satırın değişiklikleri geri alınır (SAVEPOINT)
  v_durum := 'HATALI'; v_hata := sqlerrm; v_kontrol := null;
end;
insert into aktarim_satiri (aktarim_id, satir_no, ham_veri, durum, hata_mesaji, bina_id, benzerlik_skoru, olusturulan_kontrol_id)
values (…);                          -- satırın sonucu, hatalı olsa da kaydedilir
```

```js
// web/js/lib/xlsx-io.js: CSV önce UTF-8, olmazsa Windows-1254
try { metin = new TextDecoder('utf-8', { fatal: true }).decode(buf); }
catch { metin = new TextDecoder('windows-1254').decode(buf); }
```

**Uygulama.** Ayrıştırma, sütun eşleme ve aktarım kuralları 34 otomatik testle denetlenmektedir (20 aktarım eşleme, 5 dönüştürücü Excel'i aktarımı, 9 doğrudan Word aktarımı). Doğrudan Word testleri, beş uydurma raporu (periyodik, montaj, proje, sızdırmazlık ve tanınmayan biçim) program içinde üretir; JavaScript okuyucunun çıktısını Python dönüştürücünün çıktısıyla karşılaştırır, ardından PGlite üzerinde cihaz, hat ve firma yazımını ve var olan bilginin ezilmediğini denetler. Word aktarım testleri, dönüştürücü biçimindeki uydurma verili örnek dosyayı (`supabase/tests/veri/word_aktarim_ornek.xlsx`) PGlite üzerinde `sp_arsiv_satiri_aktar` ile aktarır. v3.1 döneminde firmanın gerçek bir eski raporu demo ortamında dönüştürücüden geçirilip aktarılmış; adresinde iki "NO:" bulunduğu için satır HATALI işaretlenmiş, adres düzeltilince aktarılmıştır. Gizlilik nedeniyle gerçek belgeler depoya ve bu rapora alınmamıştır. Canlı veri tabanına toplu geçmiş rapor aktarımı henüz yapılmamıştır.

Tablo: İçe Aktarım Durumu

| Parça | Durum |
|---|---|
| Word (.docx) doğrudan aktarım (tarayıcı) | Hazır; uydurma örneklerle test ve demo; gerçek raporlarla canlıda denenmedi |
| Word → Excel dönüştürücü (Python) | Hazır; gerçek bir rapor ve uydurma örneklerle denendi |
| XLSX / CSV (UTF-8, Windows-1254) okuma, sütun eşleme, önizleme | Hazır; birim testleri ve demo |
| Adres ayrıştırma, benzerlik, elle eşleştirme | Hazır; testte ve demoda doğrulandı |
| `sp_arsiv_satiri_aktar` (SAVEPOINT), muayeneyi yapan / talep kaynağı eşleşmesi, cihaz/hat/firma yazımı | Hazır; testte doğrulandı |
| Canlı veri tabanına toplu aktarım | Canlıda denenmedi |

Aktarım ekranının sütun eşleme ve önizleme bölümü Şekil 6.15'te verilmiştir.

## 7.4 Diğer Entegrasyonlar

### 7.4.1 QR Kod ile Rapor Doğrulama

Onaylanan her rapora `sp_rapor_olustur` yordamı bir doğrulama kodu verir. Rapor sayfasında bu koda giden adres QR kod olarak basılır; adres `config.js`'teki `dogrulamaTabanUrl` değerinden (https://adilmuayeneyonetim.com/) üretilir. QR okutulduğunda oturum gerektirmeyen `#/dogrula/<kod>` sayfası açılır ve `fn_rapor_dogrula` fonksiyonu çağrılır. `0007_guvenlik.sql` tüm fonksiyonlardaki yetkileri kaldırıp oturumsuz (`anon`) role yalnız bu fonksiyon için çalıştırma izni verir. Fonksiyon kişisel veri döndürmez: rapor numarası, türü, tarihi, revizyonu, sonucu, durumu ve il/ilçe bilgisi gösterilir. Fonksiyonun oturumsuz çağrılabildiği ve oturumsuz kullanıcının tabloları okuyamadığı canlıda doğrulanmıştır.

### 7.4.2 Ek Dosyalar (Supabase Storage)

Kontrol formundaki Ek dosyalar sekmesinden fotoğraf ve belge yüklenebilir; onaylı rapora e-imzalı PDF bağlanabilir (FR-44). Dosyalar herkese kapalı `ek-dosyalar` deposuna yüklenir. Depo yalnız PDF, JPG ve PNG türlerini ve en çok 20 MB'lık dosyaları kabul eder; aynı kural `ek_dosya` tablosunda CHECK kısıtıyla da yazılmıştır (VG-112). Yükleme sırasında tarayıcı dosyanın SHA-256 özetini hesaplar ve `ek_dosya.sha256_ozeti` sütununa yazar; böylece dosyanın sonradan değişip değişmediği denetlenebilir. Dosyalar 120 saniye geçerli imzalı bağlantıyla açılır. Depo ve iki erişim politikası `0010_depolama.sql` ile kurulur. Storage'a yükleme 17.12.2026'da canlıda denenmiştir: muayene mühendisi rolüyle bir kontrolün Ek dosyalar sekmesinden 1 sayfalık deneme PDF'i yüklenmiş, dosya listede türü, boyutu ve yüklenme zamanıyla görünmüş, dosya adına tıklanınca imzalı bağlantı üretilmiştir. Yönetici rolünde yükleme düğmesi görünmez (Tablo 5.17).

### 7.4.3 Yedekleme (GitHub Actions)

Supabase'in ücretsiz planında otomatik yedek bulunmadığı için yedekleme GitHub Actions iş akışlarıyla tasarlanmıştır. Günlük iş akışı (`gunluk-yedek.yml`, her gün 01.30 UTC) `pg_dump` ile veri tabanının yedeğini alır, tablo başına kayıt sayımını çıkarır, ikisini gpg ile AES-256 simetrik şifrelemeyle şifreler ve 30 gün saklar. Şifreleme parolası tanımlı değilse iş durur; şifresiz yedek alınmaz (NFR-08, NFR-12). Aylık iş akışı (`aylik-geri-yukleme.yml`, her ayın 1'i) son başarılı yedeği indirir, çözer, boş bir PostgreSQL 17 veri tabanına geri yükler ve kayıt sayımlarını karşılaştırır; son yedek 48 saatten eskiyse hata vererek günlük yedeğin durduğunu bildirir (NFR-13). Daha önce bunların yerine tek dosyalık bir `yedek.yml` de bulunuyordu; ekip kararıyla ayrı dosyalı set tutulmuş, eski dosya kaldırılmıştır.

```yaml
# .github/workflows/gunluk-yedek.yml (kısaltılmış)
on:
  schedule:
    - cron: "30 1 * * *"     # her gün 01:30 UTC
  workflow_dispatch:
env:
  GERCEK_DB_URL: ${{ secrets.SUPABASE_DB_URL }}
  YEDEK_PAROLASI: ${{ secrets.YEDEK_PAROLASI }}
steps: pg_dump --format=custom → kayıt sayımı → gpg --symmetric --cipher-algo AES256 → upload-artifact (30 gün)
```

Tablo: Diğer Entegrasyonların Durumu

| Entegrasyon | Durum |
|---|---|
| QR kod ve `fn_rapor_dogrula` | Canlıda doğrulandı (oturumsuz çağrı) |
| Ek dosya yükleme, SHA-256 özeti, imzalı bağlantı | Canlıda yükleme ve imzalı bağlantı denendi |
| Günlük şifreli yedek ve aylık geri yükleme | Hazır; GitHub gizli değişkenleri tanımlanınca çalışır |

Doğrulama sayfası Şekil 6.19'da verilmiştir.
