-- =====================================================================
-- 0006_yordamlar.sql  |  Saklı yordamlar (iş akışı) ve sorgu fonksiyonları
-- Uygulama bu yordamları supabase.rpc(...) ile çağırır. Yazma yapanlar
-- SECURITY DEFINER'dır ve yetkiyi kendi içinde denetler.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Oturum / kullanıcı yönetimi
-- ---------------------------------------------------------------------
create or replace function sp_giris() returns jsonb
language plpgsql security definer set search_path = public as $$
declare k kullanici%rowtype; p personel%rowtype; f firma%rowtype;
begin
  select * into k from kullanici where auth_kullanici_id = auth.uid();
  if not found then return jsonb_build_object('durum', 'YOK'); end if;
  update kullanici set son_giris_zamani = now() where kullanici_id = k.kullanici_id;
  if k.personel_id is not null then
    select * into p from personel where personel_id = k.personel_id;
    select * into f from firma where firma_id = p.firma_id;
  end if;
  return jsonb_build_object(
    'kullanici_id', k.kullanici_id, 'eposta', k.eposta,
    'durum', case when k.durum = 'AKTIF' and not k.aktif_mi then 'PASIF' else k.durum::text end,
    'rol', k.rol, 'personel_id', k.personel_id,
    'ad_soyad', case when p.personel_id is not null then p.ad || ' ' || p.soyad end,
    'firma', f.unvan, 'onay_yetkisi', coalesce(p.onay_yetkisi, false));
end $$;

create or replace function sp_kullanici_onayla(p_kullanici_id bigint, p_personel_id bigint, p_rol kullanici_rol)
returns void language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici
     set durum = 'AKTIF', personel_id = p_personel_id, rol = p_rol, aktif_mi = true,
         onaylayan_id = v_yon, onay_zamani = now()
   where kullanici_id = p_kullanici_id and durum in ('BEKLIYOR', 'RED');
  if not found then raise exception 'Onaylanacak bekleyen kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

create or replace function sp_kullanici_reddet(p_kullanici_id bigint) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici set durum = 'RED', onaylayan_id = v_yon, onay_zamani = now()
   where kullanici_id = p_kullanici_id and durum = 'BEKLIYOR';
  if not found then raise exception 'Reddedilecek bekleyen kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

create or replace function sp_kullanici_durum_ayarla(p_kullanici_id bigint, p_aktif boolean) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici set aktif_mi = p_aktif where kullanici_id = p_kullanici_id and durum = 'AKTIF';
  if not found then raise exception 'Aktif kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

create or replace function sp_kullanici_rol_degistir(p_kullanici_id bigint, p_rol kullanici_rol) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI');
begin
  update kullanici set rol = p_rol where kullanici_id = p_kullanici_id and durum = 'AKTIF';
  if not found then raise exception 'Aktif kullanıcı bulunamadı.' using errcode = 'VT006'; end if;
end $$;

-- Kurulum: ilk yöneticiyi atar. Yalnızca veritabanı sahibi/service_role çağırabilir (aşağıda REVOKE).
create or replace function sp_ilk_yonetici_ata(p_eposta text, p_ad text, p_soyad text, p_firma_id bigint) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_pid bigint; v_kid bigint;
begin
  if exists (select 1 from kullanici where rol = 'YONETICI' and durum = 'AKTIF') then
    raise exception 'Sistemde zaten aktif bir yönetici var.' using errcode = 'VT009';
  end if;
  select kullanici_id into v_kid from kullanici where eposta = lower(p_eposta);
  if v_kid is null then
    raise exception 'Önce % adresiyle Google ile bir kez giriş yapılmalı.', p_eposta using errcode = 'VT014';
  end if;
  insert into personel (firma_id, ad, soyad, eposta, onay_yetkisi) values (p_firma_id, p_ad, p_soyad, lower(p_eposta), true)
  returning personel_id into v_pid;
  update kullanici set personel_id = v_pid, rol = 'YONETICI', durum = 'AKTIF', onay_zamani = now() where kullanici_id = v_kid;
  return v_kid;
end $$;

