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
