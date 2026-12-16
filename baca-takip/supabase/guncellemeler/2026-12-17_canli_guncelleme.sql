-- 17.12.2026 canlı veritabanı güncellemesi (16.12 yamasının yerine geçer; o çalıştırıldıysa da bu çalıştırılabilir).
-- Supabase SQL Editor'de dosyanın tamamını BİR KEZ çalıştırın. Tek işlemdir: hata olursa hiçbir şey değişmez.
-- İçerik: çevrimdışı eşitleme düzeltmesi, kontrol ayrıntı günlüğü, istatistik kırılımları, arşiv aktarımı iyileştirmeleri,
-- bina adres metni, 0011 bütünlük kuralları, 0012 tamamlama (VG-86–90, imzalı PDF, kullanıcı adı, RLS başarımı).
begin;
create or replace function tg_bina_normalize() returns trigger language plpgsql
set search_path = public, extensions as $$
begin
  new.mahalle         := btrim(new.mahalle);
  new.cadde_sokak     := nullif(btrim(coalesce(new.cadde_sokak, '')), '');
  new.dis_kapi_no     := nullif(btrim(coalesce(new.dis_kapi_no, '')), '');
  new.ic_kapi_no      := nullif(btrim(coalesce(new.ic_kapi_no, '')), '');
  new.adres_normalize := fn_bina_anahtar(new.mahalle, new.cadde_sokak, new.dis_kapi_no, new.ic_kapi_no);
  -- adres parçaları düzenlenip özgün metin elle değiştirilmediyse, ekranda eski adres kalmasın diye metin yeniden kurulur
  if tg_op = 'UPDATE' and new.adres_ham is not distinct from old.adres_ham
     and (new.mahalle, new.cadde_sokak, new.dis_kapi_no, new.ic_kapi_no) is distinct from (old.mahalle, old.cadde_sokak, old.dis_kapi_no, old.ic_kapi_no) then
    new.adres_ham := '';
  end if;
  if coalesce(new.adres_ham, '') = '' then
    new.adres_ham := concat_ws(' ', new.mahalle, new.cadde_sokak,
                               case when new.dis_kapi_no is not null then 'No:' || new.dis_kapi_no end,
                               case when new.ic_kapi_no  is not null then 'D:'  || new.ic_kapi_no end);
  end if;
  return new;
end $$;
create or replace function sp_taslak_esitle(p_payload jsonb, p_cihaz text default null, p_istemci_zamani timestamptz default now())
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');   -- VG-99: kontrol verisini mühendisler yazar
  -- Her çevrimdışı gönderimin kendi kimliği vardır (esitleme_kimligi). Kontrolün kalıcı istemci_kimligi yalnız
  -- yeni kontrolün kopyalanmasını önler; eşitleme tekrarı için kullanılırsa aynı kontrolde ikinci çevrimdışı
  -- düzenleme "zaten gönderildi" sayılıp kaybolurdu. (Eski istemciler için istemci_kimligi yedek olarak okunur.)
  v_ist uuid := coalesce(nullif(p_payload ->> 'esitleme_kimligi', ''), nullif(p_payload -> 'kontrol' ->> 'istemci_kimligi', ''))::uuid;
  v_onceki esitleme_kaydi%rowtype; v_sonuc jsonb; v_durum esitleme_sonucu; v_mesaj text; v_kid bigint;
begin
  if v_ist is null then raise exception 'İstemci kimliği zorunludur.' using errcode = 'VT011'; end if;
  select * into v_onceki from esitleme_kaydi where istemci_kimligi = v_ist;
  if found and v_onceki.sonuc = 'BASARILI' then
    return jsonb_build_object('sonuc', 'BASARILI', 'tekrar', true, 'kontrol_id', v_onceki.kontrol_id);
  end if;
  begin
    v_sonuc := sp_kontrol_kaydet(p_payload);
    v_durum := (v_sonuc ->> 'sonuc')::esitleme_sonucu;
    v_kid   := (v_sonuc ->> 'kontrol_id')::bigint;
    v_mesaj := v_sonuc ->> 'mesaj';
  exception when others then
    v_durum := 'HATA'; v_mesaj := sqlerrm; v_kid := null;
    v_sonuc := jsonb_build_object('sonuc', 'HATA', 'mesaj', sqlerrm, 'kod', sqlstate);
  end;
  insert into esitleme_kaydi (kullanici_id, kontrol_id, istemci_kimligi, sonuc, mesaj, cihaz_bilgisi, istemci_zamani)
  values (v_kul, v_kid, v_ist, v_durum, v_mesaj, p_cihaz, p_istemci_zamani)
  on conflict (istemci_kimligi) do update
     set sonuc = excluded.sonuc, mesaj = excluded.mesaj, kontrol_id = excluded.kontrol_id,
         cihaz_bilgisi = excluded.cihaz_bilgisi, sunucu_zamani = now();
  return v_sonuc;
