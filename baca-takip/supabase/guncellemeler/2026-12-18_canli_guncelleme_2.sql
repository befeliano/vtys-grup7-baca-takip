-- 18.12.2026 canlı veri tabanı güncellemesi 2 (17.12 yamasından SONRA çalıştırılır; 0001–0012 kurulu olmalı).
-- İçerik (migrasyon sırasıyla, metinler migrasyon dosyalarıyla birebir aynı):
--   0013_aktarim_alanlari.sql      Word/Excel arşiv aktarımında cihaz, hat, rakım ve firmaların yazılması (VG-93)
--   0014_sinif_demo_ve_kalite.sql  Sınıf sunumu araçları (GEÇİCİ: test verisi yükle / tüm verileri sıfırla),
--                                  reddedilen denemeler (NFR-11/VG-38), kısaltma → adres anahtarı (VG-33), Türkçe sıralama (NFR-14)
--   0015_vt_nesneleri.sql          Açıklamalar ("Kullanıldığı yer") ve Veri tabanı nesneleri ekranının fonksiyonları
--   0016_il_ilce.sql               Ankara, Afyonkarahisar, Bilecik, Kütahya ilçeleri
-- Supabase SQL Editor'de dosyanın tamamını BİR KEZ çalıştırın. Tek işlemdir: hata olursa hiçbir şey değişmez.
-- Tekrar çalıştırılması zararsızdır. Sondaki kontrol sorgusu: hata_kaydi=1, yordam_4=4, musteri_ad_harmanlama=tr_siralama,
-- gorunum = gorunum_okunur, ilce_sayisi=78, vt_nesneleri=1 beklenir.
begin;

-- ######################## 0013_aktarim_alanlari.sql ########################
-- =====================================================================
-- 0013_aktarim_alanlari.sql  |  VG-93: geçmiş rapor aktarımında cihaz, hat ölçüsü, rakım ve firma bilgileri (17.12.2026)
-- sp_arsiv_satiri_aktar 0006'daki hâlinin üzerine genişletilir (imza ve yetkiler aynı; CREATE OR REPLACE).
-- Yeni (isteğe bağlı) p_ham alanları — istemci (web/js/lib/xlsx-io.js) sayıları ve kodları hazırlar:
--   cihaz_marka, cihaz_model, yakit_turu (DOGALGAZ|LPG|SIVI_YAKIT|KATI_YAKIT), isil_guc, isil_guc_birim (KW|KCAL_H),
--   atik_gaz_sicakligi (°C), cikis_capi (mm), cihaz_sayisi, brulor_tipi, seri_no      → yakici_cihaz
--   {yatay|dikey}_cap (mm), _etkili_yukseklik (m), _toplam_uzunluk (m), _model, _bolum_sayisi,
--   _uretici, _sistem_tanimi                                                           → baca_hatti
--   rakim (m)                                                                          → bina.rakim
--   imalatci_firma, montajci_firma (unvan)                                             → baca.imalatci/montajci_firma_id
-- Kurallar:
--   * Var olan kayıt ezilmez, yalnız boş olan doldurulur (bacada aktif cihaz/aynı tipte aktif hat varsa eklenmez,
--     bina rakımı ve bacanın firmaları boşsa yazılır). Arşiv satırları her sırayla gelebilir; eski rapor güncel
--     bilgiyi bozmasın diye.
--   * Bu bilgilerdeki bir eksik ya da hata satırı düşürmez: o parça kendi alt işleminde (BEGIN … EXCEPTION) atlanır,
--     nedeni satırın notuna (aktarim_satiri.hata_mesaji, durum BASARILI kalır) ve raporun veri görüntüsüne yazılır.
--   * Firma eşleştirme: sadeleştirilmiş unvanı (fn_ad_normalize) aynı olan firma kullanılır; yoksa yeni firma açılır
--     (imalatçı → IMALAT, montajcı → MONTAJ, ikisi aynıysa IMALAT_MONTAJ, hat üreticisi → IMALAT).
--   * Önceki kurallar (satır başına SAVEPOINT, ELLE_ESLESTIRME_BEKLIYOR, tesisat no ile baca seçimi, muayeneyi yapan
--     ve talep kaynağı eşleşmesi, eski rapor numarasının korunması) değişmedi. Bacanın montajcı firması bu satırda
--     doldurulduysa "montaj firması" talebi o firmaya bağlanır.
-- =====================================================================

create or replace function sp_arsiv_satiri_aktar(p_aktarim_id bigint, p_satir_no int, p_ham jsonb,
                                                 p_bina_id bigint default null, p_yeni_bina boolean default false)
returns aktarim_durumu
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_kul bigint := fn_yetki_zorunlu('BURO');   -- VG-99: arşiv aktarımını büro yapar
  v_per bigint := fn_personel_id(); v_yapan bigint; v_talep talep_kaynagi; v_talep_firma bigint;
  v_durum aktarim_durumu := 'BASARILI'; v_hata text; v_bina bigint := p_bina_id; v_skor numeric := null; v_kontrol bigint;
  v_il smallint; v_ilce int; v_musteri bigint; v_baca bigint; v_tur kontrol_turu; v_tip rapor_tipi; v_tarih date; v_muayene date;
  v_ad text; v_tel text; v_sonuc kontrol_sonucu; v_aday record; v_anahtar text; v_ayni numeric; v_uyari numeric;
  v_eski text; v_no varchar; v_tes text := nullif(btrim(coalesce(p_ham ->> 'tesisat_no', '')), ''); v_n int;
  -- VG-93
  v_not text[] := '{}'; v_firmalar jsonb := '{}'; v_fk text; v_fturu text; v_fad text; v_fid bigint; v_eksik text[];
  v_h text; v_hetiket text; v_imalatci bigint; v_montajci bigint; v_x numeric;
