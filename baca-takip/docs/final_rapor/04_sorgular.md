# 4. Sorgular

```degisiklik
* v3.1'in 8.8 "Örnek Sorgular" kısmı bu bölüme taşınmış; her sorgu için amaç, kod, çağrıldığı ekran ve örnek sonuç verilecek biçimde genişletilmiştir.
* Eklenen (0012, 17.12.2026): fn_istatistik'e kontrol türü ve yıl kırılımında en sık uygunsuz maddeler, mühendis bazında aylık kontrol ve ortalama onay süresi, ısıl güç aralığı ve yakıt türüne göre çekiş uygunluğu bölümleri (VG-86, VG-87, VG-89); tamamlanmamış yeni baca süreçleri (fn_tamamlanmamis_yeni_baca, VG-88); olası mükerrer bina ve müşteri kayıtları (fn_olasi_mukerrer, VG-90); kontroller ekranında personel ve firma adıyla arama (v_kontrol_liste, VG-83).
* Değişen: arşiv aramasında adres kısaltmaları aranan metinde de açılmaktadır ("sk." = "sokak"). Örnek çıktılar PGlite üzerinde gerçek fonksiyonlar çalıştırılarak alınmıştır.
* v3.0'a ve birinci sunuma göre: v3.0'da sorgular yalnız gereksinim (VG-71 – VG-90) olarak tanımlanmıştı; finalde tamamı SQL fonksiyonu veya görünüm olarak gerçeklenmiştir.
```

Bu bölümde uygulamanın kullandığı karmaşık sorgular verilmiştir. Sorguların tamamı veri tabanında SQL fonksiyonu veya görünüm olarak tanımlıdır; arayüz yalnız fonksiyonu adıyla çağırır ya da görünüme filtre ekler. Böylece sorgu mantığı tek yerde tutulur ve RLS kuralları her sorguda geçerli olur.

## 4.1 Kullanılan Teknolojiler

Tablo: Sorgularda Kullanılan Teknolojiler

| Teknoloji | Açıklama | Kullanıldığı sorgular |
|---|---|---|
| SQL ve PL/pgSQL fonksiyonları | `language sql stable` sorgu fonksiyonları; tablo (`returns table`) veya JSONB döndürür | Tüm sorgu fonksiyonları |
| Görünümler (`security_invoker`) | Çağıranın RLS yetkisiyle çalışan liste görünümleri | `v_kontrol_liste`, `v_rapor_liste`, `v_bina_ozet` vb. |
| PostgREST ve supabase-js | Fonksiyonlar `supabase.rpc('ad', parametreler)`, görünümler `from('ad').select().ilike()…` ile HTTP üzerinden çağrılır | Tüm ekranlar |
| Satır düzeyi güvenlik (RLS) | Sorgu fonksiyonları `SECURITY INVOKER`'dır; kullanıcının göremediği satır sonuca girmez | Tüm sorgular (doğrulama hariç) |
| pg_trgm | `similarity()` fonksiyonu, `%` benzerlik işleci ve GIN trigram dizini | `fn_benzer_bina_bul`, `fn_olasi_mukerrer` |
| Ortak tablo ifadeleri (CTE) | `WITH` ile ara sonuçların adlandırılması | `fn_istatistik`, `fn_yaklasan_periyodik`, `fn_tamamlanmamis_yeni_baca` |
| `DISTINCT ON` | Her grup için sıralamadaki ilk satır (ör. bacanın son kontrolü) | `fn_yaklasan_periyodik`, `fn_tamamlanmamis_yeni_baca`, `fn_istatistik` |
| Pencere fonksiyonları | `rank() over (partition by … order by …)` | `fn_istatistik` |
| Filtreli toplama | `count(*) filter (where …)`, `avg(…) filter (…)` | `fn_istatistik` |
| JSONB | `jsonb_build_object`, `jsonb_agg`, `jsonb_object_agg`; tek çağrıda iç içe sonuç | `fn_istatistik`, `fn_olasi_mukerrer`, `fn_rapor_dogrula`, `fn_panel_ozeti` |
| `LATERAL`, `UNION`, `ON CONFLICT` | Satır başına alt sorgu; tekrar etmeyen ekleme | `sp_hatirlatma_planla` |

## 4.2 Sorguların Uygulamadan Çağrılması

Arayüz, veri tabanına doğrudan bağlanmaz. Her istek, oturumdaki JWT ile Supabase'in REST katmanına (PostgREST) gider; PostgREST isteği JWT'deki kullanıcıya karşılık gelen veri tabanı rolüyle çalıştırır. Uygulamada bütün çağrılar `web/js/data/api.js` dosyasındaki iki yardımcıdan geçer:

* `rpc(ad, parametreler)`: bir fonksiyonu veya yordamı çağırır, hatayı Türkçe iletiye çevirir ve eşzamanlılık hatalarında yeniden dener (bkz. Bölüm 5.3).
* `liste(gorunum, {filtre, sira, limit, sayfa})`: bir görünümden sayfalı okuma yapar ve toplam satır sayısını (`count: 'exact'`) döndürür.