-- ---------------------------------------------------------------------
-- Bina: benzer kayıt bulma ve birleştirme (VG-03, VG-72)
-- ---------------------------------------------------------------------
create or replace function fn_benzer_bina_bul(p_ilce_id int, p_mahalle text, p_cadde text, p_dis text, p_ic text)
returns table (bina_id bigint, adres_ham text, bina_adi varchar, skor numeric, ayni_mi boolean)
language plpgsql stable set search_path = public, extensions as $$
declare
  v_anahtar text := fn_bina_anahtar(p_mahalle, p_cadde, p_dis, p_ic);
  v_uyari numeric := fn_param_sayi('benzerlik_uyari_esigi', 0.60);
  v_ayni  numeric := fn_param_sayi('benzerlik_ayni_esigi', 0.85);
begin
  return query
  select b.bina_id, b.adres_ham, b.bina_adi, s.skor,
         (s.skor >= v_ayni) as ayni_mi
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

create or replace function sp_bina_birlestir(p_kaynak bigint, p_hedef bigint) returns void
language plpgsql security definer set search_path = public as $$
declare v_yon bigint := fn_yetki_zorunlu('YONETICI'); v_i1 int; v_i2 int;
begin
  if p_kaynak = p_hedef then raise exception 'Kaynak ve hedef bina aynı olamaz.' using errcode = 'VT010'; end if;
  select ilce_id into v_i1 from bina where bina_id = p_kaynak;
  select ilce_id into v_i2 from bina where bina_id = p_hedef;
  if v_i1 is null or v_i2 is null then raise exception 'Bina bulunamadı.' using errcode = 'VT010'; end if;
  update baca set bina_id = p_hedef where bina_id = p_kaynak;
  update aktarim_satiri set bina_id = p_hedef where bina_id = p_kaynak;
  update bina set aktif_mi = false where bina_id = p_kaynak;
end $$;

-- ---------------------------------------------------------------------
-- Kontrol kaydetme (çevrimiçi ve çevrimdışı eşitleme ortak yordamı)
-- ---------------------------------------------------------------------
-- VG-38: kontrolün ayrıntı tabloları (madde sonuçları, çekiş, sızdırmazlık, standart, not) tek bir JSON özetinde
-- toplanır; sp_kontrol_kaydet kayıttan önce ve sonra bu özeti karşılaştırır, değiştiyse işlem günlüğüne tek satır yazar.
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

-- Çevrimdışı taslakları sunucuya işler; aynı istemci kimliğiyle tekrar çağrı güvenlidir (VG-108, VG-109)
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

-- ---------------------------------------------------------------------
-- Rapor üretimi, onay, revizyon, iptal
-- ---------------------------------------------------------------------
-- Raporun hazır olup olmadığını denetler ve kontrol sonucunu ölçülerden türetir
create or replace function fn_kontrol_sonuc_hesapla(p_kontrol_id bigint) returns kontrol_sonucu
language plpgsql stable security definer set search_path = public as $$
declare k kontrol%rowtype; v_sonuc kontrol_sonucu; v_eksik int; v_ud int; v_gs kontrol_sonucu; v_test varchar;
begin
  select * into k from kontrol where kontrol_id = p_kontrol_id;
  if not found then raise exception 'Kontrol bulunamadı.' using errcode = 'VT001'; end if;

  if k.kontrol_turu = 'PROJE' then
    select genel_sonuc into v_gs from cekis_hesabi where kontrol_id = p_kontrol_id;
    if v_gs is null then raise exception 'Proje kontrolü için çekiş hesabı ve yük değerleri girilmelidir.' using errcode = 'VT011'; end if;
    v_sonuc := v_gs;
  elsif k.kontrol_turu in ('MONTAJ', 'PERIYODIK') then
    select count(*) into v_eksik from kontrol_maddesi m
     where m.aktif_mi and not exists (select 1 from kontrol_madde_sonucu s where s.kontrol_id = p_kontrol_id and s.madde_id = m.madde_id);
    if v_eksik > 0 then raise exception 'Kontrol listesinde % madde işaretlenmemiş.', v_eksik using errcode = 'VT011'; end if;
    select count(*) into v_ud from kontrol_madde_sonucu where kontrol_id = p_kontrol_id and sonuc = 'UD';
    v_sonuc := case when v_ud > 0 then 'UYGUN_DEGIL' else 'UYGUN' end;
    -- FR-29, VG-61: periyodik kontrol sahadan alınan verilerle yapılan çekiş simülasyonuna dayanır → çekiş hesabı zorunlu.
    -- Montajda isteğe bağlıdır. Girilen hesabın "uygun değil" sonucu kontrol sonucunu da "uygun değil" yapar.
    -- (Arşiv aktarımı bu fonksiyonu çağırmaz; eski raporlar bu kuraldan muaftır.)
    if k.kontrol_turu = 'PERIYODIK' and not exists (select 1 from cekis_hesabi where kontrol_id = p_kontrol_id) then
      raise exception 'Periyodik kontrol için çekiş hesabı ve yük değerleri girilmelidir.' using errcode = 'VT011';
    end if;
    if exists (select 1 from cekis_hesabi where kontrol_id = p_kontrol_id) then
      select genel_sonuc into v_gs from cekis_hesabi where kontrol_id = p_kontrol_id;
      if v_gs is null then raise exception 'Çekiş hesabı açılmış ama yük değerleri girilmemiş.' using errcode = 'VT011'; end if;
      if v_gs = 'UYGUN_DEGIL' then v_sonuc := 'UYGUN_DEGIL'; end if;
    end if;
  else
    select sonuc into v_test from sizdirmazlik_testi where kontrol_id = p_kontrol_id;
    if v_test is null then raise exception 'Sızdırmazlık test ölçümleri girilmelidir.' using errcode = 'VT011'; end if;
    v_sonuc := case when v_test = 'SAGLADI' then 'UYGUN' else 'UYGUN_DEGIL' end;
  end if;

  if v_sonuc = 'UYGUN_DEGIL' and coalesce(btrim(k.sonuc_aciklamasi), '') = '' then
    raise exception '"Uygun değil" sonuçlar için sonuç açıklaması zorunludur.' using errcode = 'VT003';
  end if;
  return v_sonuc;
