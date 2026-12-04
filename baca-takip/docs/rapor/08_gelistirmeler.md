# 8. Geliştirmeler

Bu bölümde v3.0 raporunda tasarlanan sistemin nasıl geliştirildiği verilmektedir. Önce geliştirilen nesnelerin özeti ve kullanıcı arayüzü ekranları, ardından tablolar ve kısıtlar, dizinler, tetikleyiciler, saklı yordamlar, görünümler ve örnek sorgular, son olarak satır düzeyi güvenlik ve otomatik testler açıklanmıştır.

## 8.1 Geliştirme Özeti

v3.0 raporunda tasarlanan sistem demo ortamında (tarayıcı içi PostgreSQL) çalışır hâle getirilmiştir. Veri tabanı Supabase üzerinde çalışacak PostgreSQL 17 migrasyon dosyaları olarak, arayüz ise tarayıcıda çalışan bir PWA olarak geliştirilmiştir. Hesap gerektirmeyen **demo modunda** aynı SQL dosyaları tarayıcı içindeki PostgreSQL motoru (PGlite) üzerinde çalışır. Bu sayede sistem, sunucu kurulmadan sunumda ve testlerde gösterilebilir.

Tablo: Geliştirme Özeti

| Katman | Geliştirilen | Ölçü |
|---|---|---|
| Veri tabanı yapısı | Tablolar, ENUM tipleri, CHECK / UNIQUE / FK kısıtları, hesaplanan sütunlar | 31 tablo, 305 sütun, 32 ENUM, 44 yabancı anahtar |
| Performans | B-tree, kısmi benzersiz ve trigram (GIN) dizinleri | 95 dizin |
| İş kuralları | Tetikleyiciler ve tetikleyici fonksiyonları | 53 tetikleyici, 20 tetikleyici fonksiyonu |
| İş akışı ve sorgular | Saklı yordamlar ve sorgu fonksiyonları | 45 fonksiyon / yordam |
| Raporlama | Liste ve dışa aktarım görünümleri | 7 görünüm |
| Güvenlik | Satır düzeyi güvenlik politikaları, rol yetkileri | 63 politika, DELETE yetkisi yok |
| Arayüz | Ekranlar, çevrimdışı kuyruk, XLSX/CSV ve JSON/XML, QR'lı rapor, istatistik | 22 ekran |
| Doğrulama | Otomatik testler | 49 test (24 iş kuralı, 20 aktarım birim testi, 5 Word aktarım testi), 28 adımlık tarayıcı senaryosu (hepsi geçiyor) |

## 8.2 Kullanıcı Arayüzü

Arayüz tek sayfalık bir web uygulamasıdır. Sol menü kullanıcının rolüne göre oluşur; yetkisi olmayan ekran menüde görünmez. Adres çubuğundan açılmaya çalışılırsa "yetkiniz yok" mesajı gösterilir. Asıl engel yine veri tabanındaki RLS kurallarıdır. Ekranlar telefon genişliğinde tek sütuna iner.

Tablo: Ekranlar