Tablo: Sorgular ve Çağrıldıkları Ekranlar

| Sorgu | Tür | Ekran ve işlem |
|---|---|---|
| `fn_benzer_bina_bul` | Fonksiyon | Yeni bina formu (adres yazıldıkça); geçmiş rapor aktarımı (her satır) |
| `fn_istatistik` | Fonksiyon | İstatistikler ekranı (tarih aralığı seçilince) |
| `fn_yaklasan_periyodik` | Fonksiyon | Panel, Periyodik takvim; hatırlatma kuyruğu |
| `fn_tamamlanmamis_yeni_baca` | Fonksiyon | İstatistikler ekranı, "Tamamlanmamış yeni baca süreçleri" |
| `fn_olasi_mukerrer` | Fonksiyon | İstatistikler ekranı, "Olası mükerrer binalar / müşteriler" |
| `fn_rapor_dogrula` | Fonksiyon (anon) | Rapor doğrulama sayfası (QR kodundan, oturumsuz) |
| `fn_panel_ozeti` | Fonksiyon | Panel sayaçları ve menüdeki rozetler |
| `fn_bina_gecmisi` | Fonksiyon | Bina ayrıntısı, rapor geçmişi zaman çizgisi |
| `v_kontrol_liste`, `v_rapor_liste` | Görünüm | Kontroller, Raporlar ve arşiv (arama, dönem filtresi, sayfalama) |

Aşağıdaki alt bölümlerde yedi sorgu ayrıntılı verilmiştir. Kod parçaları migrasyon dosyalarından alınmış, yer kazanmak için yalnız "…" ile kısaltılmıştır. Örnek sonuçlar, migrasyonlar PGlite üzerinde kurulup test verisiyle (dört rol, iki bina, bir proje raporu, bir arşiv raporu) çalıştırılarak elde edilmiştir; veri tabanı tarihi bu çalıştırmada 16.12.2026'dır.

## 4.3 Benzer Bina Bulma (fn_benzer_bina_bul)

**Amaç.** Aynı binanın farklı yazılmış adreslerle ("Gül Sk. No:5", "GÜL SOKAĞI 5") ikinci kez kaydedilmesini önlemek (VG-03, VG-72). Firmanın eski raporlarındaki temel sorun, aynı adresin her raporda farklı yazılması ve geçmişin birleştirilememesiydi.

**Yöntem.** Girilen adres önce `fn_bina_anahtar` ile karşılaştırma anahtarına çevrilir: Türkçe karakterler sadeleştirilir, kısaltmalar `adres_kisaltma` tablosundan açılır, "mah." gibi gürültü sözcükleri atılır. Anahtar, aynı ilçedeki aktif binaların `adres_normalize` sütunuyla trigram benzerliğiyle karşılaştırılır. Kapı numarası farklı olan iki adres metin olarak çok benzer olabileceğinden ("No 5" ile "No 15"), adreslerdeki sayı dizisi farklıysa puan 0,84 ile sınırlanır; böylece bu adresler hiçbir zaman "aynı bina" (≥ 0,85) sayılmaz. Eşikler `sistem_parametresi` tablosundan okunur.

```sql
create or replace function fn_benzer_bina_bul(p_ilce_id int, p_mahalle text, p_cadde text, p_dis text, p_ic text)
returns table (bina_id bigint, adres_ham text, bina_adi varchar, skor numeric, ayni_mi boolean)
language plpgsql stable set search_path = public, extensions as $$
declare
  v_anahtar text := fn_bina_anahtar(p_mahalle, p_cadde, p_dis, p_ic);
  v_uyari numeric := fn_param_sayi('benzerlik_uyari_esigi', 0.60);
  v_ayni  numeric := fn_param_sayi('benzerlik_ayni_esigi', 0.85);
begin
  return query
  select b.bina_id, b.adres_ham, b.bina_adi, s.skor, (s.skor >= v_ayni) as ayni_mi
    from (select b2.bina_id,
                 (case when fn_sayilar(b2.adres_normalize) <> fn_sayilar(v_anahtar)
                       then least(extensions.similarity(b2.adres_normalize, v_anahtar)::numeric, 0.84)
                       else extensions.similarity(b2.adres_normalize, v_anahtar)::numeric end) as skor
            from bina b2
           where b2.ilce_id = p_ilce_id and b2.aktif_mi) s
    join bina b on b.bina_id = s.bina_id
   where s.skor >= v_uyari
   order by s.skor desc, b.bina_id
   limit 10;
end $$;
```

