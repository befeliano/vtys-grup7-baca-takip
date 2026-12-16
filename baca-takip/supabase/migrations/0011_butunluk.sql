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
