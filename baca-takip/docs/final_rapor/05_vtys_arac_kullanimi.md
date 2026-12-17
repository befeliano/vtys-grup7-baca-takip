# 5. VTYS Araç Kullanımı

```degisiklik
* v3.1'in 8.5 (tetikleyiciler), 8.6 (saklı yordamlar) ve 8.10 (testler) kısımları ile 7.3'teki hata kodu açıklaması bu bölümde birleştirilmiş; her yordam ve tetikleyici için amaç, kod, tetiklendiği ekran ve örnek hata iletisi verilmiştir.
* Eklenen tetikleyiciler (53 → 57; tetikleyici fonksiyonu 20 → 24): 0011 ile baca statüsü kilidi (tg_04_statu_kilit), kontrol sonucu/durumu kilidi ve aynı gün aynı tür kontrol yasağı (tg_04_butunluk), rapor tarihi kuralları (tg_04_tarih); 0012 ile imzalı PDF'in onaylı rapora otomatik bağlanması (tg_93_imzali_pdf, tg_06_imzali_pdf).
* Değişen yordamlar: sp_taslak_esitle her çevrimdışı gönderim için ayrı eşitleme kimliği kullanmaktadır (aynı kontrolde ikinci çevrimdışı düzenlemenin kaybolması hatası giderildi); sp_kontrol_kaydet kontrol ayrıntılarındaki değişikliği işlem günlüğüne tek özet satırı olarak yazmaktadır; sp_arsiv_satiri_aktar muayeneyi yapan personeli ve talep kaynağını eşleştirmektedir; fn_kontrol_sonuc_hesapla istemciye kapatılmıştır.
* Hata ayıklama: tüm adlı CHECK ve tekillik kısıtları için Türkçe ileti, adsız CHECK kısıtları için sütun adından ileti üretimi ve 40001/40P01 hatalarında yeniden deneme eklenmiştir. Test sayıları 49 → 52 (iş kuralı testleri 24 → 27), tarayıcı senaryosu 28 → 29 adımdır.
* 17.12.2026'da eklenen (0013–0016): `sp_hata_kaydet` (reddedilen denemeler), `sp_adres_anahtarlarini_yenile` ve `tg_95_anahtar_yenile` (kısaltma → adres anahtarı), `fn_vt_nesneleri` ve `fn_vt_nesne_kullanim` (Veri tabanı nesneleri ekranı), sınıf sunumu için geçici `sp_test_verisi_yukle` ve `sp_tum_verileri_sifirla`, `sp_arsiv_satiri_aktar`'ın cihaz/hat/firma yazan sürümü; VT015 hata kodu; her yordam, fonksiyon ve tetikleyiciye "Kullanıldığı yer" açıklaması (COMMENT). Testler 52 → 69.
* v3.0'a ve birinci sunuma göre: v3.0'da yalnız gereksinim olarak tanımlanan iş kuralları (VG-50 – VG-104) finalde tetikleyici, saklı yordam ve kısıt olarak gerçeklenmiş ve otomatik testlerle sınanmıştır.
```

Sistemin temel tasarım kararı, iş kurallarının uygulamada değil veri tabanında tutulmasıdır. Süreç sırası, onaylı kaydın değiştirilememesi, sonucun ölçümden türetilmesi, ikinci göz ilkesi ve rol yetkileri tetikleyici, saklı yordam ve kısıtlarla zorlanır. Arayüz bu kuralları kullanıcıya erken göstermek için tekrar edebilir, ancak arayüz atlanıp REST arayüzüne doğrudan istek gönderilse bile kural veri tabanında çalışır. Bu bölümde saklı yordamlar, tetikleyiciler, hata yönetimi ve bunları sınayan testler verilmiştir.

## 5.1 Saklı Yordamlar

### 5.1.1 Genel Yapı

Veri tabanında 58 fonksiyon ve yordam bulunmaktadır (tetikleyici fonksiyonları hariç). Bunların 21'i birden çok tabloyu değiştiren iş akışı yordamıdır ve `sp_` önekiyle adlandırılmıştır; kalan 37'si sorgu (`fn_istatistik` vb., bkz. Bölüm 4), normalizasyon (`fn_tr_sade`, `fn_adres_normalize`) ve yetki yardımcısıdır (`fn_aktif_mi`, `fn_yetki_zorunlu`). Supabase'de saklı yordamlar PostgreSQL fonksiyonu olarak yazılır ve PostgREST üzerinden `supabase.rpc('sp_...', parametreler)` ile çağrılır. Yordamların ortak özellikleri:

* **Tek işlem:** Yordamın tüm adımları tek bir işlem (transaction) içinde çalışır; herhangi bir adım hata verirse yapılan bütün değişiklikler geri alınır.
* **`SECURITY DEFINER` ve açık yetki denetimi:** İstemcinin doğrudan yazamadığı tablolara (`rapor`, `kullanici`, `rapor_numara_sayaci` vb.) yalnız yordamlar yazar. Bu nedenle yordamlar sahibinin yetkisiyle çalışır ve ilk satırda `fn_yetki_zorunlu(...)` ile çağıranın onaylı ve yetkili olduğunu denetler.
* **Sabit `search_path`:** Her yordam `set search_path = public` ile tanımlanmıştır; böylece `SECURITY DEFINER` fonksiyonlarında başka şemadaki aynı adlı nesnelerin araya girmesi önlenir.
* **Anlamlı hata kodu:** Kurala aykırı durumda `RAISE EXCEPTION ... USING ERRCODE = 'VT0xx'` ile uygulamaya özgü bir SQLSTATE ve Türkçe ileti döner (bkz. Bölüm 5.3).

```sql
create or replace function fn_yetki_zorunlu(variadic p_roller kullanici_rol[]) returns bigint
language plpgsql stable security definer set search_path = public as $$
declare v_id bigint; v_durum kullanici_durum; v_rol kullanici_rol; v_aktif boolean;
begin
  select kullanici_id, durum, rol, aktif_mi into v_id, v_durum, v_rol, v_aktif
    from kullanici where auth_kullanici_id = auth.uid();
  if v_id is null or v_durum <> 'AKTIF' or not v_aktif then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not (v_rol = any (p_roller)) then
    raise exception 'Bu işlem için yetkiniz yok (rol: %).', v_rol using errcode = 'VT006';
  end if;
  return v_id;
end $$;
```

Tablo: Saklı Yordamlar

| Yordam | Yetkili rol | Ekran ve işlem | Başlıca hata kodları |
|---|---|---|---|
| `sp_giris()` | Oturum açan herkes (onay bekleyen dahil) | Uygulama açılışı; durum, rol ve personel bilgisini döndürür | — |
| `sp_ilk_yonetici_ata(eposta, ad, soyad, firma)` | Yalnız `service_role` (kurulum) | Supabase SQL düzenleyicisinden bir kez | VT009, VT014 |
| `sp_kullanici_onayla(kullanici, personel, rol)` | Yönetici | Kullanıcılar → Onayla | VT006, VT014 |
| `sp_kullanici_reddet(kullanici)` | Yönetici | Kullanıcılar → Reddet | VT006 |
| `sp_kullanici_rol_degistir(kullanici, rol)` | Yönetici | Kullanıcılar → rol değişikliği | VT006, VT009 |
| `sp_kullanici_durum_ayarla(kullanici, aktif)` | Yönetici | Kullanıcılar → pasife alma / etkinleştirme | VT006, VT009 |
| `sp_bina_birlestir(kaynak, hedef)` | Yönetici | Bina ayrıntısı → Birleştir | VT010 |
| `sp_kontrol_kaydet(jsonb)` | Muayene ve onay mühendisi | Yeni kontrol → Kontrolü başlat; Kontrol formu → Kaydet | VT001, VT002, VT004, VT007, VT008, VT013; `CAKISMA` sonucu |
| `sp_taslak_esitle(jsonb, cihaz, zaman)` | Muayene ve onay mühendisi | Bağlantı gelince çevrimdışı kuyruktan otomatik | VT011; `HATA`/`CAKISMA` sonucu |
| `sp_rapor_olustur(kontrol)` | Muayene ve onay mühendisi | Kontrol formu → Kaydet ve rapor taslağı oluştur | VT003, VT004, VT011 |
| `sp_rapor_no_uret(tip, yıl)` | Yalnız yordamların içinden | Rapor taslağı ve arşiv aktarımı sırasında | — |
| `sp_raporu_onayla(rapor)` | Onay mühendisi (hazırlayan dışında) | Rapor önizleme → Onayla | VT003, VT004, VT006, VT011 |
| `sp_revizyon_ac(rapor, gerekçe)` | Muayene ve onay mühendisi | Rapor önizleme → Revizyon aç | VT012 |
| `sp_kontrol_iptal(kontrol, gerekçe)` | Muayene ve onay mühendisi | Kontrol formu → İptal et | VT003, VT004 |
| `sp_arsiv_satiri_aktar(aktarım, satır, ham, …)` | Büro personeli | Geçmiş rapor aktarımı → "n satırı aktar" | VT011; satır `HATALI` |
| `sp_arsiv_elle_esle(satır, bina)` | Büro personeli | Geçmiş rapor aktarımı → bekleyen satırı binaya bağla | VT011 |
| `sp_hatirlatma_planla(gün)` | Yönetici; zamanlanmış görev (`service_role`) | Periyodik takvim → Hatırlatma e-postalarını kuyruğa al | VT006 |