**Kullanımda.** Müşteri ve bina ekranında "Yeni bina" formunda ilçe ve mahalle seçildikten sonra her tuş vuruşundan 350 ms sonra `rpc('fn_benzer_bina_bul', …)` çağrılır. Benzer bina bulunursa formun altında "Benzer n bina kayıtlı. Aynı bina ise tekrar eklemeyin" uyarısı ve benzerlik yüzdeleri gösterilir; kullanıcı yine de eklemek isterse "Bunlardan farklı, yeni bir bina olduğunu onaylıyorum" kutusunu işaretlemelidir. Aynı fonksiyon geçmiş rapor aktarımında her satır için çağrılır: puan 0,85 ve üzerindeyse satır var olan binaya bağlanır, 0,60–0,85 arasındaysa "elle eşleştirme bekliyor" durumuna düşer. Adres birebir aynı yazılmışsa (`ilce_id`, `adres_normalize`) tekillik kısıtı kaydı zaten reddeder.

Tablo: fn_benzer_bina_bul Örnek Sonucu (Odunpazarı, "Atatürk / Gül Sokağı / 5")

| bina_id | adres_ham | skor | ayni_mi |
|---|---|---|---|
| 1 | Atatürk Mah. Gül Sk. No:5 | 1 | true |
| 2 | Atatürk Mah. Gül Sk. No:15 | 0,807692 | false |

Aynı sokakta "25" numara arandığında iki bina da 0,81 ve 0,78 puanla yalnız uyarı olarak listelenmiş, hiçbiri "aynı" sayılmamıştır.

> Şekil 4.1 Yeni bina eklerken benzer adres uyarısı (ekran_benzer_bina.png)

## 4.4 İstatistikler (fn_istatistik)

**Amaç.** Seçilen dönemdeki onaylı raporlardan firmanın yönetim istatistiklerini tek çağrıda üretmek (FR-55; VG-86, VG-87, VG-89): aylara ve rapor tipine göre sayılar, personel başına kontrol ve onay sayısı, montajcı firmaya göre uygunsuzluk oranı, talep kaynağı dağılımı, en sık uygunsuz bulunan kontrol maddeleri ve 0012 ile eklenen üç kırılım.

**Yöntem.** Fonksiyon tek bir SQL ifadesidir. Dönem içindeki onaylı raporlar `r` adlı CTE'de bir kez seçilir; her bölüm bu CTE üzerinde ayrı bir alt sorguyla hesaplanır ve sonuçlar `jsonb_build_object` / `jsonb_agg` ile tek bir JSON belgesinde birleştirilir. Koşullu sayımlar için `count(*) filter (where …)`, sıralama için `rank()` pencere fonksiyonu, sıfıra bölmeyi önlemek için `nullif` kullanılır.

```sql
create or replace function fn_istatistik(p_baslangic date default null, p_bitis date default null) returns jsonb
language sql stable set search_path = public as $$
  with r as (
    select ra.rapor_id, ra.rapor_tipi, ra.rapor_tarihi, ra.kaynak, k.kontrol_id, k.sonuc, k.yapan_personel_id,
           k.onaylayan_personel_id, k.talep_kaynagi, k.talep_eden_firma_id, b.montajci_firma_id
      from rapor ra join kontrol k on k.kontrol_id = ra.kontrol_id join baca b on b.baca_id = k.baca_id
     where ra.durum = 'ONAYLANDI'
       and ra.rapor_tarihi >= coalesce(p_baslangic, date '1900-01-01') and ra.rapor_tarihi <= coalesce(p_bitis, current_date))
  select jsonb_build_object(
    'toplam', jsonb_build_object('rapor', (select count(*) from r),
                                 'uygun_degil', (select count(*) from r where sonuc = 'UYGUN_DEGIL'), …),
    'aylik', coalesce((select jsonb_agg(x order by x.ay) from (
        select to_char(rapor_tarihi, 'YYYY-MM') ay, count(*) toplam,
               count(*) filter (where rapor_tipi = 'RPR001') proje, … ,
               count(*) filter (where sonuc = 'UYGUN_DEGIL') uygun_degil
          from r group by 1) x), '[]'),
    …
    'sik_uygunsuzluk', coalesce((select jsonb_agg(x order by x.sira) from (
        select rank() over (order by count(*) filter (where s.sonuc = 'UD') desc) sira, m.sira_no, m.madde_metni,
               count(*) filter (where s.sonuc = 'UD') uygun_degil, count(*) degerlendirme,
               round(100.0 * count(*) filter (where s.sonuc = 'UD')
                     / nullif(count(*) filter (where s.sonuc <> 'NU'), 0), 1) oran
          from r join kontrol_madde_sonucu s on s.kontrol_id = r.kontrol_id
                 join kontrol_maddesi m on m.madde_id = s.madde_id
         group by m.madde_id, m.sira_no, m.madde_metni
        having count(*) filter (where s.sonuc = 'UD') > 0
         order by 4 desc limit 10) x), '[]'),
    -- VG-86: kontrol türü ve yıl kırılımında her grubun ilk 5 maddesi
    'sik_uygunsuzluk_tur_yil', coalesce((select jsonb_agg(x order by x.yil desc, x.kontrol_turu, x.sira) from (
        select * from (
          select g.*, rank() over (partition by g.kontrol_turu, g.yil order by g.uygun_degil desc, g.sira_no) sira from (
            select k.kontrol_turu, extract(year from r.rapor_tarihi)::int yil, m.sira_no, m.madde_metni, count(*) uygun_degil
              from r join kontrol k on k.kontrol_id = r.kontrol_id
                     join kontrol_madde_sonucu s on s.kontrol_id = r.kontrol_id and s.sonuc = 'UD'
                     join kontrol_maddesi m on m.madde_id = s.madde_id
             group by 1, 2, 3, 4) g) t where t.sira <= 5) x), '[]'),
    -- VG-87: mühendis bazında aylık kontrol ve muayeneden onaya ortalama gün (arşiv hariç)
    'muhendis_aylik', coalesce((select jsonb_agg(x order by x.ay desc, x.ad) from (
        select p.ad || ' ' || p.soyad ad, to_char(k.muayene_tarihi, 'YYYY-MM') ay, count(*) kontrol,
               round(avg(ra.onay_zamani::date - k.muayene_tarihi) filter (where r.kaynak = 'SISTEM'), 1) ort_onay_gun
          from r join kontrol k on … join rapor ra on … join personel p on p.personel_id = k.yapan_personel_id
         group by p.personel_id, p.ad, p.soyad, 2) x), '[]'),
    -- VG-89: ısıl güç aralığı ve yakıt türüne göre çekiş hesabı uygunluk oranı
    'cekis_uygunluk', coalesce((select jsonb_agg(x order by x.yakit_turu, x.sira) from (
        select g.yakit_turu, g.sira, g.aralik, count(*) hesap, count(*) filter (where g.genel_sonuc = 'UYGUN') uygun, …
          from (select distinct on (c.hesap_id) c.hesap_id, c.genel_sonuc, y.yakit_turu,
                       case when y.isil_guc_kcal_h <= 20640 then '≤ 24 kW' when … end aralik, …
                  from r join cekis_hesabi c on c.kontrol_id = r.kontrol_id …
                 order by c.hesap_id, y.isil_guc_kcal_h desc) g
         group by g.yakit_turu, g.sira, g.aralik) x), '[]'))
$$;
```