| Ekran | Açıklama | Roller |
|---|---|---|
| Giriş | Google ile giriş; demo modunda örnek kullanıcı seçimi | Herkes |
| Onay bekleniyor | Onaylanmamış, reddedilmiş veya pasif hesap için bilgi ekranı | Onaysız |
| Panel | Açık kontroller, onay bekleyen raporlar, yaklaşan ve geciken vadeler | Tümü |
| Periyodik takvim | Vadesi yaklaşan/geçen bacalar, hatırlatma kuyruğu | Tümü |
| İstatistikler | Aylara, personele, montajcı firmaya ve talep kaynağına göre özet; en sık uygunsuz maddeler; Excel | Tümü |
| Müşteri ve bina | Arama, ekleme; benzer adres uyarısı | Tümü |
| Bina ayrıntısı | Bacalar, rapor geçmişi zaman çizgisi; birleştirme | Tümü |
| Bacalar / Baca ayrıntısı | Cihaz, hat, direnç unsurları (pasife alma dahil); sıradaki süreç adımı | Tümü |
| Kontroller / Yeni kontrol | Liste (dönem filtresiyle); baca → tür → müşteri → talep sihirbazı | Tümü / Muayene mühendisi, Onay mühendisi |
| Kontrol formu | Genel, çekiş hesabı, kontrol listesi, sızdırmazlık, standart/not, ek dosya, özet | Muayene mühendisi, Onay mühendisi (diğerleri okur) |
| Rapor önizleme | A4 rapor, QR, onay, revizyon, yazdır/PDF, JSON/XML indirme; arşiv raporunun özeti | Tümü |
| Raporlar ve arşiv | Arama (adres, müşteri, no, tesisat, personel, firma), dönem ve talep kaynağı filtresi, Excel/CSV; Esgaz dönemsel listesi | Tümü |
| Geçmiş rapor aktarımı | XLSX/CSV yükleme, sütun eşleme, önizleme, elle eşleştirme | Büro personeli (yönetici izler) |
| Firma ve personel | MYK belgeleri, onay yetkisi | Ekleme: Yönetici, Büro personeli; güncelleme: Yönetici |
| Kullanıcılar | Onay, ret, rol değişikliği, pasife alma | Yönetici |
| Tanımlar | Standartlar, kontrol maddeleri, not şablonları, kısaltmalar, ilçeler, parametreler | Yönetici |
| İşlem günlüğü | Kim, ne zaman, hangi alanı değiştirdi | Yönetici |
| E-posta kayıtları | Hatırlatma kuyruğu ve gönderim durumu | Yönetici, Büro personeli |
| Çevrimdışı taslaklar | Gönderilmeyi bekleyen veya çakışan kayıtlar | Muayene mühendisi, Onay mühendisi |
| Rapor doğrulama | Oturumsuz; QR kodundan açılır | Herkes |

> Şekil 8.1 Giriş ekranı (ekran_giris.png)
> Şekil 8.2 Onay bekleyen kullanıcının gördüğü ekran (ekran_bekliyor.png)
> Şekil 8.3 Ana panel (ekran_panel.png)
> Şekil 8.4 Yeni bina eklerken benzer adres uyarısı (ekran_benzer_bina.png)
> Şekil 8.5 Baca ayrıntısı: süreç adımı, cihazlar, hatlar, kontrol geçmişi (ekran_baca.png)
> Şekil 8.6 Kontrol listesi (20 madde; U / U.D. / NU); uygun değil maddesinde açıklama zorunlu (ekran_kontrol_listesi.png)
> Şekil 8.7 Çekiş hesabı sekmesi ve canlı denetim sonucu (ekran_cekis_hesabi.png)
> Şekil 8.8 Kontrol özeti ve rapora hazırlık denetimi (ekran_kontrol_ozet.png)
> Şekil 8.9 Taslak raporun onay mühendisi tarafından görünümü (ekran_rapor_taslak.png)
> Şekil 8.10 Onaylanmış rapor (A4, QR kodlu) (ekran_rapor_onayli.png)
> Şekil 8.11 Kullanıcı onayları (ekran_kullanicilar.png)
> Şekil 8.12 Geçmiş rapor aktarımı: sütun eşleme ve önizleme (ekran_aktarim.png)
> Şekil 8.13 Rapor arşivi ve dışa aktarım (ekran_arsiv.png)
> Şekil 8.14 Periyodik takvim (ekran_hatirlatma.png)
> Şekil 8.15 İşlem günlüğü (ekran_gunluk.png)
> Şekil 8.16 Herkese açık rapor doğrulama (ekran_dogrulama.png)
> Şekil 8.17 Telefon görünümü (ekran_mobil_liste.png)
> Şekil 8.18 İstatistikler (ekran_istatistik.png)
> Şekil 8.19 Arşivden aktarılan raporun görünümü (ekran_rapor_arsiv.png)

## 8.3 Tablolar ve Kısıtlar

Tablolar `0002_tablolar.sql` dosyasındadır. Kapalı değer kümeleri (rapor tipi, kontrol türü, madde sonucu U / U.D. / NU vb.) `ENUM` tipiyle tanımlanmıştır; böylece geçersiz bir değer veri tabanına giremez. Elle girilmemesi gereken değerler **hesaplanan sütun** olarak tanımlanmıştır:

```sql
isil_guc_kcal_h numeric(12,2) generated always as (
  case when isil_guc_birim = 'KW' then round(isil_guc_deger * 859.845, 2) else isil_guc_deger end
) stored,

-- sızdırmazlık sonucu ölçümden türer, elle yazılamaz
sonuc varchar(10) generated always as (
  case when olculen_kacak <= izin_verilen_kacak then 'SAGLADI' else 'SAGLAMADI' end
) stored,
```

