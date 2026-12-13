-- v104 (13/12/2026): bucket PRIVAT "peta" — semua file folder peta/ (lapisan GeoJSON, gambar peta, citra, DEM, kontur, laporan)
--   pindah dari situs GitHub Pages (terbuka untuk umum) ke Supabase Storage. Hanya pengguna TERDAFTAR (punya peran di X-Terra)
--   yang bisa mengunduh; client tidak bisa membuka tracking 2022 (data pribadi). Hanya admin (General admin/Owner/Database) yang bisa menulis.
-- Jalankan di SQL Editor: https://supabase.com/dashboard/project/ytrvezripgkzuwyjvmnb/sql/new
-- Setelah itu: X-Terra → Pengguna → kartu "🔒 Pindahkan file peta ke penyimpanan privat" → Mulai (Owner).

insert into storage.buckets (id, name, public, file_size_limit)
values ('peta', 'peta', false, 52428800)
on conflict (id) do update set public = false;

drop policy if exists "peta: baca pengguna terdaftar" on storage.objects;
create policy "peta: baca pengguna terdaftar" on storage.objects for select to authenticated
  using (bucket_id = 'peta' and (select private.my_role()) is not null
         and not ((select private.my_role()) = 'client' and name ilike '%tracking_2022%'));

drop policy if exists "peta: admin tulis" on storage.objects;
create policy "peta: admin tulis" on storage.objects for insert to authenticated
  with check (bucket_id = 'peta' and (select private.my_role()) = 'admin');
drop policy if exists "peta: admin ubah" on storage.objects;
create policy "peta: admin ubah" on storage.objects for update to authenticated
  using (bucket_id = 'peta' and (select private.my_role()) = 'admin') with check (bucket_id = 'peta' and (select private.my_role()) = 'admin');
drop policy if exists "peta: admin hapus" on storage.objects;
create policy "peta: admin hapus" on storage.objects for delete to authenticated
  using (bucket_id = 'peta' and (select private.my_role()) = 'admin');

-- cek: bucket harus public = false
select id, public from storage.buckets where id = 'peta';

-- ===================== ROLLBACK =====================
-- drop policy if exists "peta: baca pengguna terdaftar" on storage.objects;
-- drop policy if exists "peta: admin tulis" on storage.objects;
-- drop policy if exists "peta: admin ubah" on storage.objects;
-- drop policy if exists "peta: admin hapus" on storage.objects;
-- (bucket "peta" dibiarkan; hapus lewat Dashboard → Storage bila perlu)