### 5.1.2 Kontrolün Kaydedilmesi (sp_kontrol_kaydet)

**Amaç.** Bir kontrolü ve bütün ayrıntılarını (madde sonuçları, çekiş hesabı ve yük değerleri, sızdırmazlık testi, standartlar, notlar) tek çağrıda, tek işlem içinde eklemek veya güncellemek. Aynı yordam çevrimiçi kayıt ve çevrimdışı eşitleme tarafından ortak kullanılır.

**Önemli kısımlar.** Yordam, istemcinin okuduğu sürümü (`beklenen_surum`) sunucudakiyle karşılaştırır; farklıysa kayda dokunmadan `CAKISMA` döndürür. Ayrıntı tabloları "sil ve yeniden ekle" yöntemiyle güncellenir; ancak her ekleme, ilgili tablonun kilit ve tür uyumu tetikleyicilerinden geçer. Kontrol yeni açılıyorsa türüne göre varsayılan standartlar eklenir. Son olarak ayrıntıların kayıttan önceki ve sonraki JSON özeti karşılaştırılır; değiştiyse işlem günlüğüne tek bir `kontrol_ayrinti` satırı yazılır.

```sql
create or replace function sp_kontrol_kaydet(p_payload jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');
  k jsonb := coalesce(p_payload -> 'kontrol', '{}'::jsonb);
  v_beklenen int := nullif(p_payload ->> 'beklenen_surum', '')::int; …
begin
  …
  if v_id is null then
    v_ilk := true;
    v_yeni := jsonb_populate_record(null::kontrol, k);
    insert into kontrol (baca_id, musteri_id, kontrol_turu, …, istemci_kimligi, olusturan_kullanici_id)
    values (v_yeni.baca_id, v_yeni.musteri_id, v_yeni.kontrol_turu, …, v_istemci, v_kul)
    returning kontrol_id into v_id;
  else
    select * into v_mevcut from kontrol where kontrol_id = v_id for update;
    if v_beklenen is not null and v_beklenen <> v_mevcut.surum then
      return jsonb_build_object('sonuc', 'CAKISMA', 'kontrol_id', v_id, 'sunucu_surumu', v_mevcut.surum,
        'mesaj', 'Kayıt başka bir cihazda veya kullanıcıda değiştirilmiş.');
    end if;
    if v_mevcut.durum <> 'ACIK' then
      raise exception 'Yalnızca açık kontrol düzenlenebilir.' using errcode = 'VT004';
    end if;
    v_detay_once := fn_kontrol_detay_ozeti(v_id);
    update kontrol set musteri_id = v_yeni.musteri_id, … where kontrol_id = v_id;
  end if;
  if p_payload ? 'madde_sonuclari' then
    delete from kontrol_madde_sonucu where kontrol_id = v_id;
    insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_id, (e ->> 'madde_id')::smallint, (e ->> 'sonuc')::madde_sonucu, nullif(e ->> 'aciklama', '')
      from jsonb_array_elements(p_payload -> 'madde_sonuclari') e;
  end if;
  …                                   -- çekiş hesabı ve yükler, sızdırmazlık, standartlar, notlar
  v_detay_sonra := fn_kontrol_detay_ozeti(v_id);
  if v_detay_sonra is distinct from v_detay_once then
    insert into islem_logu (tablo_adi, kayit_anahtari, islem_turu, eski_deger, yeni_deger, kullanici_id)
    values ('kontrol_ayrinti', v_id::text, case when v_ilk then 'INSERT' else 'UPDATE' end::islem_turu,
            v_detay_once, v_detay_sonra, v_kul);
  end if;
  return jsonb_build_object('sonuc', 'BASARILI', 'kontrol_id', v_id, 'surum', v_mevcut.surum);
end $$;
```

**Kullanımda.** Muayene mühendisi Yeni kontrol sihirbazında baca, tür, müşteri ve talep bilgisini seçip "Kontrolü başlat" dediğinde yordam yeni kontrolü açar; Kontrol formunun sekmelerinde (Genel; türe göre Çekiş hesabı, Kontrol listesi veya Sızdırmazlık testi; Standart ve notlar) "Kaydet" dendiğinde aynı yordam güncelleme yapar. Örnek çağrı ve sonuçlar:

```sql
select sp_kontrol_kaydet('{"kontrol": {"baca_id": 1, "musteri_id": 1, "kontrol_turu": "PROJE", "talep_kaynagi": "SAHSI",
                          "muayene_tarihi": "2026-12-10", "yapan_personel_id": 2},
                          "cekis": {"hesap_tarihi": "2026-12-05", "yukler": [{"yuk_durumu": "TAM_YUK", "nominal_guc_kw": 24,
                          "basinc_sarti": 12.5, "negatif_basinc": 8.1, "sicaklik_farki": 15}]}}');
-- {"sonuc": "BASARILI", "kontrol_id": 3, "surum": 1}

-- Aynı baca ve türde ikinci açık kontrol (ertesi gün):
-- ERROR 23505: duplicate key value violates unique constraint "ux_kontrol_tek_acik"
-- Ekranda: "Bu baca için aynı türde açık bir kontrol zaten var."

-- Montaj kontrolünde "uygun değil" işaretli maddeye açıklama yazılmadan kayıt:
-- ERROR 23514: … violates check constraint "ck_madde_aciklama"
-- Ekranda: "\"Uygun değil\" olarak işaretlenen maddede açıklama zorunludur."
```

> Şekil 5.1 Kontrol formunun kontrol listesi sekmesi (ekran_kontrol_listesi.png)

### 5.1.3 Rapor Taslağı ve Numara Üretimi (sp_rapor_olustur, sp_rapor_no_uret)

**Amaç.** Açık bir kontrolden rapor taslağı üretmek: rapora hazırlığı denetlemek, sonucu ölçümlerden türetmek, kesintisiz rapor numarası ve doğrulama kodu vermek.

**Önemli kısımlar.** Sonuç `fn_kontrol_sonuc_hesapla` ile türetilir: proje kontrolünde çekiş hesabının genel sonucu; montaj ve periyodikte kontrol listesindeki "uygun değil" maddeler ve (periyodikte zorunlu) çekiş hesabı; sızdırmazlıkta ölçülen kaçağın izin verilen kaçakla karşılaştırması esas alınır. Eksik veri varsa VT011, "uygun değil" sonuçta açıklama yoksa VT003 döner. Bu fonksiyonun istemci tarafından doğrudan çağrılması 0011 ile kapatılmıştır. Rapor numarası, eşzamanlı iki istekte bile aynı numarayı vermeyecek biçimde tek bir `INSERT … ON CONFLICT … RETURNING` ifadesiyle üretilir; sayaç satırı güncelleme sırasında kilitlendiği için ikinci işlem birincinin bitmesini bekler.

```sql
create or replace function sp_rapor_no_uret(p_tip rapor_tipi, p_yil int) returns varchar
language plpgsql security definer set search_path = public as $$
declare v_sira int; v_onek text;
begin
  insert into rapor_numara_sayaci as s (rapor_tipi, yil, son_sira) values (p_tip, p_yil, 1)
  on conflict (rapor_tipi, yil) do update set son_sira = s.son_sira + 1
  returning s.son_sira into v_sira;
  v_onek := case p_tip when 'RPR001' then 'B-PR-' when 'RPR002' then 'B-M-' when 'RPR003' then 'B-PE-' else 'B-S-' end;
  return v_onek || p_yil::text || lpad(v_sira::text, 5, '0');        -- örnek: B-PR-202600001
end $$;

create or replace function sp_rapor_olustur(p_kontrol_id bigint) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'); …
begin
  select * into k from kontrol where kontrol_id = p_kontrol_id for update;
  if k.durum <> 'ACIK' then raise exception 'Yalnızca açık kontrolden rapor üretilir.' using errcode = 'VT004'; end if;
  …
  v_sonuc := fn_kontrol_sonuc_hesapla(p_kontrol_id);       -- VT011 / VT003 burada doğar
  update kontrol set sonuc = v_sonuc where kontrol_id = p_kontrol_id;
  v_tip := fn_rapor_tipi_of(k.kontrol_turu);
  v_no  := sp_rapor_no_uret(v_tip, extract(year from current_date)::int);
  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, dogrulama_kodu)
  values (p_kontrol_id, v_no, v_tip, current_date, fn_dogrulama_kodu())
  returning rapor_id into v_id;
  return v_id;
end $$;
```

**Kullanımda.** Kontrol formunun "Özet ve rapor" sekmesinde eksikler listelenir; eksik yoksa "Kaydet ve rapor taslağı oluştur" düğmesi etkinleşir. Düğmeye basıldığında yordam çağrılır ve kullanıcı rapor önizlemesine yönlendirilir. Örnekte proje kontrolünden `B-PR-202600001` numaralı TASLAK rapor oluşmuştur. Kontrol listesi doldurulmamış bir montaj kontrolü için aynı çağrı şu hatayı vermiştir:

```sql
select sp_rapor_olustur(7);
-- ERROR VT011: Kontrol listesinde 20 madde işaretlenmemiş.
```

> Şekil 5.2 Kontrol özeti ve rapora hazırlık denetimi (ekran_kontrol_ozet.png)

### 5.1.4 Raporun Onaylanması (sp_raporu_onayla)

**Amaç.** Taslak raporu, onay yetkisi olan ve raporu hazırlamamış ikinci bir mühendisin onayıyla kesinleştirmek (ikinci göz ilkesi); onay anındaki bütün bilgileri değişmez bir kopya olarak saklamak; revizyonsa önceki sürümü geçersiz kılmak.