begin
  if not exists (select 1 from aktarim_kaydi where aktarim_id = p_aktarim_id) then
    raise exception 'Aktarım kaydı bulunamadı.' using errcode = 'VT011';
  end if;
  v_ayni := fn_param_sayi('benzerlik_ayni_esigi', 0.85);
  v_uyari := fn_param_sayi('benzerlik_uyari_esigi', 0.60);

  begin   -- alt işlem: hata olursa bu satırın tüm değişiklikleri geri alınır
    perform set_config('vt.arsiv', 'on', true);
    -- VG-111: UTF-8 olmayan dosya okunurken bozulan karakter (U+FFFD) satırı hatalı yapar
    if strpos(p_ham::text, chr(65533)) > 0 then
      raise exception 'Karakter kodlaması bozuk: dosya UTF-8 olarak kaydedilmemiş.';
    end if;
    -- istemci tek sütunlu adresi ayrıştıramadıysa satır yanlış binaya yazılmasın diye reddedilir
    if coalesce(btrim(p_ham ->> 'adres_hatasi'), '') <> '' then
      raise exception 'Adres ayrıştırılamadı: %', p_ham ->> 'adres_hatasi';
    end if;
    -- adres
    select il_id into v_il from il where fn_tr_sade(il_adi) = fn_tr_sade(p_ham ->> 'il');
    if v_il is null then raise exception 'İl bulunamadı: %', coalesce(p_ham ->> 'il', '(boş)'); end if;
    select ilce_id into v_ilce from ilce where il_id = v_il and fn_tr_sade(ilce_adi) = fn_tr_sade(p_ham ->> 'ilce');
    if v_ilce is null then
      if coalesce(btrim(p_ham ->> 'ilce'), '') = '' then raise exception 'İlçe boş.'; end if;
      -- yazım hatalı ilçe sessizce yeni ilçe açmasın: önce Tanımlar → İlçeler'den eklenmeli
      raise exception 'İlçe "%" % ilinde tanımlı değil; yazımı kontrol edin ya da önce Tanımlar → İlçeler''den ekleyin.',
        btrim(p_ham ->> 'ilce'), (select il_adi from il where il_id = v_il);
    end if;
    if coalesce(btrim(p_ham ->> 'mahalle'), '') = '' then raise exception 'Mahalle boş.'; end if;

    -- tür, tarih
    v_tur := case upper(coalesce(p_ham ->> 'rapor_tipi', ''))
               when 'RPR001' then 'PROJE' when 'PROJE' then 'PROJE'
               when 'RPR002' then 'MONTAJ' when 'MONTAJ' then 'MONTAJ'
               when 'RPR003' then 'PERIYODIK' when 'PERIYODIK' then 'PERIYODIK'
               when 'RPR004' then 'SIZDIRMAZLIK' when 'SIZDIRMAZLIK' then 'SIZDIRMAZLIK'
               else null end;
    if v_tur is null then raise exception 'Rapor tipi tanınmadı: %', coalesce(p_ham ->> 'rapor_tipi', '(boş)'); end if;
    v_tip := fn_rapor_tipi_of(v_tur);
    -- rapor tarihi raporun tarihidir; muayene tarihi ayrıca geldiyse kontrolün tarihi odur (yoksa rapor tarihi).
    -- Rapor tarihi yoksa muayene tarihi yedek olarak rapor tarihine de yazılır.
    begin v_muayene := nullif(btrim(p_ham ->> 'muayene_tarihi'), '')::date; exception when others then
      raise exception 'Muayene tarihi okunamadı: %', p_ham ->> 'muayene_tarihi'; end;
    begin v_tarih := coalesce(nullif(btrim(p_ham ->> 'rapor_tarihi'), '')::date, v_muayene); exception when others then v_tarih := null; end;
    if v_tarih is null then raise exception 'Rapor tarihi okunamadı: %', coalesce(p_ham ->> 'rapor_tarihi', '(boş)'); end if;
    v_muayene := coalesce(v_muayene, v_tarih);
    if v_muayene > v_tarih then raise exception 'Muayene tarihi (%) rapor tarihinden (%) sonra olamaz.', v_muayene, v_tarih; end if;
    -- sonuç: boşsa UYGUN; Türkçe yazımlar (UYGUN DEĞİL, U.D.) sadeleştirilerek tanınır, tanınmayan değer satırı reddeder
    v_sonuc := case fn_tr_sade(p_ham ->> 'sonuc')
                 when '' then 'UYGUN' when 'uygun' then 'UYGUN' when 'u' then 'UYGUN'
                 when 'uygun degil' then 'UYGUN_DEGIL' when 'ud' then 'UYGUN_DEGIL' when 'u d' then 'UYGUN_DEGIL'
                 else null end;
    if v_sonuc is null then raise exception 'Sonuç tanınmadı: %', p_ham ->> 'sonuc'; end if;
    v_ad := btrim(coalesce(p_ham ->> 'musteri_adi', ''));
    if v_ad = '' then raise exception 'Müşteri adı boş.'; end if;
    v_tel := fn_telefon_duzelt(p_ham ->> 'telefon');

    -- bina eşleştirme
    if v_bina is null and not p_yeni_bina then
      v_anahtar := fn_bina_anahtar(p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak', p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no');
      select bina_id into v_bina from bina where ilce_id = v_ilce and adres_normalize = v_anahtar;
      if found then v_skor := 1;
      else
        select * into v_aday from fn_benzer_bina_bul(v_ilce, p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak',
                                                    p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no') limit 1;
        if found then
          v_skor := v_aday.skor;
          if v_aday.skor >= v_ayni then v_bina := v_aday.bina_id;
          else v_bina := v_aday.bina_id; v_durum := 'ELLE_ESLESTIRME_BEKLIYOR'; end if;
        end if;
      end if;
    end if;

    if v_durum = 'BASARILI' then
      if v_bina is null then
        insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no, bina_adi, adres_ham, adres_normalize)
        values (v_ilce, p_ham ->> 'mahalle', p_ham ->> 'cadde_sokak', p_ham ->> 'dis_kapi_no', p_ham ->> 'ic_kapi_no',
                p_ham ->> 'bina_adi', left(coalesce(btrim(p_ham ->> 'adres'), ''), 300), '')   -- FR-03: belgedeki özgün adres metni
        returning bina_id into v_bina;
        v_skor := coalesce(v_skor, 1);
      end if;

      select musteri_id into v_musteri from musteri
       where ad_normalize = fn_ad_normalize(v_ad) and coalesce(telefon, '') = coalesce(v_tel, '');
      if v_musteri is null then
        insert into musteri (musteri_tipi, ad_unvan, ad_normalize, telefon, eposta)
        values (coalesce(nullif(upper(p_ham ->> 'musteri_tipi'), '')::musteri_tipi, 'SAHIS'), v_ad, '', v_tel, p_ham ->> 'eposta')
        returning musteri_id into v_musteri;
      end if;

      -- baca seçimi (tesisat no bacaları ayırt eder):
      --  * tesisat no varsa: binada aynı tesisat no'lu aktif baca → o; yoksa tesisat no'su boş TEK aktif baca → o (tesisat no doldurulur);
      --    ikisi de yoksa yeni baca.
      --  * tesisat no yoksa: binada tek aktif baca → o; hiç yoksa yeni baca; birden fazla varsa hangi baca olduğu bilinemez → HATALI.
      if v_tes is not null then
        select baca_id into v_baca from baca where bina_id = v_bina and aktif_mi and tesisat_no = v_tes order by baca_id limit 1;
        if v_baca is null then
          select count(*), min(baca_id) into v_n, v_baca from baca where bina_id = v_bina and aktif_mi and tesisat_no is null;
          if v_n = 1 then update baca set tesisat_no = v_tes where baca_id = v_baca; else v_baca := null; end if;
        end if;
      else
        select count(*), min(baca_id) into v_n, v_baca from baca where bina_id = v_bina and aktif_mi;
        if v_n > 1 then
          raise exception 'Binada % aktif baca var; raporun hangi bacaya ait olduğu için tesisat no gerekli.', v_n;
        end if;
      end if;
      if v_baca is null then
        insert into baca (bina_id, tesisat_no, abone_no, yakma_tertibati, baca_konumu, baca_statusu)
        values (v_bina, v_tes, nullif(p_ham ->> 'abone_no', ''),
                coalesce(nullif(upper(p_ham ->> 'yakma_tertibati'), '')::yakma_tertibati, 'B_TIPI'),
                coalesce(nullif(upper(p_ham ->> 'baca_konumu'), '')::baca_konumu, 'BINA_DISI'), 'MEVCUT')
        returning baca_id into v_baca;
      end if;

      if exists (select 1 from kontrol k join rapor r on r.kontrol_id = k.kontrol_id
                  where k.baca_id = v_baca and k.kontrol_turu = v_tur and k.muayene_tarihi = v_muayene and r.kaynak = 'ARSIV') then
        raise exception 'Aynı baca, tür ve tarihte arşiv raporu zaten aktarılmış.';
      end if;

      -- ---------- VG-93: firma, rakım, cihaz ve hat bilgileri (isteğe bağlı; her parça kendi alt işleminde) ----------
      -- firmalar: imalatçı, montajcı ve hat üreticileri unvanla eşlenir, yoksa açılır
      begin
        for v_fk, v_fturu in select * from (values ('imalatci_firma', 'IMALAT'), ('montajci_firma', 'MONTAJ'),
                                                   ('yatay_uretici', 'IMALAT'), ('dikey_uretici', 'IMALAT')) as t(k, tur) loop
          v_fad := left(nullif(btrim(coalesce(p_ham ->> v_fk, '')), ''), 200);
          continue when v_fad is null or fn_ad_normalize(v_fad) = '';
          select firma_id into v_fid from firma where unvan_normalize = fn_ad_normalize(v_fad);
          if v_fid is null then
            if v_fk = 'imalatci_firma' and fn_ad_normalize(v_fad) = fn_ad_normalize(p_ham ->> 'montajci_firma') then v_fturu := 'IMALAT_MONTAJ'; end if;
            insert into firma (unvan, unvan_normalize, firma_turu) values (v_fad, '', v_fturu::firma_turu) returning firma_id into v_fid;
          end if;
          v_firmalar := v_firmalar || jsonb_build_object(v_fk, v_fid);
        end loop;
        select imalatci_firma_id, montajci_firma_id into v_imalatci, v_montajci from baca where baca_id = v_baca;
        if v_firmalar ? 'imalatci_firma' and v_imalatci is not null and v_imalatci <> (v_firmalar ->> 'imalatci_firma')::bigint then
          v_not := v_not || 'Bacada farklı bir imalatçı firma kayıtlı; değiştirilmedi.'::text;
        end if;
        if v_firmalar ? 'montajci_firma' and v_montajci is not null and v_montajci <> (v_firmalar ->> 'montajci_firma')::bigint then
          v_not := v_not || 'Bacada farklı bir montajcı firma kayıtlı; değiştirilmedi.'::text;
        end if;
        if (v_imalatci is null and v_firmalar ? 'imalatci_firma') or (v_montajci is null and v_firmalar ? 'montajci_firma') then
          update baca set imalatci_firma_id = coalesce(imalatci_firma_id, (v_firmalar ->> 'imalatci_firma')::bigint),
                          montajci_firma_id = coalesce(montajci_firma_id, (v_firmalar ->> 'montajci_firma')::bigint)
           where baca_id = v_baca;
        end if;
      exception when others then
        v_firmalar := '{}';
        v_not := v_not || ('Firma bilgisi kaydedilmedi: ' || sqlerrm);
      end;

      -- rakım (bina): yalnız boşsa
      begin
        v_x := nullif(btrim(coalesce(p_ham ->> 'rakim', '')), '')::numeric;
        if v_x is not null then
          update bina set rakim = v_x where bina_id = v_bina and rakim is null;
        end if;
      exception when others then
        v_not := v_not || ('Rakım kaydedilmedi: ' || sqlerrm);
      end;

      -- yakıcı cihaz: bacada aktif cihaz yoksa eklenir
      begin
        if coalesce(btrim(p_ham ->> 'cihaz_marka'), '') <> '' or coalesce(btrim(p_ham ->> 'cihaz_model'), '') <> ''
           or coalesce(btrim(p_ham ->> 'isil_guc'), '') <> '' then
          v_eksik := array_remove(array[
            case when coalesce(btrim(p_ham ->> 'cihaz_marka'), '') = '' then 'marka' end,
            case when coalesce(btrim(p_ham ->> 'cihaz_model'), '') = '' then 'model' end,
            case when coalesce(btrim(p_ham ->> 'yakit_turu'), '') = '' then 'yakıt türü' end,
            case when coalesce(btrim(p_ham ->> 'isil_guc'), '') = '' then 'ısıl güç' end,
            case when coalesce(btrim(p_ham ->> 'isil_guc_birim'), '') = '' then 'ısıl güç birimi' end], null);
          if cardinality(v_eksik) > 0 then
            v_not := v_not || ('Cihaz bilgisi eksik (' || array_to_string(v_eksik, ', ') || '); cihaz kaydedilmedi.');
          elsif exists (select 1 from yakici_cihaz where baca_id = v_baca and aktif_mi
                         and fn_ad_normalize(marka) = fn_ad_normalize(p_ham ->> 'cihaz_marka')
                         and fn_ad_normalize(model) = fn_ad_normalize(p_ham ->> 'cihaz_model')) then
            null;   -- aynı cihaz zaten kayıtlı
          elsif exists (select 1 from yakici_cihaz where baca_id = v_baca and aktif_mi) then
            v_not := v_not || 'Bacada başka bir aktif cihaz kayıtlı; arşivdeki cihaz eklenmedi.'::text;
          else
            insert into yakici_cihaz (baca_id, marka, model, yakit_turu, isil_guc_deger, isil_guc_birim, atik_gaz_sicakligi,
                                      cikis_capi, cihaz_sayisi, brulor_tipi, seri_no)
            values (v_baca, left(btrim(p_ham ->> 'cihaz_marka'), 80), left(btrim(p_ham ->> 'cihaz_model'), 80),
                    upper(btrim(p_ham ->> 'yakit_turu'))::yakit_turu, (p_ham ->> 'isil_guc')::numeric,
                    upper(btrim(p_ham ->> 'isil_guc_birim'))::isil_guc_birim,
                    nullif(btrim(coalesce(p_ham ->> 'atik_gaz_sicakligi', '')), '')::numeric,
                    round(nullif(btrim(coalesce(p_ham ->> 'cikis_capi', '')), '')::numeric)::smallint,
                    coalesce(round(nullif(btrim(coalesce(p_ham ->> 'cihaz_sayisi', '')), '')::numeric)::smallint, 1),
                    coalesce(nullif(upper(btrim(coalesce(p_ham ->> 'brulor_tipi', ''))), '')::brulor_tipi, 'DIGER'),
                    left(nullif(btrim(coalesce(p_ham ->> 'seri_no', '')), ''), 50));
          end if;
        end if;
      exception when others then
        v_not := v_not || ('Cihaz kaydedilmedi: ' || sqlerrm);
      end;

      -- yatay / dikey hat: bacada aynı tipte aktif hat yoksa eklenir (VG-42: tipte tek aktif hat)
      foreach v_h in array array['yatay', 'dikey'] loop
        v_hetiket := case v_h when 'yatay' then 'Yatay hat' else 'Dikey hat' end;
        begin
          continue when coalesce(btrim(p_ham ->> (v_h || '_cap')), '') = '' and coalesce(btrim(p_ham ->> (v_h || '_etkili_yukseklik')), '') = ''
                    and coalesce(btrim(p_ham ->> (v_h || '_toplam_uzunluk')), '') = '';
          v_eksik := array_remove(array[
            case when coalesce(btrim(p_ham ->> (v_h || '_cap')), '') = '' then 'çap' end,
            case when coalesce(btrim(p_ham ->> (v_h || '_etkili_yukseklik')), '') = '' then 'etkili yükseklik' end,
            case when coalesce(btrim(p_ham ->> (v_h || '_toplam_uzunluk')), '') = '' then 'toplam uzunluk' end], null);
          if cardinality(v_eksik) > 0 then
            v_not := v_not || (v_hetiket || ' bilgisi eksik (' || array_to_string(v_eksik, ', ') || '); hat kaydedilmedi.');
          elsif exists (select 1 from baca_hatti where baca_id = v_baca and aktif_mi and hat_tipi = upper(v_h)::hat_tipi) then
            if not exists (select 1 from baca_hatti where baca_id = v_baca and aktif_mi and hat_tipi = upper(v_h)::hat_tipi
                            and cap = round((p_ham ->> (v_h || '_cap'))::numeric)) then
              v_not := v_not || (v_hetiket || ' bacada farklı ölçüyle kayıtlı; değiştirilmedi.');
            end if;
          else
            insert into baca_hatti (baca_id, hat_tipi, uretici_firma_id, model, bolum_sayisi, cap, etkili_yukseklik, toplam_uzunluk, sistem_tanimi)
            values (v_baca, upper(v_h)::hat_tipi, (v_firmalar ->> (v_h || '_uretici'))::bigint,
                    left(nullif(btrim(coalesce(p_ham ->> (v_h || '_model'), '')), ''), 80),
                    coalesce(round(nullif(btrim(coalesce(p_ham ->> (v_h || '_bolum_sayisi'), '')), '')::numeric)::smallint, 1),
                    round((p_ham ->> (v_h || '_cap'))::numeric)::smallint,
                    (p_ham ->> (v_h || '_etkili_yukseklik'))::numeric, (p_ham ->> (v_h || '_toplam_uzunluk'))::numeric,
                    left(nullif(btrim(coalesce(p_ham ->> (v_h || '_sistem_tanimi'), '')), ''), 100));
          end if;
        exception when others then
          v_not := v_not || (v_hetiket || ' kaydedilmedi: ' || sqlerrm);
        end;
      end loop;

      -- muayeneyi yapan kişi adı sistemdeki personelle eşleşiyorsa kontrol ona yazılır (istatistik ve hatırlatma
      -- doğru kişiye gitsin); eşleşmezse aktarımı yapan büro personeli kaydedilir, adı ham veride kalır.
      select coalesce((select p.personel_id from personel p
                        where fn_ad_normalize(p.ad || ' ' || p.soyad) = fn_ad_normalize(coalesce(p_ham ->> 'muayeneyi_yapan', ''))
                        order by p.aktif_mi desc, p.personel_id limit 1), v_per) into v_yapan;
      -- talep kaynağı (FR-58): "gaz/Esgaz" → gaz dağıtım (firma adı eşleşirse ya da tek gaz dağıtım firması varsa),
      -- "montaj/firma" → montaj firması; boş ya da tanınmazsa şahsi.
      v_talep := case when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'gaz' then 'GAZ_DAGITIM'
                      when fn_tr_sade(p_ham ->> 'talep_kaynagi') ~ 'montaj|firma' then 'MONTAJ_FIRMASI' else 'SAHSI' end::talep_kaynagi;
      v_talep_firma := null;
      if v_talep in ('GAZ_DAGITIM', 'MONTAJ_FIRMASI') then
        select f.firma_id into v_talep_firma from firma f
         where f.aktif_mi and nullif(btrim(coalesce(p_ham ->> 'talep_eden_firma', '')), '') is not null
           and fn_ad_normalize(f.unvan) like '%' || fn_ad_normalize(p_ham ->> 'talep_eden_firma') || '%'
         order by f.firma_id limit 1;
        if v_talep_firma is null and v_talep = 'GAZ_DAGITIM' and (select count(*) from firma where firma_turu = 'GAZ_DAGITIM' and aktif_mi) = 1 then
          select firma_id into v_talep_firma from firma where firma_turu = 'GAZ_DAGITIM' and aktif_mi;
        end if;
        if v_talep = 'MONTAJ_FIRMASI' and v_talep_firma is null then
          select montajci_firma_id into v_talep_firma from baca where baca_id = v_baca;
          if v_talep_firma is null then v_talep := 'SAHSI'; end if;
        end if;
        if v_talep = 'GAZ_DAGITIM' and v_talep_firma is null then
          raise exception 'Gaz dağıtım talebi için firma bulunamadı: %', coalesce(p_ham ->> 'talep_eden_firma', '(boş)');
        end if;
      end if;
      insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, talep_eden_firma_id, muayene_tarihi, yapan_personel_id, sonuc, durum,
                           sonuc_aciklamasi, olusturan_kullanici_id)
      values (v_baca, v_musteri, v_tur, v_talep, v_talep_firma, v_muayene, v_yapan, v_sonuc, 'TAMAMLANDI',
              case when v_sonuc = 'UYGUN_DEGIL' then coalesce(p_ham ->> 'aciklama', 'Arşiv aktarımı') end, v_kul)
      returning kontrol_id into v_kontrol;
      -- VG-95 / VG-96: sistem biçimindeki eski rapor numarası aynen korunur; sayaç o numaranın devamından sürer.
      v_eski := upper(btrim(coalesce(p_ham ->> 'eski_rapor_no', '')));
      if v_eski ~ '^B-(PR|M|PE|S)-[0-9]{9}$' then
        if v_eski not like (case v_tip when 'RPR001' then 'B-PR-' when 'RPR002' then 'B-M-' when 'RPR003' then 'B-PE-' else 'B-S-' end) || '%' then
          raise exception 'Rapor numarası (%) rapor türüyle uyuşmuyor.', v_eski;
        end if;
        if exists (select 1 from rapor where rapor_no = v_eski) then
          raise exception 'Rapor numarası % sistemde zaten kayıtlı.', v_eski;
        end if;
        insert into rapor_numara_sayaci as s (rapor_tipi, yil, son_sira)
        values (v_tip, substr(right(v_eski, 9), 1, 4)::smallint, right(v_eski, 5)::int)
        on conflict (rapor_tipi, yil) do update set son_sira = greatest(s.son_sira, excluded.son_sira);
        v_no := v_eski;
      else
        v_no := sp_rapor_no_uret(v_tip, extract(year from v_tarih)::int);
      end if;
      insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, durum, onay_zamani, veri_goruntusu, dogrulama_kodu, kaynak)
      values (v_kontrol, v_no, v_tip, v_tarih, 'ONAYLANDI', now(),
              jsonb_build_object('kaynak', 'ARSIV', 'eski_rapor_no', p_ham ->> 'eski_rapor_no', 'ham_veri', p_ham)
                || case when cardinality(v_not) > 0 then jsonb_build_object('aktarim_notlari', to_jsonb(v_not)) else '{}'::jsonb end,
              fn_dogrulama_kodu(), 'ARSIV');
    end if;
    perform set_config('vt.arsiv', 'off', true);
  exception when others then
    v_durum := 'HATALI'; v_hata := sqlerrm; v_kontrol := null; v_not := '{}';
    perform set_config('vt.arsiv', 'off', true);
  end;

  insert into aktarim_satiri (aktarim_id, satir_no, ham_veri, durum, hata_mesaji, bina_id, benzerlik_skoru, olusturulan_kontrol_id)
  values (p_aktarim_id, p_satir_no, p_ham, v_durum,
          -- başarılı satırda atlanan isteğe bağlı bilgiler "Not:" olarak yazılır (VG-93)
          case when v_durum = 'HATALI' then v_hata
               when cardinality(v_not) > 0 then 'Not: ' || array_to_string(v_not, ' ') end,
          case when v_durum = 'HATALI' then null else v_bina end,
          case when v_durum = 'HATALI' then null else least(v_skor, 1) end, v_kontrol)
  on conflict (aktarim_id, satir_no) do update
     set ham_veri = excluded.ham_veri, durum = excluded.durum, hata_mesaji = excluded.hata_mesaji,
         bina_id = excluded.bina_id, benzerlik_skoru = excluded.benzerlik_skoru, olusturulan_kontrol_id = excluded.olusturulan_kontrol_id;
  return v_durum;
end $$;


-- ######################## 0014_sinif_demo_ve_kalite.sql ########################
-- =====================================================================
-- 0014_sinif_demo_ve_kalite.sql  |  Sınıf sunumu araçları ve kalite eksikleri (17.12.2026)
--  1) sp_test_verisi_yukle / sp_tum_verileri_sifirla  — GEÇİCİ, sınıf sunumu için (aşağıdaki büyük uyarıya bakın)
--  2) NFR-11 / VG-38: reddedilen (hata verip geri alınan) denemeler hata_kaydi tablosuna yazılır (sp_hata_kaydet)
--  3) VG-33: adres kısaltması eklenince/değişince var olan binaların adres anahtarı yeniden hesaplanır
--  4) NFR-14: ad/adres sütunlarında Türkçe sıralama (ICU "tr-TR" harmanlaması; ICU yoksa atlanır)
-- Yeni hata kodu: VT015 — sınıf sunumu aracı koşulu sağlanmadı (test verisi zaten yüklü / sıfırlama onay metni hatalı).
-- Migrasyon tekrar çalıştırılabilir (canlı yamada da aynı metin kullanılır).
-- =====================================================================

-- =====================================================================
-- 2) Reddedilen denemelerin günlüğü (NFR-11, VG-38)
-- İşlem günlüğü (islem_logu) tetikleyicilerle yazılır; hata veren işlem geri alındığı için orada iz kalmaz.
-- İstemci, veri tabanı iş kuralı hatası aldığında (VT0xx, kısıt ihlali, 42501 yetki) ayrı bir çağrıyla
-- sp_hata_kaydet'i çağırır; kayıt kullanıcının kendi kimliğiyle yazılır, yalnız yönetici okur, kimse değiştiremez.
-- =====================================================================
create table if not exists hata_kaydi (
  hata_id      bigint       generated always as identity primary key,
  kullanici_id bigint       not null references kullanici (kullanici_id) on delete restrict,
  islem        varchar(120) not null,             -- ör. rpc:sp_raporu_onayla, ekle:bina, guncelle:baca
  sqlstate     varchar(5),                        -- VT004, 23505, 42501 …
  ileti        text         not null,
  ayrinti      jsonb,                             -- PostgreSQL ayrıntısı/ipucu ve kısaltılmış parametre özeti
  hata_zamani  timestamptz  not null default now()
);
create index if not exists ix_hata_kaydi_zaman on hata_kaydi (hata_zamani desc);
create index if not exists ix_hata_kaydi_kullanici on hata_kaydi (kullanici_id, hata_zamani desc);

