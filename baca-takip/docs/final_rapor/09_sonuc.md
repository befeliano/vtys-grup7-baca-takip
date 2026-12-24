# 9. Sonuç ve Değerlendirme

```degisiklik
* Yeni bölümdür: v3.1'de sonuç ve özdeğerlendirme bölümü yoktu. Planlanan çalışmaların gerçekleşen hâli, kalan sınırlılıklar ve dersin özdeğerlendirme tablosu eklenmiştir.
```

## 9.1 Projenin Genel Değerlendirmesi

Proje başındaki amaç değişmemiştir: firmanın baca kontrol süreçleri tek bir ilişkisel veri tabanında toplanmış ve kurallar veri tabanı düzeyinde zorlanmıştır. Gereksinim analizinden sonra eklenenler de bu amaca hizmet etmiştir: Google ile giriş ve yönetici onayı, çevrimdışı çalışma, geçmiş rapor aktarımı ve e-posta hatırlatması.

Veri bütünlüğü uygulamaya bırakılmamıştır. Süreç sırası, rapor kilidi, ikinci göz onayı, tekil adres ve sürüm denetimi gibi kurallar istemci hangi yoldan gelirse gelsin veri tabanında uygulanmaktadır. Final dönemindeki bağımsız denetimde bu kuralların doğrudan SQL ile atlatılabildiği birkaç yol bulunmuş ve kapatılmıştır.

## 9.2 Tam Entegre Tamamlanma ve Alanda Kullanılabilirlik

Uygulama canlı alan adında, canlı veri tabanıyla çalışmaktadır. Google ile giriş ve kullanıcı onayı, e-posta gönderimi ve günlük zamanlanmış görev, Storage'a dosya yükleme canlıda denenmiştir. Firma eski raporlarını Excel, CSV veya Word (.docx) olarak doğrudan aktarım ekranından yükleyebilir. Firmanın günlük işinde kullanılabilmesi için kalan adımlar şunlardır:

* sınıf sunumu için yüklenen test verisinin silinmesi ve test verisi/sıfırlama araçlarının kaldırılması (`teslim_oncesi_sifirlamayi_kaldir.sql`),
* şifreli yedek iş akışının gizli değişkenlerinin tanımlanıp ilk yedeğin ve geri yükleme denemesinin yapılması,
* firmanın gerçek eski raporlarından birkaçıyla aktarımın denenmesi, ardından toplu aktarım,
* gerçek saha örnekleriyle firma kabul testi.

## 9.3 Kalan Sınırlılıklar ve Gelecek Çalışmalar

* Başarım yalnız tarayıcı içi PostgreSQL'de ölçülmüştür; canlı veri tabanında EXPLAIN ANALYZE ile ölçüm yapılacaktır.
* Çok kullanıcılı eşzamanlılık testi ve Safari'de uçtan uca test yapılmamıştır.
* SMS bildirimi uygulamanın tesliminden sonra eklenecektir.
* İlçe listesi Eskişehir, Ankara, Afyonkarahisar, Bilecik ve Kütahya'yı kapsar; diğer illerin ilçeleri Tanımlar ekranından eklenir.
* Word aktarımında eski .doc biçimi desteklenmez; MYK personeli, direnç unsurları ve test cihazı bilgileri yalnız ham veride saklanır.

## 9.4 Özdeğerlendirme

Tablo: Özdeğerlendirme

| Özdeğerlendirme başlığı | % (0–100) |
|---|---|
| 1. Proje başındaki amaç-hedeflerde değişme oranı | 10 |
| 2. Mevcut veri yapısının (tasarım, tablolar vb.) proje isterlerini ve uygulama ihtiyaçlarını karşılama oranı | 98 |
| 3. Karmaşık sorguların tasarımı ve tam entegre uygulamaya alınma oranı | 95 |
| 4. Saklı yordam, hata ayıklama ve tetikleyicilerin tam entegre uygulamaya alınma oranı | 98 |
| 5. Arayüzlerin tamamlanması ve tam entegre uygulamaya alınma oranı | 95 |
| 6. Diğer entegrasyonların (sosyal medya, e-posta/GSM, export/import) tam entegre uygulamaya alınma oranı | 90 |
| 7. Projenin tam entegre tamamlanma oranı | 95 |
| 8. Uygulamanın alanda kullanılabilirlik oranı | 85 |
| 9. Sunumun genel akışı, teknik içerik aktarımı, ekip içi denge ve zaman kullanımı | 90 |
| 10. Proje raporunun proje çalışmalarını yansıtma oranı | 98 |

Gerekçeler:

* **1. madde** bir değişme oranıdır; düşük olması hedeflerin korunduğunu gösterir. %10'luk değişim çevrimdışı çalışma, Google ile giriş ve aktarım gibi sonradan eklenen isterlerden kaynaklanır.
* **2. madde:** Gereksinimlerin istediği veriler tablolarda karşılanmıştır; eksik kalan, beş il dışındaki illerin ilçe listesidir.
* **3. madde:** Sorgular arayüz ekranlarına bağlanmıştır; büyük veriyle başarım canlıda ölçülmemiştir.
* **4. madde:** Yordam, tetikleyici ve hata yönetimi uygulamaya bağlıdır ve testlidir; çok kullanıcılı eşzamanlılık denenmemiştir.
* **5. madde:** 23 ekran canlıdadır; Safari'de denenmemiştir.
* **6. madde:** Google girişi, e-posta ve içe/dışa aktarım tamamdır; SMS yoktur.
* **7. madde:** Yedekleme iş akışı hazırdır ancak çalıştırılmamıştır; SMS teslimden sonraya kalmıştır.
* **8. madde:** Uygulama canlıda ve çevrimdışı kullanılabilir; firma ile gerçek örneklerle kabul testi henüz yapılmamıştır.
* **9. madde** sunumdan önce verilen bir tahmindir.
* **10. madde:** Rapor ve diyagramlar final şemayı yansıtır; canlı başarım ölçümü ve firma kabul testi yapılmadığı için sonuçları raporda yoktur.