**Önemli kısımlar.** Rapor ve kontrol satırları `FOR UPDATE` ile kilitlenir; böylece iki onay mühendisi aynı anda onaylayamaz. Sonuç onay anında yeniden hesaplanır. `fn_rapor_goruntusu`, bina, baca, cihaz, hat, çekiş, madde, standart, not ve kişi bilgilerini tek sorguda iç içe JSONB olarak toplar. Rapor satırı yalnız bu yordamın açtığı işlem içi bayrakla (`set_config('vt.onay', 'on', true)`) onaylanabilir; `tg_rapor_denetim` tetikleyicisi başka yoldan yapılan onayı reddeder.

```sql
create or replace function sp_raporu_onayla(p_rapor_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('ONAY_MUHENDISI');
  v_per bigint := fn_personel_id(); r rapor%rowtype; k kontrol%rowtype; v_sonuc kontrol_sonucu; v_gor jsonb;
begin
  select * into r from rapor where rapor_id = p_rapor_id for update;
  if r.durum <> 'TASLAK' then raise exception 'Yalnızca taslak rapor onaylanabilir.' using errcode = 'VT004'; end if;
  select * into k from kontrol where kontrol_id = r.kontrol_id for update;
  if not coalesce((select onay_yetkisi from personel where personel_id = v_per), false) then
    raise exception 'Onay yetkiniz tanımlı değil.' using errcode = 'VT006';
  end if;
  if v_per = k.yapan_personel_id then
    raise exception 'Raporu hazırlayan kişi aynı raporu onaylayamaz (ikinci göz ilkesi).' using errcode = 'VT006';
  end if;
  v_sonuc := fn_kontrol_sonuc_hesapla(k.kontrol_id);
  update kontrol set sonuc = v_sonuc, onaylayan_personel_id = v_per, durum = 'TAMAMLANDI' where kontrol_id = k.kontrol_id;
  v_gor := fn_rapor_goruntusu(k.kontrol_id);
  if r.onceki_rapor_id is not null then
    update rapor set durum = 'GECERSIZ' where rapor_id = r.onceki_rapor_id and durum = 'ONAYLANDI';
  end if;
  perform set_config('vt.onay', 'on', true);
  update rapor set durum = 'ONAYLANDI', onay_zamani = now(), veri_goruntusu = v_gor where rapor_id = p_rapor_id;
  perform set_config('vt.onay', 'off', true);
  return jsonb_build_object('rapor_id', p_rapor_id, 'rapor_no', r.rapor_no, 'sonuc', v_sonuc);
end $$;
```

**Kullanımda.** Onay mühendisi Rapor önizleme ekranında "Onayla" düğmesine basar; "Onaydan sonra rapor değiştirilemez; düzeltme ancak revizyonla yapılır" uyarısı onaylandıktan sonra yordam çağrılır. Muayene mühendisinin ekranında bu düğme görünmez; yine de REST üzerinden doğrudan çağrılırsa yordam reddeder. Onay sonrasında rapor A4 görünümünde onaylayanın adıyla ve QR koduyla gösterilir.

```sql
-- muayene mühendisi oturumu:  select sp_raporu_onayla(1);
-- ERROR VT006: Bu işlem için yetkiniz yok (rol: MUAYENE_MUHENDISI).
-- raporu kendisi hazırlayan onay mühendisi:
-- ERROR VT006: Raporu hazırlayan kişi aynı raporu onaylayamaz (ikinci göz ilkesi).
-- başka bir onay mühendisi:
-- {"rapor_id": 1, "rapor_no": "B-PR-202600001", "sonuc": "UYGUN"}
```

> Şekil 5.3 Taslak raporun onay mühendisi tarafından görünümü (ekran_rapor_taslak.png)

Onaylı raporda düzeltme gerekirse `sp_revizyon_ac` kontrolü ve tüm ayrıntılarını kopyalar, aynı rapor numarasının bir sonraki revizyonunu TASLAK olarak açar ve gerekçeyi nota ekler. Yeni revizyon onaylanınca eski sürüm GECERSIZ olur. Bir rapora aynı anda yalnız bir açık revizyon olabilir (VT012 ve `ux_rapor_tek_revizyon`).

### 5.1.5 Geçmiş Rapor Aktarımı (sp_arsiv_satiri_aktar)

**Amaç.** Firmanın Word ve Excel'deki eski raporlarını, Excel/CSV satırı başına bir çağrıyla sisteme aktarmak: adresi var olan binayla eşleştirmek veya yeni bina açmak, müşteriyi ve bacayı bulmak, kontrolü ve onaylı arşiv raporunu oluşturmak. Hatalı bir satır diğer satırları etkilememelidir.

**Önemli kısımlar.** Satırın bütün işlemleri iç içe bir `BEGIN … EXCEPTION … END` bloğundadır. PL/pgSQL bu bloğu bir SAVEPOINT olarak çalıştırır: bloğun içinde herhangi bir hata (tanımsız ilçe, okunamayan tarih, tetikleyicinin reddettiği gelecek tarih vb.) oluşursa yalnız o satırın değişiklikleri geri alınır. Hata iletisi `sqlerrm` ile yakalanıp `aktarim_satiri` tablosuna yazılır ve yordam `HATALI` döndürür. Aktarım sırasında süreç sırası denetiminin eski raporlara uygulanmaması için işlem içi `vt.arsiv` bayrağı kullanılır; bayrak hata durumunda da kapatılır. Sistem biçimindeki eski rapor numarası korunur ve sayaç bu numaranın devamından sürer.

```sql
begin   -- alt işlem (SAVEPOINT): hata olursa bu satırın tüm değişiklikleri geri alınır
  perform set_config('vt.arsiv', 'on', true);
  if strpos(p_ham::text, chr(65533)) > 0 then
    raise exception 'Karakter kodlaması bozuk: dosya UTF-8 olarak kaydedilmemiş.';
  end if;
  select ilce_id into v_ilce from ilce where il_id = v_il and fn_tr_sade(ilce_adi) = fn_tr_sade(p_ham ->> 'ilce');
  if v_ilce is null then
    raise exception 'İlçe "%" % ilinde tanımlı değil; yazımı kontrol edin ya da önce Tanımlar → İlçeler''den ekleyin.', …;
  end if;
  …
  select * into v_aday from fn_benzer_bina_bul(v_ilce, p_ham ->> 'mahalle', …) limit 1;
  if found then
    v_skor := v_aday.skor;
    if v_aday.skor >= v_ayni then v_bina := v_aday.bina_id;
    else v_bina := v_aday.bina_id; v_durum := 'ELLE_ESLESTIRME_BEKLIYOR'; end if;
  end if;
  …                                   -- müşteri, baca, kontrol ve onaylı ARSIV raporu
  perform set_config('vt.arsiv', 'off', true);
exception when others then
  v_durum := 'HATALI'; v_hata := sqlerrm; v_kontrol := null;
  perform set_config('vt.arsiv', 'off', true);
end;
insert into aktarim_satiri (aktarim_id, satir_no, ham_veri, durum, hata_mesaji, bina_id, benzerlik_skoru, olusturulan_kontrol_id)
values (p_aktarim_id, p_satir_no, p_ham, v_durum, v_hata, …)
on conflict (aktarim_id, satir_no) do update set durum = excluded.durum, hata_mesaji = excluded.hata_mesaji, …;
return v_durum;
```

**Kullanımda.** Büro personeli Geçmiş rapor aktarımı ekranında XLSX veya CSV dosyasını seçer; sütunlar eşlenip önizleme gösterildikten sonra "n satırı aktar" düğmesiyle her satır için yordam sırayla çağrılır ve ilerleme çubuğu güncellenir. Sonunda "Aktarım bitti: a başarılı, b elle eşleştirme, c hatalı" bildirimi verilir; elle eşleştirme bekleyen satırlar aynı ekranda bir binaya bağlanabilir (`sp_arsiv_elle_esle`). Dört satırlık örnek aktarımın sonucu:

Tablo: Geçmiş Rapor Aktarımı Örnek Sonucu (aktarim_satiri)

| Satır | Durum | Benzerlik | Hata iletisi |
|---|---|---|---|
| 1 | BASARILI | 1,000 | — (eski numara B-PE-202500042 korundu) |
| 2 | ELLE_ESLESTIRME_BEKLIYOR | 0,778 | — (aynı sokak, farklı daire) |
| 3 | HATALI | — | İlçe "Odunpazar" Eskişehir ilinde tanımlı değil; yazımı kontrol edin ya da önce Tanımlar → İlçeler'den ekleyin. |
| 4 | HATALI | — | Muayene tarihi gelecekte olamaz. |

Dördüncü satırdaki hata yordamın kendisinden değil, kontrol tablosundaki `tg_04_butunluk` tetikleyicisinden gelmiştir; SAVEPOINT sayesinde bu satır için açılmış bina ve müşteri kayıtları da geri alınmış, birinci satırın kaydı etkilenmemiştir.

> Şekil 5.4 Geçmiş rapor aktarımı: sütun eşleme ve önizleme (ekran_aktarim.png)

## 5.2 Tetikleyiciler

### 5.2.1 Genel Yapı

`public` şemasındaki tablolarda 24 fonksiyona bağlı 59 tetikleyici vardır; ayrıca Supabase'in `auth.users` tablosunda, Google ile ilk girişte kullanıcı satırını açan 1 tetikleyici bulunur. PostgreSQL aynı olaydaki BEFORE tetikleyicilerini ad sırasıyla çalıştırdığından adlara sıra numarası verilmiştir:

* `tg_01_…` kilit: onaylı kaydı korur; diğer denetimlerden önce çalışır.
* `tg_02_…` sürüm: eşzamanlı düzenlemeyi yakalar.
* `tg_03_…` iş kuralı denetimi; `tg_04_…` normalizasyon ve 0011 bütünlük kuralları; `tg_05_…`/`tg_06_…` alan güncelleme.
* `tg_9x_…` AFTER tetikleyicileri: türetilen değerler, onay sonrası işlemler ve işlem günlüğü (`tg_99_log` en son).

Tablo: Tetikleyici Grupları

| Grup | Tetikleyici fonksiyonu | Tablolar | Zaman / olay | Sayı |
|---|---|---|---|---|
| Onaylı kayıt kilidi | `tg_kontrol_kilit`, `tg_detay_kilit`, `tg_rapor_kilit`, `tg_log_degistirilemez` | `kontrol`, 6 ayrıntı tablosu, `rapor`, `islem_logu`, `hata_kaydi` | BEFORE INSERT/UPDATE/DELETE | 10 |
| Sürüm denetimi | `tg_surum_denetimi` | `kontrol`, `rapor` | BEFORE UPDATE | 2 |
| İş kuralı denetimi | `tg_kontrol_denetim`, `tg_rapor_denetim`, `tg_baca_denetim`, `tg_detay_tur_denetim`, `tg_madde_aktif_denetim`, `tg_kullanici_denetim` | `kontrol`, `rapor`, `baca`, `cekis_hesabi`, `kontrol_madde_sonucu`, `sizdirmazlik_testi`, `kullanici` | BEFORE INSERT/UPDATE | 8 |
| Bütünlük (0011) | `tg_baca_statu_kilit`, `tg_kontrol_butunluk`, `tg_rapor_tarih` | `baca`, `kontrol`, `rapor` | BEFORE INSERT/UPDATE | 3 |
| Normalizasyon | `tg_bina_normalize`, `tg_musteri_normalize`, `tg_firma_normalize`, `tg_personel_normalize` | `bina`, `musteri`, `firma`, `personel` | BEFORE INSERT/UPDATE | 4 |
| Güncelleme zamanı | `tg_guncelleme_zamani` | 11 tablo | BEFORE UPDATE | 11 |
| Türetme ve onay sonrası | `tg_cekis_genel_sonuc`, `tg_rapor_onay_sonrasi`, `tg_imzali_pdf_bagla` (2 tetikleyici) | `cekis_yuk_degeri`, `rapor`, `ek_dosya` | AFTER (imzalı PDF için rapor tarafında BEFORE UPDATE OF durum) | 4 |
| Adres anahtarı yenileme (0014) | `tg_kisaltma_degisti` | `adres_kisaltma` | AFTER INSERT/UPDATE, deyim düzeyinde | 1 |
| İşlem günlüğü | `tg_islem_logu` | 16 tablo | AFTER INSERT/UPDATE/DELETE | 16 |
| Toplam | 24 fonksiyon | 25 tablo | | 59 |
| Supabase Auth | `tg_auth_yeni_kullanici` | `auth.users` | AFTER INSERT | (+1) |

### 5.2.2 Süreç Sırası (tg_kontrol_denetim)

**Amaç.** Yeni bir bacada proje → montaj → sızdırmazlık sırasının atlanmamasını, mevcut bacada yalnız periyodik kontrol ve sızdırmazlık testi açılmasını sağlamak; zincir bağını (`onceki_kontrol_id`) kendiliğinden kurmak (FR-22, FR-23, FR-25).

**Önemli kısımlar.** Yeni kontrol eklenirken bacanın statüsü okunur. Montaj için onaylı ve "uygun" bir proje, sızdırmazlık için onaylı ve "uygun" bir montaj kontrolü aranır; bulunamazsa VT001 döner, bulunursa yeni kontrol bu kontrole bağlanır. Arşiv aktarımı (`vt.arsiv` bayrağı) ve revizyonlar bu denetimden muaftır.

```sql
if tg_op = 'INSERT' and not v_arsiv and not new.revizyon_mu then
  select baca_statusu, aktif_mi into v_statu, v_baca_aktif from baca where baca_id = new.baca_id;
  if v_statu = 'YENI' then
    if new.kontrol_turu = 'PERIYODIK' then
      raise exception 'Periyodik kontrol yalnızca mevcut bacalarda yapılır; yeni bacada önce proje, montaj ve sızdırmazlık tamamlanmalıdır.' using errcode = 'VT001';
    elsif new.kontrol_turu in ('MONTAJ', 'SIZDIRMAZLIK') then
      select k.kontrol_id into v_onceki_id
        from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
       where k.baca_id = new.baca_id and k.sonuc = 'UYGUN'
         and k.kontrol_turu = case new.kontrol_turu when 'MONTAJ' then 'PROJE'::kontrol_turu else 'MONTAJ'::kontrol_turu end
       order by k.muayene_tarihi desc, k.kontrol_id desc limit 1;
      if v_onceki_id is null then
        raise exception 'Yeni bacada % kontrolünden önce onaylı ve uygun bir % kontrolü bulunmalıdır.', … using errcode = 'VT001';
      end if;
      new.onceki_kontrol_id := coalesce(new.onceki_kontrol_id, v_onceki_id);
    end if;
  elsif new.kontrol_turu in ('PROJE', 'MONTAJ') then
    raise exception 'Mevcut bacada % kontrolü açılamaz; yalnızca periyodik kontrol ve sızdırmazlık testi yapılır.', … using errcode = 'VT001';
  end if;
end if;
```

**Kullanımda.** Yeni kontrol sihirbazı, bacanın geçmişine bakarak yalnız açılabilecek türleri listeler ve "Yeni bacada adımlar atlanamaz" notunu gösterir. Tetikleyici, arayüzün göremediği durumları (örneğin başka bir kullanıcının aynı anda raporu geri çekmesi veya REST arayüzüne doğrudan istek) kapatır; hata ileti olarak ekranda gösterilir. Projesi onaylanmamış yeni bacada montaj açılmak istendiğinde:

```sql
-- ERROR VT001: Yeni bacada montaj kontrolünden önce onaylı ve uygun bir proje kontrolü bulunmalıdır.
-- Proje onaylandıktan sonra açılan montaj kontrolü: kontrol_id = 7, onceki_kontrol_id = 3 (otomatik bağlandı)
```

### 5.2.3 Baca Statüsü Kilidi ve Onay Sonrası (tg_baca_statu_kilit, tg_rapor_onay_sonrasi)

**Amaç.** Kapsam denetiminde, bacanın statüsü elle YENI'den MEVCUT'a çevrilerek süreç sırasının atlanabildiği görülmüştür. 0011 ile statü yalnız sızdırmazlık raporunun "uygun" onayıyla değişebilir hâle getirilmiştir (VG-55, VG-56).

**Önemli kısımlar.** Kilit, değişikliği yapan rolün istemci rolü (`authenticated`, `anon`) olup olmadığına bakar. Statüyü değiştiren `tg_rapor_onay_sonrasi` ise `SECURITY DEFINER` olduğundan sahibinin rolüyle çalışır ve kilide takılmaz. Aynı AFTER tetikleyicisi revizyon onaylandığında önceki sürümü GECERSIZ yapar.

```sql
create or replace function tg_baca_statu_kilit() returns trigger language plpgsql set search_path = public as $$
begin
  if new.baca_statusu is distinct from old.baca_statusu and current_user in ('authenticated', 'anon') then
    raise exception 'Baca durumu elle değiştirilemez; yeni baca, sızdırmazlık raporu onaylanınca kendiliğinden "mevcut" olur.'
      using errcode = 'VT001';
  end if;
  return new;
end $$;

create or replace function tg_rapor_onay_sonrasi() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.durum <> 'ONAYLANDI' or (tg_op = 'UPDATE' and old.durum = 'ONAYLANDI') then return null; end if;
  if new.onceki_rapor_id is not null then
    update rapor set durum = 'GECERSIZ' where rapor_id = new.onceki_rapor_id and durum = 'ONAYLANDI';
  end if;
  if new.rapor_tipi = 'RPR004' then
    select baca_id, sonuc into v_baca, v_sonuc from kontrol where kontrol_id = new.kontrol_id;
    if v_sonuc = 'UYGUN' then
      update baca set baca_statusu = 'MEVCUT' where baca_id = v_baca and baca_statusu = 'YENI';
    end if;
  end if;
  return null;
end $$;
```

**Kullanımda.** Baca ayrıntısındaki düzenleme formunda statü alanı yalnız ilk kayıtta gösterilir. Sızdırmazlık raporu Rapor önizleme ekranında onaylandığında baca ayrıntısındaki etiket kendiliğinden "Mevcut" olur ve sihirbaz artık periyodik kontrol önerir. REST üzerinden statü değiştirilmek istendiğinde:

```sql
-- muayene mühendisi oturumu: update baca set baca_statusu = 'MEVCUT' where baca_id = 1;
-- ERROR VT001: Baca durumu elle değiştirilemez; yeni baca, sızdırmazlık raporu onaylanınca kendiliğinden "mevcut" olur.
```