end $$;

create or replace function sp_rapor_olustur(p_kontrol_id bigint) returns bigint
language plpgsql security definer set search_path = public as $$
declare v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'); k kontrol%rowtype; v_sonuc kontrol_sonucu;
  v_tip rapor_tipi; v_no varchar; v_id bigint;
begin
  select * into k from kontrol where kontrol_id = p_kontrol_id for update;
  if not found then raise exception 'Kontrol bulunamadı.' using errcode = 'VT001'; end if;
  if k.durum <> 'ACIK' then raise exception 'Yalnızca açık kontrolden rapor üretilir.' using errcode = 'VT004'; end if;
  if exists (select 1 from rapor where kontrol_id = p_kontrol_id) then
    raise exception 'Bu kontrol için rapor zaten üretilmiş.' using errcode = 'VT004';
  end if;
  v_sonuc := fn_kontrol_sonuc_hesapla(p_kontrol_id);
  update kontrol set sonuc = v_sonuc where kontrol_id = p_kontrol_id;
  v_tip := fn_rapor_tipi_of(k.kontrol_turu);
  v_no  := sp_rapor_no_uret(v_tip, extract(year from current_date)::int);
  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, dogrulama_kodu)
  values (p_kontrol_id, v_no, v_tip, current_date, fn_dogrulama_kodu())
  returning rapor_id into v_id;
  return v_id;
end $$;