Satır düzeyindeki iş kuralları CHECK kısıtlarıyla yazılmıştır. Kısıtların çoğu `0002_tablolar.sql` dosyasındadır; çekiş yük değerlerine ilişkin `ck_yuk_basinc` gibi sonradan eklenen kısıtlar `0003_dizinler.sql` dosyasında `ALTER TABLE … ADD CONSTRAINT` ile tanımlanmıştır. Örnekler:

```sql
constraint ck_kontrol_talep_firma  check (talep_kaynagi = 'SAHSI' or talep_eden_firma_id is not null),
constraint ck_kontrol_farkli_kisi  check (onaylayan_personel_id is null or onaylayan_personel_id <> yapan_personel_id),
constraint ck_madde_aciklama       check (sonuc <> 'UD' or aciklama is not null),
constraint ck_hat_uzunluk          check (toplam_uzunluk >= etkili_yukseklik),
constraint ck_rapor_no_onek        check ((rapor_tipi = 'RPR001' and rapor_no like 'B-PR-%') or ...),
constraint ck_yuk_basinc           check (basinc_uygun = (basinc_sarti >= 0)),
-- aynı baca, alıcı ve vade için tek e-posta (PostgreSQL 15+)
constraint uq_eposta_vade unique nulls not distinct (baca_id, personel_id, planlanan_vade)
```

## 8.4 Dizinleme

Dizinler `0003_dizinler.sql` dosyasında, her birinin hızlandırdığı sorguyla birlikte tanımlanmıştır. PostgreSQL birincil anahtar ve UNIQUE için dizini kendisi kurar, yabancı anahtarlar için kurmaz; bu yüzden yabancı anahtar sütunları ayrıca dizinlenmiştir. Toplam 95 dizinin 31'i birincil anahtar, 23'ü tekillik (UNIQUE) kısıtı dizinidir; kalan 41 dizin `0003_dizinler.sql` dosyasında açıkça tanımlanmıştır.

Tablo: Dizin Stratejisi

| Dizin türü | Örnek | Hızlandırdığı iş |
|---|---|---|
| Trigram GIN | `ix_bina_adres_trgm on bina using gin (adres_normalize gin_trgm_ops)` | Benzer bina araması, arşivde adres araması |
| Bileşik B-tree | `ix_kontrol_baca_tarih on kontrol (baca_id, muayene_tarihi desc)` | Bir bacanın kontrol geçmişi, son muayene |
| Kısmi B-tree | `ix_kontrol_acik on kontrol (kontrol_turu, muayene_tarihi) where durum = 'ACIK'` | Paneldeki açık işler |
| Kısmi benzersiz (kural) | `ux_rapor_gecerli_no on rapor (rapor_no) where durum = 'ONAYLANDI'` | Aynı numaranın tek geçerli sürümü |
| Kısmi benzersiz (kural) | `ux_kontrol_tek_acik on kontrol (baca_id, kontrol_turu) where durum = 'ACIK'` | Aynı baca ve türde tek açık kontrol |
| Kısmi benzersiz (kural) | `ux_rapor_tek_revizyon on rapor (onceki_rapor_id) where ... durum <> 'GECERSIZ'` | Bir rapora aynı anda tek revizyon |
| İfade dizini | `ux_musteri_ad_tel on musteri (ad_normalize, coalesce(telefon, ''))` | Yinelenen müşteriyi engelleme |
| Yabancı anahtar | `ix_baca_bina`, `ix_cihaz_baca`, `ix_rapor_onceki`, … | JOIN'ler ve silme/güncelleme denetimi |
| Kuyruk | `ix_eposta_durum_vade on eposta_kaydi (durum, planlanan_vade)` | Gönderilecek e-postaların seçimi |

## 8.5 Tetikleyiciler

Tablo: Tetikleyiciler