end $$;

create or replace function fn_kontrol_detay_ozeti(p_kontrol_id bigint) returns jsonb
language sql stable set search_path = public as $$
  select jsonb_build_object(
    'maddeler', (select jsonb_object_agg(madde_id, jsonb_build_object('sonuc', sonuc, 'aciklama', aciklama)) from kontrol_madde_sonucu where kontrol_id = p_kontrol_id),
    'cekis', (select jsonb_agg((to_jsonb(c) - 'hesap_id' - 'kontrol_id') || jsonb_build_object('yukler',
               (select jsonb_agg(to_jsonb(y) - 'hesap_id' - 'yuk_id' order by y.yuk_durumu) from cekis_yuk_degeri y where y.hesap_id = c.hesap_id)))
               from cekis_hesabi c where c.kontrol_id = p_kontrol_id),
    'sizdirmazlik', (select jsonb_agg(to_jsonb(s) - 'test_id' - 'kontrol_id') from sizdirmazlik_testi s where s.kontrol_id = p_kontrol_id),
    'standartlar', (select jsonb_agg(standart_id order by standart_id) from kontrol_standart where kontrol_id = p_kontrol_id),
    'notlar', (select jsonb_agg(jsonb_build_object('not_id', not_id, 'metin', serbest_metin) order by sira_no) from kontrol_notu where kontrol_id = p_kontrol_id));
$$;