Aynı 0011 migrasyonundaki `tg_kontrol_butunluk`, istemcinin kontrolü sonuçlu açmasını veya sonucunu/durumunu doğrudan değiştirmesini ("Kontrol açık ve sonuçsuz açılır; sonuç rapor onayında belirlenir.") ve aynı bacaya aynı gün aynı türde ikinci kontrol açılmasını ("Bu bacada aynı gün aynı türde bir kontrol zaten kayıtlı.") engeller.

### 5.2.4 Onaylı Rapor Kilidi (tg_rapor_kilit, tg_kontrol_kilit, tg_detay_kilit)

**Amaç.** Onaylanmış raporun, kontrolünün ve kontrolün altı ayrıntı tablosundaki satırlarının değiştirilememesi ve silinememesi; düzeltmenin yalnız revizyonla yapılması (VG-31, VG-45).

**Önemli kısımlar.** Rapor kilidi, satırın eski ve yeni hâlini JSONB'ye çevirip değişmesine izin verilen alanları (`durum`, `imzali_pdf_dosya_id`, `surum`, `guncelleme_zamani`) çıkardıktan sonra karşılaştırır. Böylece onaylı rapora sonradan imzalı PDF bağlanabilir ve rapor GECERSIZ yapılabilir, ama içeriği değişemez. Ayrıntı kilidi tek fonksiyondur; tetikleyici argümanıyla (`'kontrol'` veya `'hesap'`) altı tabloya bağlanır.

```sql
create or replace function tg_rapor_kilit() returns trigger language plpgsql as $$
begin
  if tg_op = 'DELETE' then
    if old.durum <> 'TASLAK' then
      raise exception 'Onaylanmış veya geçersiz rapor silinemez.' using errcode = 'VT004';
    end if;
    return old;
  end if;
  if old.durum = 'GECERSIZ' then
    raise exception 'Geçersiz kılınmış rapor değiştirilemez.' using errcode = 'VT004';
  end if;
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
create trigger tg_01_kilit before insert or update or delete on cekis_yuk_degeri
  for each row execute function tg_detay_kilit('hesap');
```

**Kullanımda.** Onaylı bir raporun kontrol formu salt okunur açılır ve formda "Kaydet" düğmesi bulunmaz; düzeltme için Rapor önizlemede "Revizyon aç" kullanılır. Kilit, arayüz dışından yapılan denemelerde de çalışır:

```sql
update rapor set rapor_tarihi = '2026-12-11' where rapor_id = 1;
-- ERROR VT004: Onaylanmış raporun içeriği değiştirilemez; revizyon açın.
update kontrol set sonuc_aciklamasi = 'x' where kontrol_id = 3;
-- ERROR VT004: Onaylanmış raporun kontrol kaydı değiştirilemez; revizyon açın.
delete from cekis_yuk_degeri;
-- ERROR VT004: Onaylanmış raporun ayrıntıları değiştirilemez; revizyon açın.
```

0012 ile eklenen `tg_imzali_pdf_bagla`, kontrole "imzalı rapor" türünde dosya eklendiğinde dosyayı geçerli onaylı rapora bağlar; dosya onaydan önce yüklenmişse onay anında bağlar. Bu tetikleyici PGlite testinde sınanmıştır; Storage'a gerçek dosya yükleme canlı ortamda henüz denenmemiştir.

### 5.2.5 İşlem Günlüğü (tg_islem_logu)

**Amaç.** Kim, ne zaman, hangi kaydın hangi alanını değiştirdi sorusunu yanıtlamak (VG-38, VG-100). Günlük, uygulamadan bağımsız olarak veri tabanında tutulur ve değiştirilemez.

**Önemli kısımlar.** Tek bir AFTER tetikleyici fonksiyonu 16 tabloya bağlanır; birincil anahtar sütununun adı tetikleyici argümanıyla verilir. Eski ve yeni satır JSONB olarak saklanır; raporun büyük değişmez kopyası (`veri_goruntusu`) günlüğe yazılmaz. Yalnız `surum` ve `guncelleme_zamani` değişmişse satır yazılmaz. `islem_logu` tablosundaki `tg_01_degistirilemez` tetikleyicisi her güncelleme ve silme girişimini reddeder.

```sql
create or replace function tg_islem_logu() returns trigger language plpgsql security definer set search_path = public as $$
declare v_eski jsonb; v_yeni jsonb; v_pk text;
begin
  if tg_op <> 'INSERT' then v_eski := to_jsonb(old) - 'veri_goruntusu'; end if;
  if tg_op <> 'DELETE' then v_yeni := to_jsonb(new) - 'veri_goruntusu'; end if;
  if tg_op = 'UPDATE' and (v_eski - 'surum' - 'guncelleme_zamani') = (v_yeni - 'surum' - 'guncelleme_zamani') then
    return null;
  end if;
  v_pk := coalesce(v_yeni, v_eski) ->> tg_argv[0];
  insert into islem_logu (tablo_adi, kayit_anahtari, islem_turu, eski_deger, yeni_deger, kullanici_id)
  values (tg_table_name, v_pk, tg_op::islem_turu, v_eski, v_yeni, fn_kullanici_id());
  return null;
end $$;
```

**Kullanımda.** Yönetici, İşlem günlüğü ekranında kayıtları tablo ve işlem türüne göre süzer; bir satır açıldığında eski ve yeni değerler alan alan karşılaştırmalı gösterilir. Kontrol ayrıntıları (madde sonuçları, çekiş, sızdırmazlık vb.) satır satır değil, `sp_kontrol_kaydet`'in yazdığı tek `kontrol_ayrinti` özet satırıyla izlenir; böylece 20 maddenin her kaydında 20 ayrı günlük satırı oluşmaz. Örnek akışta (kurulum, bir proje kontrolü ve onayı) günlüğe `kontrol` için 1 ekleme ve 2 güncelleme, `kontrol_ayrinti` için 1 ekleme, `rapor` için 1 ekleme ve 1 güncelleme yazılmıştır. Günlüğü değiştirme girişimi:

```sql
update islem_logu set tablo_adi = 'x';
-- ERROR VT004: İşlem günlüğü değiştirilemez ve silinemez.
```

> Şekil 5.5 İşlem günlüğü ekranı (ekran_gunluk.png)

## 5.3 Hata Ayıklama ve Hata Yönetimi

### 5.3.1 Uygulamaya Özgü Hata Kodları (VT001–VT015)

PostgreSQL, `RAISE EXCEPTION … USING ERRCODE` ile beş karakterlik özel SQLSTATE kodu tanımlanmasına izin verir. Sistemde iş kuralı ihlalleri için VT001–VT015 kodları kullanılmıştır (`0004_fonksiyonlar.sql` başındaki tablo). Kod, istemcinin hatayı türüne göre ayırt etmesini; ileti ise kullanıcının ne yapması gerektiğini anlamasını sağlar. İletiler doğrudan koddan alınmıştır; `%` işaretleri çalışma anında değerle doldurulur.

Tablo: Uygulamaya Özgü Hata Kodları ve Örnek İletiler

| Kod | Anlamı | Örnek ileti (koddan) | Doğduğu yer |
|---|---|---|---|
| VT001 | Süreç sırası, değiştirilemez alan | Yeni bacada montaj kontrolünden önce onaylı ve uygun bir proje kontrolü bulunmalıdır. | `tg_kontrol_denetim`, `tg_baca_statu_kilit`, `tg_kontrol_butunluk` |
| VT002 | Tarih tutarsızlığı | Muayene tarihi gelecekte olamaz. / Rapor tarihi muayene tarihinden önce olamaz. | `tg_kontrol_denetim`, `tg_kontrol_butunluk`, `tg_rapor_tarih`, `tg_baca_denetim` |
| VT003 | Sonuç–açıklama tutarsızlığı | "Uygun değil" sonuçlar için sonuç açıklaması zorunludur. | `fn_kontrol_sonuc_hesapla`, `sp_kontrol_iptal` |
| VT004 | Onaylı kayıt değiştirilemez | Onaylanmış raporun içeriği değiştirilemez; revizyon açın. | Kilit tetikleyicileri, `tg_kontrol_butunluk`, yordamlar |
| VT005 | Rapor tipi–kontrol türü uyumsuz | Rapor tipi (RPR002) kontrol türüyle (PROJE) uyuşmuyor. | `tg_rapor_denetim` |
| VT006 | Yetki, MYK belgesi, onay yetkisi | Raporu hazırlayan kişi aynı raporu onaylayamaz (ikinci göz ilkesi). | `fn_yetki_zorunlu`, `sp_raporu_onayla`, `tg_baca_denetim`, `tg_kontrol_denetim` |
| VT007 | Kalibrasyon geçersiz | Ölçüm cihazının kalibrasyonu 365 günden eskidir (…). | `tg_detay_tur_denetim` |
| VT008 | Ayrıntı–kontrol türü uyumsuz | Sızdırmazlık kontrolüne çekiş hesabı eklenemez. | `tg_detay_tur_denetim`, `tg_madde_aktif_denetim` |
| VT009 | Son yönetici korunur | Sistemdeki son aktif yönetici pasife alınamaz veya rolü değiştirilemez. | `tg_kullanici_denetim`, `sp_ilk_yonetici_ata` |
| VT010 | Bina birleştirme hatası | Kaynak ve hedef bina aynı olamaz. | `sp_bina_birlestir` |
| VT011 | Rapor için eksik veri | Kontrol listesinde 20 madde işaretlenmemiş. / Periyodik kontrol için çekiş hesabı ve yük değerleri girilmelidir. | `fn_kontrol_sonuc_hesapla`, aktarım ve eşitleme yordamları |
| VT012 | Revizyon kuralı | Bu raporun açık bir revizyonu zaten var. | `sp_revizyon_ac`, `tg_rapor_denetim`, `tg_kontrol_denetim` |
| VT013 | Sürüm çakışması | Kayıt siz düzenlerken başka biri tarafından değiştirildi (sürüm 1 ≠ 2). Sayfayı yenileyin. | `tg_surum_denetimi` |
| VT014 | Onaylanmamış kullanıcı | Hesabınız henüz yönetici tarafından onaylanmadı. | `fn_yetki_zorunlu`, `fn_rapor_onizleme`, `sp_ilk_yonetici_ata`, `sp_hata_kaydet` |
| VT015 | Sınıf sunumu aracı koşulu (geçici) | Test verisi zaten yüklü. / Onay metni hatalı. | `sp_test_verisi_yukle`, `sp_tum_verileri_sifirla` |