| Tetikleyici fonksiyonu | Tablolar | Zaman / olay | Görev |
|---|---|---|---|
| `tg_bina_normalize`, `tg_musteri_normalize`, `tg_firma_normalize`, `tg_personel_normalize` | bina, musteri, firma, personel | BEFORE INSERT/UPDATE | Adres ve adların sade biçimini üretir; telefonu `0XXXXXXXXXX` biçimine çevirir |
| `tg_kontrol_denetim` | kontrol | BEFORE INSERT/UPDATE | Süreç sırası ve önceki adımın onaylı + uygun olması; zincir bağını (`onceki_kontrol_id`) otomatik kurma; periyodiğin yalnız mevcut bacada, proje/montajın yalnız yeni bacada açılması (VT001); tarih (VT002); personel ve onay yetkisi (VT006); revizyon tutarlılığı (VT012) |
| `tg_detay_tur_denetim` | cekis_hesabi, kontrol_madde_sonucu, sizdirmazlik_testi | BEFORE INSERT/UPDATE | Ayrıntının kontrol türüne uygunluğu (VT008), kalibrasyon süresi (VT007) |
| `tg_madde_aktif_denetim` | kontrol_madde_sonucu | BEFORE INSERT/UPDATE OF madde_id | Pasife alınmış kontrol maddesine sonuç yazılmasını engeller (FR-38) |
| `tg_baca_denetim` | baca | BEFORE INSERT/UPDATE | MYK seviye ve belge geçerliliği (VT006) |
| `tg_cekis_genel_sonuc` | cekis_yuk_degeri | AFTER INSERT/UPDATE/DELETE | Çekiş hesabının genel sonucunu yük satırlarından yeniden hesaplar |
| `tg_kontrol_kilit`, `tg_rapor_kilit` | kontrol, rapor | BEFORE UPDATE/DELETE | Onaylı raporun kontrolünü ve kendisini kilitler (VT004) |
| `tg_detay_kilit` | 6 ayrıntı tablosu | BEFORE INSERT/UPDATE/DELETE | Onaylı kontrolün ayrıntılarına ekleme, değişiklik ve silmeyi engeller (VT004) |
| `tg_rapor_denetim` | rapor | BEFORE INSERT/UPDATE | Rapor tipi–kontrol türü uyumu (VT005), revizyon numarası (VT012), yalnızca yordamla onay |
| `tg_rapor_onay_sonrasi` | rapor | AFTER INSERT/UPDATE | Sızdırmazlık UYGUN ise bacayı MEVCUT yapar |
| `tg_surum_denetimi` | kontrol, rapor | BEFORE UPDATE | Eşzamanlı düzenlemede eski sürümle yazmayı engeller (VT013) |
| `tg_kullanici_denetim` | kullanici | BEFORE UPDATE | Son aktif yöneticinin pasife alınmasını engeller (VT009) |
| `tg_auth_yeni_kullanici` | auth.users | AFTER INSERT | Google ile ilk girişte kullanıcıyı BEKLIYOR açar |
| `tg_islem_logu` | 16 tablo | AFTER INSERT/UPDATE/DELETE | Eski ve yeni değeri, kullanıcıyı ve zamanı `islem_logu`na yazar |
| `tg_log_degistirilemez` | islem_logu | BEFORE UPDATE/DELETE | Günlüğün değiştirilmesini engeller |
| `tg_guncelleme_zamani` | 11 tablo | BEFORE UPDATE | `guncelleme_zamani` sütununu günceller |

Onaylı kayıt kilidi, kaydın yalnızca izin verilen alanlarının değişip değişmediğini JSONB karşılaştırmasıyla denetler:

```sql
create or replace function tg_rapor_kilit() returns trigger language plpgsql as $$
begin
  if old.durum = 'ONAYLANDI' then
    if new.durum not in ('ONAYLANDI', 'GECERSIZ') then
      raise exception 'Onaylanmış rapor taslağa döndürülemez.' using errcode = 'VT004';
    end if;
    if (to_jsonb(new) - 'durum' - 'imzali_pdf_dosya_id' - 'surum' - 'guncelleme_zamani')
       is distinct from (to_jsonb(old) - 'durum' - 'imzali_pdf_dosya_id' - 'surum' - 'guncelleme_zamani') then
      raise exception 'Onaylanmış raporun içeriği değiştirilemez; revizyon açın.' using errcode = 'VT004';
    end if;
  end if;
  return new;
end $$;
```

## 8.6 Saklı Yordamlar ve Fonksiyonlar

Arayüz, birden çok tabloya dokunan her işlemi tek bir yordam çağrısıyla yapar. Yordamın içindeki tüm adımlar tek işlem (transaction) olarak çalışır: bir adım hata verirse hepsi geri alınır.

Tablo: Saklı Yordamlar ve Fonksiyonlar