VG-86 bölümünde iç içe üç sorgu kullanılmıştır: en içte tür, yıl ve maddeye göre "uygun değil" sayıları gruplanır; ortadaki sorgu `rank() over (partition by kontrol_turu, yil …)` ile her tür–yıl grubunda sıra verir; dıştaki sorgu yalnız ilk beşi alır. Pencere fonksiyonunun sonucu aynı sorgunun `WHERE` koşulunda kullanılamadığı için bu katman gereklidir. VG-89 bölümünde bir bacaya birden çok cihaz bağlı olabileceğinden, `DISTINCT ON (hesap_id)` ile her hesap için en büyük güçlü cihaz seçilir; böylece bir hesap iki kez sayılmaz.

**Kullanımda.** İstatistikler ekranı açıldığında ve tarih aralığı değiştirildiğinde `rpc('fn_istatistik', {p_baslangic, p_bitis})` çağrılır. Dönen JSON'un her anahtarı ekranda ayrı bir tabloya dönüşür ("Aylara göre raporlar", "Personel", "Montajcı firmaya göre uygunsuzluk", "En sık uygunsuz kontrol maddeleri", "Talep kaynağına göre", "Mühendis bazında aylık kontrol", "Isıl güç ve yakıta göre çekiş uygunluğu", "Kontrol türü ve yıla göre en sık uygunsuz maddeler"); tablolar Excel'e aktarılabilir. Fonksiyon RLS altında çalıştığından onaylanmamış kullanıcıya boş sonuç döner.

Örnek çağrı ve sonucun bir bölümü (`select fn_istatistik('2025-01-01', null)`):

```sql
{"toplam": {"rapor": 2, "arsiv": 1, "uygun_degil": 0},
 "aylik": [{"ay": "2025-12", "toplam": 1, "proje": 0, "periyodik": 1, …},
           {"ay": "2026-12", "toplam": 1, "proje": 1, "periyodik": 0, …}],
 "personel": [{"ad": "Mehmet Yılmaz", "kontrol": 2, "onay": 0, "uygun_degil": 0},
              {"ad": "Ayşe Demir", "kontrol": 0, "onay": 1, "uygun_degil": 0}],
 "talep_kaynagi": [{"talep_kaynagi": "GAZ_DAGITIM", "firma": "Esgaz Eskişehir Doğal Gaz", "rapor": 1}, …],
 "muhendis_aylik": [{"ad": "Mehmet Yılmaz", "ay": "2026-12", "kontrol": 1, "ort_onay_gun": 6},
                    {"ad": "Mehmet Yılmaz", "ay": "2025-12", "kontrol": 1, "ort_onay_gun": null}],
 "cekis_uygunluk": [{"yakit_turu": "DOGALGAZ", "aralik": "≤ 24 kW", "hesap": 1, "uygun": 1, "oran": 100}], …}
```

Arşivden aktarılan raporun onay süresi anlamlı olmadığından `ort_onay_gun` değeri `null` dönmüştür (`filter (where r.kaynak = 'SISTEM')`).

