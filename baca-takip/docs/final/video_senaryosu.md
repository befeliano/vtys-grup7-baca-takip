# Final Tanıtım Videosu · Senaryo (≤ 20 MB)

Grup 7 · Baca Takip ve Kontrol Sistemi · Teslim adı: `grp_A_7_SunumVideoFinal.mp4` · Teslim 26.12.2026 23.00

Video, `grp_A_7_sunumFinal.pptx` slaytlarını izler; metinler slaytların konuşma notlarıyla aynıdır, aynı akış
28 Aralık'taki sunumda da kullanılır. Toplam **8:00** (MUSTAFA 1:30 · EREN 2:00 · BURAK 2:30 · KIVANÇ 1:50 · HEP BİRLİKTE 0:10). Sınır 10:00.

## Çekim öncesi

- Muayene mühendisi, onay mühendisi ve yönetici hesapları ayrı tarayıcı profillerinde açık olsun.
- Canlıda sorun çıkarsa demo modu: https://adilmuayeneyonetim.com/?demo=selim.aydin (yönetici), `mehmet.yilmaz`
  (muayene), `ayse.demir` (onay), `can.kaya` (büro). Bu durumda demo modunda olduğunuzu söyleyin.
- Kayıt 1280×720; kulaklık mikrofonu. Her sahneyi ayrı dosyaya kaydedip birleştirin.
- E-posta adresi, anahtar, Supabase ayar sayfası ve gerçek müşteri belgesi görünmesin.
- Denenmemiş özelliği "çalışıyor" diye anlatmayın: yedek iş akışı ve Word aktarımı canlıda denenmedi.

## Sahneler

### Sahne 1 · 0:00–0:20 · MUSTAFA

- **Ekranda:** 1. slayt. Slayt tam ekran; konuşanın kamerası köşede küçük olabilir.
- **Metin:** "Merhaba, biz Grup 7. Adil Muayene firması için baca kontrol süreçlerini tek bir veri tabanında toplayan Baca Takip ve Kontrol Sistemini geliştirdik. Uygulama şu an adilmuayeneyonetim.com adresinde canlı. Sırasıyla ben amaç ve süreci, Eren veri tabanını, Burak arayüzü ve canlı demoyu, Kıvanç entegrasyonları ve özdeğerlendirmeyi anlatacak."

### Sahne 2 · 0:20–0:50 · MUSTAFA

- **Ekranda:** 2. slayt.
- **Metin:** "Firma iki iş yapıyor: mevcut bacaların periyodik kontrolü ve yeni bacaların proje, montaj, sızdırmazlık süreci. Önceden her şey Word ve Excel ile yürüyordu: aynı adres her raporda farklı yazıldığı için bir bacanın geçmişi bulunamıyordu, periyodik vadeler elle izleniyordu, rapor numaraları elle veriliyordu. Hedefimiz kuralları uygulamaya değil doğrudan veri tabanına emanet eden, rol tabanlı ve sahada internetsiz de çalışan bir sistem kurmaktı."

### Sahne 3 · 0:50–1:30 · MUSTAFA

- **Ekranda:** 3. slayt.
- **Metin:** "Projeyi dört ana raporla ilerlettik. Ekimde v1 ile gereksinim analizi, Kasım başında v2 ile ilk sunum, Aralık başında v3.1 ile veri tabanı tasarımı ve çalışan uygulama, şimdi de final v4 ile canlı yayın. Gereksinimler 58 fonksiyoneldan 72ye, veri tabanı gereksinimleri 114e çıktı. Bugün 205 gereksinimin 191i karşılanıyor; kalan 14ü kısmen karşılanıyor ya da canlıda henüz denenmedi."

### Sahne 4 · 1:30–2:10 · EREN

- **Ekranda:** 4. slayt.
- **Metin:** "Şemamız Supabase üzerinde PostgreSQL 17. Merkezde bina, baca, kontrol ve rapor var; yeni baca için proje, montaj, sızdırmazlık zinciri onceki_kontrol_id ile bağlanıyor. 45 yabancı anahtar, 61 CHECK, 99 dizin, 64 satır düzeyi güvenlik politikası var. Kullanıcı rollerinin hiçbirinde silme yetkisi yok; onaylı kayıt değişmiyor, revizyon açılıyor. Birinci sunumdaki 29 tablodan 32ye çıktık; son eklenen hata_kaydi, reddedilen denemeleri tutuyor."

### Sahne 5 · 2:10–2:50 · EREN