alter table hata_kaydi enable row level security;
revoke all on hata_kaydi from anon, authenticated;
grant select on hata_kaydi to authenticated;       -- yazma yalnız sp_hata_kaydet ile
grant all on hata_kaydi to service_role;
drop policy if exists hata_kaydi_oku on hata_kaydi;
create policy hata_kaydi_oku on hata_kaydi for select to authenticated using ((select fn_yonetici_mi()));
drop trigger if exists tg_01_degistirilemez on hata_kaydi;
create trigger tg_01_degistirilemez before update or delete on hata_kaydi for each row execute function tg_log_degistirilemez();

create or replace function sp_hata_kaydet(p_islem text, p_sqlstate text, p_ileti text, p_ayrinti jsonb default null)
returns bigint
language plpgsql security definer set search_path = public as $$
declare v_kul bigint; v_id bigint; v_ayr jsonb := p_ayrinti;
begin
  select kullanici_id into v_kul from kullanici where auth_kullanici_id = auth.uid() and durum = 'AKTIF' and aktif_mi;
  if v_kul is null then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if coalesce(btrim(p_islem), '') = '' or coalesce(btrim(p_ileti), '') = '' then
    raise exception 'İşlem adı ve hata iletisi zorunludur.' using errcode = 'VT011';
  end if;
  -- taşkın koruması: bir kullanıcı dakikada en çok 60 kayıt yazar (fazlası sessizce atlanır)
  if (select count(*) from hata_kaydi where kullanici_id = v_kul and hata_zamani > now() - interval '1 minute') >= 60 then
    return null;
  end if;
  if v_ayr is not null and length(v_ayr::text) > 4000 then
    v_ayr := jsonb_build_object('kirpildi', true, 'ozet', left(v_ayr::text, 3900));
  end if;
  insert into hata_kaydi (kullanici_id, islem, sqlstate, ileti, ayrinti)
  values (v_kul, left(btrim(p_islem), 120),
          case when upper(btrim(coalesce(p_sqlstate, ''))) ~ '^[0-9A-Z]{5}$' then upper(btrim(p_sqlstate)) end,
          left(p_ileti, 2000), v_ayr)
  returning hata_id into v_id;
  return v_id;
end $$;

-- =====================================================================
-- 3) VG-33: kısaltma tablosu değişince adres anahtarlarının yeniden hesaplanması
-- adres_kisaltma'ya ekleme/güncelleme (silme yok) deyim düzeyinde AFTER tetikleyicisini çalıştırır. Anahtarı
-- değişen her bina güncellenir (tg_bina_normalize anahtarı yeniden kurar, tg_99_log günlüğe yazar). Yeni anahtar
-- aynı ilçedeki başka binanınkiyle çakışırsa o bina atlanır ve "cakisan" listesine girer (birleştirme adayı).
-- =====================================================================
create or replace function fn_adres_anahtarlarini_yenile_ic() returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare b record; v_say int := 0; v_cakisan jsonb := '[]'::jsonb; v_hedef bigint;
begin
  for b in select x.bina_id, x.ilce_id, x.adres_ham, x.yeni from (
             select bina_id, ilce_id, adres_ham, adres_normalize,
                    fn_bina_anahtar(mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no) as yeni from bina) x
            where x.yeni is distinct from x.adres_normalize order by x.bina_id loop
    begin
      update bina set adres_normalize = b.yeni where bina_id = b.bina_id;
      v_say := v_say + 1;
    exception when unique_violation then
      select bina_id into v_hedef from bina where ilce_id = b.ilce_id and adres_normalize = b.yeni and bina_id <> b.bina_id limit 1;
      v_cakisan := v_cakisan || jsonb_build_object('bina_id', b.bina_id, 'adres', b.adres_ham, 'ayni_anahtarli_bina_id', v_hedef);
    end;
  end loop;
  return jsonb_build_object('guncellenen', v_say, 'cakisan', v_cakisan);
end $$;

create or replace function tg_kisaltma_degisti() returns trigger
language plpgsql security definer set search_path = public as $$
declare v jsonb;
begin
  v := fn_adres_anahtarlarini_yenile_ic();
  if jsonb_array_length(v -> 'cakisan') > 0 then
    raise notice 'Adres anahtarı yenilenirken % bina başka bir binayla çakıştı (birleştirme adayı).', jsonb_array_length(v -> 'cakisan');
  end if;
  return null;
end $$;
drop trigger if exists tg_95_anahtar_yenile on adres_kisaltma;
create trigger tg_95_anahtar_yenile after insert or update on adres_kisaltma
  for each statement execute function tg_kisaltma_degisti();

-- Tanımlar ekranı kısaltma kaydından sonra çağırır: tetikleyiciden kalan işi tamamlar ve çakışan binaları bildirir.
create or replace function sp_adres_anahtarlarini_yenile() returns jsonb
language plpgsql security definer set search_path = public as $$
declare v jsonb; v_cak jsonb;
begin
  if not fn_rol_var('YONETICI') then
    raise exception 'Bu işlem için yönetici yetkisi gerekir.' using errcode = 'VT006';
  end if;
  v := fn_adres_anahtarlarini_yenile_ic();
  -- tetikleyicide atlanmış çakışmalar da raporlansın: anahtarı hâlâ hesaplanandan farklı olan binalar
  select coalesce(jsonb_agg(jsonb_build_object('bina_id', x.bina_id, 'adres', x.adres_ham,
           'ayni_anahtarli_bina_id', (select y.bina_id from bina y where y.ilce_id = x.ilce_id and y.adres_normalize = x.yeni and y.bina_id <> x.bina_id limit 1))
           order by x.bina_id), '[]'::jsonb)
    into v_cak
    from (select bina_id, ilce_id, adres_ham, adres_normalize, fn_bina_anahtar(mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no) as yeni from bina) x
   where x.yeni is distinct from x.adres_normalize;
  return jsonb_build_object('guncellenen', (v ->> 'guncellenen')::int, 'cakisan', v_cak);
end $$;

-- =====================================================================
-- 4) NFR-14: Türkçe sıralama
-- PostgREST/supabase-js listeyi sunucuda sıralar (order=adres_ham). Veri tabanının varsayılan harmanlaması
-- Türkçe harf sırasını bilmez (C'de Ç/Ş/Ö/Ü/İ sona düşer). ICU varsa "tr-TR" yerel ayarlı tr_siralama harmanlaması
-- açılır ve ekranlarda sıralanan ad/adres sütunlarına atanır. Bu sütunları kullanan görünümler (v_bina_ozet,
-- v_rapor_liste …) ALTER için geçici olarak kaldırılıp aynı tanım, seçenek (security_invoker) ve yetkilerle
-- yeniden kurulur; görünüm sütunları harmanlamayı tablodan devralır. Görünüm satır tipine bağlı başka nesne
-- varsa adım atlanır (hiçbir şey kaybolmaz). ICU yoksa (bazı yerel ortamlar) adım sessizce atlanır.
-- PGlite'ın ICU'sunda yalnız kök (root) veri vardır: Ç C'nin, Ş S'nin hemen ardından gelir ama O/Ö, I/İ ayrımı
-- Türkçe kuraldan farklı olabilir; Supabase'in ICU'su tam Türkçe kuralı uygular.
-- =====================================================================
do $$
declare
  v_hedef text[] := array['bina.adres_ham', 'bina.mahalle', 'bina.cadde_sokak', 'bina.bina_adi', 'musteri.ad_unvan',
                          'firma.unvan', 'personel.ad', 'personel.soyad', 'ilce.ilce_adi', 'il.il_adi', 'adres_kisaltma.acik_hali'];
  v_coll oid; v_sutun record; v_gorunum record; v_kalan int; v_tur int; v_hata text; v_acl record;
  v_degisecek int;
begin
  begin
    execute 'create collation if not exists tr_siralama (provider = icu, locale = ''tr-TR'')';
  exception when others then
    raise notice 'ICU harmanlaması oluşturulamadı, Türkçe sıralama atlandı: %', sqlerrm;
    return;
  end;
  select oid into v_coll from pg_collation where collname = 'tr_siralama' and collnamespace = 'public'::regnamespace;
  if v_coll is null then raise notice 'tr_siralama bulunamadı, atlandı.'; return; end if;

  create temporary table if not exists _tr_sutun (tablo text, sutun text, tip text) on commit drop;
  truncate _tr_sutun;
  insert into _tr_sutun
  select c.relname, a.attname, format_type(a.atttypid, a.atttypmod)
    from unnest(v_hedef) h
    join pg_class c on c.relname = split_part(h, '.', 1) and c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
    join pg_attribute a on a.attrelid = c.oid and a.attname = split_part(h, '.', 2) and not a.attisdropped
   where a.attcollation <> v_coll;
  select count(*) into v_degisecek from _tr_sutun;
  if v_degisecek = 0 then return; end if;   -- zaten uygulanmış

  -- bu tablolara (doğrudan veya görünüm üzerinden) bağlı bütün görünümler
  create temporary table if not exists _tr_gorunum (oid oid, sema text, ad text, tanim text, secenek text[], acl aclitem[], aciklama text, kuruldu boolean) on commit drop;
  truncate _tr_gorunum;
  insert into _tr_gorunum
  with recursive bag(oid) as (
    select distinct r.ev_class from pg_depend d join pg_rewrite r on r.oid = d.objid
     where d.classid = 'pg_rewrite'::regclass and d.refclassid = 'pg_class'::regclass
       and d.refobjid in (select ('public.' || quote_ident(tablo))::regclass::oid from _tr_sutun)
       and r.ev_class <> d.refobjid
    union
    select r.ev_class from bag join pg_depend d on d.refobjid = bag.oid and d.refclassid = 'pg_class'::regclass and d.classid = 'pg_rewrite'::regclass
      join pg_rewrite r on r.oid = d.objid where r.ev_class <> bag.oid)
  select c.oid, n.nspname, c.relname, pg_get_viewdef(c.oid, true), c.reloptions, c.relacl, obj_description(c.oid, 'pg_class'), false
    from bag join pg_class c on c.oid = bag.oid and c.relkind = 'v' join pg_namespace n on n.oid = c.relnamespace;

  -- güvenlik: görünüm satır tipine bağlı fonksiyon vb. varsa (DROP CASCADE onları da silerdi) adım atlanır
  if exists (select 1 from pg_depend d join pg_class c on c.reltype = d.refobjid
              where d.refclassid = 'pg_type'::regclass and c.oid in (select oid from _tr_gorunum) and d.deptype = 'n') then
    raise notice 'Görünüm satır tipine bağlı nesne var; Türkçe sıralama atlandı.';
    return;
  end if;

  for v_gorunum in select * from _tr_gorunum loop
    execute format('drop view if exists %I.%I cascade', v_gorunum.sema, v_gorunum.ad);
  end loop;
  for v_sutun in select * from _tr_sutun loop
    execute format('alter table public.%I alter column %I type %s collate public.tr_siralama', v_sutun.tablo, v_sutun.sutun, v_sutun.tip);
  end loop;

  -- yeniden kurulum: bağımlılık sırası bilinmediği için kurulamayan görünüm bir sonraki turda denenir
  for v_tur in 1..10 loop
    for v_gorunum in select * from _tr_gorunum where not kuruldu loop
      begin
        execute format('create view %I.%I %s as %s', v_gorunum.sema, v_gorunum.ad,
                       case when v_gorunum.secenek is null then '' else 'with (' || array_to_string(v_gorunum.secenek, ', ') || ')' end,
                       v_gorunum.tanim);
        update _tr_gorunum set kuruldu = true where oid = v_gorunum.oid;
      exception when others then v_hata := sqlerrm;
      end;
    end loop;
    select count(*) into v_kalan from _tr_gorunum where not kuruldu;
    exit when v_kalan = 0;
  end loop;
  if v_kalan > 0 then
    raise exception 'Türkçe sıralama: % görünüm yeniden kurulamadı (%).', v_kalan, v_hata;
  end if;

  -- yetkiler ve açıklamalar eski hâline getirilir (varsayılan yetkiler kaldırılıp eskiler verilir)
  for v_gorunum in select g.*, c.relacl as yeni_acl, c.relowner from _tr_gorunum g
                     join pg_class c on c.relname = g.ad and c.relnamespace = g.sema::regnamespace and c.relkind = 'v' loop
    for v_acl in select distinct grantee from aclexplode(v_gorunum.yeni_acl) where grantee <> v_gorunum.relowner loop
      execute format('revoke all on %I.%I from %s', v_gorunum.sema, v_gorunum.ad,
                     case when v_acl.grantee = 0 then 'public' else quote_ident(pg_get_userbyid(v_acl.grantee)) end);
    end loop;
    for v_acl in select grantee, privilege_type from aclexplode(v_gorunum.acl) where grantee <> v_gorunum.relowner loop
      execute format('grant %s on %I.%I to %s', v_acl.privilege_type, v_gorunum.sema, v_gorunum.ad,
                     case when v_acl.grantee = 0 then 'public' else quote_ident(pg_get_userbyid(v_acl.grantee)) end);
    end loop;
    if v_gorunum.aciklama is not null then
      execute format('comment on view %I.%I is %L', v_gorunum.sema, v_gorunum.ad, v_gorunum.aciklama);
    end if;
  end loop;
  raise notice 'Türkçe sıralama: % sütun, % görünüm yeniden kuruldu.', v_degisecek, (select count(*) from _tr_gorunum);
end $$;

-- =====================================================================
-- 1) SINIF SUNUMU ARAÇLARI
-- #####################################################################
-- ##  GEÇİCİDİR — FİRMAYA TESLİMDEN ÖNCE KALDIRILACAKTIR.                                          ##
-- ##  Projenin "hiçbir tabloda DELETE yok, onaylı kayıt değişmez" kuralına bilinçli bir istisnadır:  ##
-- ##  sınıfta uydurma veriyle anlatıp aynı veri tabanını firmaya boş teslim etmek için yazıldı.      ##
-- ##  Kaldırma: supabase/guncellemeler/teslim_oncesi_sifirlamayi_kaldir.sql (+ tanimlar.js'te        ##
-- ##  SINIF_SUNUMU = false). İş kuralları kalıcı olarak gevşetilmez: tetikleyiciler çalışır; onay     ##
-- ##  yalnız onay yordamının kullandığı işlem içi vt.onay bayrağıyla yapılır.                         ##
-- #####################################################################
-- Test verisi auth.users'a kullanıcı EKLEMEZ. Kontrolü yapan: varsa aktif bir muayene mühendisinin personeli,
-- yoksa "(test)" unvanlı uydurma personel; onaylayan: onay yetkili, yapandan FARKLI personel (ikinci göz, VG-60).
-- Bütün adlar, telefonlar (0555 000 00 xx) ve e-postalar (@ornek.test) uydurmadır.
-- =====================================================================

