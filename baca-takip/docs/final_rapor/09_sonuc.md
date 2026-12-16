# 9. Sonuç ve Değerlendirme

```degisiklik
* Yeni bölümdür: v3.1'de sonuç ve özdeğerlendirme bölümü yoktu. Planlanan çalışmaların gerçekleşen hâli, kalan sınırlılıklar ve dersin özdeğerlendirme tablosu eklenmiştir.
```

## 9.1 Projenin Genel Değerlendirmesi

Proje başındaki amaç değişmemiştir: firmanın baca kontrol süreçleri tek bir ilişkisel veri tabanında toplanmış ve kurallar veri tabanı düzeyinde zorlanmıştır. Gereksinim analizinden sonra eklenenler de bu amaca hizmet etmiştir: Google ile giriş ve yönetici onayı, çevrimdışı çalışma, geçmiş rapor aktarımı ve e-posta hatırlatması.

Veri bütünlüğü uygulamaya bırakılmamıştır. Süreç sırası, rapor kilidi, ikinci göz onayı, tekil adres ve sürüm denetimi gibi kurallar istemci hangi yoldan gelirse gelsin veri tabanında uygulanmaktadır. Final dönemindeki bağımsız denetimde bu kuralların doğrudan SQL ile atlatılabildiği birkaç yol bulunmuş ve kapatılmıştır.

## 9.2 Tam Entegre Tamamlanma ve Alanda Kullanılabilirlik

Uygulama canlı alan adında, canlı veri tabanıyla çalışmaktadır. Google ile giriş ve kullanıcı onayı canlıda denenmiştir. Firmanın günlük işinde kullanılabilmesi için kalan adımlar şunlardır:

* e-posta gönderici doğrulaması ve günlük zamanlamanın açılması,
* şifreli yedek iş akışının sırlarının tanımlanıp ilk yedeğin ve geri yükleme denemesinin yapılması (depodaki iki iş akışı setinden biri seçilmelidir),
* Google onay ekranının yayın moduna alınması,
* firmanın eski raporlarının dönüştürücüyle aktarılması ve gerçek saha örnekleriyle kabul testi.

## 9.3 Kalan Sınırlılıklar ve Gelecek Çalışmalar

* Başarım yalnız tarayıcı içi PostgreSQL'de ölçülmüştür; canlı veri tabanında EXPLAIN ANALYZE ile ölçüm ve gerekirse aranabilir sütun + trigram dizini.
* Türkçe sıralama (collation), Türkiye'nin tüm ilçeleri, aktarım şablonunda cihaz ve hat bilgileri.
* SMS bildirimi, Chrome ve Safari'de uçtan uca test, çok kullanıcılı eşzamanlılık testi.

## 9.4 Özdeğerlendirme

Tablo: Özdeğerlendirme

| Özdeğerlendirme başlığı | % (0–100) |
|---|---|
| 1. Proje başındaki amaç-hedeflerde değişme oranı | 10 |
| 2. Mevcut veri yapısının (tasarım, tablolar vb.) proje isterlerini ve uygulama ihtiyaçlarını karşılama oranı | 95 |
| 3. Karmaşık sorguların tasarımı ve tam entegre uygulamaya alınma oranı | 95 |
| 4. Saklı yordam, hata ayıklama ve tetikleyicilerin tam entegre uygulamaya alınma oranı | 95 |
| 5. Arayüzlerin tamamlanması ve tam entegre uygulamaya alınma oranı | 90 |
| 6. Diğer entegrasyonların (sosyal medya, e-posta/GSM, export/import) tam entegre uygulamaya alınma oranı | 80 |
| 7. Projenin tam entegre tamamlanma oranı | 90 |
| 8. Uygulamanın alanda kullanılabilirlik oranı | 80 |
| 9. Sunumun genel akışı, teknik içerik aktarımı, ekip içi denge ve zaman kullanımı | 90 |
| 10. Proje raporunun proje çalışmalarını yansıtma oranı | 95 |

Gerekçeler: Altıncı maddede Google girişi canlıda çalışmakta, dışa ve içe aktarım tamamlanmıştır. Ancak e-posta gönderimi canlıda denenmemiştir ve SMS entegrasyonu yoktur. Sekizinci maddede uygulama sahada çevrimdışı da çalışabilecek durumdadır; firma ile gerçek örneklerle kabul testi henüz yapılmamıştır. Dokuzuncu madde sunumdan önce verilen bir tahmindir.