| Yordam / fonksiyon | İş |
|---|---|
| `sp_giris()` | Oturumdaki kullanıcının durumunu, rolünü ve personel bilgisini döndürür; son giriş zamanını yazar |
| `sp_kontrol_kaydet(jsonb)` | Kontrolü ve tüm ayrıntılarını (madde sonuçları, çekiş hesabı ve yük satırları, sızdırmazlık, standartlar, notlar) tek çağrıda ekler/günceller; sürüm çakışmasında `CAKISMA` döndürür |
| `sp_taslak_esitle(jsonb, …)` | Çevrimdışı taslağı tekrar güvenli (idempotent) biçimde işler, sonucu `esitleme_kaydi`na yazar |
| `sp_rapor_olustur(bigint)` | Hazırlık denetimi, sonucun türetilmesi, rapor numarası ve doğrulama kodu üretimi |
| `sp_raporu_onayla(bigint)` | Yetki ve ikinci göz denetimi, kontrolü TAMAMLANDI yapma, değişmez kopya, önceki sürümü GECERSIZ yapma |
| `sp_revizyon_ac(bigint, text)` | Kontrolü ve ayrıntılarını kopyalayıp aynı numaranın sonraki revizyonunu açar |
| `sp_kontrol_iptal(bigint, text)` | Açık kontrolü gerekçeyle iptal eder |
| `sp_arsiv_satiri_aktar(…)` / `sp_arsiv_elle_esle(…)` | Geçmiş rapor satırını bina eşleştirmesiyle aktarır; her satır kendi alt işleminde |
| `sp_bina_birlestir(bigint, bigint)` | Yinelenen binayı hedefe birleştirir |
| `sp_kullanici_onayla / reddet / rol_degistir / durum_ayarla` | Kullanıcı yönetimi (yalnız yönetici) |
| `sp_hatirlatma_planla(int)` | Vadesi yaklaşan/geçen bacalar için kontrolü yapan personele ve aktif yöneticilere e-posta kuyruğu oluşturur (tekrar eklemez) |
| `sp_rapor_no_uret(rapor_tipi, int)` | Tip ve yıl başına kesintisiz sıra numarası |
| `fn_rapor_dogrula(text)` | Oturumsuz doğrulama (kişisel veri döndürmez) |
| `fn_benzer_bina_bul(…)`, `fn_bina_gecmisi(bigint)`, `fn_yaklasan_periyodik(int)`, `fn_panel_ozeti()`, `fn_istatistik(date, date)` | Sorgu fonksiyonları (Bölüm 8.8) |
| `fn_tr_sade`, `fn_adres_normalize`, `fn_bina_anahtar`, `fn_telefon_duzelt` | Türkçe karakter ve adres normalizasyonu |
| `fn_yetki_zorunlu(variadic rol[])`, `fn_aktif_mi()`, `fn_rol_var(…)` | Yordamlarda ve RLS kurallarında yetki denetimi |

Rapor numarası, eşzamanlı iki onayda bile aynı numarayı vermeyecek şekilde tek bir `INSERT … ON CONFLICT … RETURNING` ifadesiyle üretilir:

```sql
insert into rapor_numara_sayaci as s (rapor_tipi, yil, son_sira) values (p_tip, p_yil, 1)
on conflict (rapor_tipi, yil) do update set son_sira = s.son_sira + 1
returning s.son_sira into v_sira;
return v_onek || p_yil::text || lpad(v_sira::text, 5, '0');      -- B-PE-202600001
```

Geçmiş rapor aktarımında her satır bir `BEGIN … EXCEPTION` bloğunda işlenir. PL/pgSQL bu bloğu bir SAVEPOINT olarak çalıştırır: hatalı satırın değişiklikleri geri alınır, hata mesajı `aktarim_satiri`na yazılır, diğer satırlar etkilenmez.

## 8.7 Görünümler

Tablo: Görünümler

| Görünüm | Kullanıldığı ekran |
|---|---|
| `v_bina_ozet` | Bina listesi ve ayrıntısı (baca sayısı, son rapor tarihi) |
| `v_baca_ozet` | Baca listesi (toplam ısıl güç, son rapor) |
| `v_kontrol_liste` | Kontroller, panel |
| `v_rapor_liste` | Arşiv, panel |
| `v_kullanici_liste` | Kullanıcı yönetimi |
| `v_personel_liste` | Firma ve personel (MYK süresi dolmuş işareti) |
| `v_disa_aktarim_rapor` | Excel/CSV dışa aktarım (Türkçe sütun başlıkları) |