create or replace function sp_kontrol_kaydet(p_payload jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');   -- VG-99: kontrol verisini mühendisler yazar
  k jsonb := coalesce(p_payload -> 'kontrol', '{}'::jsonb);
  v_id bigint; v_istemci uuid; v_mevcut kontrol%rowtype; v_yeni kontrol%rowtype;
  v_beklenen int := nullif(p_payload ->> 'beklenen_surum', '')::int;
  c jsonb; v_hesap bigint; y jsonb; s jsonb; v_ilk boolean := false; v_detay_once jsonb; v_detay_sonra jsonb;
begin
  v_id      := nullif(k ->> 'kontrol_id', '')::bigint;
  v_istemci := nullif(k ->> 'istemci_kimligi', '')::uuid;
  if v_id is null and v_istemci is not null then
    select kontrol_id into v_id from kontrol where istemci_kimligi = v_istemci;
  end if;

  if v_id is null then
    v_ilk := true;
    v_yeni := jsonb_populate_record(null::kontrol, k);
    insert into kontrol (baca_id, musteri_id, kontrol_turu, onceki_kontrol_id, talep_kaynagi, talep_eden_firma_id, talep_tarihi,
                         muayene_tarihi, yapan_personel_id, onaylayan_personel_id, sonuc_aciklamasi, revizyon_mu,
                         istemci_kimligi, olusturan_kullanici_id)
    values (v_yeni.baca_id, v_yeni.musteri_id, v_yeni.kontrol_turu, v_yeni.onceki_kontrol_id, v_yeni.talep_kaynagi,
            v_yeni.talep_eden_firma_id, v_yeni.talep_tarihi, v_yeni.muayene_tarihi, v_yeni.yapan_personel_id,
            v_yeni.onaylayan_personel_id, v_yeni.sonuc_aciklamasi, coalesce(v_yeni.revizyon_mu, false),
            v_istemci, v_kul)
    returning kontrol_id into v_id;
  else
    select * into v_mevcut from kontrol where kontrol_id = v_id for update;
    if not found then raise exception 'Kontrol bulunamadı.' using errcode = 'VT001'; end if;
    if v_beklenen is not null and v_beklenen <> v_mevcut.surum then
      return jsonb_build_object('sonuc', 'CAKISMA', 'kontrol_id', v_id, 'sunucu_surumu', v_mevcut.surum,
        'mesaj', 'Kayıt başka bir cihazda veya kullanıcıda değiştirilmiş.');
    end if;
    if v_mevcut.durum <> 'ACIK' then
      raise exception 'Yalnızca açık kontrol düzenlenebilir.' using errcode = 'VT004';
    end if;
    v_detay_once := fn_kontrol_detay_ozeti(v_id);
    v_yeni := jsonb_populate_record(v_mevcut, k);
    update kontrol set musteri_id = v_yeni.musteri_id, talep_kaynagi = v_yeni.talep_kaynagi,
           talep_eden_firma_id = v_yeni.talep_eden_firma_id, talep_tarihi = v_yeni.talep_tarihi,
           muayene_tarihi = v_yeni.muayene_tarihi, yapan_personel_id = v_yeni.yapan_personel_id,
           onaylayan_personel_id = v_yeni.onaylayan_personel_id, sonuc_aciklamasi = v_yeni.sonuc_aciklamasi
     where kontrol_id = v_id;
  end if;

  -- maddeler
  if p_payload ? 'madde_sonuclari' then
    delete from kontrol_madde_sonucu where kontrol_id = v_id;
    insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_id, (e ->> 'madde_id')::smallint, (e ->> 'sonuc')::madde_sonucu, nullif(e ->> 'aciklama', '')
      from jsonb_array_elements(p_payload -> 'madde_sonuclari') e;
  end if;

  -- çekiş hesabı
  if p_payload ? 'cekis' then
    delete from cekis_yuk_degeri where hesap_id in (select hesap_id from cekis_hesabi where kontrol_id = v_id);
    delete from cekis_hesabi where kontrol_id = v_id;
    c := p_payload -> 'cekis';
    if c is not null and jsonb_typeof(c) = 'object' then
      insert into cekis_hesabi (kontrol_id, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, atik_gaz_tesisati_turu,
             guzergah, hava_temini, kurulum_odasi, agiz_tipi, agiz_zeta, mekan, rakim, guvenlik_se, duzeltme_sh,
             t_baca_agzi, t_disarida, t_isitilmayan, t_sicak_alan, t_cevre_havasi, isletme_turu, uyarilar)
      select v_id, coalesce(r.hesap_yazilimi, 'kesa-aladin'), r.yazilim_surumu, coalesce(r.hesap_standardi, 'EN_13384_1'),
             coalesce(r.hesap_tarihi, current_date), r.atik_gaz_tesisati_turu, coalesce(r.guzergah, 'BINA_DISINDA'),
             r.hava_temini, r.kurulum_odasi, r.agiz_tipi, r.agiz_zeta, r.mekan, r.rakim, r.guvenlik_se, r.duzeltme_sh,
             r.t_baca_agzi, r.t_disarida, r.t_isitilmayan, r.t_sicak_alan, r.t_cevre_havasi, r.isletme_turu, r.uyarilar
        from jsonb_populate_record(null::cekis_hesabi, c) r
      returning hesap_id into v_hesap;
      for y in select * from jsonb_array_elements(coalesce(c -> 'yukler', '[]'::jsonb)) loop
        insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, atesleme_guc_kw, co2_orani, atik_gaz_debisi,
               yanma_havasi_debisi, hava_ihtiyaci, atik_gaz_sicakligi, azami_sevk_basinci, gercek_sevk_basinci,
               basinc_sarti, basinc_uygun, negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
        select v_hesap, r.yuk_durumu, r.nominal_guc_kw, r.atesleme_guc_kw, r.co2_orani, r.atik_gaz_debisi,
               r.yanma_havasi_debisi, r.hava_ihtiyaci, r.atik_gaz_sicakligi, r.azami_sevk_basinci, r.gercek_sevk_basinci,
               r.basinc_sarti, (r.basinc_sarti >= 0), r.negatif_basinc, (r.negatif_basinc >= 0),
               r.sicaklik_farki, (r.sicaklik_farki >= 0), r.atik_gaz_hizi
          from jsonb_populate_record(null::cekis_yuk_degeri, y) r;
      end loop;
    end if;
  end if;

  -- sızdırmazlık
  if p_payload ? 'sizdirmazlik' then
    delete from sizdirmazlik_testi where kontrol_id = v_id;
    s := p_payload -> 'sizdirmazlik';
    if s is not null and jsonb_typeof(s) = 'object' then
      insert into sizdirmazlik_testi (kontrol_id, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi,
             test_basinci, baca_capi, test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak)
      select v_id, r.cihaz_marka, r.cihaz_model, r.cihaz_seri_no, r.kalibrasyon_tarihi, r.test_yontemi, r.test_basinci,
             r.baca_capi, r.test_uzunlugu, coalesce(r.kacak_birimi, 'M3_H'), r.izin_verilen_kacak, r.olculen_kacak
        from jsonb_populate_record(null::sizdirmazlik_testi, s) r;
    end if;
  end if;

  if p_payload ? 'standartlar' then
    delete from kontrol_standart where kontrol_id = v_id;
    insert into kontrol_standart (kontrol_id, standart_id)
    select distinct v_id, e::smallint from jsonb_array_elements_text(p_payload -> 'standartlar') e;
  elsif v_ilk then
    -- FR-27: kontrol açılırken türe göre varsayılan standartlar eklenir
    insert into kontrol_standart (kontrol_id, standart_id)
    select v_id, s.standart_id from standart s
     where s.aktif_mi and case v_yeni.kontrol_turu when 'PROJE' then s.proje_varsayilan when 'MONTAJ' then s.montaj_varsayilan
                                                   when 'PERIYODIK' then s.periyodik_varsayilan else s.sizdirmazlik_varsayilan end;
  end if;

  if p_payload ? 'notlar' then
    delete from kontrol_notu where kontrol_id = v_id;
    insert into kontrol_notu (kontrol_id, not_id, serbest_metin, sira_no)
    select v_id, nullif(e ->> 'not_id', '')::smallint, nullif(e ->> 'serbest_metin', ''), ord::smallint
      from jsonb_array_elements(p_payload -> 'notlar') with ordinality as t(e, ord);
  end if;

  v_detay_sonra := fn_kontrol_detay_ozeti(v_id);
  if v_detay_sonra is distinct from v_detay_once then
    insert into islem_logu (tablo_adi, kayit_anahtari, islem_turu, eski_deger, yeni_deger, kullanici_id)
    values ('kontrol_ayrinti', v_id::text, case when v_ilk then 'INSERT' else 'UPDATE' end::islem_turu,
            v_detay_once, v_detay_sonra, v_kul);
  end if;
  select * into v_mevcut from kontrol where kontrol_id = v_id;
  return jsonb_build_object('sonuc', 'BASARILI', 'kontrol_id', v_id, 'surum', v_mevcut.surum);
end $$;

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
              jsonb_build_object('kaynak', 'ARSIV', 'eski_rapor_no', p_ham ->> 'eski_rapor_no', 'ham_veri', p_ham),
              fn_dogrulama_kodu(), 'ARSIV');
    end if;
    perform set_config('vt.arsiv', 'off', true);
  exception when others then
    v_durum := 'HATALI'; v_hata := sqlerrm; v_kontrol := null;
    perform set_config('vt.arsiv', 'off', true);
  end;

  insert into aktarim_satiri (aktarim_id, satir_no, ham_veri, durum, hata_mesaji, bina_id, benzerlik_skoru, olusturulan_kontrol_id)
  values (p_aktarim_id, p_satir_no, p_ham, v_durum, v_hata,
          case when v_durum = 'HATALI' then null else v_bina end,
          case when v_durum = 'HATALI' then null else least(v_skor, 1) end, v_kontrol)
  on conflict (aktarim_id, satir_no) do update
     set ham_veri = excluded.ham_veri, durum = excluded.durum, hata_mesaji = excluded.hata_mesaji,
         bina_id = excluded.bina_id, benzerlik_skoru = excluded.benzerlik_skoru, olusturulan_kontrol_id = excluded.olusturulan_kontrol_id;
  return v_durum;