-- iç yardımcı: bir kontrolü ayrıntılarıyla açar; hedefe göre taslak rapor üretir ve/veya onaylar
create or replace function fn_test_kontrol(p jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_tarih date := current_date - (p ->> 'gun')::int;
  v_tur kontrol_turu := (p ->> 'tur')::kontrol_turu;
  v_hedef text := coalesce(p ->> 'hedef', 'ONAYLI');
  v_kid bigint; v_rid bigint; v_hesap bigint; v_guc numeric; v_rakim numeric; v_tip rapor_tipi; v_rapor_tarihi date;
  v_ud boolean := coalesce((p ->> 'ud')::boolean, false);
  v_cekis_ud boolean := coalesce((p ->> 'cekis_ud')::boolean, false);
begin
  insert into kontrol (baca_id, musteri_id, kontrol_turu, talep_kaynagi, talep_eden_firma_id, talep_tarihi, muayene_tarihi,
                       yapan_personel_id, sonuc_aciklamasi, olusturan_kullanici_id)
  values ((p ->> 'baca')::bigint, (p ->> 'musteri')::bigint, v_tur, coalesce(p ->> 'talep', 'SAHSI')::talep_kaynagi,
          nullif(p ->> 'firma', '')::bigint, v_tarih - 7, v_tarih, (p ->> 'yapan')::bigint, p ->> 'aciklama', (p ->> 'kul')::bigint)
  returning kontrol_id into v_kid;

  -- varsayılan standartlar (FR-27) ve varsayılan notlar
  insert into kontrol_standart (kontrol_id, standart_id)
  select v_kid, s.standart_id from standart s
   where s.aktif_mi and case v_tur when 'PROJE' then s.proje_varsayilan when 'MONTAJ' then s.montaj_varsayilan
                                   when 'PERIYODIK' then s.periyodik_varsayilan else s.sizdirmazlik_varsayilan end;
  insert into kontrol_notu (kontrol_id, not_id, sira_no)
  select v_kid, n.not_id, (row_number() over (order by n.not_id))::smallint from not_sablonu n where n.aktif_mi and n.varsayilan_mi;

  -- kontrol listesi (montaj, periyodik): açık taslakta yalnız ilk 6 madde işaretli
  if v_tur in ('MONTAJ', 'PERIYODIK') then
    insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_kid, m.madde_id,
           case when v_ud and m.sira_no = (select min(sira_no) from kontrol_maddesi where aktif_mi and sira_no >= 6) then 'UD'::madde_sonucu
                else 'U'::madde_sonucu end,
           case when v_ud and m.sira_no = (select min(sira_no) from kontrol_maddesi where aktif_mi and sira_no >= 6)
                then 'Birleşim yerinde is izi ve gaz kaçağı belirtisi görüldü.' end
      from kontrol_maddesi m
     where m.aktif_mi and (v_hedef <> 'ACIK' or m.sira_no <= (select min(sira_no) + 5 from kontrol_maddesi where aktif_mi));
  end if;

  -- çekiş hesabı (proje ve periyodik zorunlu): baca cihazlarının toplam gücüyle
  if v_tur in ('PROJE', 'PERIYODIK') then
    select coalesce(sum(c.isil_guc_kcal_h * c.cihaz_sayisi) / 859.845, 24), max(bi.rakim)
      into v_guc, v_rakim
      from baca b join bina bi on bi.bina_id = b.bina_id left join yakici_cihaz c on c.baca_id = b.baca_id and c.aktif_mi
     where b.baca_id = (p ->> 'baca')::bigint;
    insert into cekis_hesabi (kontrol_id, yazilim_surumu, hesap_tarihi, guzergah, hava_temini, mekan, rakim, guvenlik_se, duzeltme_sh,
                              t_baca_agzi, t_disarida, isletme_turu)
    values (v_kid, '3.4', v_tarih - case when v_tur = 'PROJE' then 2 else 0 end, 'BINA_DISINDA', 'Dışarıdan', 'Kazan dairesi',
            coalesce(v_rakim, 790), 1.2, 1.0, 4, -3, 'Kesintili')
    returning hesap_id into v_hesap;
    insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, co2_orani, atik_gaz_sicakligi, basinc_sarti, basinc_uygun,
                                  negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
    values (v_hesap, 'TAM_YUK', round(v_guc, 2), 9.1, 150, 9.6, true, 5.4, true, 14.5, true, 3.2),
           (v_hesap, 'KISMI_YUK', round(v_guc * 0.35, 2), 8.2, 104, 4.1, true, 1.9, true,
            case when v_cekis_ud then -3.5 else 6.5 end, not v_cekis_ud, 1.4);
  end if;

  if v_tur = 'SIZDIRMAZLIK' then
    insert into sizdirmazlik_testi (kontrol_id, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi,
                                    test_basinci, baca_capi, test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak)
    values (v_kid, 'Örnek Ölçüm', 'SZ-200', 'TEST-0001', v_tarih - 60, 'Basınç düşümü', 200, 200, 14.5, 'M3_H', 0.500, 0.210);
  end if;

  if v_hedef = 'ACIK' then return jsonb_build_object('kontrol_id', v_kid); end if;

  -- taslak rapor (sp_rapor_olustur ile aynı adımlar; numara rapor tarihinin yılından)
  update kontrol set sonuc = fn_kontrol_sonuc_hesapla(v_kid) where kontrol_id = v_kid;
  v_tip := fn_rapor_tipi_of(v_tur);
  v_rapor_tarihi := least(v_tarih + 1, current_date);
  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, dogrulama_kodu)
  values (v_kid, sp_rapor_no_uret(v_tip, extract(year from v_rapor_tarihi)::int), v_tip, v_rapor_tarihi, fn_dogrulama_kodu())
  returning rapor_id into v_rid;

  if v_hedef = 'ONAYLI' then
    perform fn_test_rapor_onayla(v_rid, (p ->> 'onaylayan')::bigint);
  end if;
  return jsonb_build_object('kontrol_id', v_kid, 'rapor_id', v_rid);
end $$;

-- iç yardımcı: sp_raporu_onayla'nın adımları (sonuç, onaylayan, değişmez kopya); onay zamanı rapor tarihinin öğleden sonrası
create or replace function fn_test_rapor_onayla(p_rapor_id bigint, p_onaylayan bigint) returns void
language plpgsql security definer set search_path = public as $$
declare r rapor%rowtype;
begin
  select * into r from rapor where rapor_id = p_rapor_id for update;
  update kontrol set sonuc = fn_kontrol_sonuc_hesapla(r.kontrol_id), onaylayan_personel_id = p_onaylayan, durum = 'TAMAMLANDI'
   where kontrol_id = r.kontrol_id;
  if r.onceki_rapor_id is not null then
    update rapor set durum = 'GECERSIZ' where rapor_id = r.onceki_rapor_id and durum = 'ONAYLANDI';
  end if;
  perform set_config('vt.onay', 'on', true);
  update rapor set durum = 'ONAYLANDI', onay_zamani = (r.rapor_tarihi + time '15:30')::timestamptz,
                   veri_goruntusu = fn_rapor_goruntusu(r.kontrol_id)
   where rapor_id = p_rapor_id;
  perform set_config('vt.onay', 'off', true);
end $$;

-- iç yardımcı: sp_revizyon_ac'ın adımları (kontrol ve ayrıntılar kopyalanır, aynı numaranın sonraki revizyonu)
create or replace function fn_test_revizyon(p_rapor_id bigint, p_gerekce text, p_kul bigint, p_gun_sonra int) returns bigint
language plpgsql security definer set search_path = public as $$
declare r rapor%rowtype; k kontrol%rowtype; v_yk bigint; v_yr bigint; v_eh bigint; v_yh bigint;
begin
  select * into r from rapor where rapor_id = p_rapor_id;
  select * into k from kontrol where kontrol_id = r.kontrol_id;
  insert into kontrol (baca_id, musteri_id, kontrol_turu, onceki_kontrol_id, talep_kaynagi, talep_eden_firma_id, talep_tarihi,
                       muayene_tarihi, yapan_personel_id, sonuc_aciklamasi, revizyon_mu, olusturan_kullanici_id)
  values (k.baca_id, k.musteri_id, k.kontrol_turu, k.kontrol_id, k.talep_kaynagi, k.talep_eden_firma_id, k.talep_tarihi,
          k.muayene_tarihi, k.yapan_personel_id, k.sonuc_aciklamasi, true, p_kul)
  returning kontrol_id into v_yk;
  insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_yk, madde_id, sonuc, aciklama from kontrol_madde_sonucu where kontrol_id = k.kontrol_id;
  insert into kontrol_standart (kontrol_id, standart_id) select v_yk, standart_id from kontrol_standart where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, not_id, serbest_metin, sira_no)
    select v_yk, not_id, serbest_metin, sira_no from kontrol_notu where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, serbest_metin, sira_no)
    values (v_yk, 'Revizyon gerekçesi: ' || p_gerekce, coalesce((select max(sira_no) from kontrol_notu where kontrol_id = v_yk), 0) + 1);
  select hesap_id into v_eh from cekis_hesabi where kontrol_id = k.kontrol_id;
  if v_eh is not null then
    insert into cekis_hesabi (kontrol_id, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, guzergah, hava_temini, mekan,
                              rakim, guvenlik_se, duzeltme_sh, t_baca_agzi, t_disarida, isletme_turu)
      select v_yk, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, guzergah, hava_temini, mekan,
             rakim, guvenlik_se, duzeltme_sh, t_baca_agzi, t_disarida, isletme_turu from cekis_hesabi where hesap_id = v_eh
      returning hesap_id into v_yh;
    insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, co2_orani, atik_gaz_sicakligi, basinc_sarti, basinc_uygun,
                                  negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
      select v_yh, yuk_durumu, nominal_guc_kw, co2_orani, atik_gaz_sicakligi, basinc_sarti, basinc_uygun,
             negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi from cekis_yuk_degeri where hesap_id = v_eh;
  end if;
  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, revizyon_no, onceki_rapor_id, dogrulama_kodu)
  values (v_yk, r.rapor_no, r.rapor_tipi, least(r.rapor_tarihi + p_gun_sonra, current_date), r.revizyon_no + 1, r.rapor_id, fn_dogrulama_kodu())
  returning rapor_id into v_yr;
  return v_yr;
end $$;

create or replace function sp_test_verisi_yukle() returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint; v_muh bigint; v_onay bigint; v_olusturan bigint; v_firma bigint;
  f_gaz bigint; f_mont1 bigint; f_mont2 bigint; f_imal bigint;
  m bigint[]; bi bigint[]; ba bigint[]; o int; t int; s int;
  r jsonb; v_rev bigint; v_hat bigint;