> Şekil 4.2 İstatistikler ekranının üst bölümü, v3.1 sürümündeki görünüm (ekran_istatistik.png)

## 4.5 Periyodik Vadesi Yaklaşan Bacalar (fn_yaklasan_periyodik ve sp_hatirlatma_planla)

**Amaç.** Mevcut bacalarda periyodik kontrol yılda bir yapılır (FR-54). Her bacanın son onaylı periyodik kontrolünden veya sızdırmazlık testinden itibaren periyot dolan ya da dolmak üzere olan bacaları listelemek ve kontrolü yapan personel ile yöneticilere hatırlatma kuyruğu oluşturmak (FR-65, VG-106, VG-107).

**Yöntem.** `son` CTE'sinde `DISTINCT ON (baca_id)` ile her bacanın en son onaylı periyodik veya sızdırmazlık kontrolü seçilir. `vadeli` CTE'si, `periyodik_ay` parametresindeki ay sayısını `make_interval` ile ekleyerek vadeyi bulur. Yalnız statüsü MEVCUT olan aktif bacalar alınır; o bacada açık bir periyodik kontrol varsa (`NOT EXISTS`) baca listeye girmez, çünkü iş zaten başlatılmıştır.

```sql
create or replace function fn_yaklasan_periyodik(p_gun int default 30)
returns table (baca_id bigint, bina_id bigint, adres text, …, vade date, kalan_gun int, son_rapor_no varchar, yapan_personel_id bigint)
language sql stable set search_path = public as $$
  with son as (
    select distinct on (k.baca_id) k.baca_id, k.musteri_id, k.muayene_tarihi, r.rapor_no, k.yapan_personel_id
      from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
     where k.kontrol_turu in ('PERIYODIK', 'SIZDIRMAZLIK')
     order by k.baca_id, k.muayene_tarihi desc, k.kontrol_id desc),
  vadeli as (
    select s.*, (s.muayene_tarihi + make_interval(months => fn_param_sayi('periyodik_ay', 12)::int))::date as vade from son s)
  select v.baca_id, b.bina_id, bi.adres_ham, m.musteri_id, m.ad_unvan, m.eposta, v.muayene_tarihi,
         v.vade, (v.vade - current_date)::int, v.rapor_no, v.yapan_personel_id
    from vadeli v
    join baca b on b.baca_id = v.baca_id and b.aktif_mi and b.baca_statusu = 'MEVCUT'
    join bina bi on bi.bina_id = b.bina_id and bi.aktif_mi
    join musteri m on m.musteri_id = v.musteri_id
   where v.vade <= current_date + p_gun
     and not exists (select 1 from kontrol a where a.baca_id = v.baca_id and a.kontrol_turu = 'PERIYODIK' and a.durum = 'ACIK')
   order by v.vade
$$;
```

`sp_hatirlatma_planla` bu fonksiyonun sonucunu kullanır. Her baca için alıcılar `CROSS JOIN LATERAL` içinde iki kümenin `UNION`'ıyla bulunur: son kontrolü yapan aktif personel ve aktif yöneticiler. Kayıtlar `ON CONFLICT DO NOTHING` ile eklenir; `uq_eposta_vade` kısıtı nedeniyle aynı vade için aynı kişiye ikinci kayıt oluşmaz.

```sql
insert into eposta_kaydi (baca_id, personel_id, alici_adresi, konu, tur, planlanan_vade)
select y.baca_id, a.personel_id, a.eposta,
       left(case when y.kalan_gun < 0 then 'Vadesi geçen periyodik kontrol — ' else 'Yaklaşan periyodik kontrol — ' end || y.adres, 200),
       'HATIRLATMA', y.vade
  from fn_yaklasan_periyodik(v_gun) y
  cross join lateral (
    select p.personel_id, p.eposta from personel p
     where p.personel_id = y.yapan_personel_id and p.aktif_mi and p.eposta is not null
    union
    select k.personel_id, coalesce(p.eposta, k.eposta) from kullanici k left join personel p on p.personel_id = k.personel_id
     where k.rol = 'YONETICI' and k.durum = 'AKTIF' and k.aktif_mi) a
on conflict do nothing;
```

**Kullanımda.** Panel açıldığında `fn_panel_ozeti` "yaklaşan" ve "geciken" sayaçlarını bu fonksiyonla hesaplar ve liste `rpc('fn_yaklasan_periyodik', …)` ile gösterilir. Periyodik takvim ekranında gün aralığı seçilerek liste alınır; yönetici "Hatırlatma e-postalarını kuyruğa al" düğmesiyle `sp_hatirlatma_planla`'yı çağırır ve E-posta kayıtları ekranında kuyruk görüntülenir. Kuyruğun her gün otomatik oluşturulması ve Brevo ile gönderilmesi için Edge Function ve pg_cron zamanlaması hazırdır, ancak gerçek e-posta gönderimi canlı ortamda henüz denenmemiştir.

