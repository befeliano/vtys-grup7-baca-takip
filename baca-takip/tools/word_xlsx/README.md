# Word Raporlarını Aktarım Şablonuna Dönüştürme

> **Not (17.12.2026):** Aynı ayrıştırma mantığı artık uygulamanın içinde de var. **Geçmiş rapor aktarımı** ekranında
> dosya seçicide bir ya da birden çok `.docx` seçilebilir; raporlar tarayıcıda okunur (`web/js/lib/word-oku.js`) ve bu
> aracın ürettiği satırlarla aynı sütunlarla önizleme/aktarım akışına girer. Bu araç toplu ön inceleme (Uyarı Özeti) ve
> Excel çıktısı için kullanılmaya devam edebilir. İki ayrıştırıcının aynı sonucu verdiği
> `supabase/tests/aktarim_word_docx.test.mjs` ile denetlenir (`json_cikti.py` bu araçla JSON üretir).

Firmanın Word (.docx) ile hazırladığı geçmiş baca raporlarını okuyup Baca Takip
sisteminin geçmiş rapor aktarımına uygun tek bir Excel dosyasına dönüştürür
(Gereksinim Analizi Raporu v3.1, FR-49 – FR-52, VG-93).

Desteklenen rapor türleri: Proje (RPR001), Montaj (RPR002), Periyodik (RPR003),
Sızdırmazlık (RPR004).

## Kurulum (bir kez)

Python 3 gerekir. PowerShell'de bu klasörün içinde:

```powershell
py -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
mkdir girdi, cikti
```

`Activate.ps1` "running scripts is disabled" hatası verirse önce şunu çalıştırın:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

## Kullanım

1. Word raporlarını `girdi` klasörüne koyun (dosya adları önemli değil; tür, raporun içinden okunur).
2. Raporlar Word'de açıksa kapatın.
3. Çalıştırın:

```powershell
.venv\Scripts\Activate.ps1
python donustur.py
```

Farklı klasör ve çıktı adı için:

```powershell
python donustur.py <girdi_klasoru> <cikti_dosyasi.xlsx>
```

## Çıktı: `cikti/aktarim.xlsx`

| Sayfa | İçerik |
|---|---|
| Veri | Her rapor bir satır. Önce aktarım şablonu sütunları, sonra türe özel alanlar. |
| Uyarı Özeti | Uyarılar türlerine göre gruplanmış, en sık olan üstte. |
| Uyarılar | Elle kontrol edilmesi gereken her durum, hangi rapordan geldiğiyle. |
| Hatalar | Açılamayan dosyalar. |

Script tahmin yapmaz: anlayamadığı değerleri boş bırakır, Word'deki hâlini
`_ham` ile biten sütunda saklar ve uyarı verir. Aktarımdan önce **Uyarı Özeti**
sayfasını kontrol edin.

## Dosyalar

| Dosya | Görevi |
|---|---|
| `donustur.py` | Ana program; diğer dosyaları kullanır. |
| `ortak.py` | Dört raporda ortak bilgiler: üst/alt bilgi, müşteri, standartlar, sonuç, sayı ayrıştırma. |
| `cihaz_hat.py` | Proje, montaj ve periyodikte ortak yapı, cihaz ve hat bilgileri. |
| `tip_montaj_periyodik.py` | MYK personeli, 20 maddelik kontrol listesi (M01–M20). |
| `tip_proje.py` | Baca çekişi ve proje uygunluk maddeleri. |
| `tip_sizdirmazlik.py` | Test cihazı, kaçak değerleri, ölçümden hesaplanan sonuç. |
| `json_cikti.py` | `donustur.rapor_oku` çıktısını JSON yazar (tarayıcıdaki ayrıştırıcıyla karşılaştırma için; openpyxl gerekmez). |

Her tip dosyası tek başına da çalıştırılabilir (hata ayıklama için):

```powershell
python tip_sizdirmazlik.py "girdi\rapor.docx"
```

## Bilinen açık konular

- Çok parçalı dikey hat (`17 m (1) - 1 m (2)`) sayıya çevrilmez, ham hâli saklanır.
- `90.000 kcal/h` gibi değerlerde nokta binlik ayracı kabul edilir (uyarıyla).
- Sızdırmazlık raporlarında test cihazının kalibrasyon tarihi yoktur; sistemde ayrıca girilmelidir.
- `T.N:` ile başlayan değer tesisat numarası olarak alınır; firmayla doğrulanacak.
- ~~Çıktı sütun adları, sistemin aktarım ekranındaki eşleme listesiyle karşılaştırılmalıdır.~~ Yapıldı, aşağıya bakın.