end $$;

create or replace function fn_istatistik(p_baslangic date default null, p_bitis date default null) returns jsonb
language sql stable set search_path = public as $$
  with r as (
    select ra.rapor_id, ra.rapor_tipi, ra.rapor_tarihi, ra.kaynak, k.kontrol_id, k.sonuc, k.yapan_personel_id, k.onaylayan_personel_id,
           k.talep_kaynagi, k.talep_eden_firma_id, b.montajci_firma_id
      from rapor ra join kontrol k on k.kontrol_id = ra.kontrol_id join baca b on b.baca_id = k.baca_id
     where ra.durum = 'ONAYLANDI'
       and ra.rapor_tarihi >= coalesce(p_baslangic, date '1900-01-01') and ra.rapor_tarihi <= coalesce(p_bitis, current_date))
  select jsonb_build_object(
    'donem', jsonb_build_object('baslangic', p_baslangic, 'bitis', coalesce(p_bitis, current_date)),
    'toplam', jsonb_build_object('rapor', (select count(*) from r),
                                 'uygun_degil', (select count(*) from r where sonuc = 'UYGUN_DEGIL'),
                                 'arsiv', (select count(*) from r where kaynak = 'ARSIV')),
    'aylik', coalesce((select jsonb_agg(x order by x.ay) from (
        select to_char(rapor_tarihi, 'YYYY-MM') ay, count(*) toplam,
               count(*) filter (where rapor_tipi = 'RPR001') proje, count(*) filter (where rapor_tipi = 'RPR002') montaj,
               count(*) filter (where rapor_tipi = 'RPR003') periyodik, count(*) filter (where rapor_tipi = 'RPR004') sizdirmazlik,
               count(*) filter (where sonuc = 'UYGUN_DEGIL') uygun_degil
          from r group by 1) x), '[]'),
    'personel', coalesce((select jsonb_agg(x order by x.kontrol desc, x.ad) from (
        select p.ad || ' ' || p.soyad ad,
               count(*) filter (where r.yapan_personel_id = p.personel_id) kontrol,
               count(*) filter (where r.yapan_personel_id = p.personel_id and r.sonuc = 'UYGUN_DEGIL') uygun_degil,
               count(*) filter (where r.onaylayan_personel_id = p.personel_id) onay
          from personel p join r on p.personel_id in (r.yapan_personel_id, r.onaylayan_personel_id)
         group by p.personel_id, p.ad, p.soyad) x), '[]'),
    'montajci_firma', coalesce((select jsonb_agg(x order by x.oran desc nulls last, x.rapor desc) from (
        select f.unvan, count(*) rapor, count(*) filter (where r.sonuc = 'UYGUN_DEGIL') uygun_degil,
               round(100.0 * count(*) filter (where r.sonuc = 'UYGUN_DEGIL') / count(*), 1) oran
          from r join firma f on f.firma_id = r.montajci_firma_id group by f.unvan) x), '[]'),
    'talep_kaynagi', coalesce((select jsonb_agg(x) from (
        select r.talep_kaynagi, coalesce(f.unvan, '—') firma, count(*) rapor
          from r left join firma f on f.firma_id = r.talep_eden_firma_id group by 1, 2 order by 3 desc) x), '[]'),
    'sik_uygunsuzluk', coalesce((select jsonb_agg(x order by x.sira) from (
        select rank() over (order by count(*) filter (where s.sonuc = 'UD') desc) sira, m.sira_no, m.madde_metni,
               count(*) filter (where s.sonuc = 'UD') uygun_degil, count(*) degerlendirme,
               round(100.0 * count(*) filter (where s.sonuc = 'UD') / nullif(count(*) filter (where s.sonuc <> 'NU'), 0), 1) oran
          from r join kontrol_madde_sonucu s on s.kontrol_id = r.kontrol_id join kontrol_maddesi m on m.madde_id = s.madde_id
         group by m.madde_id, m.sira_no, m.madde_metni
        having count(*) filter (where s.sonuc = 'UD') > 0
         order by 4 desc limit 10) x), '[]'),
    -- VG-86: en sık uygun değil çıkan maddeler, kontrol türü ve yıl kırılımında (her grupta ilk 5)
    'sik_uygunsuzluk_tur_yil', coalesce((select jsonb_agg(x order by x.yil desc, x.kontrol_turu, x.sira) from (
        select * from (
          select g.*, rank() over (partition by g.kontrol_turu, g.yil order by g.uygun_degil desc, g.sira_no) sira from (
            select k.kontrol_turu, extract(year from r.rapor_tarihi)::int yil, m.sira_no, m.madde_metni, count(*) uygun_degil
              from r join kontrol k on k.kontrol_id = r.kontrol_id join kontrol_madde_sonucu s on s.kontrol_id = r.kontrol_id and s.sonuc = 'UD'
              join kontrol_maddesi m on m.madde_id = s.madde_id
             group by 1, 2, 3, 4) g) t where t.sira <= 5) x), '[]'),
    -- VG-87: mühendis bazında aylık kontrol sayısı ve muayene ile onay arasındaki ortalama süre (gün)
    'muhendis_aylik', coalesce((select jsonb_agg(x order by x.ay desc, x.ad) from (
        select p.ad || ' ' || p.soyad ad, to_char(k.muayene_tarihi, 'YYYY-MM') ay, count(*) kontrol,
               round(avg(ra.onay_zamani::date - k.muayene_tarihi) filter (where r.kaynak = 'SISTEM'), 1) ort_onay_gun
          from r join kontrol k on k.kontrol_id = r.kontrol_id join rapor ra on ra.rapor_id = r.rapor_id
          join personel p on p.personel_id = k.yapan_personel_id
         group by p.personel_id, p.ad, p.soyad, 2) x), '[]'),
    -- VG-89: ısıl güç aralığı ve yakıt türüne göre çekiş hesabı uygunluk oranı
    'cekis_uygunluk', coalesce((select jsonb_agg(x order by x.yakit_turu, x.sira) from (
        select g.yakit_turu, g.sira, g.aralik, count(*) hesap, count(*) filter (where g.genel_sonuc = 'UYGUN') uygun,
               round(100.0 * count(*) filter (where g.genel_sonuc = 'UYGUN') / count(*), 1) oran
          from (select distinct on (c.hesap_id) c.hesap_id, c.genel_sonuc, y.yakit_turu,
                       case when y.isil_guc_kcal_h <= 20640 then 1 when y.isil_guc_kcal_h <= 42990 then 2
                            when y.isil_guc_kcal_h <= 85985 then 3 else 4 end sira,
                       case when y.isil_guc_kcal_h <= 20640 then '≤ 24 kW' when y.isil_guc_kcal_h <= 42990 then '24–50 kW'
                            when y.isil_guc_kcal_h <= 85985 then '50–100 kW' else '> 100 kW' end aralik
                  from r join cekis_hesabi c on c.kontrol_id = r.kontrol_id
                  join kontrol k on k.kontrol_id = r.kontrol_id
                  join yakici_cihaz y on y.baca_id = k.baca_id and y.aktif_mi
                 where c.genel_sonuc is not null
                 order by c.hesap_id, y.isil_guc_kcal_h desc) g
         group by g.yakit_turu, g.sira, g.aralik) x), '[]'))