Örnekte 20.12.2025 tarihli arşiv periyodik raporu olan baca için vade 20.12.2026, kalan gün 4 bulunmuştur. Hatırlatma yordamı ilk çağrıda 2 kayıt (kontrolü yapan mühendis ve yönetici) eklemiş, ikinci çağrıda 0 kayıt eklemiştir.

Tablo: fn_yaklasan_periyodik(30) Örnek Sonucu

| baca_id | adres | musteri_adi | son_kontrol_tarihi | vade | kalan_gun | son_rapor_no |
|---|---|---|---|---|---|---|
| 2 | Vişnelik Zeytin Sk. No:12 | Kemal Arslan | 20.12.2025 | 20.12.2026 | 4 | B-PE-202500042 |

> Şekil 4.3 Periyodik takvim ekranı (ekran_hatirlatma.png)

## 4.6 Tamamlanmamış Yeni Baca Süreçleri (fn_tamamlanmamis_yeni_baca)

**Amaç.** Yeni bir bacada proje → montaj → sızdırmazlık sırası tamamlanmadan baca kullanıma alınamaz. Projesi veya montajı onaylanmış, ancak bir sonraki adımı uzun süredir başlatılmamış bacaları bulmak (VG-88). Bekleme süresi `yeni_baca_bekleme_gun` parametresiyle (varsayılan 90 gün) belirlenir.

**Yöntem.** `DISTINCT ON (baca_id)` ile her bacanın en ileri onaylı ve "uygun" adımı seçilir. Sıralamada önce süreçteki ilerleme (`case kontrol_turu when 'MONTAJ' then 2 else 1 end desc`), sonra onay zamanı kullanılır; böylece montajı onaylı bir baca için proje değil montaj adımı esas alınır. Bekleyen adım `CASE` ile türetilir; bu adım için açık bir kontrol varsa baca listeye alınmaz.

```sql
create or replace function fn_tamamlanmamis_yeni_baca() returns table (
  baca_id bigint, bina_id bigint, adres text, ilce_adi varchar, baca_tanimi varchar, son_adim kontrol_turu,
  son_onay_tarihi date, bekleyen_adim kontrol_turu, gecen_gun int)
language sql stable set search_path = public as $$
  with son as (
    select distinct on (k.baca_id) k.baca_id, k.kontrol_turu, r.onay_zamani::date as onay
      from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
     where k.sonuc = 'UYGUN' and k.kontrol_turu in ('PROJE', 'MONTAJ')
     order by k.baca_id, case k.kontrol_turu when 'MONTAJ' then 2 else 1 end desc, r.onay_zamani desc)
  select b.baca_id, bi.bina_id, bi.adres_ham, ic.ilce_adi, b.baca_tanimi, s.kontrol_turu, s.onay,
         case s.kontrol_turu when 'PROJE' then 'MONTAJ'::kontrol_turu else 'SIZDIRMAZLIK'::kontrol_turu end,
         (current_date - s.onay)::int
    from son s join baca b on b.baca_id = s.baca_id and b.aktif_mi and b.baca_statusu = 'YENI'
    join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id
   where current_date - s.onay > fn_param_sayi('yeni_baca_bekleme_gun', 90)
     and not exists (select 1 from kontrol k2 where k2.baca_id = b.baca_id and k2.durum = 'ACIK'
                      and k2.kontrol_turu = case s.kontrol_turu when 'PROJE' then 'MONTAJ'::kontrol_turu
                                                                 else 'SIZDIRMAZLIK'::kontrol_turu end)
   order by 9 desc;
$$;
```

**Kullanımda.** İstatistikler ekranının altındaki "Tamamlanmamış yeni baca süreçleri" tablosunda, `rpc('fn_tamamlanmamis_yeni_baca')` sonucuyla adres, son onaylı adım, bekleyen adım ve geçen gün sayısı listelenir. Örnek çalıştırmada projesi onaylanan bacada montaj kontrolü açık olduğu için baca listeye girmemiştir; bu, `NOT EXISTS` koşulunun beklenen davranışıdır. Fonksiyon, `npm test` içindeki 0012 testinde bekleme parametresi düşürülerek, onaylı projesi olup montajı başlatılmamış bacanın listelendiği sınanmaktadır.

## 4.7 Olası Mükerrer Kayıtlar (fn_olasi_mukerrer)

**Amaç.** Benzer bina uyarısına rağmen ya da eski verilerin aktarımı sırasında oluşmuş olabilecek mükerrer bina ve müşteri kayıtlarını yöneticiye göstermek (VG-90). Mükerrer bina, yönetici tarafından Bina ayrıntısı ekranındaki "Birleştir" işlemiyle (`sp_bina_birlestir`) tek kayda indirilebilir.

**Yöntem.** `bina` tablosu kendisiyle birleştirilir (self-join). Her çift bir kez gelsin diye `b.bina_id > a.bina_id` koşulu kullanılır. Birleştirme koşulundaki pg_trgm `%` işleci, trigram GIN dizininin kullanılabilmesini sağlar; ardından benzerlik puanı eşikle süzülür. Müşteriler için aynı sadeleştirilmiş ad veya aynı telefon aranır. İki liste tek JSONB belgesinde döner.