- **Ekranda:** 5. slayt. Slayttan sonra canlı sitede İstatistikler ekranı 5–10 sn gösterilebilir.
- **Metin:** "Üç karmaşık sorguyu örnek veriyorum. fn_benzer_bina_bul: yeni bina eklerken adresi normalize edip pg_trgm benzerliğiyle aynı binanın farklı yazımlarını bulur; kapı numarası farklıysa benzerliği 0,84te keser, No 5 ile No 15 aynı bina sayılmaz. fn_istatistik: CTEler, filtreli toplamalar ve rank pencere fonksiyonuyla istatistik ekranının tablolarını tek JSON olarak döndürür. fn_olasi_mukerrer: tabloyu kendisiyle birleştirip benzer adresli bina çiftlerini ve aynı telefonlu müşterileri listeler. Hepsi satır düzeyi güvenlik altında, kullanıcının rolüne göre çalışıyor."

### Sahne 6 · 2:50–3:30 · EREN

- **Ekranda:** 6. slayt. Slayttan sonra canlı sitede Veri tabanı nesneleri → sp_raporu_onayla satırına tıklanıp kodu gösterilebilir (yönetici hesabı).
- **Metin:** "Bir kontrolün hayatı boyunca hangi nesnelerin çalıştığını gösteriyorum. Kontrol açılırken tg_kontrol_denetim süreç sırasını denetler; yeni bacaya periyodik kontrol açmaya çalışırsanız VT001 hatası gelir ve arayüz bunu Türkçe gösterir, sağdaki ekran bu. Kaydederken sp_kontrol_kaydet sürüm denetimi yapar ve ayrıntı değişikliklerini günlüğe yazar. sp_rapor_olustur rapor numarasını üretir, sp_raporu_onayla ikinci mühendisi zorunlu kılar, onaydan sonra kilit tetikleyicisi raporu değiştirilemez yapar. Bütün nesneleri uygulamadaki Veri tabanı nesneleri ekranında kodlarıyla gösterebiliyoruz."

### Sahne 7 · 3:30–4:10 · BURAK

- **Ekranda:** 7. slayt.
- **Metin:** "Arayüz çerçevesiz JavaScript ile yazılmış bir PWA; telefon ve masaüstünde çalışıyor. Dört rol var: yönetici, muayene mühendisi, onay mühendisi ve büro; menü role göre değişiyor. Muayene mühendisi 20 maddelik kontrol listesini U, U.D., N.U. olarak doldurur, çekiş hesabını girer, sistem sonucu kendisi hesaplar. Onay mühendisi raporu onaylayınca QR kodlu A4 rapor oluşur."

### Sahne 8 · 4:10–4:40 · BURAK

- **Ekranda:** 8. slayt. Slayt yeterli; istenirse tarayıcıda ağ kapatılıp Kaydet’e basılan 5 sn’lik kayıt eklenir.
- **Metin:** "Bodrumda, çatıda internet olmayabiliyor. Bağlantı kopunca üstte uyarı şeridi çıkıyor, kayıt cihazda IndexedDB içinde taslak olarak saklanıyor; bağlantı gelince sp_taslak_esitle ile sunucuya yazılıyor. Aynı kaydı başkası değiştirdiyse çakışma olarak gösteriliyor, veri kaybolmuyor. Final döneminde aynı kontrolde ikinci çevrimdışı düzenlemenin kaybolduğu bir hatayı bulup düzelttik ve testini ekledik."

### Sahne 9 · 4:40–6:00 · BURAK

- **Ekranda:** 9. slayt. Uygulama kaydı (tek çekim olması gerekmez, sahneler ayrı kaydedilip birleştirilir). E-posta adresleri görünmemeli.
- **Metin:** "Ekranı uygulamaya geçiriyorum. 1) Google ile giriş; ilk kez giren kullanıcı onay bekler, yönetici Kullanıcılar ekranından onaylar. 2) Yeni bina eklerken Emek Mahallesi Lale Sokağı 14 yazınca sistem Lale Sk. No:14 kaydını benzer bina olarak gösteriyor. 3) Kontrol listesini dolduruyorum, Boş olanları U yap, kaydet; rapor oluştur, onay mühendisiyle onayla. Aynı kişi onaylamaya çalışırsa hata verir. 4) Raporun QR kodu herkese açık doğrulama sayfasını açıyor. Yedek plan: ?demo=selim.aydin ile giriş gerektirmeyen demo modu."

### Sahne 10 · 6:00–6:40 · KIVANÇ

- **Ekranda:** 10. slayt. Slayt; istenirse Excel dışa aktarma ve rapordan JSON indirme 5’er sn.
- **Metin:** "Google ile giriş Supabase Auth üzerinden çalışıyor; parola saklamıyoruz, ilk girişte kullanıcı onay bekliyor. Vadesi yaklaşan bacalar için e-posta hatırlatması Edge Function ve Brevo ile canlıda gönderiliyor. Bütün listeler Excel ve CSV olarak, raporlar JSON ve XML olarak dışa aktarılıyor. Firmanın eski raporları Excel, CSV ve doğrudan Word dosyası olarak içe aktarılıyor. SMS entegrasyonunu uygulama tesliminden sonraki sürüme bıraktık."