begin
  if not fn_rol_var('YONETICI') then
    raise exception 'Test verisini yalnız aktif yönetici yükleyebilir.' using errcode = 'VT006';
  end if;
  perform pg_advisory_xact_lock(hashtext('sp_test_verisi_yukle'));
  if exists (select 1 from musteri where eposta like '%@ornek.test') or exists (select 1 from firma where eposta like '%@ornek.test') then
    raise exception 'Test verisi zaten yüklü. Yeniden yüklemek için önce "Tüm verileri sıfırla" kullanın.' using errcode = 'VT015';
  end if;
  v_kul := fn_kullanici_id();
  select ilce_id into o from ilce where il_id = 26 and ilce_adi = 'Odunpazarı';
  select ilce_id into t from ilce where il_id = 26 and ilce_adi = 'Tepebaşı';
  select ilce_id into s from ilce where il_id = 26 and ilce_adi = 'Sivrihisar';
  if o is null or t is null or s is null then
    raise exception 'Eskişehir ilçe tanımları (Odunpazarı, Tepebaşı, Sivrihisar) bulunamadı.' using errcode = 'VT011';
  end if;

  -- ---------- personel: yapan ve onaylayan (ikisi farklı kişi) ----------
  v_firma := coalesce((select firma_id from firma where firma_turu = 'MUAYENE' and aktif_mi order by firma_id limit 1),
                      (select p.firma_id from kullanici k join personel p on p.personel_id = k.personel_id where k.kullanici_id = v_kul));
  select p.personel_id, k.kullanici_id into v_muh, v_olusturan
    from kullanici k join personel p on p.personel_id = k.personel_id
   where k.durum = 'AKTIF' and k.aktif_mi and p.aktif_mi and k.rol = 'MUAYENE_MUHENDISI' order by k.kullanici_id limit 1;
  if v_muh is null then
    insert into personel (firma_id, ad, soyad, unvan, myk_seviye, myk_belge_no, myk_belge_gecerlilik)
    values (v_firma, 'Deniz', 'Örnekçi', 'Muayene Mühendisi (test)', 'SEVIYE_4', 'MYK-TEST-01', current_date + 700)
    returning personel_id into v_muh;
  end if;
  select p.personel_id into v_onay
    from kullanici k join personel p on p.personel_id = k.personel_id
   where k.durum = 'AKTIF' and k.aktif_mi and p.aktif_mi and p.onay_yetkisi and k.rol = 'ONAY_MUHENDISI' and p.personel_id <> v_muh
   order by k.kullanici_id limit 1;
  if v_onay is null then
    select personel_id into v_onay from personel where aktif_mi and onay_yetkisi and personel_id <> v_muh order by personel_id limit 1;
  end if;
  if v_onay is null then
    insert into personel (firma_id, ad, soyad, unvan, myk_seviye, myk_belge_no, myk_belge_gecerlilik, onay_yetkisi)
    values (v_firma, 'Ece', 'Denemeci', 'Onay Mühendisi (test)', 'SEVIYE_4', 'MYK-TEST-02', current_date + 700, true)
    returning personel_id into v_onay;
  end if;
  v_olusturan := coalesce(v_olusturan, v_kul);

  -- ---------- firmalar ----------
  insert into firma (unvan, firma_turu, vergi_no, telefon, eposta, adres) values
    ('Porsuk Doğal Gaz Dağıtım A.Ş. (Örnek)', 'GAZ_DAGITIM', null, '02220000101', 'talep@porsukgaz.ornek.test', 'Odunpazarı / Eskişehir')
    returning firma_id into f_gaz;
  insert into firma (unvan, firma_turu, telefon, eposta, adres) values
    ('Kalaba Baca Montaj Ltd. Şti. (Örnek)', 'MONTAJ', '02220000102', 'bilgi@kalababaca.ornek.test', 'Tepebaşı / Eskişehir')
    returning firma_id into f_mont1;
  insert into firma (unvan, firma_turu, telefon, eposta, adres) values
    ('Kuzey Isı Baca İmalat ve Montaj (Örnek)', 'IMALAT_MONTAJ', '02220000103', 'iletisim@kuzeyisi.ornek.test', 'OSB / Eskişehir')
    returning firma_id into f_mont2;
  insert into firma (unvan, firma_turu, telefon, eposta, adres) values
    ('Atlas Paslanmaz Baca Sanayi (Örnek)', 'IMALAT', '02220000104', 'satis@atlasbaca.ornek.test', 'OSB / Eskişehir')
    returning firma_id into f_imal;

  -- ---------- müşteriler (6 ve 7 aynı ad: olası mükerrer müşteri örneği) ----------
  with x as (
    insert into musteri (musteri_tipi, ad_unvan, telefon, eposta) values
      ('KURUM', 'Kartal Apartmanı Yönetimi',        '05550000001', 'kartal.apt@ornek.test'),
      ('KURUM', 'Defne Sitesi Yönetimi',            '05550000002', 'defne.site@ornek.test'),
      ('KURUM', 'Mavi Yapı İnşaat Ltd. Şti. (Örnek)', '05550000003', 'proje@maviyapi.ornek.test'),
      ('SAHIS', 'Cem Örnek',                        '05550000004', 'cem.ornek@ornek.test'),
      ('SAHIS', 'Ömer Deneme',                      '05550000009', 'omer.deneme@ornek.test'),
      ('SAHIS', 'Elif Deneme',                      '05550000005', 'elif.deneme@ornek.test'),
      ('SAHIS', 'ELİF DENEME',                      '05550000006', 'elif.d@ornek.test'),
      ('SAHIS', 'Şule Örnekoğlu',                   '05550000007', 'sule.ornekoglu@ornek.test'),
      ('KURUM', 'Ilgaz Konutları Yönetimi',         '05550000008', 'ilgaz.konut@ornek.test')
    returning musteri_id)
  select array_agg(musteri_id order by musteri_id) into m from x;

  -- ---------- binalar (2↔1 ve 4↔3 aynı adresin farklı yazımı: benzer bina / mükerrer örneği) ----------
  with x as (
    insert into bina (ilce_id, mahalle, cadde_sokak, dis_kapi_no, ic_kapi_no, bina_adi, adres_ham, adres_normalize, rakim) values
      (o, 'Emek Mah.',        'Lale Sk.',        '14',  null, 'Kartal Apartmanı',        '', '', 800),
      (o, 'Emek Mahallesi',   'Lale Sokağı',     '14A', null, null,                      '', '', 800),
      (t, 'Batıkent Mah.',    'Çamlık Cd.',      '7',   null, 'Defne Sitesi A Blok',     '', '', 790),
      (t, 'Batikent Mh.',     'Camlik Caddesi',  '7',   '2',  null,                      '', '', 790),
      (t, 'Şirintepe Mah.',   'Papatya Sk.',     '22',  null, null,                      '', '', 785),
      (o, 'Vişnelik Mah.',    'Kızılcık Sk.',    '3',   null, null,                      '', '', 805),
      (o, 'Akarbaşı Mah.',    'Menekşe Sk.',     '9',   null, 'Ilgaz Konutları A Blok',  '', '', 795),
      (t, 'Yenidoğan Mah.',   'Ihlamur Sk.',     '5',   null, null,                      '', '', 790),
      (o, 'Gökmeydan Mah.',   'Sedir Cd.',       '31',  null, 'Ilgaz Konutları B Blok',  '', '', 800),
      (t, 'Çamlıca Mah.',     'Atlas Cd.',       '120', null, 'Mavi Yapı Rezidans',      '', '', 795),
      (t, 'Çamlıca Mah.',     'Atlas Cd.',       '122', null, 'Mavi Yapı Rezidans 2',    '', '', 795),
      (s, 'Yunus Emre Mah.',  'Pınar Sk.',       '4',   null, null,                      '', '', 1015)
    returning bina_id)
  select array_agg(bina_id order by bina_id) into bi from x;

  -- ---------- bacalar: 1–10 mevcut, 11–15 yeni (proje → montaj → sızdırmazlık süreci) ----------
  with x as (
    insert into baca (bina_id, baca_tanimi, tesisat_no, abone_no, yakma_tertibati, baca_konumu, baca_statusu,
                      montajci_firma_id, imalatci_firma_id, montaj_tarihi) values
      (bi[1],  'Kombi bacası',         '400101', 'A-90101', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[3],  'Kazan dairesi bacası', '400102', 'A-90102', 'B_TIPI', 'BINA_ICI',  'MEVCUT', null, null, null),
      (bi[5],  'Kombi bacası',         '400103', 'A-90103', 'C_TIPI', 'SAFT_ICI',  'MEVCUT', null, null, null),
      (bi[6],  'Kombi bacası',         '400104', 'A-90104', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[7],  'Ortak baca',           '400105', 'A-90105', 'B_TIPI', 'SAFT_ICI',  'MEVCUT', null, null, null),
      (bi[8],  'Kombi bacası',         '400106', 'A-90106', 'C_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[2],  'Daire bacası',         '400107', 'A-90107', 'B_TIPI', 'BINA_DISI', 'MEVCUT', null, null, null),
      (bi[4],  'Daire bacası',         '400108', 'A-90108', 'C_TIPI', 'SAFT_ICI',  'MEVCUT', null, null, null),
      (bi[9],  'Kazan bacası 1',       '400109', 'A-90109', 'B_TIPI', 'BINA_ICI',  'MEVCUT', null, null, null),
      (bi[9],  'Kazan bacası 2',       '400110', 'A-90110', 'B_TIPI', 'BINA_ICI',  'MEVCUT', null, null, null),
      (bi[10], 'A Blok ana baca',      '400111', null,      'B_TIPI', 'BINA_DISI', 'YENI',   f_mont1, f_imal,  current_date - 160),
      (bi[10], 'B Blok ana baca',      '400112', null,      'B_TIPI', 'BINA_DISI', 'YENI',   f_mont1, f_imal,  current_date - 70),
      (bi[11], 'Ana baca',             '400113', null,      'B_TIPI', 'BINA_DISI', 'YENI',   f_mont2, f_mont2, current_date - 210),
      (bi[12], 'Kombi bacası',         '400114', null,      'C_TIPI', 'BINA_DISI', 'YENI',   f_mont2, f_mont2, null),
      (bi[11], 'Ek baca',              '400115', null,      'B_TIPI', 'SAFT_ICI',  'YENI',   f_mont1, f_imal,  current_date - 140)
    returning baca_id)
  select array_agg(baca_id order by baca_id) into ba from x;

  insert into yakici_cihaz (baca_id, marka, model, yakit_turu, isil_guc_deger, isil_guc_birim, atik_gaz_sicakligi, cikis_capi, cihaz_sayisi, brulor_tipi, seri_no)
  values (ba[1],  'Bosch',     'Condens 2500 W',  'DOGALGAZ', 24,    'KW',     110, 80,  1, 'YOGUSMALI',  'TST-0001'),
         (ba[2],  'Viessmann', 'Vitoplex 100',    'DOGALGAZ', 120,   'KW',     160, 200, 1, 'UFLEMELI',   'TST-0002'),
         (ba[3],  'Vaillant',  'ecoTEC plus',     'DOGALGAZ', 20640, 'KCAL_H', 105, 60,  1, 'YOGUSMALI',  'TST-0003'),
         (ba[4],  'Baymak',    'Duotec',          'DOGALGAZ', 28,    'KW',     115, 80,  1, 'ATMOSFERIK', 'TST-0004'),
         (ba[5],  'Buderus',   'Logamax plus',    'DOGALGAZ', 45,    'KW',     120, 100, 2, 'YOGUSMALI',  'TST-0005'),
         (ba[6],  'ECA',       'Proteus Premix',  'DOGALGAZ', 24,    'KW',     108, 80,  1, 'YOGUSMALI',  'TST-0006'),
         (ba[7],  'Demirdöküm','Atromix',         'DOGALGAZ', 24,    'KW',     112, 80,  1, 'ATMOSFERIK', 'TST-0007'),
         (ba[8],  'Ariston',   'Clas One',        'LPG',      30,    'KW',     115, 80,  1, 'YOGUSMALI',  'TST-0008'),
         (ba[9],  'Viessmann', 'Vitocrossal 200', 'DOGALGAZ', 250,   'KW',     150, 250, 1, 'UFLEMELI',   'TST-0009'),
         (ba[10], 'Viessmann', 'Vitocrossal 200', 'DOGALGAZ', 250,   'KW',     150, 250, 1, 'UFLEMELI',   'TST-0010'),
         (ba[11], 'Buderus',   'Logano G234',     'DOGALGAZ', 300,   'KW',     170, 250, 1, 'UFLEMELI',   'TST-0011'),
         (ba[12], 'Buderus',   'Logano G234',     'DOGALGAZ', 150,   'KW',     165, 200, 1, 'UFLEMELI',   'TST-0012'),
         (ba[13], 'Bosch',     'Condens 7000 F',  'DOGALGAZ', 75,    'KW',     130, 150, 1, 'YOGUSMALI',  'TST-0013'),
         (ba[14], 'Vaillant',  'ecoTEC pro',      'DOGALGAZ', 24,    'KW',     105, 60,  1, 'YOGUSMALI',  'TST-0014'),
         (ba[15], 'Baymak',    'Lambert',         'SIVI_YAKIT', 60,  'KW',     190, 150, 1, 'UFLEMELI',   'TST-0015');

  -- baca hatları ve direnç unsurları
  insert into baca_hatti (baca_id, hat_tipi, model, cap, etkili_yukseklik, toplam_uzunluk, malzeme, et_kalinligi, puruzluluk)
  values (ba[2],  'DIKEY', 'Çift cidarlı çelik', 200, 18.0, 18.6, 'Paslanmaz çelik 316L', 0.8, 0.001),
         (ba[9],  'DIKEY', 'Çift cidarlı çelik', 250, 21.5, 22.4, 'Paslanmaz çelik 316L', 0.8, 0.001),
         (ba[11], 'DIKEY', 'Çift cidarlı çelik', 250, 14.5, 15.2, 'Paslanmaz çelik 316L', 0.8, 0.001),
         (ba[13], 'DIKEY', 'Çift cidarlı çelik', 150, 12.0, 12.8, 'Paslanmaz çelik 316L', 0.6, 0.001);
  insert into baca_hatti (baca_id, hat_tipi, model, cap, etkili_yukseklik, toplam_uzunluk, malzeme, et_kalinligi, puruzluluk)
  values (ba[11], 'YATAY', 'Bağlantı borusu', 250, 0, 1.2, 'Paslanmaz çelik 316L', 0.8, 0.001) returning hat_id into v_hat;
  insert into hat_direnc_unsuru (hat_id, unsur_tipi, adet) values (v_hat, 'DIRSEK_90', 1), (v_hat, 'T_PARCASI_87', 1);

  -- ---------- kontroller ve raporlar ----------
  -- periyodik: vadesi yaklaşan (350 gün önce), vadesi geçmiş (400), uygun değil (120), revizyonlu (300), onay bekleyen (3), açık taslak (1)
  perform fn_test_kontrol(jsonb_build_object('baca', ba[1], 'musteri', m[1], 'tur', 'PERIYODIK', 'gun', 350, 'talep', 'GAZ_DAGITIM', 'firma', f_gaz,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[2], 'musteri', m[2], 'tur', 'PERIYODIK', 'gun', 400, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[3], 'musteri', m[8], 'tur', 'PERIYODIK', 'gun', 120, 'ud', true,
                                             'aciklama', 'Baca birleşim yerinde sızdırmazlık sorunu; onarım sonrası yeniden muayene gerekir.',
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  r := fn_test_kontrol(jsonb_build_object('baca', ba[4], 'musteri', m[4], 'tur', 'PERIYODIK', 'gun', 300, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  v_rev := fn_test_revizyon((r ->> 'rapor_id')::bigint, 'Müşteri adı rapora eksik yazılmıştı; düzeltildi.', v_olusturan, 6);
  perform fn_test_rapor_onayla(v_rev, v_onay);
  perform fn_test_kontrol(jsonb_build_object('baca', ba[5], 'musteri', m[9], 'tur', 'PERIYODIK', 'gun', 3, 'hedef', 'TASLAK', 'yapan', v_muh, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[6], 'musteri', m[5], 'tur', 'PERIYODIK', 'gun', 1, 'hedef', 'ACIK', 'yapan', v_muh, 'kul', v_olusturan));
  -- çekiş hesabı uygun değil (kısmi yükte sıcaklık şartı) → kontrol uygun değil
  perform fn_test_kontrol(jsonb_build_object('baca', ba[7], 'musteri', m[6], 'tur', 'PERIYODIK', 'gun', 200, 'cekis_ud', true,
                                             'aciklama', 'Kısmi yükte atık gaz sıcaklığı yoğuşma sınırının altında kalıyor; baca yalıtımı yenilenmeli.',
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[8], 'musteri', m[7], 'tur', 'SIZDIRMAZLIK', 'gun', 45, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[9], 'musteri', m[9], 'tur', 'PERIYODIK', 'gun', 370, 'talep', 'GAZ_DAGITIM', 'firma', f_gaz,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[10], 'musteri', m[9], 'tur', 'PERIYODIK', 'gun', 340, 'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));

  -- yeni bacalar: proje onaylı ama 150 gündür montaj yok (VG-88); proje+montaj onaylı (sızdırmazlık bekliyor);
  -- tam süreç (sızdırmazlık onayıyla baca MEVCUT olur); proje raporu onay bekliyor; montajdan 110 gün sonra hâlâ sızdırmazlık yok (VG-88)
  perform fn_test_kontrol(jsonb_build_object('baca', ba[11], 'musteri', m[3], 'tur', 'PROJE', 'gun', 150, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[12], 'musteri', m[3], 'tur', 'PROJE', 'gun', 60, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[12], 'musteri', m[3], 'tur', 'MONTAJ', 'gun', 20, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[13], 'musteri', m[3], 'tur', 'PROJE', 'gun', 200, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[13], 'musteri', m[3], 'tur', 'MONTAJ', 'gun', 120, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[13], 'musteri', m[3], 'tur', 'SIZDIRMAZLIK', 'gun', 100, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[14], 'musteri', m[4], 'tur', 'PROJE', 'gun', 2, 'hedef', 'TASLAK', 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont2,
                                             'yapan', v_muh, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[15], 'musteri', m[3], 'tur', 'PROJE', 'gun', 130, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));
  perform fn_test_kontrol(jsonb_build_object('baca', ba[15], 'musteri', m[3], 'tur', 'MONTAJ', 'gun', 110, 'talep', 'MONTAJ_FIRMASI', 'firma', f_mont1,
                                             'yapan', v_muh, 'onaylayan', v_onay, 'kul', v_olusturan));

  return jsonb_build_object(
    'firma', 4, 'musteri', array_length(m, 1), 'bina', array_length(bi, 1), 'baca', array_length(ba, 1),
    'cihaz', (select count(*) from yakici_cihaz where baca_id = any (ba)),
    'hat', (select count(*) from baca_hatti where baca_id = any (ba)),
    'kontrol', (select count(*) from kontrol where baca_id = any (ba)),
    'acik_kontrol', (select count(*) from kontrol where baca_id = any (ba) and durum = 'ACIK'),
    'onayli_rapor', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id where k.baca_id = any (ba) and r.durum = 'ONAYLANDI'),
    'taslak_rapor', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id where k.baca_id = any (ba) and r.durum = 'TASLAK'),
    'gecersiz_rapor', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id where k.baca_id = any (ba) and r.durum = 'GECERSIZ'),
    'yapan_personel_id', v_muh, 'onaylayan_personel_id', v_onay);
end $$;

-- ---------------------------------------------------------------------
-- Tüm iş verilerini sıfırlama (GEÇİCİ — teslimden önce kaldırılacak; bkz. yukarıdaki uyarı)
-- İş tabloları TRUNCATE … RESTART IDENTITY CASCADE ile boşaltılır (satır tetikleyicileri çalışmaz; işlem günlüğü
-- de iş verisidir). Kullanıcılar, roller ve tanımlar (il, ilçe, kısaltma, standart, kontrol maddesi, not şablonu,
-- sistem parametresi) KORUNUR. Firma/personel: kullanıcı hesabına bağlı personel, onların firmaları ve muayene
-- firması kalır; diğer firma ve personel (montajcı, gaz dağıtım, test personeli) silinir. Sıfırlama, boşalan
-- işlem günlüğüne kim ve ne zaman yaptığıyla tek satır olarak yazılır. Depodaki (Storage) dosyalar silinmez.
-- ---------------------------------------------------------------------
create or replace function sp_tum_verileri_sifirla(p_onay text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint;
  v_is text[] := array['bina', 'musteri', 'baca', 'yakici_cihaz', 'baca_hatti', 'hat_direnc_unsuru',
                       'kontrol', 'cekis_hesabi', 'cekis_yuk_degeri', 'kontrol_madde_sonucu', 'sizdirmazlik_testi',
                       'kontrol_standart', 'kontrol_notu', 'ek_dosya', 'rapor', 'rapor_numara_sayaci',
                       'aktarim_kaydi', 'aktarim_satiri', 'eposta_kaydi', 'esitleme_kaydi', 'hata_kaydi', 'islem_logu'];
  v_koru text[] := array['kullanici', 'personel', 'firma', 'il', 'ilce', 'adres_kisaltma', 'standart',
                         'kontrol_maddesi', 'not_sablonu', 'sistem_parametresi'];
  v_var text[]; v_hepsi text[]; v_diger text[]; v_sayim jsonb := '{}'::jsonb; t text; n bigint; v_per int; v_fir int;
begin
  if not fn_rol_var('YONETICI') then
    raise exception 'Verileri yalnız aktif yönetici sıfırlayabilir.' using errcode = 'VT006';
  end if;
  if p_onay is distinct from 'TÜM VERİLERİ SİL' then
    raise exception 'Onay metni hatalı: sıfırlamak için tam olarak "TÜM VERİLERİ SİL" yazın.' using errcode = 'VT015';
  end if;
  v_kul := fn_kullanici_id();
  select array_agg(x order by x) into v_var from unnest(v_is) x where to_regclass('public.' || x) is not null;

  -- CASCADE'in ulaşacağı bütün tablolar (iş tablolarına yabancı anahtarla bağlı olanlar); korunan tabloya ulaşırsa dur
  with recursive c(oid) as (
    select ('public.' || x)::regclass::oid from unnest(v_var) x
    union
    select con.conrelid from pg_constraint con join c on con.confrelid = c.oid where con.contype = 'f')
  select array_agg(distinct cl.relname::text) into v_hepsi from c join pg_class cl on cl.oid = c.oid;
  if v_hepsi && v_koru then
    raise exception 'Sıfırlama durduruldu: korunan bir tablo iş tablolarına bağlı (%).', array(select unnest(v_hepsi) intersect select unnest(v_koru));
  end if;

  foreach t in array v_hepsi loop
    execute format('select count(*) from public.%I', t) into n;
    v_sayim := v_sayim || jsonb_build_object(t, n);
  end loop;
  execute 'truncate table ' || (select string_agg(format('public.%I', x), ', ') from unnest(v_var) x) || ' restart identity cascade';

  delete from personel p where not exists (select 1 from kullanici k where k.personel_id = p.personel_id);
  get diagnostics v_per = row_count;
  delete from firma f where f.firma_turu <> 'MUAYENE' and not exists (select 1 from personel p where p.firma_id = f.firma_id);
  get diagnostics v_fir = row_count;
  -- firma/personel silmeleri günlüğe satır yazdı; günlük de iş verisidir: boşaltılıp tek özet satırı yazılır
  truncate table islem_logu restart identity;

  select array_agg(c.relname::text order by c.relname) into v_diger from pg_class c
   where c.relnamespace = 'public'::regnamespace and c.relkind = 'r'
     and c.relname <> all (v_hepsi) and c.relname <> all (v_koru);
  insert into islem_logu (tablo_adi, kayit_anahtari, islem_turu, eski_deger, yeni_deger, kullanici_id)
  values ('tum_veriler', 'sifirlama', 'DELETE', v_sayim || jsonb_build_object('personel', v_per, 'firma', v_fir),
          jsonb_build_object('not', 'Sınıf sunumu sonrası tüm iş verileri sıfırlandı.', 'dokunulmayan_tablolar', to_jsonb(v_diger)), v_kul);

  return jsonb_build_object('silinen', v_sayim || jsonb_build_object('personel', v_per, 'firma', v_fir),
                            'korunan', to_jsonb(v_koru), 'dokunulmayan', to_jsonb(coalesce(v_diger, '{}'::text[])));
end $$;

-- ---------- yetkiler ----------
revoke all on function sp_hata_kaydet(text, text, text, jsonb), fn_adres_anahtarlarini_yenile_ic(), tg_kisaltma_degisti(),
                       sp_adres_anahtarlarini_yenile(), fn_test_kontrol(jsonb), fn_test_rapor_onayla(bigint, bigint),
                       fn_test_revizyon(bigint, text, bigint, int), sp_test_verisi_yukle(),
                       sp_tum_verileri_sifirla(text) from public, anon, authenticated;
grant execute on function sp_hata_kaydet(text, text, text, jsonb), sp_adres_anahtarlarini_yenile(),
                          sp_test_verisi_yukle(), sp_tum_verileri_sifirla(text) to authenticated;

-- ---------- açıklamalar (0015'in sözlüğünde olmayan yeni nesneler) ----------
comment on table hata_kaydi is 'Reddedilen (hata verip geri alınan) işlem denemeleri: kim, ne zaman, hangi işlem, hangi hata kodu. Yalnız yönetici okur; güncellenemez, silinemez. Kullanıldığı yer: İşlem günlüğü → Reddedilen denemeler. Gereksinim: NFR-11, VG-38.';
comment on function fn_adres_anahtarlarini_yenile_ic() is 'Bütün binaların adres anahtarını güncel kısaltma tablosuna göre yeniden hesaplar; aynı ilçede çakışan anahtarları atlayıp listeler. Kullanıldığı yer: tg_kisaltma_degisti ve sp_adres_anahtarlarini_yenile içinden. Gereksinim: VG-33, VG-05.';
comment on function tg_kisaltma_degisti() is 'Adres kısaltması eklenince veya değişince (deyim düzeyinde AFTER) var olan binaların adres anahtarlarını yeniler. Kullanıldığı yer: Tanımlar → Adres kısaltmaları → Kaydet. Gereksinim: VG-33.';
comment on function fn_test_kontrol(jsonb) is 'GEÇİCİ (sınıf sunumu): test verisi için kontrolü ayrıntılarıyla açar, taslak rapor üretir, istenirse onaylar. Kullanıldığı yer: sp_test_verisi_yukle içinden.';
comment on function fn_test_rapor_onayla(bigint, bigint) is 'GEÇİCİ (sınıf sunumu): sp_raporu_onayla adımlarıyla test raporunu onaylar (vt.onay bayrağı). Kullanıldığı yer: sp_test_verisi_yukle içinden.';
comment on function fn_test_revizyon(bigint, text, bigint, int) is 'GEÇİCİ (sınıf sunumu): sp_revizyon_ac adımlarıyla test raporuna revizyon açar. Kullanıldığı yer: sp_test_verisi_yukle içinden.';


-- ######################## 0015_vt_nesneleri.sql ########################
-- =====================================================================
-- 0015_vt_nesneleri.sql  |  Veri tabanı nesnelerinin açıklamaları ve "Veri tabanı nesneleri" ekranı (17.12.2026)
-- 1) Her saklı yordam, fonksiyon, tetikleyici fonksiyonu ve tetikleyici için COMMENT ON ile Türkçe açıklama:
--    "<amaç>. Kullanıldığı yer: <ekran> → <işlem>. Gereksinim: <FR/VG/NFR>."
--    Açıklamalar veri tabanı kataloğunda (pg_description) durur; \df+ , Supabase Studio ve uygulamadaki
--    "Veri tabanı nesneleri" ekranı aynı metni gösterir.
-- 2) fn_vt_nesneleri(): yordam/fonksiyon/tetikleyici listesi, kodları (pg_get_functiondef / pg_get_triggerdef) ve
--    şema özet sayıları. fn_vt_nesne_kullanim(): son N günde işlem günlüğüne düşen satırlar (tetikleyicilerin
--    gerçekten çalıştığını göstermek için).
-- Açıklamalar ada göre yazılır: aynı adlı bütün imzalara uygulanır, veri tabanında olmayan ad (ör. henüz
-- kurulmamış bir migrasyonun nesnesi) sessizce atlanır. Migrasyon tekrar çalıştırılabilir.
-- =====================================================================

-- ---------- 1) açıklama sözlüğü ----------
-- sablon: aynı fonksiyonu kullanan tetikleyicinin açıklaması (%1$s = tablo adı); boşsa fonksiyon açıklaması kullanılır.
-- Sözlük geçici tabloda değil, tek bir DO bloğunun içinde jsonb olarak tutulur (Supabase SQL Editor'de
-- geçici tablo sonraki bloklarda görünmeyebildiği için).
do $vt$
declare d jsonb; r record; p record; t record; v_metin text;
begin
  select jsonb_object_agg(ad, jsonb_build_object('aciklama', aciklama, 'sablon', sablon)) into d
    from (values
-- ===== saklı yordamlar (sp_) =====
('sp_giris', $c$Oturum açan kullanıcının durumunu (AKTIF, BEKLIYOR, RED, PASIF), rolünü ve personel bilgisini döndürür, son giriş zamanını yazar. Kullanıldığı yer: Giriş → Google ile giriş sonrası her açılış; "Onay bekleniyor" ekranı bu sonuca göre gösterilir. Gereksinim: FR-19, FR-60, VG-16.$c$, null),
('sp_ilk_yonetici_ata', $c$Kurulumda ilk yöneticiyi atar (personel kaydı açar, rol YONETICI); sistemde aktif yönetici varsa VT009 ile reddeder. Kullanıldığı yer: yalnız Supabase SQL Editor'de kurulumda bir kez (service_role). Gereksinim: FR-61.$c$, null),
('sp_kullanici_onayla', $c$Onay bekleyen kullanıcıyı bir personele bağlayıp rol vererek etkinleştirir. Kullanıldığı yer: Kullanıcılar → Onayla. Gereksinim: FR-61, VG-105.$c$, null),
('sp_kullanici_reddet', $c$Onay bekleyen kullanıcının başvurusunu reddeder; kişi sisteme giremez. Kullanıldığı yer: Kullanıcılar → Reddet. Gereksinim: FR-61.$c$, null),
('sp_kullanici_durum_ayarla', $c$Aktif kullanıcıyı pasife alır veya yeniden etkinleştirir; pasif kullanıcının erişimi RLS ile hemen kesilir. Kullanıldığı yer: Kullanıcılar → Pasife al / Etkinleştir. Gereksinim: FR-63.$c$, null),
('sp_kullanici_rol_degistir', $c$Aktif kullanıcının rolünü değiştirir (son yönetici tg_kullanici_denetim ile korunur). Kullanıldığı yer: Kullanıcılar → rol seçimi. Gereksinim: FR-61, VG-99.$c$, null),
('sp_bina_birlestir', $c$Mükerrer binanın bacalarını ve aktarım satırlarını hedef binaya taşır, kaynak binayı silmeden pasife alır (VT010). Kullanıldığı yer: Müşteri ve bina → bina ayrıntısı → Başka binayla birleştir. Gereksinim: FR-08, VG-74.$c$, null),
('sp_kontrol_kaydet', $c$Kontrolü ve bütün ayrıntılarını (madde sonuçları, çekiş hesabı ve yükleri, sızdırmazlık testi, standartlar, notlar) tek işlemde ekler veya günceller; sürüm farklıysa üzerine yazmaz, CAKISMA döndürür. Kullanıldığı yer: Yeni kontrol → Kontrolü başlat; Kontrol formu → Kaydet. Gereksinim: FR-27, FR-70, VG-38, VG-99.$c$, null),
('sp_taslak_esitle', $c$Çevrimdışı kaydedilen kontrol taslağını sunucuya işler; aynı eşitleme kimliğiyle tekrar gönderimde kopya açmaz, hatayı SAVEPOINT ile yakalayıp esitleme_kaydi tablosuna yazar. Kullanıldığı yer: bağlantı gelince otomatik (Çevrimdışı taslaklar ekranı). Gereksinim: FR-69, FR-70, VG-108, VG-109.$c$, null),
('sp_rapor_olustur', $c$Açık kontrolden TASLAK rapor üretir: rapora hazırlığı denetler, sonucu ölçümlerden hesaplar, rapor numarası ve doğrulama kodu verir. Kullanıldığı yer: Kontrol formu → Özet ve rapor → Kaydet ve rapor taslağı oluştur. Gereksinim: FR-42, VG-30, VG-61.$c$, null),
('sp_rapor_no_uret', $c$Rapor tipi ve yıl başına kesintisiz rapor numarası üretir (ör. B-PR-202600001); tek INSERT … ON CONFLICT DO UPDATE satır kilidi kullandığı için eşzamanlı iki istek aynı numarayı alamaz. Kullanıldığı yer: sp_rapor_olustur ve arşiv aktarımı içinden (Kaydet ve rapor taslağı oluştur). Gereksinim: FR-42, VG-51, VG-52.$c$, null),
('sp_raporu_onayla', $c$Taslak raporu onay mühendisi onaylar: hazırlayan kişi onaylayamaz (ikinci göz), sonuç yeniden hesaplanır, onay anındaki veri değişmez kopya (veri_goruntusu) olarak saklanır, revizyonsa eski sürüm GECERSIZ olur. Kullanıldığı yer: Rapor önizleme → Raporu onayla. Gereksinim: FR-45, FR-46, FR-47, VG-31, VG-60.$c$, null),
('sp_revizyon_ac', $c$Onaylı rapor için kontrolü ve ayrıntılarını kopyalar, aynı rapor numarasının sonraki revizyonunu TASLAK açar; açık revizyon varsa VT012. Kullanıldığı yer: Rapor önizleme → Revizyon aç. Gereksinim: FR-46, VG-62.$c$, null),
('sp_kontrol_iptal', $c$Açık kontrolü gerekçesiyle iptal eder (silmez, durum IPTAL), varsa taslak raporunu geçersiz kılar. Kullanıldığı yer: Kontrol formu → Kontrolü iptal et. Gereksinim: VG-77.$c$, null),
('sp_arsiv_satiri_aktar', $c$Eski raporun Excel/CSV satırını ya da tarayıcıda okunan Word (.docx) raporunu aktarır: adresi var olan binayla eşler veya bina açar, müşteri, baca, kontrol ve onaylı ARSIV raporu oluşturur; boşsa cihaz, hat, rakım ve imalatçı/montajcı firmayı da yazar (var olanı ezmez); her satır kendi SAVEPOINT'inde (BEGIN … EXCEPTION) çalışır, hatalı satır diğerlerini bozmaz. Kullanıldığı yer: Geçmiş rapor aktarımı → n satırı aktar. Gereksinim: FR-49, FR-50, VG-93, VG-94, VG-95, VG-96.$c$, null),
('sp_arsiv_elle_esle', $c$Elle eşleştirme bekleyen aktarım satırını seçilen binaya bağlayarak ya da yeni bina açarak yeniden aktarır. Kullanıldığı yer: Geçmiş rapor aktarımı → bekleyen satırda binaya bağla / yeni bina. Gereksinim: FR-50, VG-94.$c$, null),
('sp_hatirlatma_planla', $c$Vadesi yaklaşan veya geçen bacalar için ilgili muayene personeline ve yöneticilere hatırlatma e-postalarını kuyruğa alır; aynı vade için aynı kişiye ikinci e-posta oluşmaz. Kullanıldığı yer: Periyodik takvim → Hatırlatma e-postalarını kuyruğa al; E-posta kayıtları → Yeni hatırlatmaları kuyruğa al; günlük zamanlanmış görev. Gereksinim: FR-65, FR-66, VG-107.$c$, null),
-- 0013 / 0014 ile gelebilecek yordamlar (yoksa atlanır)
('sp_test_verisi_yukle', $c$GEÇİCİ (sınıf sunumu): uydurma test verisini (@ornek.test) iş kurallarından geçirerek yükler; yalnız aktif yönetici, veri zaten yüklüyse VT015. Kullanıldığı yer: Tanımlar ekranı (şirkete teslimden önce kaldırılacak). Gereksinim: sunum aracı.$c$, null),
('sp_tum_verileri_sifirla', $c$GEÇİCİ (sınıf sunumu): iş tablolarını boşaltır, kullanıcıları ve tanımları korur; yalnız aktif yönetici ve tam onay metniyle ("TÜM VERİLERİ SİL", yoksa VT015). Kullanıldığı yer: Tanımlar ekranı (şirkete teslimden önce kaldırılacak). Gereksinim: sunum aracı.$c$, null),
('sp_hata_kaydet', $c$Reddedilen (hata verip geri alınan) işlem denemesini kullanıcı, işlem adı, SQLSTATE ve iletiyle hata_kaydi tablosuna yazar; dakikada en çok 60 kayıt. Kullanıldığı yer: istemci bir veri tabanı kuralı hatası aldığında otomatik; yönetici İşlem günlüğünde görür. Gereksinim: NFR-11, VG-38.$c$, null),
('sp_adres_anahtarlarini_yenile', $c$Kısaltma tablosu değişince var olan binaların adres anahtarlarını yeniden hesaplar ve başka binayla çakışanları (birleştirme adayı) listeler; yalnız yönetici. Kullanıldığı yer: Tanımlar → Adres kısaltmaları → Kaydet sonrası. Gereksinim: VG-33.$c$, null),

-- ===== fonksiyonlar (fn_) =====
('fn_tr_sade', $c$Metni Türkçe karakter ve noktalamadan arındırıp küçük harfe çevirir (aksan duyarsız karşılaştırma için). Kullanıldığı yer: arka planda; ad/adres normalizasyonu ve arşiv aktarımında ilçe adı eşleştirme. Gereksinim: FR-04, NFR-14.$c$, null),
('fn_ad_normalize', $c$Müşteri, firma ve personel adını karşılaştırma için sadeleştirir. Kullanıldığı yer: müşteri/firma normalizasyon tetikleyicileri; Kontroller → arama (v_kontrol_liste). Gereksinim: FR-02, VG-73.$c$, null),
('fn_adres_normalize', $c$Adres kısaltmalarını adres_kisaltma tablosuna göre açar (ör. "gül sk. no:5" → "gul sokak no 5"). Kullanıldığı yer: Müşteri ve bina → bina kaydı (tg_bina_normalize üzerinden). Gereksinim: FR-04, VG-05.$c$, null),
('fn_bina_anahtar', $c$Mahalle, cadde, dış ve iç kapı numarasından binanın karşılaştırma anahtarını (adres_normalize) üretir. Kullanıldığı yer: tg_bina_normalize ve fn_benzer_bina_bul (bina kaydı, benzer bina uyarısı). Gereksinim: FR-51, VG-05.$c$, null),
('fn_sayilar', $c$Adres anahtarındaki sayıları sırayla döndürür; "No 5" ile "No 15" aynı bina sayılmasın diye benzerlik puanını sınırlar. Kullanıldığı yer: fn_benzer_bina_bul (benzer bina uyarısı). Gereksinim: FR-05, VG-72.$c$, null),
('fn_telefon_duzelt', $c$Telefon numarasını tek biçime (0 ile başlayan 11 hane) çevirir. Kullanıldığı yer: müşteri, firma ve personel kaydında normalizasyon tetikleyicileri. Gereksinim: VG-76.$c$, null),
('fn_kw_kcal', $c$kW değerini kcal/h'ye çevirir (1 kW = 859,845 kcal/h). Kullanıldığı yer: istemciye açık birim dönüşüm yardımcısı; ısıl güç hesaplanan sütunu aynı katsayıyı kullanır. Gereksinim: FR-11, VG-09, VG-25.$c$, null),
('fn_kcal_kw', $c$kcal/h değerini kW'a çevirir. Kullanıldığı yer: istemciye açık birim dönüşüm yardımcısı. Gereksinim: FR-11, VG-25.$c$, null),
('fn_param', $c$sistem_parametresi tablosundan bir ayarı metin olarak okur. Kullanıldığı yer: yordamların içinden; değerler Tanımlar → Sistem parametreleri ekranından değiştirilir. Gereksinim: VG-36.$c$, null),
('fn_param_sayi', $c$Sistem parametresini sayı olarak okur, yoksa varsayılanı döndürür (periyot ayı, hatırlatma günü, benzerlik eşikleri, kalibrasyon süresi). Kullanıldığı yer: fn_yaklasan_periyodik, fn_benzer_bina_bul, tg_detay_tur_denetim vb. Gereksinim: VG-36.$c$, null),
('fn_kullanici_id', $c$Oturumdaki Supabase kullanıcısının kullanici_id değerini verir. Kullanıldığı yer: RLS politikaları (ek dosya, aktarım, eşitleme) ve işlem günlüğü tetikleyicisi. Gereksinim: FR-62, VG-100.$c$, null),
('fn_aktif_mi', $c$Oturumdaki kullanıcı onaylı ve aktif mi? Kullanıldığı yer: bütün tabloların okuma RLS politikaları; onay bekleyen kullanıcı hiçbir veri göremez. Gereksinim: FR-60, FR-63, VG-105.$c$, null),
('fn_rol', $c$Oturumdaki aktif kullanıcının rolünü döndürür. Kullanıldığı yer: fn_rol_var ve fn_yonetici_mi üzerinden RLS politikaları. Gereksinim: FR-62, VG-99.$c$, null),
('fn_rol_var', $c$Kullanıcının verilen rollerden birine sahip olup olmadığını döndürür. Kullanıldığı yer: RLS politikaları (kontrolü yalnız mühendis yazar, firma/personeli yönetici ve büro ekler vb.). Gereksinim: VG-99, NFR-09.$c$, null),
('fn_yonetici_mi', $c$Kullanıcı yönetici mi? Kullanıldığı yer: tanım tablolarının, kullanıcı listesinin ve işlem günlüğünün RLS politikaları; sp_hatirlatma_planla. Gereksinim: VG-81, VG-99.$c$, null),
('fn_personel_id', $c$Oturumdaki kullanıcının bağlı olduğu personel kimliğini verir. Kullanıldığı yer: sp_raporu_onayla (ikinci göz denetimi). Gereksinim: FR-47.$c$, null),
('fn_yetki_zorunlu', $c$Yordamların ilk satırında çağrılır: kullanıcı onaysızsa VT014, rolü yetkisizse VT006 hatası verir; yetkiliyse kullanici_id döndürür. Kullanıldığı yer: bütün sp_ yordamları. Gereksinim: FR-62, VG-101.$c$, null),
('fn_dogrulama_kodu', $c$Rapor için 16 karakterlik rastgele doğrulama (QR) kodu üretir. Kullanıldığı yer: sp_rapor_olustur, sp_revizyon_ac ve arşiv aktarımı içinden. Gereksinim: FR-48, VG-91.$c$, null),
('fn_rapor_tipi_of', $c$Kontrol türünden rapor tipini verir (PROJE → RPR001 … SIZDIRMAZLIK → RPR004). Kullanıldığı yer: sp_rapor_olustur ve tg_rapor_denetim (tip–tür uyumu). Gereksinim: FR-20, VG-53.$c$, null),
('fn_benzer_bina_bul', $c$Aynı ilçede adresi benzeyen binaları pg_trgm benzerlik puanıyla (ix_bina_adres_trgm dizini) listeler. Kullanıldığı yer: Müşteri ve bina → yeni bina formu (benzer bina uyarısı); Geçmiş rapor aktarımı (sp_arsiv_satiri_aktar). Gereksinim: FR-05, FR-50, VG-72.$c$, null),
('fn_kontrol_detay_ozeti', $c$Kontrolün ayrıntı tablolarını tek JSON özetine çevirir; sp_kontrol_kaydet kayıttan önce ve sonra karşılaştırıp işlem günlüğüne tek "kontrol_ayrinti" satırı yazar. Kullanıldığı yer: Kontrol formu → Kaydet (yordamın içinden). Gereksinim: VG-38, NFR-11.$c$, null),
('fn_kontrol_sonuc_hesapla', $c$Rapora hazırlığı denetler ve kontrol sonucunu ölçümlerden türetir (UYGUN / UYGUN_DEGIL); eksik veride VT011, açıklamasız "uygun değil"de VT003. İstemciye kapalıdır. Kullanıldığı yer: sp_rapor_olustur ve sp_raporu_onayla içinden. Gereksinim: VG-57, VG-58, VG-61.$c$, null),
('fn_rapor_goruntusu', $c$Rapordaki bütün bilgileri (bina, baca, cihaz, hat, çekiş, madde, standart, not, kişiler) iç içe JSONB olarak tek sorguda toplar; onayda değişmez kopya olarak saklanır. Kullanıldığı yer: sp_raporu_onayla ve fn_rapor_onizleme. Gereksinim: FR-15, FR-45, VG-31.$c$, null),
('fn_rapor_onizleme', $c$Taslak raporun A4 önizlemesi için verileri döndürür (yalnız aktif kullanıcı). Kullanıldığı yer: Rapor önizleme ekranı (taslak rapor açılınca). Gereksinim: FR-45.$c$, null),
('fn_bina_gecmisi', $c$Bir binanın bütün bacalarındaki raporları tarih sırasıyla listeler. Kullanıldığı yer: Müşteri ve bina → bina ayrıntısı → rapor geçmişi. Gereksinim: FR-51, VG-82.$c$, null),
('fn_yaklasan_periyodik', $c$Son onaylı periyodik veya sızdırmazlık kontrolünden itibaren periyodu dolan ya da dolmak üzere olan bacaları listeler (CTE + DISTINCT ON + make_interval). Kullanıldığı yer: Panel; Periyodik takvim; sp_hatirlatma_planla. Gereksinim: FR-54, VG-84.$c$, null),
('fn_istatistik', $c$Onaylı raporlardan dönem, ay, personel, montajcı firma, talep kaynağı, en sık uygunsuz madde, mühendis bazında aylık sayı ve çekiş uygunluk kırılımlarını tek JSON'da döndürür. Kullanıldığı yer: İstatistikler ekranı (dönem seçimi, Excel). Gereksinim: FR-55, VG-85, VG-86, VG-87, VG-89.$c$, null),
('fn_rapor_dogrula', $c$Doğrulama (QR) koduyla raporun geçerliliğini giriş yapmamış kişiye gösterir; kişisel veri ve tam adres döndürmez. Kullanıldığı yer: QR okutulunca açılan Rapor doğrulama sayfası (anonim). Gereksinim: FR-48, VG-91.$c$, null),
('fn_panel_ozeti', $c$Panel sayaçlarını (açık kontrol, onay bekleyen rapor, yaklaşan/geciken periyodik, bekleyen kullanıcı, elle eşleştirme) tek çağrıda döndürür. Kullanıldığı yer: Panel; sol menü rozetleri. Gereksinim: FR-54.$c$, null),
('fn_tamamlanmamis_yeni_baca', $c$Projesi veya montajı onaylanmış ama sonraki adımı belirlenen süreyi (varsayılan 90 gün) aşan yeni bacaları listeler. Kullanıldığı yer: İstatistikler → Tamamlanmamış yeni baca süreçleri. Gereksinim: VG-88.$c$, null),
('fn_olasi_mukerrer', $c$Benzer adresli binaları (pg_trgm) ve aynı ad ya da telefonlu müşterileri olası mükerrer olarak listeler. Kullanıldığı yer: İstatistikler → Olası mükerrer kayıtlar. Gereksinim: VG-73, VG-90.$c$, null),
('fn_vt_nesneleri', $c$Veri tabanındaki saklı yordam, fonksiyon ve tetikleyicileri açıklamaları ve kodlarıyla, şema özet sayılarıyla birlikte döndürür (yalnız aktif yönetici ve mühendis). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri. Gereksinim: sunum/dokümantasyon.$c$, null),
('fn_vt_nesne_kullanim', $c$Son N günde işlem günlüğüne tablo bazında düşen ekleme/güncelleme/silme sayılarını döndürür; tetikleyicilerin çalıştığını gösterir (yalnız yönetici). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri → Tetikleyiciler. Gereksinim: VG-100.$c$, null),

-- ===== tetikleyici fonksiyonları (tg_) ve bağlı tetikleyiciler =====
('tg_guncelleme_zamani', $c$Satır güncellenince guncelleme_zamani sütununu şimdiki zamana ayarlar. Kullanıldığı yer: 11 tabloda her güncellemede (BEFORE UPDATE). Gereksinim: NFR-11.$c$,
 $c$%1$s satırı güncellenince guncelleme_zamani alanını yeniler. Kullanıldığı yer: %1$s kaydını düzenleyen her ekran → Kaydet. Gereksinim: NFR-11.$c$),
('tg_surum_denetimi', $c$İstemcinin okuduğu sürüm sunucudakinden farklıysa güncellemeyi VT013 ile reddeder, değilse sürümü bir artırır (iyimser kilitleme). Kullanıldığı yer: Kontrol formu → Kaydet; Rapor önizleme → Raporu onayla. Gereksinim: FR-71, VG-109.$c$,
 $c$%1$s tablosunda eşzamanlı düzenlemeyi yakalar: okunan sürüm değişmişse VT013, değilse surum + 1. Kullanıldığı yer: %1$s kaydını güncelleyen ekran (Kontrol formu → Kaydet, Raporu onayla). Gereksinim: FR-71, VG-109.$c$),
('tg_bina_normalize', $c$Bina adres parçalarını temizler, karşılaştırma anahtarını (adres_normalize) hesaplar ve özgün adres metnini gerekirse yeniden kurar. Kullanıldığı yer: Müşteri ve bina → bina ekle/düzenle; arşiv aktarımı. Gereksinim: FR-04, VG-05.$c$, null),
('tg_musteri_normalize', $c$Müşteri adını sadeleştirir (ad_normalize), telefonu tek biçime, e-postayı küçük harfe çevirir. Kullanıldığı yer: Müşteri ve bina → müşteri ekle/düzenle; Yeni kontrol sihirbazı; arşiv aktarımı. Gereksinim: FR-02, VG-76.$c$, null),
('tg_firma_normalize', $c$Firma unvanını sadeleştirir (unvan_normalize, tekil dizin), telefon ve e-postayı tek biçime çevirir. Kullanıldığı yer: Firma ve personel → firma ekle/düzenle. Gereksinim: VG-73, VG-76.$c$, null),
('tg_personel_normalize', $c$Personel adını, telefonunu ve e-postasını temizler. Kullanıldığı yer: Firma ve personel → personel ekle/düzenle; Kullanıcılar → onaylarken yeni personel. Gereksinim: VG-76.$c$, null),
('tg_baca_denetim', $c$Montaj tarihi gelecekte olamaz; bacaya yazılan MYK Seviye 3/4 personelinin belgesi uygun seviyede ve montaj tarihinde geçerli olmalıdır (VT002, VT006). Kullanıldığı yer: Bacalar → baca ekle/düzenle. Gereksinim: FR-09, VG-65.$c$, null),
('tg_kontrol_denetim', $c$Süreç sırasını zorlar (yeni bacada proje → montaj → sızdırmazlık; periyodik yalnız mevcut bacada), önceki kontrole zincir bağını kendiliğinden kurar; tarih, yapan/onaylayan ve revizyon kurallarını denetler (VT001, VT002, VT006, VT012). Kullanıldığı yer: Yeni kontrol → Kontrolü başlat. Gereksinim: FR-22, FR-23, FR-25, VG-55, VG-60.$c$, null),
('tg_detay_tur_denetim', $c$Ayrıntı satırının kontrol türüne uygunluğunu (ör. sızdırmazlık kontrolüne çekiş hesabı eklenemez, VT008) ve ölçüm cihazı kalibrasyonunun geçerliliğini (VT007) denetler. Kullanıldığı yer: Kontrol formu → Çekiş hesabı / Kontrol listesi / Sızdırmazlık testi → Kaydet. Gereksinim: VG-46, VG-66.$c$,
 $c$%1$s satırının bağlı olduğu kontrolün türüne uygun olmasını (VT008), sızdırmazlık testinde kalibrasyonun geçerli olmasını (VT007) denetler. Kullanıldığı yer: Kontrol formu → ilgili sekme → Kaydet. Gereksinim: VG-46, VG-66.$c$),
('tg_madde_aktif_denetim', $c$Kullanımdan kaldırılmış (pasif) kontrol maddesinin yeni kontrolde işaretlenmesini engeller (VT008). Kullanıldığı yer: Kontrol formu → Kontrol listesi → Kaydet. Gereksinim: FR-38.$c$, null),
('tg_cekis_genel_sonuc', $c$Çekiş hesabının genel sonucunu yük satırlarındaki basınç, negatif basınç ve sıcaklık işaretlerinden türetir; sonuç elle girilemez (AFTER). Kullanıldığı yer: Kontrol formu → Çekiş hesabı → Kaydet. Gereksinim: FR-34, VG-58.$c$, null),
('tg_kontrol_kilit', $c$Onaylı (veya geçersiz) raporu olan kontrol satırının değiştirilmesini ve silinmesini engeller (VT004). Kullanıldığı yer: onaylı raporun kontrol formu salt okunur açılır; REST ile doğrudan deneme de reddedilir. Gereksinim: FR-46, VG-62.$c$, null),
('tg_detay_kilit', $c$Onaylı raporun ayrıntı satırlarının (çekiş, yük, madde, sızdırmazlık, standart, not) eklenmesini, değiştirilmesini ve silinmesini engeller (VT004). Kullanıldığı yer: onaylı kontrolün formu; düzeltme yalnız Revizyon aç ile. Gereksinim: FR-46, VG-62.$c$,
 $c$Onaylı raporun %1$s satırlarını kilitler: ekleme, güncelleme ve silme VT004 ile reddedilir. Kullanıldığı yer: onaylı kontrolün formu; düzeltme yalnız Rapor önizleme → Revizyon aç ile. Gereksinim: FR-46, VG-62.$c$),
('tg_rapor_kilit', $c$Onaylı raporun içeriğini kilitler; yalnız durum (GECERSIZ) ve imzalı PDF bağlantısı değişebilir, onaylı/geçersiz rapor silinemez (VT004). Kullanıldığı yer: Rapor önizleme (onaylı rapor). Gereksinim: FR-46, VG-31, VG-62.$c$, null),
('tg_rapor_denetim', $c$Rapor tipi–kontrol türü uyumunu (VT005) ve revizyon numarası kurallarını (VT012) denetler; raporun yalnız onay yordamıyla (işlem içi vt.onay bayrağı) onaylanmasına izin verir (VT004). Kullanıldığı yer: Kaydet ve rapor taslağı oluştur; Raporu onayla; Revizyon aç. Gereksinim: FR-46, VG-53, VG-61.$c$, null),
('tg_rapor_onay_sonrasi', $c$Rapor onaylanınca önceki revizyonu GECERSIZ yapar; "uygun" sızdırmazlık raporunda bacayı YENI'den MEVCUT'a çevirir (AFTER, SECURITY DEFINER). Kullanıldığı yer: Rapor önizleme → Raporu onayla. Gereksinim: FR-24, VG-56.$c$, null),
('tg_kullanici_denetim', $c$Sistemdeki son aktif yöneticinin pasife alınmasını, reddedilmesini veya rolünün değiştirilmesini engeller (VT009). Kullanıldığı yer: Kullanıcılar → rol değiştir / pasife al. Gereksinim: FR-61.$c$, null),
('tg_auth_yeni_kullanici', $c$Google ile ilk girişte Supabase auth.users kaydına karşılık kullanici satırını BEKLIYOR durumunda ve Google adıyla açar. Kullanıldığı yer: Giriş → Google ile giriş (ilk kez) → "Onay bekleniyor". Gereksinim: FR-19, FR-60, VG-105.$c$, null),
('tg_islem_logu', $c$Her ekleme, güncelleme ve silmeyi eski ve yeni değerleriyle (JSONB), kullanıcı ve zamanla işlem günlüğüne yazar (AFTER, SECURITY DEFINER). Kullanıldığı yer: İşlem günlüğü ekranı (yönetici). Gereksinim: FR-64, VG-100, NFR-11.$c$,
 $c$%1$s tablosundaki her ekleme, güncelleme ve silmeyi eski/yeni değerleriyle islem_logu tablosuna yazar. Kullanıldığı yer: %1$s kaydını değiştiren her ekran; sonuç İşlem günlüğü → Tablo: %1$s süzgeciyle görülür. Gereksinim: FR-64, VG-100, NFR-11.$c$),
('tg_log_degistirilemez', $c$Günlük satırlarının (işlem günlüğü, hata kaydı) güncellenmesini ve silinmesini engeller (VT004). Kullanıldığı yer: islem_logu ve hata_kaydi tabloları; SQL ile bile değiştirme denemesi reddedilir. Gereksinim: VG-81.$c$,
 $c$%1$s satırlarının güncellenmesini ve silinmesini engeller (VT004). Kullanıldığı yer: %1$s tablosu; SQL ile bile değiştirme denemesi reddedilir. Gereksinim: VG-81.$c$),
('tg_baca_statu_kilit', $c$Baca statüsünün (YENI / MEVCUT) uygulama kullanıcısı tarafından elle değiştirilmesini engeller (VT001); statü yalnız uygun sızdırmazlık onayıyla değişir. Kullanıldığı yer: Bacalar → baca düzenle. Gereksinim: FR-22, VG-55, VG-56.$c$, null),
('tg_kontrol_butunluk', $c$Kontrolün sonucunun ve durumunun istemcice yazılmasını, aynı bacaya aynı gün aynı türde ikinci kontrolü ve gelecek tarihli muayeneyi engeller (VT001, VT002, VT004). Kullanıldığı yer: Yeni kontrol → Kontrolü başlat; Kontrol formu → Kaydet; arşiv aktarımı. Gereksinim: VG-54, VG-57, VG-63.$c$, null),
('tg_rapor_tarih', $c$Rapor tarihinin gelecekte veya muayene tarihinden önce olmasını engeller (VT002), arşiv aktarımı dahil. Kullanıldığı yer: Kaydet ve rapor taslağı oluştur; Geçmiş rapor aktarımı. Gereksinim: VG-54.$c$, null),
('tg_imzali_pdf_bagla', $c$Kontrole "imzalı rapor" türünde dosya eklenince onu geçerli onaylı rapora bağlar; dosya onaydan önce yüklendiyse onay anında bağlar. Kullanıldığı yer: Kontrol formu → ek dosya yükleme; Rapor önizleme → Raporu onayla. Gereksinim: FR-44, VG-30.$c$,
 $c$%1$s üzerinde: imzalı rapor PDF'ini kontrolün onaylı raporuna bağlar (ek_dosya eklenince veya rapor onaylanınca). Kullanıldığı yer: ek dosya yükleme; Raporu onayla. Gereksinim: FR-44, VG-30.$c$)
  ) v(ad, aciklama, sablon);

  -- fonksiyon açıklamaları (aynı adlı bütün imzalara)
  for r in select key as ad, value->>'aciklama' as aciklama from jsonb_each(d) loop
    for p in select pr.oid::regprocedure as imza from pg_proc pr
              where pr.proname = r.ad and pr.pronamespace = 'public'::regnamespace loop
      execute format('comment on function %s is %L', p.imza, r.aciklama);
    end loop;
  end loop;

  -- tetikleyici açıklamaları: tetikleyicinin fonksiyonuna göre (şablon varsa tablo adıyla)
  for t in select tg.tgname, tg.tgrelid::regclass as tablo, tg.tgfoid, c.relname, n.nspname, pr.proname
             from pg_trigger tg join pg_class c on c.oid = tg.tgrelid join pg_namespace n on n.oid = c.relnamespace
             join pg_proc pr on pr.oid = tg.tgfoid
            where not tg.tgisinternal and pr.pronamespace = 'public'::regnamespace loop
    v_metin := case when d ? t.proname then coalesce(format(d->t.proname->>'sablon', t.relname), d->t.proname->>'aciklama') end;
    -- sözlükte yoksa (ör. kendi açıklamasını yazan sonraki migrasyon) tetikleyici fonksiyonunun açıklaması
    v_metin := coalesce(v_metin, obj_description(t.tgfoid, 'pg_proc'));
    continue when v_metin is null;
    begin
      execute format('comment on trigger %I on %s is %L', t.tgname, t.tablo, v_metin);
    exception when insufficient_privilege then
      -- Supabase'de auth.users tablosunun sahibi supabase_auth_admin'dir; açıklama yazılamazsa fonksiyon açıklaması yeter.
      raise notice 'Tetikleyici açıklaması atlandı: % (%): %', t.tgname, t.tablo, sqlerrm;
    end;
  end loop;
end $vt$;

-- ---------- 2) fn_vt_nesneleri: ekran için katalog okuması ----------
create or replace function fn_vt_nesneleri() returns jsonb
language plpgsql stable security definer set search_path = public, pg_catalog as $$
declare v jsonb;
begin
  if not fn_aktif_mi() then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not fn_rol_var('YONETICI', 'MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') then
    raise exception 'Bu ekran yalnız yönetici ve mühendislere açıktır.' using errcode = 'VT006';
  end if;

  with fonk as (   -- eklentiye ait olmayan public fonksiyonları
    select p.oid, p.proname, p.prosecdef, p.prorettype, l.lanname,
           p.prorettype = 'trigger'::regtype as tetikleyici_mi
      from pg_proc p join pg_language l on l.oid = p.prolang
     where p.pronamespace = 'public'::regnamespace and p.prokind in ('f', 'p')
       and not exists (select 1 from pg_depend d where d.classid = 'pg_proc'::regclass and d.objid = p.oid and d.deptype = 'e')),
  tet as (
    select t.oid, t.tgname, t.tgtype::int as tip, t.tgfoid, t.tgenabled, n.nspname, c.relname
      from pg_trigger t join pg_class c on c.oid = t.tgrelid join pg_namespace n on n.oid = c.relnamespace
     where not t.tgisinternal and t.tgfoid in (select oid from fonk where tetikleyici_mi))
  select jsonb_build_object(
    'yordamlar', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', f.proname,
          'tur', case when f.proname like 'sp\_%' then 'yordam' else 'fonksiyon' end,
          'argumanlar', pg_get_function_arguments(f.oid),
          'donus', pg_get_function_result(f.oid),
          'dil', f.lanname,
          'guvenlik', case when f.prosecdef then 'definer' else 'invoker' end,
          'istemci', has_function_privilege('authenticated', f.oid, 'EXECUTE'),
          'anonim', has_function_privilege('anon', f.oid, 'EXECUTE'),
          'aciklama', obj_description(f.oid, 'pg_proc'),
          'kod', pg_get_functiondef(f.oid)) order by f.proname, f.oid)
        from fonk f where not f.tetikleyici_mi), '[]'::jsonb),
    'tetikleyici_fonksiyonlari', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', f.proname,
          'guvenlik', case when f.prosecdef then 'definer' else 'invoker' end,
          'tetikleyici_sayisi', (select count(*) from tet where tet.tgfoid = f.oid),
          'aciklama', obj_description(f.oid, 'pg_proc'),
          'kod', pg_get_functiondef(f.oid)) order by f.proname)
        from fonk f where f.tetikleyici_mi), '[]'::jsonb),
    'tetikleyiciler', coalesce((select jsonb_agg(jsonb_build_object(
          'ad', t.tgname,
          'tablo', case when t.nspname = 'public' then t.relname else t.nspname || '.' || t.relname end,
          'zaman', case when t.tip & 2 <> 0 then 'BEFORE' when t.tip & 64 <> 0 then 'INSTEAD OF' else 'AFTER' end,
          'olaylar', array_remove(array[case when t.tip & 4 <> 0 then 'INSERT' end, case when t.tip & 16 <> 0 then 'UPDATE' end,
                                        case when t.tip & 8 <> 0 then 'DELETE' end, case when t.tip & 32 <> 0 then 'TRUNCATE' end], null),
          'satir', t.tip & 1 <> 0,
          'etkin', t.tgenabled <> 'D',
          'fonksiyon', (select proname from pg_proc where oid = t.tgfoid),
          'aciklama', coalesce(obj_description(t.oid, 'pg_trigger'), obj_description(t.tgfoid, 'pg_proc')),
          'kod', pg_get_triggerdef(t.oid, true)) order by t.nspname <> 'public', t.relname, t.tgname)
        from tet t), '[]'::jsonb),
    'ozet', jsonb_build_object(
      'tablo', (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind in ('r', 'p')),
      'gorunum', (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind in ('v', 'm')),
      'tetikleyici', (select count(*) from tet where nspname = 'public'),
      'tetikleyici_diger_sema', (select count(*) from tet where nspname <> 'public'),
      'tetikleyici_fonksiyonu', (select count(*) from fonk where tetikleyici_mi),
      'fonksiyon', (select count(*) from fonk where not tetikleyici_mi),
      'yordam', (select count(*) from fonk where not tetikleyici_mi and proname like 'sp\_%'),
      'politika', (select count(*) from pg_policies where schemaname = 'public'),
      'dizin', (select count(*) from pg_indexes where schemaname = 'public'),
      'aciklamali', (select count(*) from fonk where obj_description(fonk.oid, 'pg_proc') is not null)))
  into v;
  return v;