Görünümler `security_invoker = true` ile tanımlıdır; çağıran kullanıcının RLS kuralları görünüm içinde de geçerlidir. Listeler, aksan ve büyük/küçük harf duyarsız arama için `ara` sütunu üretir (`fn_tr_sade` ile "Şirintepe" = "sirintepe").

## 8.8 Örnek Sorgular

**Benzer bina arama.** Rakamlar farklıysa ("No 5" ile "No 15") benzerlik puanı 0,84'ü geçemez, böylece farklı binalar otomatik eşleşmez:

```sql
select b.bina_id, b.adres_ham, b.bina_adi, s.skor, (s.skor >= v_ayni) as ayni_mi
  from (select b2.bina_id,
               case when fn_sayilar(b2.adres_normalize) <> fn_sayilar(v_anahtar)
                    then least(similarity(b2.adres_normalize, v_anahtar)::numeric, 0.84)
                    else similarity(b2.adres_normalize, v_anahtar)::numeric end as skor
          from bina b2
         where b2.ilce_id = p_ilce_id and b2.aktif_mi) s
  join bina b on b.bina_id = s.bina_id
 where s.skor >= v_uyari
 order by s.skor desc
 limit 10;
```

**Periyodik vadesi yaklaşan bacalar.** `fn_yaklasan_periyodik` fonksiyonunda her bacanın son onaylı periyodik kontrolü veya sızdırmazlık testi `DISTINCT ON` ile seçilir ve sistem parametresindeki ay sayısı eklenerek vade bulunur (FR-54). Yalnız statüsü MEVCUT olan aktif bacalar listelenir; açık bir periyodik kontrolü bulunan baca listeye girmez. Sonuçtaki `yapan_personel_id`, hatırlatma alıcısını belirlemek için kullanılır:

```sql
with son as (
  select distinct on (k.baca_id) k.baca_id, k.musteri_id, k.muayene_tarihi, r.rapor_no, k.yapan_personel_id
    from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
   where k.kontrol_turu in ('PERIYODIK', 'SIZDIRMAZLIK')
   order by k.baca_id, k.muayene_tarihi desc, k.kontrol_id desc),
vadeli as (
  select s.*, (s.muayene_tarihi + make_interval(months => fn_param_sayi('periyodik_ay', 12)::int))::date as vade
    from son s)
select v.baca_id, bi.adres_ham, m.ad_unvan, m.eposta, v.muayene_tarihi, v.vade,
       (v.vade - current_date)::int as kalan_gun, v.rapor_no, v.yapan_personel_id
  from vadeli v
  join baca b on b.baca_id = v.baca_id and b.aktif_mi and b.baca_statusu = 'MEVCUT'
  join bina bi on bi.bina_id = b.bina_id and bi.aktif_mi
  join musteri m on m.musteri_id = v.musteri_id
 where v.vade <= current_date + p_gun
   and not exists (select 1 from kontrol a where a.baca_id = v.baca_id and a.kontrol_turu = 'PERIYODIK' and a.durum = 'ACIK')
 order by v.vade;
```

`sp_hatirlatma_planla` yordamı bu fonksiyonun sonucunu kullanır. Her baca için alıcılar, son kontrolü yapan aktif personel ile aktif yöneticilerdir; ikisi `UNION` ile birleştirilir ve kayıtlar `eposta_kaydi` tablosuna `ON CONFLICT DO NOTHING` ile eklenir, böylece aynı vade için aynı kişiye ikinci kayıt açılmaz (FR-65, VG-107).

**Onay anındaki değişmez kopya.** Rapordaki tüm bilgiler tek sorguda iç içe JSON olarak toplanır (kısaltılmış):