-- onay anında tüm içerik değişmez JSON olarak saklanır (VG-31)
create or replace function fn_rapor_goruntusu(p_kontrol_id bigint) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'kontrol', to_jsonb(k) - 'istemci_kimligi',
    'baca', to_jsonb(b) || jsonb_build_object(
        'imalatci', (select unvan from firma where firma_id = b.imalatci_firma_id),
        'montajci', (select unvan from firma where firma_id = b.montajci_firma_id),
        'myk3', (select p.ad || ' ' || p.soyad || coalesce(' (' || p.myk_belge_no || ')', '') from personel p where p.personel_id = b.myk3_personel_id),
        'myk4', (select p.ad || ' ' || p.soyad || coalesce(' (' || p.myk_belge_no || ')', '') from personel p where p.personel_id = b.myk4_personel_id)),
    'bina', to_jsonb(bi) || jsonb_build_object('ilce_adi', ic.ilce_adi, 'il_adi', il.il_adi),
    'musteri', jsonb_build_object('ad_unvan', m.ad_unvan, 'telefon', m.telefon, 'eposta', m.eposta),
    'talep_eden_firma', (select f.unvan from firma f where f.firma_id = k.talep_eden_firma_id),
    'yapan', (select jsonb_build_object('ad_soyad', p.ad || ' ' || p.soyad, 'unvan', p.unvan, 'myk_seviye', p.myk_seviye,
                                        'myk_belge_no', p.myk_belge_no, 'firma', f.unvan)
                from personel p join firma f on f.firma_id = p.firma_id where p.personel_id = k.yapan_personel_id),
    'onaylayan', (select jsonb_build_object('ad_soyad', p.ad || ' ' || p.soyad, 'unvan', p.unvan, 'myk_belge_no', p.myk_belge_no)
                    from personel p where p.personel_id = k.onaylayan_personel_id),
    'cihazlar', coalesce((select jsonb_agg(to_jsonb(c) order by c.cihaz_id) from yakici_cihaz c where c.baca_id = k.baca_id and c.aktif_mi), '[]'),
    'hatlar', coalesce((select jsonb_agg(to_jsonb(h) || jsonb_build_object('direnc_unsurlari',
                 coalesce((select jsonb_agg(to_jsonb(d) order by d.direnc_id) from hat_direnc_unsuru d where d.hat_id = h.hat_id), '[]'))
                 order by h.hat_id) from baca_hatti h where h.baca_id = k.baca_id and h.aktif_mi), '[]'),
    'cekis', (select to_jsonb(ch) || jsonb_build_object('yukler',
                 coalesce((select jsonb_agg(to_jsonb(y) order by y.yuk_durumu) from cekis_yuk_degeri y where y.hesap_id = ch.hesap_id), '[]'))
                from cekis_hesabi ch where ch.kontrol_id = k.kontrol_id),
    'maddeler', coalesce((select jsonb_agg(jsonb_build_object('sira_no', mm.sira_no, 'madde_metni', mm.madde_metni,
                 'madde_grubu', mm.madde_grubu, 'sonuc', s.sonuc, 'aciklama', s.aciklama) order by mm.sira_no)
                from kontrol_madde_sonucu s join kontrol_maddesi mm on mm.madde_id = s.madde_id where s.kontrol_id = k.kontrol_id), '[]'),
    'sizdirmazlik', (select to_jsonb(t) from sizdirmazlik_testi t where t.kontrol_id = k.kontrol_id),
    'standartlar', coalesce((select jsonb_agg(sd.standart_kodu order by sd.standart_kodu)
                from kontrol_standart ks join standart sd on sd.standart_id = ks.standart_id where ks.kontrol_id = k.kontrol_id), '[]'),
    'notlar', coalesce((select jsonb_agg(coalesce(n.serbest_metin, ns.not_metni) order by n.sira_no)
                from kontrol_notu n left join not_sablonu ns on ns.not_id = n.not_id where n.kontrol_id = k.kontrol_id), '[]')
  )
  from kontrol k
  join baca b on b.baca_id = k.baca_id
  join bina bi on bi.bina_id = b.bina_id
  join ilce ic on ic.ilce_id = bi.ilce_id
  join il on il.il_id = ic.il_id
  join musteri m on m.musteri_id = k.musteri_id
  where k.kontrol_id = p_kontrol_id
$$;

-- taslak/onaylı önizleme: yalnız aktif kullanıcılar çağırabilir
create or replace function fn_rapor_onizleme(p_kontrol_id bigint) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not fn_aktif_mi() then raise exception 'Hesabınız henüz onaylanmadı.' using errcode = 'VT014'; end if;
  return fn_rapor_goruntusu(p_kontrol_id);
end $$;

create or replace function sp_raporu_onayla(p_rapor_id bigint) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('ONAY_MUHENDISI');   -- VG-99: rapor onayı yalnız onay mühendisi
  v_per bigint := fn_personel_id();
  r rapor%rowtype; k kontrol%rowtype; v_sonuc kontrol_sonucu; v_gor jsonb;
