-- =====================================================================
-- 0010_depolama.sql  |  Ek dosyalar için Supabase Storage kovası ve erişim kuralları
-- Yalnızca gerçek Supabase'de çalışır (storage şeması yoksa sessizce atlanır; demo/test ortamı).
-- =====================================================================
do $$
begin
  if to_regclass('storage.buckets') is null then
    raise notice 'storage şeması yok: depolama kuralları atlandı (demo/test ortamı).';
    return;
  end if;

  insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('ek-dosyalar', 'ek-dosyalar', false, 20971520,
          array['application/pdf', 'image/jpeg', 'image/png', 'image/heic', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'text/csv'])
  on conflict (id) do update set file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

  drop policy if exists ek_dosya_oku on storage.objects;
  drop policy if exists ek_dosya_yukle on storage.objects;
  -- okuma: aktif (onaylı) her kullanıcı; yükleme: kontrol yapan/onaylayan roller; silme ve güncelleme yok
  create policy ek_dosya_oku on storage.objects for select to authenticated
    using (bucket_id = 'ek-dosyalar' and public.fn_aktif_mi());
  create policy ek_dosya_yukle on storage.objects for insert to authenticated
    with check (bucket_id = 'ek-dosyalar' and public.fn_rol_var('MUAYENE_MUHENDISI', 'ONAY_MUHENDISI'));
end $$;