```sql
select jsonb_build_object(
  'kontrol', to_jsonb(k) - 'istemci_kimligi',
  'bina',    to_jsonb(bi) || jsonb_build_object('ilce_adi', ic.ilce_adi, 'il_adi', il.il_adi),
  'cekis',   (select to_jsonb(ch) || jsonb_build_object('yukler',
                (select jsonb_agg(to_jsonb(y) order by y.yuk_durumu) from cekis_yuk_degeri y where y.hesap_id = ch.hesap_id))
              from cekis_hesabi ch where ch.kontrol_id = k.kontrol_id),
  'maddeler', (select jsonb_agg(jsonb_build_object('sira_no', mm.sira_no, 'madde_metni', mm.madde_metni,
                 'sonuc', s.sonuc, 'aciklama', s.aciklama) order by mm.sira_no)
              from kontrol_madde_sonucu s join kontrol_maddesi mm on mm.madde_id = s.madde_id
             where s.kontrol_id = k.kontrol_id))
  from kontrol k join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id
  join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
 where k.kontrol_id = p_kontrol_id;
```

**Panel sayaçları.** Tek çağrıda alt sorgular ve `jsonb_object_agg` ile özet:

```sql
select jsonb_build_object(
  'acik_kontrol',        (select count(*) from kontrol where durum = 'ACIK'),
  'onay_bekleyen_rapor', (select count(*) from rapor where durum = 'TASLAK'),
  'geciken_periyodik',   (select count(*) from fn_yaklasan_periyodik(0) where kalan_gun < 0),
  'son_12_ay', (select jsonb_object_agg(rapor_tipi, n)
                  from (select rapor_tipi, count(*) n from rapor
                         where durum in ('ONAYLANDI', 'GECERSIZ') and rapor_tarihi >= current_date - interval '12 months'
                         group by rapor_tipi) t));
```

**En sık uygunsuz kontrol maddeleri (istatistik).** `FILTER` ile koşullu sayım, `rank()` pencere fonksiyonuyla sıralama ve sıfıra bölmeyi önleyen `nullif` birlikte kullanılır:

```sql
select rank() over (order by count(*) filter (where s.sonuc = 'UD') desc) as sira,
       m.sira_no, m.madde_metni,
       count(*) filter (where s.sonuc = 'UD') as uygun_degil,
       round(100.0 * count(*) filter (where s.sonuc = 'UD')
             / nullif(count(*) filter (where s.sonuc <> 'NU'), 0), 1) as oran
  from r                                   -- dönem içindeki onaylı raporlar (CTE)
  join kontrol_madde_sonucu s on s.kontrol_id = r.kontrol_id
  join kontrol_maddesi m on m.madde_id = s.madde_id
 group by m.madde_id, m.sira_no, m.madde_metni
having count(*) filter (where s.sonuc = 'UD') > 0
 order by uygun_degil desc
 limit 10;
```

**Arşiv araması (arayüzün ürettiği sorgu).** Aranan metin sadeleştirilir, her sözcük `ILIKE` ile aranır; sayfalama `LIMIT/OFFSET` ile yapılır:

```sql
select * from v_rapor_liste
 where ara ilike '%zeytin%' and ara ilike '%12%' and rapor_tipi = 'RPR003'
   and rapor_tarihi >= '2026-01-01' and rapor_tarihi <= '2026-06-30'
 order by rapor_tarihi desc
 limit 25 offset 0;
```

## 8.9 Satır Düzeyi Güvenlik

Tüm tablolarda RLS açıktır. `public` şemasında 63 politika tanımlıdır; ek dosya deposu için `0010_depolama.sql` dosyası `storage.objects` tablosuna 2 politika daha ekler. Onaylanmamış kullanıcı için okuma kuralları hiçbir satır döndürmez; yazma kuralları role bağlıdır. Örnekler:

```sql
create policy bina_oku on bina for select to authenticated using (fn_aktif_mi());
create policy bina_ekle on bina for insert to authenticated with check (fn_aktif_mi());   -- tüm aktif roller
create policy firma_guncelle on firma for update to authenticated using (fn_yonetici_mi());
create policy kontrol_guncelle on kontrol for update to authenticated
  using (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') and durum = 'ACIK');    -- yalnız taslak
create policy kullanici_oku on kullanici for select to authenticated
  using (auth_kullanici_id = auth.uid() or fn_yonetici_mi());
create policy log_oku on islem_logu for select to authenticated using (fn_yonetici_mi());
```

`rapor`, `kullanici`, `rapor_numara_sayaci`, `islem_logu` gibi tablolara doğrudan yazma yetkisi verilmemiştir; bu tablolara yalnızca yordamlar yazar. Hiçbir role DELETE yetkisi verilmemiştir; kayıtlar pasife alma (`aktif_mi`), iptal veya geçersiz kılma ile kapatılır (VG-100).