## Sistemle entegrasyon (aktarım ekranı)

`cikti/aktarim.xlsx` dosyası **Geçmiş rapor aktarımı** ekranına olduğu gibi yüklenir; ilk sayfa (Veri) okunur.
Bu klasördeki kodun mantığı değiştirilmedi; uyum, sistem tarafında (`web/js/lib/xlsx-io.js`, `web/js/lib/adres.js`,
`sp_arsiv_satiri_aktar`) sağlandı.

| Veri sütunu | Sistem alanı |
|---|---|
| Rapor No | eski rapor no (`B-PE-202500101` gibi sistem biçimindeyse aynen korunur, sayaç devam eder) |
| Rapor Tipi | rapor türü (Proje / Montaj / Periyodik / Sızdırmazlık) |
| Rapor Tarihi | rapor tarihi |
| Muayene Tarihi | kontrolün muayene tarihi (rapor tarihi boşsa rapor tarihi olarak da kullanılır) |
| Müşteri Adı / Müşteri Telefon / Müşteri E-posta | müşteri adı / telefon / e-posta |
| Tesisat No | tesisat no |
| İl, İlçe | il, ilçe |
| Adres | mahalle, cadde/sokak, dış kapı no, iç kapı no, bina adı (ayrıştırılır; sondaki `İLÇE/İL` il/ilçe sütunları boşsa kullanılır) |
| Sonuç | UYGUN / UYGUN DEĞİL |
| sonuc_metni | sonuç açıklaması |
| yakma_tertibati, baca_konumu | bacanın yakma tertibatı ve konumu |
| Muayeneyi Yapan, Onaylayan, Standartlar, notlar, M01–M20 | arşiv raporunun veri görüntüsünde saklanır |
| cihaz_marka, cihaz_model, yakit_turu, isil_guc(_ham), isil_guc_birim, atik_gaz_sicakligi(_ham), cikis_capi(_ham), cihaz_sayisi, brulor_tipi, seri_no | bacanın yakıcı cihazı (bacada aktif cihaz yoksa; 0013, VG-93) |
| yatay_/dikey_ cap, etkili_yukseklik, toplam_uzunluk (`_ham`), model, bolum_sayisi, uretici, sistem_tanimi | yatay/dikey baca hattı (o tipte aktif hat yoksa) |
| rakim(_ham) | binanın rakımı (boşsa) |
| imalatci_firma, montajci_firma | bacanın imalatçı/montajcı firması (unvanla eşlenir, yoksa firma açılır; bacada boşsa) |

Birimli sütunlarda `_ham` (özgün metin, ör. `24 kW`, `0,5 m`) tercih edilir; birim oradan çevrilir (çap mm, uzunluk/rakım m).
Bu bilgilerdeki eksik ya da hatalı değer satırı düşürmez: o parça atlanır, nedeni satırın "Not:" alanına yazılır.
Diğer sütunlar (MYK, direnç unsurları, şaft ölçüleri, sızdırmazlık test cihazı…) aktarımda atlanır; Excel'de kalır.

Adres ayrıştırma kuralları: `MH./MAH./MAHALLESİ` öncesi mahalle; `SK./SOK./SOKAK`, `CAD./CD./CADDE`, `BLV./BULVAR`, `ÇIKMAZI`
ile biten kısım cadde/sokak; `NO:35` ve `DIŞ KAPI NO:35` dış kapı, `NO:35/4` dış kapı + iç kapı; `D:4`, `DAİRE 4`,
`İÇ KAPI NO:4` iç kapı; `APT./SİTESİ/BLOK` bina adı (hemen ardından `SK./CAD.` geliyorsa sokak adının parçası: `GÜLLÜK SİTE SK.`);
sondaki `İLÇE/İL` ya da `İLÇE - İL` ilçe/il. Mahalle bulunamazsa ya da adreste birden fazla `NO:` varsa satır aktarılmaz, "hatalı" olarak nedeniyle kaydedilir
(hangi numaranın kapı numarası olduğu elle belirlenmeli).

M01–M20, sistemdeki kontrol listesinin sıra numaralarıyla (1–20) aynıdır: 19 "Baca montaj uygunluk kontrolü" maddesi + 20. madde
sızdırmazlık testi. (Not: örnek periyodik raporun dosya adı "RPR002" ile başlasa da üst bilgideki şablon kodu RPR003'tür;
tür, rapor no önekinden (`B-PE-`) doğru belirlenir.)

Yalıtılmış Python (`python -I`) ile çalıştırırken betik klasörü `sys.path`'e eklenmez; bu durumda modüller bulunamaz.
Normal kullanımda (`python donustur.py`) sorun yoktur.
