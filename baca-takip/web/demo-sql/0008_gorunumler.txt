-- =====================================================================
-- 0008_gorunumler.sql  |  Liste ekranları ve dışa aktarım için görünümler
-- security_invoker: görünüm, çağıran kullanıcının RLS yetkileriyle çalışır.
-- =====================================================================

create view v_bina_ozet with (security_invoker = true) as
select bi.bina_id, bi.adres_ham, bi.bina_adi, bi.mahalle, bi.cadde_sokak, bi.dis_kapi_no, bi.ic_kapi_no, bi.rakim, bi.aktif_mi,
       bi.adres_normalize || ' ' || fn_tr_sade(coalesce(bi.bina_adi, '') || ' ' || ic.ilce_adi) as ara,
       ic.ilce_id, ic.ilce_adi, il.il_id, il.il_adi,
       (select count(*) from baca b where b.bina_id = bi.bina_id and b.aktif_mi)  as baca_sayisi,
       (select max(r.rapor_tarihi) from baca b join kontrol k on k.baca_id = b.baca_id
          join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI' where b.bina_id = bi.bina_id) as son_rapor_tarihi
  from bina bi join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id;

create view v_baca_ozet with (security_invoker = true) as
select b.baca_id, b.bina_id, b.baca_tanimi, b.tesisat_no, b.abone_no, b.yakma_tertibati, b.baca_konumu, b.baca_statusu,
       b.montaj_tarihi, b.aktif_mi, bi.adres_ham, ic.ilce_adi, il.il_adi,
       bi.adres_normalize || ' ' || coalesce(b.tesisat_no, '') || ' ' || coalesce(b.abone_no, '') || ' ' || fn_tr_sade(coalesce(b.baca_tanimi, '') || ' ' || ic.ilce_adi) as ara,
       (select count(*) from yakici_cihaz c where c.baca_id = b.baca_id and c.aktif_mi)               as cihaz_sayisi,
       (select coalesce(sum(c.isil_guc_kcal_h * c.cihaz_sayisi), 0) from yakici_cihaz c where c.baca_id = b.baca_id and c.aktif_mi) as toplam_kcal_h,
       (select max(r.rapor_tarihi) from kontrol k join rapor r on r.kontrol_id = k.kontrol_id and r.durum = 'ONAYLANDI'
          where k.baca_id = b.baca_id)                                                               as son_rapor_tarihi,
       im.unvan as imalatci_unvan, mo.unvan as montajci_unvan
  from baca b join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
  left join firma im on im.firma_id = b.imalatci_firma_id
  left join firma mo on mo.firma_id = b.montajci_firma_id;

create view v_kontrol_liste with (security_invoker = true) as
select k.kontrol_id, k.kontrol_turu, k.durum, k.sonuc, k.muayene_tarihi, k.revizyon_mu, k.surum, k.baca_id,
       bi.bina_id, bi.adres_ham, ic.ilce_adi, m.musteri_id, m.ad_unvan as musteri_adi,
       yp.ad || ' ' || yp.soyad as yapan, op.ad || ' ' || op.soyad as onaylayan,
       r.rapor_id, r.rapor_no, r.rapor_tipi, r.durum as rapor_durumu, r.revizyon_no,
       bi.adres_normalize || ' ' || m.ad_normalize || ' ' || lower(coalesce(r.rapor_no, '')) as ara
  from kontrol k
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id join ilce ic on ic.ilce_id = bi.ilce_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id
  left join rapor r on r.kontrol_id = k.kontrol_id;

create view v_rapor_liste with (security_invoker = true) as
select r.rapor_id, r.rapor_no, r.rapor_tipi, r.rapor_tarihi, r.revizyon_no, r.durum, r.kaynak, r.dogrulama_kodu, r.onay_zamani,
       k.kontrol_id, k.kontrol_turu, k.sonuc, k.muayene_tarihi,
       bi.bina_id, bi.adres_ham, bi.mahalle, ic.ilce_adi, il.il_adi,
       m.ad_unvan as musteri_adi, b.baca_id, b.tesisat_no,
       yp.ad || ' ' || yp.soyad as yapan, op.ad || ' ' || op.soyad as onaylayan,
       k.talep_kaynagi, tf.unvan as talep_eden_firma, mf.unvan as montajci_firma,
       -- FR-57: dışa aktarımda ısıl güç kcal/h cinsinden
       (select coalesce(sum(c.isil_guc_kcal_h * c.cihaz_sayisi), 0) from yakici_cihaz c where c.baca_id = b.baca_id and c.aktif_mi) as toplam_kcal_h,
       -- FR-53: müşteri, adres, rapor no, tesisat, personel ve firmaya göre aksan duyarsız arama
       bi.adres_normalize || ' ' || m.ad_normalize || ' ' || lower(r.rapor_no) || ' ' || coalesce(b.tesisat_no, '') || ' ' ||
       fn_tr_sade(concat_ws(' ', yp.ad, yp.soyad, op.ad, op.soyad, tf.unvan, mf.unvan, ic.ilce_adi)) as ara
  from rapor r join kontrol k on k.kontrol_id = r.kontrol_id
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id
  join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id
  left join firma tf on tf.firma_id = k.talep_eden_firma_id
  left join firma mf on mf.firma_id = b.montajci_firma_id;

create view v_kullanici_liste with (security_invoker = true) as
select u.kullanici_id, u.eposta, u.durum, u.rol, u.aktif_mi, u.olusturma_zamani, u.onay_zamani, u.son_giris_zamani,
       p.personel_id, p.ad || ' ' || p.soyad as personel, f.unvan as firma, a.eposta as onaylayan_eposta
  from kullanici u left join personel p on p.personel_id = u.personel_id
  left join firma f on f.firma_id = p.firma_id left join kullanici a on a.kullanici_id = u.onaylayan_id;

create view v_personel_liste with (security_invoker = true) as
select p.personel_id, p.firma_id, f.unvan as firma, p.ad, p.soyad, p.unvan, p.telefon, p.eposta, p.myk_seviye, p.myk_belge_no,
       p.myk_belge_gecerlilik, p.onay_yetkisi, p.aktif_mi,
       case when p.myk_belge_gecerlilik is not null and p.myk_belge_gecerlilik < current_date then true else false end as myk_suresi_dolmus
  from personel p join firma f on f.firma_id = p.firma_id;

-- Excel/CSV dışa aktarım: düz, sütun başlıkları Türkçe okunur
create view v_disa_aktarim_rapor with (security_invoker = true) as
select r.rapor_no as "Rapor No", r.revizyon_no as "Revizyon", r.rapor_tipi as "Rapor Tipi", r.rapor_tarihi as "Rapor Tarihi",
       r.durum as "Durum", k.sonuc as "Sonuç", il.il_adi as "İl", ic.ilce_adi as "İlçe", bi.mahalle as "Mahalle",
       bi.cadde_sokak as "Cadde/Sokak", bi.dis_kapi_no as "Dış Kapı No", bi.ic_kapi_no as "İç Kapı No",
       m.ad_unvan as "Müşteri", b.tesisat_no as "Tesisat No", b.yakma_tertibati as "Yakma Tertibatı",
       yp.ad || ' ' || yp.soyad as "Yapan", op.ad || ' ' || op.soyad as "Onaylayan", r.kaynak as "Kaynak"
  from rapor r join kontrol k on k.kontrol_id = r.kontrol_id
  join baca b on b.baca_id = k.baca_id join bina bi on bi.bina_id = b.bina_id
  join ilce ic on ic.ilce_id = bi.ilce_id join il on il.il_id = ic.il_id
  join musteri m on m.musteri_id = k.musteri_id
  join personel yp on yp.personel_id = k.yapan_personel_id
  left join personel op on op.personel_id = k.onaylayan_personel_id;

grant select on v_bina_ozet, v_baca_ozet, v_kontrol_liste, v_rapor_liste, v_kullanici_liste, v_personel_liste, v_disa_aktarim_rapor
  to authenticated;