### 5.3.2 SQLSTATE'in Türkçe İletiye Çevrilmesi

Supabase istemcisi hatayı `{code, message}` biçiminde döndürür. `web/js/data/api.js` dosyasındaki `cevir` fonksiyonu her hatayı aynı sırayla ele alır:

1. Kod `VT` ile başlıyorsa veri tabanının Türkçe iletisi olduğu gibi gösterilir.
2. İletide bir kısıt adı geçiyorsa (`constraint "ck_madde_aciklama"`), `KISIT` sözlüğünden o kısıta yazılmış ileti gösterilir. Sözlükte 24 adlı CHECK kısıtı, tekillik kısıtı ve benzersiz dizin için ileti bulunmaktadır.
3. Adı verilmemiş CHECK kısıtları PostgreSQL'de `<tablo>_<sütun>_check` biçiminde adlandırılır. Bu adlardan tablo ve sütun ayrıştırılır ve "\"Çap\" için girilen değer izin verilen aralıkta veya biçimde değil." gibi bir ileti üretilir; telefon ve e-posta kısıtları için biçim örneği verilir.
4. Kalan standart kodlar genel iletilere çevrilir.

Tablo: Standart SQLSTATE Kodlarının Karşılıkları

| SQLSTATE | PostgreSQL anlamı | Kullanıcıya gösterilen ileti |
|---|---|---|
| 23505 | unique_violation | Kısıta özel ileti; yoksa "Bu kayıt zaten var." |
| 23514 | check_violation | Kısıta özel ileti; adsız kısıtta sütun adından üretilen ileti |
| 23503 | foreign_key_violation | İlişkili bir kayıt bulunamadı ya da bu kayıt başka yerde kullanılıyor. |
| 23502 | not_null_violation | Zorunlu alan boş: (sütun adı) |
| 22001 | string_data_right_truncation | Girilen metin alan için çok uzun. |
| 42501 | insufficient_privilege, RLS ihlali | Bu işlem için yetkiniz yok. |
| 40001, 40P01 | serialization_failure, deadlock_detected | Kullanıcıya gösterilmeden önce yeniden denenir (aşağıda) |
| Ağ hatası | — | Sunucuya ulaşılamıyor. İnternet bağlantınızı kontrol edin. |

Eşzamanlı işlemlerde PostgreSQL, serileştirme hatası (40001) veya kilitlenme (40P01) durumunda işlemlerden birini geri alır. Bu hatalar geçicidir; aynı işlem tekrar çalıştırıldığında genellikle başarılı olur. Bu nedenle `rpc` yardımcısı yalnız bu iki kodda işlemi kısa bir beklemeden sonra (150 ms, 300 ms) en çok iki kez daha dener; diğer hatalar hemen kullanıcıya bildirilir. Yordamlar tek işlem olduğundan yeniden deneme yarım kalmış bir değişiklik bırakmaz. Bu yeniden deneme mantığı kodda bulunmaktadır; ancak çok kullanıcılı eşzamanlı kullanım canlı ortamda henüz sınanmamıştır.

### 5.3.3 Satır Başına SAVEPOINT

Toplu işlemde tek bir hatalı satırın bütün işlemi geri almasını önlemek için geçmiş rapor aktarımında her satır kendi alt işleminde (SAVEPOINT) çalıştırılır (bkz. Bölüm 5.1.5). Yakalanan hata iletisi kaybolmaz; `aktarim_satiri.hata_mesaji` sütununa yazılır ve `ck_aktarim_hata` kısıtı HATALI satırda iletinin boş olmamasını zorunlu kılar. Böylece büro personeli hangi satırın neden aktarılamadığını aynı ekranda görür, dosyayı düzeltip yalnız o satırları yeniden gönderebilir; aynı satır numarası `ON CONFLICT` ile güncellenir.

`sp_taslak_esitle` de aynı yöntemi kullanır: `sp_kontrol_kaydet` çağrısı bir `BEGIN … EXCEPTION` bloğundadır. Hata olursa kontrolün değişiklikleri geri alınır, fakat hata iletisi ve SQLSTATE kodu `esitleme_kaydi` tablosuna yazılır ve istemciye `{"sonuc": "HATA", "mesaj": …, "kod": …}` olarak döner.

### 5.3.4 Çevrimdışı Eşitlemede Tekrar ve Çakışma

Sahada bağlantı kopabileceği için kontrol formu çevrimdışı kaydedilebilir. Kayıt, tekil bir eşitleme kimliği (uuid) ve okunduğu andaki sürüm numarasıyla tarayıcının IndexedDB kuyruğuna yazılır; bağlantı gelince kuyruk sırayla `sp_taslak_esitle`'ye gönderilir. Üç durum ayrı ayrı ele alınır:

* **Tekrar gönderim:** Bağlantı yanıt gelmeden kesilirse istemci aynı taslağı yeniden gönderir. `esitleme_kaydi.istemci_kimligi` tekil olduğundan yordam önceki başarılı sonucu bulur ve yeni kayıt açmadan `{"tekrar": true}` döndürür.
* **Çakışma:** Kayıt bu arada başka bir cihazda değiştirilmişse sunucudaki sürüm farklıdır; yordam üzerine yazmaz, `CAKISMA` döndürür. Taslak "Çevrimdışı taslaklar" ekranında kullanıcıya bırakılır.
* **Hata:** Kural ihlali varsa taslak HATA olarak işaretlenir ve ileti aynı ekranda gösterilir.

```sql
select sp_taslak_esitle('{"esitleme_kimligi": "1111…", "kontrol": {"kontrol_id": 7, "sonuc_aciklamasi": "saha notu"},
                          "beklenen_surum": 1}', 'Edge', now());
-- 1. gönderim:  {"sonuc": "BASARILI", "kontrol_id": 7, "surum": 2}
-- aynı kimlikle 2. gönderim:  {"sonuc": "BASARILI", "tekrar": true, "kontrol_id": 7}
-- başka kimlik, eski sürüm (1) ile:
--   {"sonuc": "CAKISMA", "kontrol_id": 7, "sunucu_surumu": 2, "mesaj": "Kayıt başka bir cihazda veya kullanıcıda değiştirilmiş."}
-- doğrudan eski sürümle güncelleme (tg_02_surum):
--   ERROR VT013: Kayıt siz düzenlerken başka biri tarafından değiştirildi (sürüm 1 ≠ 2). Sayfayı yenileyin.
```

Bu mekanizmada final öncesinde bir hata bulunmuş ve giderilmiştir. Eşitleme tekrarı başlangıçta kontrolün kalıcı `istemci_kimligi` alanıyla tanınıyordu; bu nedenle aynı kontrolde art arda yapılan ikinci çevrimdışı düzenleme "zaten gönderildi" sayılıp sunucuya yazılmıyordu. Düzeltmede her gönderime kendi `esitleme_kimligi` verilmiştir; kontrolün `istemci_kimligi` yalnız yeni kontrolün iki kez açılmasını önlemek için kullanılmaktadır. Hata, iş kuralı testlerine ve tarayıcı senaryosuna eklenen adımlarla yeniden oluşmaması için sınanmaktadır.

### 5.3.5 Geliştirme Sırasında Kullanılan Hata Ayıklama Yöntemleri

* **İşlem günlüğü:** Beklenmeyen bir değişikliğin hangi kullanıcıdan ve hangi alandan geldiği `islem_logu` üzerinden izlenmiştir.
* **Hata kodu ile test:** Testlerde hatanın iletisi değil SQLSTATE kodu (ör. `VT004`, `23505`) beklenmiştir; böylece ileti metni değişse de kuralın çalıştığı sınanır.
* **RLS altında deneme:** Test ortamında `set role authenticated` ve JWT taklidiyle her sorgu ilgili kullanıcının yetkisiyle çalıştırılmış, yetki açıkları bu yolla bulunmuştur.
* **`RAISE NOTICE`:** Storage şeması bulunmayan test ve demo ortamlarında depolama migrasyonu hata vermek yerine bilgi iletisiyle atlanır.

Testlerin geliştirme sırasında yakaladığı hatalardan bazıları: `+90 532 …` biçimindeki telefonun normalizasyon tetikleyicisinden önce sütun uzunluğuna takılması; tarayıcıdaki aramalarda `extensions` şemasına kullanım izni eksikliği; arşiv aktarımında tanınmayan sonuç değerinin sessizce "uygun değil" sayılması (artık satır HATALI olur); bacanın statüsünün elle değiştirilerek süreç sırasının atlanabilmesi (0011 ile kapatıldı).