begin
  select * into r from rapor where rapor_id = p_rapor_id for update;
  if not found then raise exception 'Rapor bulunamadı.' using errcode = 'VT001'; end if;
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
  -- revizyon ise önceki sürüm önce geçersiz kılınır (aynı numaralı tek geçerli sürüm kuralı)
  if r.onceki_rapor_id is not null then
    update rapor set durum = 'GECERSIZ' where rapor_id = r.onceki_rapor_id and durum = 'ONAYLANDI';
  end if;
  perform set_config('vt.onay', 'on', true);
  update rapor set durum = 'ONAYLANDI', onay_zamani = now(), veri_goruntusu = v_gor where rapor_id = p_rapor_id;
  perform set_config('vt.onay', 'off', true);
  return jsonb_build_object('rapor_id', p_rapor_id, 'rapor_no', r.rapor_no, 'sonuc', v_sonuc);
end $$;

create or replace function sp_kontrol_iptal(p_kontrol_id bigint, p_gerekce text) returns void
language plpgsql security definer set search_path = public as $$
declare v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');
begin
  if coalesce(btrim(p_gerekce), '') = '' then raise exception 'İptal gerekçesi zorunludur.' using errcode = 'VT003'; end if;
  update kontrol set durum = 'IPTAL', sonuc_aciklamasi = coalesce(sonuc_aciklamasi || E'\n', '') || 'İptal gerekçesi: ' || p_gerekce
   where kontrol_id = p_kontrol_id and durum = 'ACIK';
  if not found then raise exception 'Yalnızca açık kontrol iptal edilebilir.' using errcode = 'VT004'; end if;
  update rapor set durum = 'GECERSIZ' where kontrol_id = p_kontrol_id and durum = 'TASLAK';
end $$;

-- Onaylı rapor için revizyon açar: kontrol ve ayrıntıları kopyalanır, aynı numaranın sonraki revizyonu taslak olur
create or replace function sp_revizyon_ac(p_rapor_id bigint, p_gerekce text) returns bigint
language plpgsql security definer set search_path = public as $$
declare
  v_kul bigint := fn_yetki_zorunlu('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI');   -- VG-99: kontrol verisini mühendisler yazar
  r rapor%rowtype; k kontrol%rowtype; v_yk bigint; v_yr bigint; v_eh bigint; v_yh bigint;