end $$;

-- ---------- fn_vt_nesne_kullanim: tetikleyicilerin günlüğe yazdığı satırlar ----------
create or replace function fn_vt_nesne_kullanim(p_gun int default 30) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not fn_aktif_mi() then
    raise exception 'Hesabınız henüz yönetici tarafından onaylanmadı.' using errcode = 'VT014';
  end if;
  if not fn_yonetici_mi() then
    raise exception 'İşlem günlüğü yalnız yöneticiye açıktır.' using errcode = 'VT006';
  end if;
  select jsonb_build_object(
    'gun', p_gun,
    'toplam', coalesce(sum(x.toplam), 0),
    'tablolar', coalesce(jsonb_agg(to_jsonb(x) order by x.toplam desc, x.tablo), '[]'::jsonb))
    into v
    from (select l.tablo_adi as tablo,
                 count(*) filter (where l.islem_turu = 'INSERT') as ekleme,
                 count(*) filter (where l.islem_turu = 'UPDATE') as guncelleme,
                 count(*) filter (where l.islem_turu = 'DELETE') as silme,
                 count(*) as toplam, max(l.islem_zamani) as son_islem
            from islem_logu l
           where l.islem_zamani >= now() - make_interval(days => greatest(coalesce(p_gun, 30), 1))
           group by l.tablo_adi) x;
  return v;