### 5.3.6 Reddedilen Denemelerin Kaydı (hata_kaydi, sp_hata_kaydet)

İşlem günlüğü tetikleyicilerle yazıldığı için hata veren bir işlem geri alındığında günlükte de iz kalmaz: tetikleyicinin yazdığı satır, işlemle birlikte geri alınır. Kimin neyi denediğinin ve neden reddedildiğinin görülebilmesi için (NFR-11, VG-38) 0014 ile ayrı bir kayıt eklenmiştir. İstemci (`web/js/data/api.js`) bir yordam çağrısında ya da tablo yazımında veri tabanı iş kuralı hatası aldığında (VT0xx, 23xxx kısıt ihlali, 22xxx veri hatası, 42501 yetki, P0001), kullanıcıya iletiyi gösterirken ikinci, bağımsız bir çağrıyla `sp_hata_kaydet` yordamını çalıştırır. Bu çağrı ayrı bir işlemde olduğundan kayıt kalıcıdır.

```sql
-- 0014_sinif_demo_ve_kalite.sql, sp_hata_kaydet (kısaltılmış)
create or replace function sp_hata_kaydet(p_islem text, p_sqlstate text, p_ileti text, p_ayrinti jsonb default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare v_kul bigint; v_id bigint; v_ayr jsonb := p_ayrinti;
begin
  select kullanici_id into v_kul from kullanici where auth_kullanici_id = auth.uid() and durum = 'AKTIF' and aktif_mi;
  if v_kul is null then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  -- taşkın koruması: bir kullanıcı dakikada en çok 60 kayıt yazar (fazlası sessizce atlanır)
  if (select count(*) from hata_kaydi where kullanici_id = v_kul and hata_zamani > now() - interval '1 minute') >= 60 then
    return null;
  end if;
  insert into hata_kaydi (kullanici_id, islem, sqlstate, ileti, ayrinti)
  values (v_kul, left(btrim(p_islem), 120), …, left(p_ileti, 2000), v_ayr)
  returning hata_id into v_id;
  return v_id;
end $$;
```

Kayıt kullanıcının kendi kimliğiyle yazılır; başkası adına kayıt yazılamaz. Tabloya doğrudan yazma yetkisi yoktur (42501), kayıtlar `tg_log_degistirilemez` ile güncellenemez ve silinemez (VT004), yalnız yönetici okur. Ağ hatası ve çevrimdışı durumda kayıt denenmez; kayıt çağrısının kendi hatası yok sayılır, böylece döngü oluşmaz. Kayıtlar İşlem günlüğü ekranının "Reddedilen denemeler" sekmesinde, hata kodunun açıklaması ve ayrıntı penceresiyle listelenir (Şekil 6.25). Kayıt yolu otomatik testte ve demo arayüzünde doğrulanmıştır. Canlıda muayene mühendisi rolüyle gelecek tarihli bir muayene kaydedilmek istendiğinde veri tabanının işlemi "Muayene tarihi gelecekte olamaz." iletisiyle reddettiği görülmüştür; günlük kaydının canlıdaki görünümü ayrıca denetlenmemiştir.

### 5.3.7 17 Aralık'ta Eklenen Diğer Yordam ve Tetikleyiciler

* **Kısaltma değişince adres anahtarı (VG-33).** `adres_kisaltma` tablosundaki `tg_95_anahtar_yenile` tetikleyicisi deyim düzeyinde (`FOR EACH STATEMENT`) AFTER INSERT/UPDATE olarak çalışır ve `fn_adres_anahtarlarini_yenile_ic` ile bütün binaların adres anahtarını yeniden hesaplar. Yeni anahtar aynı ilçede başka bir binanınkiyle çakışırsa (`uq_bina_ilce_adres`) o bina değiştirilmez, birleştirme adayı olarak raporlanır. Tanımlar ekranı kısaltma kaydedilince `sp_adres_anahtarlarini_yenile` yordamını çağırıp çakışan binaları bildirir.
* **Türkçe sıralama (NFR-14).** ICU sağlayıcısıyla `tr_siralama` harmanlaması (`locale = 'tr-TR'`) oluşturulmuş ve ad/adres sütunlarına atanmıştır. Bu sütunları kullanan yedi görünüm, harmanlama değişikliği için geçici olarak kaldırılıp aynı tanım, `security_invoker` seçeneği ve yetkilerle yeniden kurulur. Böylece "Çınar", "Cem"den sonra, "Dilek"ten önce sıralanır. Canlı Supabase'de harmanlama kurulmuş ve görünümlerin okuma yetkileri korunmuştur.
* **Arşiv aktarımında cihaz, hat ve firma (VG-93).** `sp_arsiv_satiri_aktar` 0013'te genişletilmiştir; her isteğe bağlı parça kendi alt işleminde yazılır ve var olan bilgiyi ezmez (Bölüm 7.3.2).
* **Sınıf sunumu araçları (geçici).** `sp_test_verisi_yukle` uydurma Eskişehir verisini (9 müşteri, 12 bina, 15 baca, 20 kontrol) bütün tetikleyiciler çalışarak yükler; raporlar `sp_raporu_onayla`'nın adımlarıyla onaylanır, iş kuralları gevşetilmez. `sp_tum_verileri_sifirla('TÜM VERİLERİ SİL')` iş tablolarını `TRUNCATE … RESTART IDENTITY CASCADE` ile boşaltır; kullanıcı ve tanım tablolarına dokunmaz, işlem günlüğünde kimin sıfırladığını yazan tek satır bırakır. İkisi de yalnız yöneticiye açıktır. "Hiçbir tabloda DELETE yok" ilkesinin bu bilinçli istisnası yalnız sınıf sunumu içindir; şirkete teslimden önce `teslim_oncesi_sifirlamayi_kaldir.sql` ile kaldırılacaktır.

## 5.5 Veri Tabanı Nesnelerinin Arayüzde Gösterilmesi

0015 ile her saklı yordama, fonksiyona ve tetikleyiciye PostgreSQL'in `COMMENT ON` komutuyla Türkçe bir açıklama yazılmıştır. Açıklama nesnenin ne yaptığını, uygulamada hangi ekranda ve hangi düğmeyle çalıştığını ("Kullanıldığı yer") ve karşıladığı gereksinimleri içerir. Açıklamalar migrasyonda tek bir sözlükten ada göre yazılır; aynı fonksiyonu kullanan tetikleyicilere tablo adıyla şablon uygulanır.

`fn_vt_nesneleri()` fonksiyonu sistem kataloğundan (`pg_proc`, `pg_trigger`, `pg_class`) yordam, fonksiyon ve tetikleyicileri; her birinin açıklamasını, parametrelerini, güvenlik türünü (`SECURITY DEFINER` / `INVOKER`), istemciden çağrılıp çağrılamadığını ve kaynak kodunu (`pg_get_functiondef`, `pg_get_triggerdef`) döndürür; tablo, görünüm, politika ve dizinler için yalnız sayı verir. Yönetici ve mühendislere açıktır. `fn_vt_nesne_kullanim(gün)` son günlerde işlem günlüğüne yazılan satırları tabloya göre sayarak günlük tetikleyicisinin çalıştığını gösterir; işlem günlüğünü okuduğu için yalnız yöneticiye açıktır.

Yönetici menüsündeki **Veri tabanı nesneleri** ekranı (`#/vt-nesneleri`) bu fonksiyonları kullanır: üstte nesne sayıları, altında üç sekme (Saklı yordamlar, Fonksiyonlar, Tetikleyiciler) ve arama kutusu bulunur; bir satıra tıklanınca nesnenin kodu açılır (Şekil 6.26). Ekran, bir nesnenin nerede kullanıldığı sorulduğunda açıklamasının ve kodunun canlı veri tabanından doğrudan gösterilebilmesi için hazırlanmıştır; adres çubuğuna `#/vt-nesneleri?sekme=tetikleyici&ara=tg_99_log` gibi bir süzgeç yazılarak doğrudan istenen nesneye gidilebilir.

## 5.4 Testler

### 5.4.1 Veri Tabanı Testleri (npm test)

`npm test` komutu 69 testi Node.js'in yerleşik test çalıştırıcısıyla çalıştırır ve tamamı geçmektedir. Testler her çalıştırmada bellekte boş bir PGlite (PostgreSQL 18.6) veri tabanı kurar, 0001–0016 migrasyonlarını uygular ve dört rolde kullanıcı oluşturur. Testler gerçek PostgreSQL motorunda çalıştığı için tetikleyiciler, yordamlar, kısıtlar ve RLS politikaları üretimdekiyle aynı SQL ile sınanır; ancak üretimdeki PostgreSQL 17 değil 18.6 sürümüdür.

Tablo: Otomatik Test Grupları

| Dosya | Test | Kapsam |
|---|---|---|
| `is_kurallari.test.mjs` | 31 | İş kuralları, tetikleyiciler, yordamlar, RLS ve rol matrisi; sınıf sunumu, hata kaydı, VG-33, Türkçe sıralama |
| `aktarim_esleme.test.mjs` | 20 | Excel/CSV sütun eşleme ve tek sütunlu adresin ayrıştırılması (istemci kodu) |
| `aktarim_word.test.mjs` | 5 | Word → Excel dönüştürücü çıktısının PGlite üzerinde `sp_arsiv_satiri_aktar` ile aktarılması |
| `aktarim_word_docx.test.mjs` | 9 | Tarayıcıda Word okuma: Python dönüştürücüyle alan alan aynı çıktı, birim çevirisi, cihaz/hat/firma yazımı, var olanı ezmeme |
| `vt_nesneleri.test.mjs` | 4 | `fn_vt_nesneleri` yetkisi, katalogla tutarlı sayılar, her nesnede "Kullanıldığı yer" açıklaması, kullanım sayımı |
| Toplam | 69 | |