### Sahne 11 · 6:40–7:10 · KIVANÇ

- **Ekranda:** 11. slayt.
- **Metin:** "Uygulama dosyaları Hostinger üzerinde adilmuayeneyonetim.com alan adında; veri tabanı, kimlik doğrulama, dosya deposu ve e-posta fonksiyonu Supabase üzerinde. Kurulum tek bir SQL dosyasıyla, sonraki değişiklikler güncelleme yamalarıyla yapılıyor. Kod GitHubda; şifreli günlük yedek ve aylık geri yükleme iş akışları hazır, henüz çalıştırılmadı."

### Sahne 12 · 7:10–7:50 · KIVANÇ

- **Ekranda:** 12. slayt.
- **Metin:** "Her başlığın yüzdesini kendi slaytında gösterdik; burada hepsi bir arada. Birinci madde bir değişme oranı: başlangıç hedeflerimiz yüzde 10 oranında genişledi. Uygulamayı yüzde 95 tam entegre, alanda yüzde 85 kullanılabilir görüyoruz; veri yapısı, sorgular, tetikleyici ve yordamlar uygulamaya bağlı. Başarım ve eşzamanlılık canlıda ölçülmediği için bunlara 100 vermedik. Eksik bıraktığımız tek entegrasyon SMS, onu teslimden sonra ekleyeceğiz. Firmaya teslim öncesi gerçek saha verisiyle kabul testi ve sunum için koyduğumuz test verisi sıfırlama düğmesinin kaldırılması kalıyor. Dinlediğiniz için teşekkürler."

### Sahne 13 · 7:50–8:00 · HEP BİRLİKTE

- **Ekranda:** 13. slayt.
- **Metin:** "Teşekkür ederiz."

---

## 20 MB sınırı için sıkıştırma

Hesap: 20 MB ≈ 160 Mbit. Güvenlik payıyla 19 MB hedeflenir: `toplam_kbps ≈ 19 × 8192 / süre_sn`. 9:20 (560 sn) için
≈ 278 kbps, 10:00 (600 sn) için ≈ 259 kbps. Ses 48 kbps mono AAC olursa video için **≈ 200 kbps** kalır.
Ekran kaydı ve slayt çoğunlukla durağan olduğundan 1280×720, 15 fps ve iki geçişli H.264 bu bit hızında okunaklı
kalır. Kamera penceresi varsa küçük tutun (hareket bit yer).

Önerilen ayarlar: **1280×720, 15 fps, H.264 (libx264, preset slow), 2 geçiş, 200 kbps video, AAC 48 kbps mono,
`+faststart`.**

PowerShell (Windows; ffmpeg PATH'te):

```powershell
ffmpeg -y -i ham.mp4 -vf "scale=1280:720:flags=lanczos,fps=15" -c:v libx264 -preset slow -b:v 200k -pass 1 -an -f mp4 NUL
ffmpeg -i ham.mp4 -vf "scale=1280:720:flags=lanczos,fps=15" -c:v libx264 -preset slow -b:v 200k -pass 2 -c:a aac -b:a 48k -ac 1 -movflags +faststart grp_A_7_SunumVideoFinal.mp4
```

Git Bash'te birinci satırdaki `NUL` yerine `/dev/null` yazın. İki geçiş `ffmpeg2pass-0.log*` dosyaları bırakır,
sonra silin.

Kontrol:

```powershell
ffprobe -v error -show_entries format=duration,size -of default=nw=1 grp_A_7_SunumVideoFinal.mp4
```

`size` 20 971 520 baytı (20 MB) geçiyorsa `-b:v` değerini 170k'ya indirip yeniden sıkıştırın. Okunaklılık
düşerse önce fps 12'ye inin, çözünürlüğü düşürmeyin: kod ve tablo yazıları 720p'nin altında okunmaz.
Alternatif (tek geçiş, boyut daha az kesin): `-c:v libx264 -preset slow -crf 30 -maxrate 260k -bufsize 520k`.

Yükleme öncesi: dosyanın sesi ve görüntüsü baştan sona izlenir. Sürenin ≤ 10:00, boyutun ≤ 20 MB, adın tam olarak
`grp_A_7_SunumVideoFinal.mp4` olduğu kontrol edilir. Ekranda e-posta adresi, anahtar veya gerçek müşteri belgesi
görünmediğinden emin olunur.