end $$;

revoke all on function fn_vt_nesneleri(), fn_vt_nesne_kullanim(int) from public, anon;
grant execute on function fn_vt_nesneleri(), fn_vt_nesne_kullanim(int) to authenticated;

-- yeni iki fonksiyonun açıklaması (yukarıdaki döngü bunlar oluşturulmadan çalıştı)
comment on function fn_vt_nesneleri() is $c$Veri tabanındaki saklı yordam, fonksiyon ve tetikleyicileri açıklamaları ve kodlarıyla, şema özet sayılarıyla birlikte döndürür (yalnız aktif yönetici ve mühendis). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri. Gereksinim: sunum/dokümantasyon.$c$;
comment on function fn_vt_nesne_kullanim(int) is $c$Son N günde işlem günlüğüne tablo bazında düşen ekleme/güncelleme/silme sayılarını döndürür; tetikleyicilerin çalıştığını gösterir (yalnız yönetici). Kullanıldığı yer: Yönetim → Veri tabanı nesneleri → Tetikleyiciler. Gereksinim: VG-100.$c$;


-- ######################## 0016_il_ilce.sql ########################
-- =====================================================================
-- 0016_il_ilce.sql  |  Çevre illerin ilçeleri (VG-06)
-- Firma Eskişehir dışında komşu illerden de kontrol talebi alabildiği için
-- Ankara, Afyonkarahisar, Bilecik ve Kütahya'nın bütün ilçeleri eklenir.
-- Eskişehir ilçeleri 0009'da vardır; tekrar çalıştırılabilir (on conflict).
-- =====================================================================