Tablo: İş Kuralı Testleri (is_kurallari.test.mjs)

| No | Test | Sınanan araç |
|---|---|---|
| 1 | Auth kaydı kullanıcıyı BEKLIYOR açar; onaysız kullanıcı veri göremez (VT014) | `tg_auth_yeni_kullanici`, RLS, `fn_yetki_zorunlu` |
| 2 | Telefon ve e-posta normalize edilir | Normalizasyon tetikleyicisi |
| 3 | Adres kısaltmaları açılır, aynı adres ikinci kez eklenemez, kapı no farkı ayrı bina | `tg_bina_normalize`, `uq_bina_ilce_adres`, `fn_benzer_bina_bul` |
| 4 | Büro kullanıcısı RLS altında bina ekler, benzerlik arar, görünümlerden arama yapar | RLS, görünümler |
| 5 | kW girişi kcal/h olarak saklanır | Hesaplanan sütun |
| 6 | Yeni bacada proje onaylanmadan montaj/sızdırmazlık açılamaz (VT001) | `tg_kontrol_denetim` |
| 7 | Proje: kayıt → taslak → onay → değişmez kopya ve kilit (VT004) | `sp_kontrol_kaydet`, `sp_rapor_olustur`, `sp_raporu_onayla`, kilit tetikleyicileri |
| 8 | İkinci göz: hazırlayan kişi onaylayamaz (VT006) | `sp_raporu_onayla` |
| 9 | "Uygun değil" sonuçta açıklama zorunlu; çekiş sonucu işaretlerden türer (VT003) | `fn_kontrol_sonuc_hesapla`, `tg_cekis_genel_sonuc` |
| 10 | Revizyon: sonraki sürüm açılır, onaylanınca eski sürüm GECERSIZ | `sp_revizyon_ac`, `tg_rapor_onay_sonrasi` |
| 11 | Montaj: eksik liste rapor üretmez; UD için açıklama; sonuç maddelerden türer (VT011) | `fn_kontrol_sonuc_hesapla`, `ck_madde_aciklama` |
| 12 | Sızdırmazlık: eski kalibrasyon reddedilir; uygun ise baca MEVCUT olur (VT007) | `tg_detay_tur_denetim`, `tg_rapor_onay_sonrasi` |
| 13 | Silme yetkisi yok, büro kontrol açamaz, anon tablo okuyamaz ama rapor doğrular | GRANT/RLS, `fn_rapor_dogrula` |
| 14 | Çevrimdışı: aynı kimlik tekrar gönderilirse kopya oluşmaz; sürüm çakışması bildirilir | `sp_taslak_esitle`, `tg_surum_denetimi` |
| 15 | Çevrimdışı: aynı kontrolde art arda iki düzenleme de sunucuya yazılır | `sp_taslak_esitle` (giderilen hata) |
| 16 | Arşiv aktarımı: otomatik eşleşme, elle eşleştirme, hatalı satır diğerlerini bozmaz | `sp_arsiv_satiri_aktar` (SAVEPOINT) |
| 17 | Hatırlatma e-postası bir kez kuyruğa alınır | `sp_hatirlatma_planla`, `uq_eposta_vade` |
| 18 | Son yönetici korunur; işlem günlüğü değiştirilemez (VT009, VT004) | `tg_kullanici_denetim`, `tg_log_degistirilemez` |
| 19 | Süreç zinciri: montaj ve sızdırmazlık önceki adıma bağlanır; yeni bacada periyodik, mevcut bacada proje açılamaz | `tg_kontrol_denetim` |
| 20 | Varsayılan standart tanımları rapor tiplerine uyar | Tanım verisi |
| 21 | Varsayılan standartlar kontrol açılırken eklenir; periyodikte çekiş sonucu etkiler | `sp_kontrol_kaydet`, `fn_kontrol_sonuc_hesapla` |
| 22 | Periyodikte çekiş hesabı girilmeden rapor üretilmez (VT011) | `fn_kontrol_sonuc_hesapla` |
| 23 | Arşivde eski numara korunur, sayaç devam eder; bozuk kodlama HATALI | `sp_arsiv_satiri_aktar`, `rapor_numara_sayaci` |
| 24 | Hatırlatma alıcıları muayene personeli ve yöneticidir; istatistik özeti üretilir | `sp_hatirlatma_planla`, `fn_istatistik` |
| 25 | Rol–erişim matrisi (VG-99): yönetici kontrol yazamaz ve onaylayamaz; büro firma güncelleyemez | RLS, `fn_yetki_zorunlu` |
| 26 | Bütünlük (0011): statü, sonuç ve aynı gün kontrol elle yazılamaz; tek aktif hat; gelecek tarihli arşiv satırı HATALI | 0011 tetikleyicileri, `ux_hat_aktif` |
| 27 | Tamamlama (0012): VG-86–90 sorguları, imzalı PDF bağlama, ayrıntı günlüğü, arşiv talep kaynağı, personel araması | 0012 fonksiyonları ve tetikleyicileri |
| 28 | Sınıf sunumu (0014): test verisi yüklenir, ekranlar dolar; tekrar yüklenmez; yalnız yönetici; sıfırlama onay metni ister ve tanımlara dokunmaz (VT006, VT015) | `sp_test_verisi_yukle`, `sp_tum_verileri_sifirla` |
| 29 | Reddedilen denemeler: kendi kimliğiyle yazılır, yalnız yönetici okur, kimse değiştiremez (42501, VT004, VT014) | `sp_hata_kaydet`, `hata_kaydi` |
| 30 | VG-33: kısaltma eklenince adres anahtarı yenilenir; çakışan bina raporlanır | `tg_95_anahtar_yenile` |
| 31 | NFR-14: ad/adres sütunları ve görünümler Türkçe harmanlamayla sıralanır; görünüm yetkileri korunur | `tr_siralama` |

### 5.4.2 Uçtan Uca Tarayıcı Senaryosu (npm run e2e)

`npm run e2e` komutu Microsoft Edge'i başsız (headless) modda açar ve uygulamayı demo modunda, yani tarayıcı içindeki PGlite veri tabanıyla, gerçek kullanıcı gibi kullanır. Senaryo 29 denetim adımından oluşur ve tamamı geçmektedir. Senaryo rol değiştirerek ilerler:

Tablo: Tarayıcı Senaryosunun Adımları

| Bölüm | Adım | Denetlenen |
|---|---|---|
| Periyodik kontrol ve rapor (muayene mühendisi) | 1–7 | Kontrol formunun açılması; 20/20 madde; periyodikte çekiş hesabı sekmesinin zorunlu olması; eksik yokken rapor düğmesinin etkinleşmesi; taslağa yönlendirme; B-PE- numarası; mühendisin onay düğmesini görmemesi |
| Onay ve revizyon (onay mühendisi, yönetici) | 8–13 | Onay düğmesi; raporun "Onaylandı" olması; onaylayanın imza alanında yer alması; onay mühendisinin revizyon açabilmesi; yöneticinin revizyon ve onay düğmesini görmemesi; revizyonun kontrol formuna yönlendirmesi |
| Bina ve rol sınırları | 14–19 | Aynı adreste benzer bina uyarısı; büro menüsünde Kullanıcılar ekranının olmaması, aktarım ekranının olması; büronun kullanıcı sayfasına girememesi; onay bekleyen kullanıcıda "Onay bekleniyor" ekranı ve menü olmaması |
| Doğrulama, istatistik, dışa aktarım, arşiv | 20–24 | Geçersiz doğrulama kodunda "bulunamadı"; istatistik ekranının tablolarla açılması; JSON ve XML düğmeleri; arşiv raporlarının eski numarayla listelenmesi ve açılması |
| Çevrimdışı çalışma | 25–29 | Ağ kesilince çevrimdışı şeridi; aynı kontrolde iki çevrimdışı kaydın tek taslakta birleşmesi; ağ gelince kuyruğun boşalması; açıklamanın sunucuda güncellenmesi; ikinci çevrimdışı oturumun da sunucuya yazılması |

### 5.4.3 Testlerin Sınırları

Testler PGlite üzerinde ve tek bir tarayıcıda (Edge) çalışmaktadır. Canlı Supabase ortamında kurulum, Google ile giriş ve yönetici onayı akışı, anonim rapor doğrulaması, anonim kullanıcının tabloları okuyamaması, e-posta gönderimi ve günlük zamanlanmış görev, Storage'a dosya yükleme, test verisinin yüklenmesi ve 0013–0016 güncelleme yaması denenmiş ve doğrulanmıştır; ayrıca güncelleme yaması eski şemaya uygulandığında sıfırdan kurulumla aynı tablo, tetikleyici, dizin, politika ve fonksiyon sayılarını vermiştir. Buna karşılık şu konular canlı ortamda henüz denenmemiştir ve yapılacak işler arasındadır: çok kullanıcılı eşzamanlı kullanım (40001/40P01 yeniden denemesi dahil), büyük veriyle başarım, imzalı PDF'in onaylı rapora bağlanması, gerçek müşteri Word raporlarının aktarımı ve Safari tarayıcısı.