$$;

-- =====================================================================
-- 0011_butunluk.sql  |  Kapsam denetiminde (16.12.2026) bulunan bütünlük açıklarının kapatılması
-- Kural: istemci (authenticated) rolü bu alanları doğrudan yazamaz; yalnız SECURITY DEFINER yordamlar
-- (rapor onayı, arşiv aktarımı, kontrol kaydı) yazabilir. Yordamların içinde current_user, sahip roldür.
-- =====================================================================

-- 1) FR-22/23/25, VG-55/56: baca statüsü elle değiştirilerek süreç sırası atlatılamaz.
--    YENI → MEVCUT geçişini yalnız sızdırmazlık raporunun onayı (tg_rapor_onay_sonrasi) yapar.
create or replace function tg_baca_statu_kilit() returns trigger language plpgsql set search_path = public as $$
begin
  if new.baca_statusu is distinct from old.baca_statusu and current_user in ('authenticated', 'anon') then
    raise exception 'Baca durumu elle değiştirilemez; yeni baca, sızdırmazlık raporu onaylanınca kendiliğinden "mevcut" olur.'
      using errcode = 'VT001';
  end if;
  return new;
end $$;
drop trigger if exists tg_04_statu_kilit on baca;
create trigger tg_04_statu_kilit before update on baca for each row execute function tg_baca_statu_kilit();