begin
  if coalesce(btrim(p_gerekce), '') = '' then raise exception 'Revizyon gerekçesi zorunludur.' using errcode = 'VT012'; end if;
  select * into r from rapor where rapor_id = p_rapor_id for update;
  if not found or r.durum <> 'ONAYLANDI' then
    raise exception 'Yalnızca güncel ve onaylı rapora revizyon açılabilir.' using errcode = 'VT012';
  end if;
  if exists (select 1 from rapor where onceki_rapor_id = p_rapor_id and durum <> 'GECERSIZ') then
    raise exception 'Bu raporun açık bir revizyonu zaten var.' using errcode = 'VT012';
  end if;
  select * into k from kontrol where kontrol_id = r.kontrol_id;

  insert into kontrol (baca_id, musteri_id, kontrol_turu, onceki_kontrol_id, talep_kaynagi, talep_eden_firma_id, talep_tarihi,
                       muayene_tarihi, yapan_personel_id, sonuc_aciklamasi, revizyon_mu, olusturan_kullanici_id)
  values (k.baca_id, k.musteri_id, k.kontrol_turu, k.kontrol_id, k.talep_kaynagi, k.talep_eden_firma_id, k.talep_tarihi,
          k.muayene_tarihi, k.yapan_personel_id, k.sonuc_aciklamasi, true, v_kul)
  returning kontrol_id into v_yk;

  insert into kontrol_madde_sonucu (kontrol_id, madde_id, sonuc, aciklama)
    select v_yk, madde_id, sonuc, aciklama from kontrol_madde_sonucu where kontrol_id = k.kontrol_id;
  insert into kontrol_standart (kontrol_id, standart_id)
    select v_yk, standart_id from kontrol_standart where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, not_id, serbest_metin, sira_no)
    select v_yk, not_id, serbest_metin, sira_no from kontrol_notu where kontrol_id = k.kontrol_id;
  insert into kontrol_notu (kontrol_id, serbest_metin, sira_no)
    values (v_yk, 'Revizyon gerekçesi: ' || p_gerekce, coalesce((select max(sira_no) from kontrol_notu where kontrol_id = v_yk), 0) + 1);
  insert into sizdirmazlik_testi (kontrol_id, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi,
                                  test_basinci, baca_capi, test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak)
    select v_yk, cihaz_marka, cihaz_model, cihaz_seri_no, kalibrasyon_tarihi, test_yontemi, test_basinci, baca_capi,
           test_uzunlugu, kacak_birimi, izin_verilen_kacak, olculen_kacak from sizdirmazlik_testi where kontrol_id = k.kontrol_id;

  select hesap_id into v_eh from cekis_hesabi where kontrol_id = k.kontrol_id;
  if v_eh is not null then
    insert into cekis_hesabi (kontrol_id, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, atik_gaz_tesisati_turu,
           guzergah, hava_temini, kurulum_odasi, agiz_tipi, agiz_zeta, mekan, rakim, guvenlik_se, duzeltme_sh,
           t_baca_agzi, t_disarida, t_isitilmayan, t_sicak_alan, t_cevre_havasi, isletme_turu, uyarilar)
      select v_yk, hesap_yazilimi, yazilim_surumu, hesap_standardi, hesap_tarihi, atik_gaz_tesisati_turu,
             guzergah, hava_temini, kurulum_odasi, agiz_tipi, agiz_zeta, mekan, rakim, guvenlik_se, duzeltme_sh,
             t_baca_agzi, t_disarida, t_isitilmayan, t_sicak_alan, t_cevre_havasi, isletme_turu, uyarilar
        from cekis_hesabi where hesap_id = v_eh
      returning hesap_id into v_yh;
    insert into cekis_yuk_degeri (hesap_id, yuk_durumu, nominal_guc_kw, atesleme_guc_kw, co2_orani, atik_gaz_debisi,
           yanma_havasi_debisi, hava_ihtiyaci, atik_gaz_sicakligi, azami_sevk_basinci, gercek_sevk_basinci,
           basinc_sarti, basinc_uygun, negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi)
      select v_yh, yuk_durumu, nominal_guc_kw, atesleme_guc_kw, co2_orani, atik_gaz_debisi,
             yanma_havasi_debisi, hava_ihtiyaci, atik_gaz_sicakligi, azami_sevk_basinci, gercek_sevk_basinci,
             basinc_sarti, basinc_uygun, negatif_basinc, negatif_basinc_uygun, sicaklik_farki, sicaklik_uygun, atik_gaz_hizi
        from cekis_yuk_degeri where hesap_id = v_eh;
  end if;

  insert into rapor (kontrol_id, rapor_no, rapor_tipi, rapor_tarihi, revizyon_no, onceki_rapor_id, dogrulama_kodu)
  values (v_yk, r.rapor_no, r.rapor_tipi, current_date, r.revizyon_no + 1, r.rapor_id, fn_dogrulama_kodu())
  returning rapor_id into v_yr;
  return v_yr;
end $$;

-- ---------------------------------------------------------------------
-- Geçmiş rapor aktarımı (Excel/CSV satırı) — satır başına kendi alt işlemi (SAVEPOINT)
-- ---------------------------------------------------------------------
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

-- bekleyen satırı kullanıcının kararıyla işler: p_bina_id verilirse o binaya, null ise yeni bina açılır
create or replace function sp_arsiv_elle_esle(p_satir_id bigint, p_bina_id bigint) returns aktarim_durumu
language plpgsql security definer set search_path = public as $$
declare v_kul bigint := fn_yetki_zorunlu('BURO'); s aktarim_satiri%rowtype;
begin
  select * into s from aktarim_satiri where satir_id = p_satir_id and durum in ('ELLE_ESLESTIRME_BEKLIYOR', 'HATALI');
  if not found then raise exception 'İşlenecek satır bulunamadı.' using errcode = 'VT011'; end if;
  return sp_arsiv_satiri_aktar(s.aktarim_id, s.satir_no, s.ham_veri, p_bina_id, p_bina_id is null);
end $$;

-- ---------------------------------------------------------------------
-- Sorgu fonksiyonları (SECURITY INVOKER: RLS geçerlidir)
-- ---------------------------------------------------------------------
create or replace function fn_bina_gecmisi(p_bina_id bigint)
returns table (rapor_id bigint, rapor_no varchar, rapor_tipi rapor_tipi, rapor_tarihi date, revizyon_no smallint,
               durum rapor_durumu, sonuc kontrol_sonucu, kaynak rapor_kaynagi, baca_id bigint, baca_tanimi varchar, kontrol_id bigint)