```sql
create or replace function fn_olasi_mukerrer(p_limit int default 100) returns jsonb
language sql stable set search_path = public, extensions as $$
  select jsonb_build_object(
    'bina', coalesce((select jsonb_agg(x) from (
        select a.bina_id as bina1, a.adres_ham as adres1, b.bina_id as bina2, b.adres_ham as adres2, ic.ilce_adi,
               round(extensions.similarity(a.adres_normalize, b.adres_normalize)::numeric, 2) as skor
          from bina a join bina b on b.ilce_id = a.ilce_id and b.bina_id > a.bina_id and b.aktif_mi
                                 and a.adres_normalize operator(extensions.%) b.adres_normalize
          join ilce ic on ic.ilce_id = a.ilce_id
         where a.aktif_mi and extensions.similarity(a.adres_normalize, b.adres_normalize) >= fn_param_sayi('benzerlik_uyari_esigi', 0.60)
         order by skor desc, a.bina_id limit p_limit) x), '[]'),
    'musteri', coalesce((select jsonb_agg(x) from (
        select a.musteri_id as musteri1, a.ad_unvan as ad1, b.musteri_id as musteri2, b.ad_unvan as ad2,
               case when a.ad_normalize = b.ad_normalize then 'Aynı ad' else 'Aynı telefon' end as neden,
               coalesce(a.telefon, b.telefon) as telefon
          from musteri a join musteri b on b.musteri_id > a.musteri_id
                                      and (b.ad_normalize = a.ad_normalize or (a.telefon is not null and b.telefon = a.telefon))
         order by a.musteri_id limit p_limit) x), '[]'));
$$;
```

**Kullanımda.** İstatistikler ekranındaki "Olası mükerrer binalar" ve "Olası mükerrer müşteriler" tablolarında gösterilir. Örnek sonuçta "Atatürk Mah. Gül Sk. No:5" ile "No:15" çifti 0,81 puanla listelenmiştir. Bu çift, kapı numarası farklı olduğu için gerçekte iki ayrı binadır; fonksiyon karar vermez, yalnız incelenecek adayları gösterir.

```sql
{"bina": [{"bina1": 1, "adres1": "Atatürk Mah. Gül Sk. No:5",
           "bina2": 2, "adres2": "Atatürk Mah. Gül Sk. No:15", "ilce_adi": "Odunpazarı", "skor": 0.81}],
 "musteri": []}
```

## 4.8 Herkese Açık Rapor Doğrulama (fn_rapor_dogrula)

**Amaç.** Basılı veya PDF raporun üzerindeki QR kodu okutan herkesin, oturum açmadan raporun gerçek, onaylı ve güncel olup olmadığını görebilmesi. Bu sırada kişisel veri ve açık adres gösterilmemelidir.

**Yöntem.** Fonksiyon `SECURITY DEFINER`'dır; `anon` rolünün hiçbir tabloyu okuma yetkisi yoktur, yalnız bu fonksiyonu çalıştırabilir. Rapor, kontrol, baca, bina, ilçe ve il tabloları birleştirilir; ancak sonuçta yalnız rapor numarası, tipi, tarihi, durumu, sonucu ile il ve ilçe döner. Raporun daha yeni onaylı bir revizyonu olup olmadığı `EXISTS` alt sorgusuyla bulunur.

```sql
create or replace function fn_rapor_dogrula(p_kod text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare r record;
begin
  select ra.rapor_no, ra.rapor_tipi, ra.rapor_tarihi, ra.revizyon_no, ra.durum, ra.kaynak, ra.rapor_id, k.sonuc, k.kontrol_turu,
         ic.ilce_adi, il.il_adi,
         exists (select 1 from rapor y where y.onceki_rapor_id = ra.rapor_id and y.durum = 'ONAYLANDI') as yeni_surum_var
    into r
    from rapor ra join kontrol k on k.kontrol_id = ra.kontrol_id
    join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id
    join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
   where ra.dogrulama_kodu = upper(btrim(coalesce(p_kod, '')));
  if not found then return jsonb_build_object('bulundu', false); end if;
  return jsonb_build_object('bulundu', true, 'rapor_no', r.rapor_no, …, 'guncel_mi', (r.durum = 'ONAYLANDI'),
    'daha_yeni_surum_var', r.yeni_surum_var, 'il', r.il_adi, 'ilce', r.ilce_adi);
end $$;
grant execute on function fn_rapor_dogrula(text) to anon, authenticated;
```

**Kullanımda.** Rapor önizlemesindeki QR kodu `…/#/dogrula/<kod>` adresine gider. Rapor doğrulama sayfası, oturum olmadan `rpc('fn_rapor_dogrula', {p_kod})` çağırır ve sonucu "Rapor sistemde kayıtlı ve geçerli." ya da "Bu kodla kayıtlı bir rapor bulunamadı." iletisiyle gösterir. Anonim çağrı canlı Supabase ortamında denenmiş ve doğrulanmıştır; aynı ortamda anonim kullanıcının tabloları okuyamadığı da görülmüştür.