-- 2) VG-57: kontrolün sonucu, durumu ve onaylayanı yalnız rapor/onay/iptal yordamlarıyla değişir;
--    istemci kontrolü yalnız "açık ve sonuçsuz" olarak ekleyebilir.
--    VG-63: aynı bacaya aynı gün aynı türde ikinci kontrol açılamaz (iptal edilenler ve revizyonlar hariç).
--    VG-54: arşiv aktarımında da muayene tarihi gelecekte olamaz.
create or replace function tg_kontrol_butunluk() returns trigger language plpgsql set search_path = public as $$
begin
  if current_user in ('authenticated', 'anon') then
    if tg_op = 'INSERT' and (new.durum <> 'ACIK' or new.sonuc is not null) then
      raise exception 'Kontrol açık ve sonuçsuz açılır; sonuç rapor onayında belirlenir.' using errcode = 'VT004';
    end if;
    if tg_op = 'UPDATE' and (new.durum is distinct from old.durum or new.sonuc is distinct from old.sonuc
                             or new.onaylayan_personel_id is distinct from old.onaylayan_personel_id) then
      raise exception 'Kontrolün sonucu, durumu ve onaylayanı yalnız rapor onayı veya iptal işlemiyle değişir.' using errcode = 'VT004';
    end if;
  end if;
  if new.muayene_tarihi > current_date then
    raise exception 'Muayene tarihi gelecekte olamaz.' using errcode = 'VT002';
  end if;
  if tg_op = 'UPDATE' and new.muayene_tarihi is distinct from old.muayene_tarihi
     and exists (select 1 from rapor r where r.kontrol_id = new.kontrol_id and r.rapor_tarihi < new.muayene_tarihi) then
    raise exception 'Muayene tarihi, bu kontrolün rapor tarihinden sonraya alınamaz.' using errcode = 'VT002';
  end if;
  if tg_op = 'INSERT' and not new.revizyon_mu and exists (
       select 1 from kontrol k where k.baca_id = new.baca_id and k.kontrol_turu = new.kontrol_turu
          and k.muayene_tarihi = new.muayene_tarihi and k.durum <> 'IPTAL' and not k.revizyon_mu) then
    raise exception 'Bu bacada aynı gün aynı türde bir kontrol zaten kayıtlı.' using errcode = 'VT001';
  end if;
  return new;
