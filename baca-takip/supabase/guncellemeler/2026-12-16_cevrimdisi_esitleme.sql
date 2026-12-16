-- 16.12.2026: çevrimdışı eşitleme düzeltmesi (aynı kontrolde ikinci çevrimdışı düzenleme kayboluyordu).
-- Canlı Supabase'de SQL Editor'de bir kez çalıştırın. (Yeni kurulumlarda 0006 zaten bu hâliyle gelir.)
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