```sql
-- anon rolüyle: select fn_rapor_dogrula('CA975D23D9AF40EC');
{"bulundu": true, "rapor_no": "B-PR-202600001", "rapor_tipi": "RPR001", "rapor_tarihi": "2026-12-16",
 "revizyon_no": 0, "durum": "ONAYLANDI", "kaynak": "SISTEM", "sonuc": "UYGUN", "guncel_mi": true,
 "daha_yeni_surum_var": false, "il": "Eskişehir", "ilce": "Odunpazarı"}
-- anon rolüyle: select * from rapor;
ERROR:  permission denied for table rapor   (SQLSTATE 42501)
```

> Şekil 4.4 Herkese açık rapor doğrulama sayfası (ekran_dogrulama.png)

## 4.9 Kontrol ve Arşiv Araması (v_kontrol_liste, v_rapor_liste)

**Amaç.** Kontroller ve Raporlar ekranlarında adres, müşteri, rapor numarası, tesisat numarası, personel ve firma adıyla aksan ve büyük/küçük harf duyarsız arama yapmak (FR-53, VG-83).

**Yöntem.** Görünüm, kontrolü bina, ilçe, müşteri, yapan ve onaylayan personel, talep eden firma ve raporla birleştirir. Aranacak tüm alanlar `fn_ad_normalize` / `fn_tr_sade` ile sadeleştirilip tek bir `ara` sütununda birleştirilir ("Yılmaz" → "yilmaz", "Gül Sk." → "gul sokak"). Görünüm `security_invoker` olduğundan arama sonucunda kullanıcının RLS yetkileri geçerlidir.

```sql
create or replace view v_kontrol_liste with (security_invoker = true) as
select k.kontrol_id, k.kontrol_turu, k.durum, k.sonuc, k.muayene_tarihi, k.revizyon_mu, k.surum, k.baca_id,
       bi.bina_id, bi.adres_ham, ic.ilce_adi, m.musteri_id, m.ad_unvan as musteri_adi,
       yp.ad || ' ' || yp.soyad as yapan, op.ad || ' ' || op.soyad as onaylayan,
       r.rapor_id, r.rapor_no, r.rapor_tipi, r.durum as rapor_durumu, r.revizyon_no,
       bi.adres_normalize || ' ' || m.ad_normalize || ' ' || lower(coalesce(r.rapor_no, '')) || ' '
         || fn_ad_normalize(yp.ad || ' ' || yp.soyad) || ' ' || fn_ad_normalize(coalesce(op.ad || ' ' || op.soyad, '')) || ' '
         || fn_ad_normalize(coalesce(tf.unvan, '')) as ara
  from kontrol k
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id
  left join firma tf on tf.firma_id = k.talep_eden_firma_id
  left join rapor r on r.kontrol_id = k.kontrol_id;
```

**Kullanımda.** Arama kutusuna yazılan metin istemcide de aynı kurallarla sadeleştirilir, adres kısaltmaları açılır ve sözcüklere bölünür. Her sözcük için supabase-js'in `.ilike('ara', '%sözcük%')` filtresi eklenir; PostgREST bunları `AND` ile birleştirip aşağıdaki sorguyu üretir. Sayfalama `LIMIT/OFFSET` ile, toplam sayı `count: 'exact'` ile alınır. Arşiv ekranında dönem ve talep kaynağı filtreleri de aynı biçimde eklenir.

```sql
-- Kontroller ekranında "Mehmet Yılmaz" araması (onay mühendisi oturumu, RLS altında)
select kontrol_id, kontrol_turu, durum, adres_ham, yapan, rapor_no
  from v_kontrol_liste
 where ara ilike '%mehmet%' and ara ilike '%yilmaz%'
 order by muayene_tarihi desc
 limit 25 offset 0;
```

Tablo: v_kontrol_liste Arama Örneği

| kontrol_id | kontrol_turu | durum | adres_ham | yapan | rapor_no |
|---|---|---|---|---|---|
| 7 | MONTAJ | ACIK | Atatürk Mah. Gül Sk. No:5 | Mehmet Yılmaz | — |
| 3 | PROJE | TAMAMLANDI | Atatürk Mah. Gül Sk. No:5 | Mehmet Yılmaz | B-PR-202600001 |
| 8 | PERIYODIK | TAMAMLANDI | Vişnelik Zeytin Sk. No:12 | Mehmet Yılmaz | B-PE-202500042 |

Arşivden aktarılan 8 numaralı kontrol, Excel satırındaki "muayeneyi yapan" adının sistemdeki personelle eşleştirilmesi sayesinde aynı aramada bulunmaktadır. `ILIKE '%…%'` araması B-tree dizinini kullanamaz; bu nedenle arama sütunu görünümde hesaplanmakta, ekranlarda sonuçlar 25–50 satırlık sayfalarla getirilmektedir. Büyük veriyle başarım yalnız PGlite üzerinde ölçülmüş, canlı ortamda ölçülmemiştir.