end $$;
drop trigger if exists tg_04_butunluk on kontrol;
create trigger tg_04_butunluk before insert or update on kontrol for each row execute function tg_kontrol_butunluk();

-- 3) VG-54: rapor tarihi gelecekte olamaz ve muayene tarihinden önce olamaz (arşiv aktarımı dahil;
--    arşivde bu hata satırı HATALI yapar, diğer satırlar etkilenmez).
create or replace function tg_rapor_tarih() returns trigger language plpgsql set search_path = public as $$
declare v_muayene date;
begin
  if new.rapor_tarihi > current_date then
    raise exception 'Rapor tarihi gelecekte olamaz.' using errcode = 'VT002';
  end if;
  select muayene_tarihi into v_muayene from kontrol where kontrol_id = new.kontrol_id;
  if new.rapor_tarihi < v_muayene then
    raise exception 'Rapor tarihi muayene tarihinden önce olamaz.' using errcode = 'VT002';
  end if;
  return new;
end $$;
drop trigger if exists tg_04_tarih on rapor;
create trigger tg_04_tarih before insert on rapor for each row execute function tg_rapor_tarih();

-- 4) VG-42: bir bacada aynı tipte (yatay/dikey) tek aktif hat.
create unique index if not exists ux_hat_aktif on baca_hatti (baca_id, hat_tipi) where aktif_mi;

-- 5) VG-112: ek dosya yalnız PDF, JPG veya PNG.
alter table ek_dosya drop constraint if exists ck_ek_dosya_tur;
alter table ek_dosya add constraint ck_ek_dosya_tur check (lower(dosya_adi) ~ '\.(pdf|jpe?g|png)$');
do $$
begin
  if to_regclass('storage.buckets') is not null then
    update storage.buckets set allowed_mime_types = array['application/pdf', 'image/jpeg', 'image/png'] where id = 'ek-dosyalar';
  end if;
end $$;

-- 6) FR-60/VG-105: onay bekleyen kullanıcı sonuç hesabını doğrudan çağıramasın (yalnız yordamların içinden).
revoke execute on function fn_kontrol_sonuc_hesapla(bigint) from public, authenticated, anon;
-- =====================================================================
-- 0012_tamamlama.sql  |  Final öncesi eksiklerin tamamlanması (17.12.2026)
-- VG-86–VG-90 sorguları, imzalı PDF bağlama, kullanıcı adı, kontrol araması, RLS başarımı.
-- =====================================================================

