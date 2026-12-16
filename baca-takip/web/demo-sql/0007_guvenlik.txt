-- =====================================================================
-- 0007_guvenlik.sql  |  Satır düzeyi güvenlik (RLS) ve yetkiler
-- İlkeler:
--  * anon: yalnızca fn_rapor_dogrula çalıştırabilir.
--  * authenticated: hiçbir tabloda DELETE hakkı yoktur (kayıt silinmez, aktif_mi/IPTAL ile kapatılır).
--  * onay bekleyen kullanıcı yalnızca kendi kullanıcı satırını ve sp_giris'i görür.
--  * rapor, sayaç, günlük, aktarım gibi tablolara yazma yalnızca yordamlar üzerinden olur.
-- =====================================================================

-- ---------- genel yetkiler ----------
revoke all on all tables    in schema public from anon, authenticated;
revoke all on all functions in schema public from public, anon, authenticated;
revoke all on all sequences in schema public from anon, authenticated;

grant usage on schema public to anon, authenticated, service_role;
grant select, insert, update on all tables in schema public to authenticated;
grant usage, select on all sequences in schema public to authenticated;
grant all on all tables    in schema public to service_role;
grant all on all sequences in schema public to service_role;

-- yazımı yalnızca yordamla yapılan tablolardan doğrudan yazma hakkı alınır
revoke insert, update on rapor, rapor_numara_sayaci, islem_logu, kullanici, aktarim_kaydi, aktarim_satiri,
                          esitleme_kaydi, eposta_kaydi, ilce, il
  from authenticated;
grant insert on aktarim_kaydi to authenticated;   -- dosya yükleme başlığı (RLS ile sınırlı)
grant insert, update on ilce to authenticated;    -- yönetici yeni ilçe ekleyebilir (RLS ile sınırlı)
grant select on rapor_numara_sayaci to authenticated;

-- yardımcı fonksiyonlar RLS ilkelerinde kullanılır
grant execute on function fn_kullanici_id(), fn_aktif_mi(), fn_rol(), fn_yonetici_mi(), fn_personel_id(),
                          fn_rol_var(variadic kullanici_rol[]) to authenticated;
grant execute on function fn_tr_sade(text), fn_ad_normalize(text), fn_adres_normalize(text), fn_bina_anahtar(text, text, text, text),
                          fn_sayilar(text), fn_telefon_duzelt(text), fn_kw_kcal(numeric), fn_kcal_kw(numeric),
                          fn_param(text), fn_param_sayi(text, numeric) to authenticated, service_role;
grant execute on function fn_rapor_tipi_of(kontrol_turu) to authenticated, service_role;

-- uygulamanın çağırdığı yordamlar
grant execute on function sp_giris(), sp_kullanici_onayla(bigint, bigint, kullanici_rol), sp_kullanici_reddet(bigint),
      sp_kullanici_durum_ayarla(bigint, boolean), sp_kullanici_rol_degistir(bigint, kullanici_rol),
      fn_benzer_bina_bul(int, text, text, text, text), sp_bina_birlestir(bigint, bigint),
      sp_kontrol_kaydet(jsonb), sp_taslak_esitle(jsonb, text, timestamptz),
      sp_rapor_olustur(bigint), sp_raporu_onayla(bigint), sp_kontrol_iptal(bigint, text), sp_revizyon_ac(bigint, text),
      sp_arsiv_satiri_aktar(bigint, int, jsonb, bigint, boolean), sp_arsiv_elle_esle(bigint, bigint),
      fn_bina_gecmisi(bigint), fn_yaklasan_periyodik(int), sp_hatirlatma_planla(int), fn_panel_ozeti(),
      fn_kontrol_sonuc_hesapla(bigint), fn_rapor_onizleme(bigint), fn_istatistik(date, date)
  to authenticated;
grant execute on function sp_hatirlatma_planla(int), fn_yaklasan_periyodik(int) to service_role;
grant execute on function sp_ilk_yonetici_ata(text, text, text, bigint) to service_role;
grant execute on function fn_rapor_dogrula(text) to anon, authenticated;

-- ---------- RLS açılışı ----------
do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table %I enable row level security', t);
  end loop;