insert into ilce (il_id, ilce_adi) values
 -- Ankara (06) — 25 ilçe
 (6,'Akyurt'),(6,'Altındağ'),(6,'Ayaş'),(6,'Bala'),(6,'Beypazarı'),(6,'Çamlıdere'),(6,'Çankaya'),(6,'Çubuk'),
 (6,'Elmadağ'),(6,'Etimesgut'),(6,'Evren'),(6,'Gölbaşı'),(6,'Güdül'),(6,'Haymana'),(6,'Kahramankazan'),(6,'Kalecik'),
 (6,'Keçiören'),(6,'Kızılcahamam'),(6,'Mamak'),(6,'Nallıhan'),(6,'Polatlı'),(6,'Pursaklar'),(6,'Sincan'),
 (6,'Şereflikoçhisar'),(6,'Yenimahalle'),
 -- Afyonkarahisar (03) — 18 ilçe
 (3,'Başmakçı'),(3,'Bayat'),(3,'Bolvadin'),(3,'Çay'),(3,'Çobanlar'),(3,'Dazkırı'),(3,'Dinar'),(3,'Emirdağ'),
 (3,'Evciler'),(3,'Hocalar'),(3,'İhsaniye'),(3,'İscehisar'),(3,'Kızılören'),(3,'Merkez'),(3,'Sandıklı'),
 (3,'Sinanpaşa'),(3,'Sultandağı'),(3,'Şuhut'),
 -- Bilecik (11) — 8 ilçe
 (11,'Bozüyük'),(11,'Gölpazarı'),(11,'İnhisar'),(11,'Merkez'),(11,'Osmaneli'),(11,'Pazaryeri'),(11,'Söğüt'),(11,'Yenipazar'),
 -- Kütahya (43) — 13 ilçe
 (43,'Altıntaş'),(43,'Aslanapa'),(43,'Çavdarhisar'),(43,'Domaniç'),(43,'Dumlupınar'),(43,'Emet'),(43,'Gediz'),
 (43,'Hisarcık'),(43,'Merkez'),(43,'Pazarlar'),(43,'Simav'),(43,'Şaphane'),(43,'Tavşanlı')
on conflict (il_id, ilce_adi) do nothing;


commit;

-- Kontrol: hata_kaydi tablosu, 4 istemci yordamı, Türkçe harmanlama ve görünüm yetkileri
select (select count(*) from pg_tables where schemaname = 'public' and tablename = 'hata_kaydi') as hata_kaydi,
       (select count(*) from pg_proc where pronamespace = 'public'::regnamespace
          and proname in ('sp_test_verisi_yukle', 'sp_tum_verileri_sifirla', 'sp_hata_kaydet', 'sp_adres_anahtarlarini_yenile')) as yordam_4,
       (select co.collname from pg_attribute a join pg_collation co on co.oid = a.attcollation
         where a.attrelid = 'public.musteri'::regclass and a.attname = 'ad_unvan') as musteri_ad_harmanlama,
       (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'v') as gorunum,
       (select count(*) from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'v'
           and has_table_privilege('authenticated', c.oid, 'select')) as gorunum_okunur,
       (select count(*) from ilce) as ilce_sayisi,
       (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and proname = 'fn_vt_nesneleri') as vt_nesneleri;