## 8.10 Testler

Tablo: Otomatik Testler

| Test | Kapsam | Sonuç |
|---|---|---|
| İş kuralı testleri (`npm test` içinde, 24 test) | Onay bekleyen kullanıcı veri göremez; telefon/e-posta normalizasyonu; adres tekilliği ve benzerlik; RLS altında büro işlemleri; kW→kcal/h; süreç sırası; proje → rapor → onay → kilit; ikinci göz; "uygun değil" için açıklama; revizyon zinciri; montaj listesi; sızdırmazlık ve kalibrasyon; silme yetkisinin olmaması ve anonim doğrulama; çevrimdışı tekrar gönderim ve sürüm çakışması; geçmiş rapor aktarımı; hatırlatma kuyruğu; son yönetici koruması ve günlük; süreç zinciri ve "uygun" şartı; varsayılan standart tanımlarının Tablo 2.1'e uyması; varsayılan standartlar ve periyodikte çekiş hesabı; arşiv numarasının korunması ve UTF-8 denetimi; hatırlatma alıcıları ve istatistik; periyodikte çekiş hesabının zorunlu olması (VT011); rol–erişim matrisi | 24/24 geçti |
| Aktarım birim testleri (`npm test` içinde, 20 test) | Tek sütun adresin ayrıştırılması (MH./SK./NO:, NO:35/4, D:4/DAİRE, APT., İLÇE/İL ve İLÇE - İL, UAVT biçimi DIŞ KAPI NO / İÇ KAPI NO); mahalle yoksa, yalnız mahalle varsa veya birden fazla "NO:" varsa hata; kapı no ve sokak türü yoksa uyarı; dönüştürücü başlıklarının eşlenmesi ve sütun sırasından bağımsızlık; rapor tarihi yoksa muayene tarihinin yedek olması; sonuç yazımlarının eşlenmesi | 20/20 geçti |
| Word aktarım testleri (`npm test` içinde, 5 test) | Dönüştürücü çıktısının eşlenmesi ve PGlite üzerinde `sp_arsiv_satiri_aktar` ile aktarılması; muayene tarihinin rapor tarihinden sonra olamaması, tanınmayan sonucun reddedilmesi; tesisat numarasıyla bacaların ayrılması; tanımsız ilçenin reddedilmesi; arşivdeki periyodik raporun çekiş hesabından muaf olması | 5/5 geçti |
| Tarayıcı senaryosu (`npm run e2e`, 28 adım) | Gerçek tarayıcıda rol değiştirerek: liste doldurma → rapor üretme → başka kullanıcıyla onay → revizyon; benzer bina uyarısı; büro yetki sınırları; onay bekleyen ekranı; doğrulama sayfası; istatistik ekranı; JSON/XML düğmeleri; arşiv raporu; ağ kesilip kayıt, ağ gelince otomatik eşitleme | 28/28 geçti |

Testler geliştirme sırasında gerçek hatalar yakalamıştır. Bunlardan biri, `+90 532 …` biçimindeki telefonun normalizasyon tetikleyicisinden önce sütun uzunluğuna takılmasıydı. Bir diğeri, tarayıcıdaki aramalarda `extensions` şemasına kullanım izni eksikliğiydi. Üçüncüsü, yeni bina formunda ilçenin sessizce ilk seçeneğe düşmesiydi. Aktarım testleri ise geçmiş rapor aktarımında tanınmayan bir sonuç değerinin sessizce "uygun değil" sayıldığını ortaya çıkarmıştır; bu değer artık satırı HATALI yapar. Ayrıca bu rapor hazırlanırken gereksinimler (Bölüm 3) uygulamayla madde madde karşılaştırılmış; 12 başlık altında toplanan 15 gereksinimde sapma bulunmuştur (FR-14, FR-22, FR-23, FR-25, FR-27, FR-29, FR-52, FR-53, FR-54, FR-55, FR-56, FR-58, FR-65, VG-111, NFR-13). Örneğin zincir bağı ve süreç sırası (FR-22, FR-23), periyodik kontrolün yalnız mevcut bacada açılması (FR-25), arşiv numaralarının korunması (FR-52), hatırlatmanın kontrolü yapan personele gitmesi (FR-65), JSON/XML dışa aktarım (FR-56) ve istatistikler (FR-55) düzeltilip testlere eklenmiştir.