end $$;

-- ---------- okuma: aktif kullanıcı her yerden okur (günlük, e-posta ve kullanıcı hariç) ----------
do $$ declare t text; begin
  foreach t in array array['il','ilce','adres_kisaltma','bina','musteri','firma','personel','baca','yakici_cihaz','baca_hatti',
      'hat_direnc_unsuru','standart','kontrol_maddesi','not_sablonu','kontrol','cekis_hesabi','cekis_yuk_degeri',
      'kontrol_madde_sonucu','sizdirmazlik_testi','kontrol_standart','kontrol_notu','ek_dosya','rapor','sistem_parametresi'] loop
    execute format('create policy %I on %I for select to authenticated using (fn_aktif_mi())', t || '_oku', t);
  end loop;
end $$;

-- ---------- yazma: tanım tabloları yalnızca yönetici ----------
do $$ declare t text; begin
  foreach t in array array['adres_kisaltma','standart','kontrol_maddesi','not_sablonu','sistem_parametresi','ilce'] loop
    execute format('create policy %I on %I for insert to authenticated with check (fn_yonetici_mi())', t || '_ekle', t);
    execute format('create policy %I on %I for update to authenticated using (fn_yonetici_mi()) with check (fn_yonetici_mi())', t || '_guncelle', t);
  end loop;
end $$;

-- ---------- yazma (VG-99, Tablo 5.17): müşteri/adres/baca/cihaz/hat tüm aktif rollere; firma-personel ekleme yönetici+büro, güncelleme yönetici ----------
do $$ declare t text; begin
  foreach t in array array['bina','musteri','baca','yakici_cihaz','baca_hatti','hat_direnc_unsuru'] loop
    execute format('create policy %I on %I for insert to authenticated with check (fn_aktif_mi())', t || '_ekle', t);
    execute format('create policy %I on %I for update to authenticated using (fn_aktif_mi()) with check (fn_aktif_mi())', t || '_guncelle', t);
  end loop;
  foreach t in array array['firma','personel'] loop
    execute format('create policy %I on %I for insert to authenticated with check (fn_rol_var(''YONETICI'',''BURO''))', t || '_ekle', t);
    execute format('create policy %I on %I for update to authenticated using (fn_yonetici_mi()) with check (fn_yonetici_mi())', t || '_guncelle', t);
  end loop;
end $$;

-- kontrol: yalnız muayene ve onay mühendisleri, yalnız açık (taslak) kayıtlar; yönetici ve büro okur (VG-99).
create policy kontrol_ekle     on kontrol for insert to authenticated with check (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'));
create policy kontrol_guncelle on kontrol for update to authenticated
  using (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') and durum = 'ACIK') with check (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'));

-- ek dosya: yükleyen kendi adına ekler
create policy ek_dosya_ekle on ek_dosya for insert to authenticated
  with check (fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI') and yukleyen_id = fn_kullanici_id());

-- ---------- kullanıcı: kendi satırı herkes (onay bekleyen dahil), tümü yönetici ----------
create policy kullanici_oku on kullanici for select to authenticated
  using (auth_kullanici_id = auth.uid() or fn_yonetici_mi());

-- ---------- günlük, e-posta, aktarım, eşitleme ----------
create policy log_oku on islem_logu for select to authenticated using (fn_yonetici_mi());
create policy eposta_oku on eposta_kaydi for select to authenticated using (fn_rol_var('YONETICI', 'BURO'));
create policy aktarim_oku on aktarim_kaydi for select to authenticated using (fn_rol_var('YONETICI', 'BURO'));
create policy aktarim_ekle on aktarim_kaydi for insert to authenticated
  with check (fn_rol_var('BURO') and kullanici_id = fn_kullanici_id());
create policy aktarim_satir_oku on aktarim_satiri for select to authenticated using (fn_rol_var('YONETICI', 'BURO'));
create policy esitleme_oku on esitleme_kaydi for select to authenticated
  using (fn_yonetici_mi() or kullanici_id = fn_kullanici_id());
create policy sayac_oku on rapor_numara_sayaci for select to authenticated using (fn_yonetici_mi());