-- ---------- FR-19 / VG-16: kullanıcının Google hesabındaki adı ----------
alter table kullanici add column if not exists ad_soyad varchar(120);
create or replace function tg_auth_yeni_kullanici() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into kullanici (auth_kullanici_id, eposta, ad_soyad)
  values (new.id, lower(new.email),
          nullif(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', '')), ''))
  on conflict do nothing;
  return new;
end $$;
update kullanici u set ad_soyad = nullif(btrim(coalesce(a.raw_user_meta_data ->> 'full_name', a.raw_user_meta_data ->> 'name', '')), '')
  from auth.users a where a.id = u.auth_kullanici_id and u.ad_soyad is null;

create or replace view v_kullanici_liste with (security_invoker = true) as
select u.kullanici_id, u.eposta, u.durum, u.rol, u.aktif_mi, u.olusturma_zamani, u.onay_zamani, u.son_giris_zamani,
       p.personel_id, p.ad || ' ' || p.soyad as personel, f.unvan as firma, a.eposta as onaylayan_eposta, u.ad_soyad
  from kullanici u left join personel p on p.personel_id = u.personel_id
  left join firma f on f.firma_id = p.firma_id left join kullanici a on a.kullanici_id = u.onaylayan_id;

-- ---------- VG-83: kontroller ekranında personel ve firma adıyla arama ----------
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

-- ---------- FR-44 / VG-30: imzalı PDF onaylı rapora bağlanır ----------
-- Kontrole "imzalı rapor" türünde dosya yüklendiğinde, kontrolün geçerli onaylı raporuna otomatik bağlanır
-- (rapor kilidi yalnız bu sütunun değişmesine izin verir). Rapor onayından önce yüklenmişse onayda bağlanır.
create or replace function tg_imzali_pdf_bagla() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_table_name = 'ek_dosya' then
    if new.dosya_turu = 'IMZALI_RAPOR' then
      update rapor set imzali_pdf_dosya_id = new.dosya_id where kontrol_id = new.kontrol_id and durum = 'ONAYLANDI';
    end if;
  elsif new.durum = 'ONAYLANDI' and new.imzali_pdf_dosya_id is null then
    new.imzali_pdf_dosya_id := (select max(dosya_id) from ek_dosya where kontrol_id = new.kontrol_id and dosya_turu = 'IMZALI_RAPOR');
  end if;
  return new;
end $$;
drop trigger if exists tg_93_imzali_pdf on ek_dosya;
create trigger tg_93_imzali_pdf after insert on ek_dosya for each row execute function tg_imzali_pdf_bagla();
drop trigger if exists tg_06_imzali_pdf on rapor;
create trigger tg_06_imzali_pdf before update of durum on rapor for each row execute function tg_imzali_pdf_bagla();

-- ---------- VG-88: tamamlanmamış yeni baca süreçleri ----------
insert into sistem_parametresi (parametre_adi, deger, veri_tipi, aciklama)
select 'yeni_baca_bekleme_gun', '90', 'TAMSAYI', 'Yeni bacada onaylı adımdan sonra bir sonraki kontrol için beklenen en uzun süre (gün)'
 where not exists (select 1 from sistem_parametresi where parametre_adi = 'yeni_baca_bekleme_gun');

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
                      and k2.kontrol_turu = case s.kontrol_turu when 'PROJE' then 'MONTAJ'::kontrol_turu else 'SIZDIRMAZLIK'::kontrol_turu end)
   order by 9 desc;
$$;

-- ---------- VG-90: olası mükerrer bina ve müşteri kayıtları ----------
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

revoke all on function fn_tamamlanmamis_yeni_baca(), fn_olasi_mukerrer(int), fn_kontrol_detay_ozeti(bigint),
                       tg_imzali_pdf_bagla(), tg_baca_statu_kilit(), tg_kontrol_butunluk(), tg_rapor_tarih() from public, anon;
grant execute on function fn_tamamlanmamis_yeni_baca(), fn_olasi_mukerrer(int) to authenticated;

-- ---------- NFR-01/NFR-03: RLS işlevleri satır başına değil sorgu başına bir kez çalışsın ----------
-- fn_aktif_mi() / fn_rol_var(...) çağrıları (select ...) içine alınır; PostgreSQL bunu tek seferlik alt sorgu
-- (InitPlan) olarak hesaplar. Denetim ölçümünde filtresiz sayım 13 s → 1 s'ye indi.
do $$
declare p record; v_using text; v_check text;
begin
  for p in select * from pg_policies where schemaname = 'public' loop
    v_using := p.qual; v_check := p.with_check;
    if v_using is not null and v_using !~* 'select fn_(aktif_mi|rol_var)' then
      v_using := regexp_replace(v_using, '(fn_aktif_mi\(\)|fn_rol_var\([^()]*\))', '(select \1)', 'g');
    end if;
    if v_check is not null and v_check !~* 'select fn_(aktif_mi|rol_var)' then
      v_check := regexp_replace(v_check, '(fn_aktif_mi\(\)|fn_rol_var\([^()]*\))', '(select \1)', 'g');
    end if;
    if v_using is distinct from p.qual then
      execute format('alter policy %I on %I.%I using (%s)', p.policyname, p.schemaname, p.tablename, v_using);
    end if;
    if v_check is distinct from p.with_check then
      execute format('alter policy %I on %I.%I with check (%s)', p.policyname, p.schemaname, p.tablename, v_check);
    end if;
  end loop;
end $$;
commit;
select (select count(*) from pg_tables where schemaname='public') tablo, (select count(*) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and not t.tgisinternal) tetikleyici, (select count(*) from pg_indexes where schemaname='public') dizin, (select count(*) from pg_policies where schemaname='public') politika;