language sql stable set search_path = public as $$
  select r.rapor_id, r.rapor_no, r.rapor_tipi, r.rapor_tarihi, r.revizyon_no, r.durum, k.sonuc, r.kaynak,
         b.baca_id, b.baca_tanimi, k.kontrol_id
    from baca b join kontrol k on k.baca_id = b.baca_id join rapor r on r.kontrol_id = k.kontrol_id
   where b.bina_id = p_bina_id
   order by r.rapor_tarihi desc, r.rapor_id desc
$$;

-- FR-54: son onaylı periyodik kontrol veya sızdırmazlık testinden itibaren periyot (ay) dolan / dolmak üzere olan bacalar
create or replace function fn_yaklasan_periyodik(p_gun int default 30)
returns table (baca_id bigint, bina_id bigint, adres text, musteri_id bigint, musteri_adi varchar, musteri_eposta varchar,
               son_kontrol_tarihi date, vade date, kalan_gun int, son_rapor_no varchar, yapan_personel_id bigint)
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

-- FR-65 / FR-66: hatırlatmalar ilgili muayene personeline ve aktif yöneticilere kuyruğa alınır.
-- (baca, personel, vade) tekil olduğundan aynı vade için aynı kişiye ikinci e-posta oluşmaz (VG-107).
create or replace function sp_hatirlatma_planla(p_gun int default null) returns int
language plpgsql security definer set search_path = public as $$
declare v_gun int := coalesce(p_gun, fn_param_sayi('hatirlatma_gun', 30)::int); v_say int;
begin
  if auth.uid() is not null and not fn_yonetici_mi() then
    raise exception 'Bu işlem için yönetici yetkisi gerekir.' using errcode = 'VT006';
  end if;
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
  get diagnostics v_say = row_count;
  return v_say;
end $$;

-- FR-55: dönem, personel, firma ve sonuç bazında istatistikler; en sık uygunsuz maddeler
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
-- Herkese açık rapor doğrulama: kişisel veri veya tam adres dönmez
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
  return jsonb_build_object('bulundu', true, 'rapor_no', r.rapor_no, 'rapor_tipi', r.rapor_tipi, 'rapor_tarihi', r.rapor_tarihi,
    'revizyon_no', r.revizyon_no, 'durum', r.durum, 'kaynak', r.kaynak, 'sonuc', r.sonuc,
    'guncel_mi', (r.durum = 'ONAYLANDI'), 'daha_yeni_surum_var', r.yeni_surum_var, 'il', r.il_adi, 'ilce', r.ilce_adi);
end $$;

-- Ana panel sayaçları
create or replace function fn_panel_ozeti() returns jsonb
language plpgsql stable set search_path = public as $$
declare v jsonb;
begin
  select jsonb_build_object(
    'acik_kontrol', (select count(*) from kontrol where durum = 'ACIK'),
    'onay_bekleyen_rapor', (select count(*) from rapor where durum = 'TASLAK'),
    'yaklasan_periyodik', (select count(*) from fn_yaklasan_periyodik(fn_param_sayi('hatirlatma_gun', 30)::int) where kalan_gun >= 0),
    'geciken_periyodik', (select count(*) from fn_yaklasan_periyodik(0) where kalan_gun < 0),
    'bekleyen_kullanici', (select count(*) from kullanici where durum = 'BEKLIYOR'),
    'elle_esleme_bekleyen', (select count(*) from aktarim_satiri where durum = 'ELLE_ESLESTIRME_BEKLIYOR'),
    'son_12_ay', coalesce((select jsonb_object_agg(rapor_tipi, n) from
         (select rapor_tipi, count(*) n from rapor where durum in ('ONAYLANDI','GECERSIZ')
           and rapor_tarihi >= current_date - interval '12 months' group by rapor_tipi) t), '{}'::jsonb),
    'uygun_degil_son_12_ay', (select count(*) from rapor r join kontrol k on k.kontrol_id = r.kontrol_id
         where r.durum = 'ONAYLANDI' and k.sonuc = 'UYGUN_DEGIL' and r.rapor_tarihi >= current_date - interval '12 months')
  ) into v;
  return v;
end $$;
