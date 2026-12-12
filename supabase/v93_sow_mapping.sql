-- v93: SOW per proyek (project_sow) + modul Mapping: stasiun pengamatan (mapping_stasiun) + unggah tracking GPX/KML/KMZ & screenshot peta (mapping_unggahan, bucket mapping-files)
-- Tahap 1. Jalankan di Supabase SQL Editor. Aman dijalankan ulang.

-- Akses proyek: admin/verifier semua proyek; pengguna lain proyek utama + proyek tambahan (v90)
create or replace function private.sow_boleh(p_project text)
 returns boolean language sql stable security definer set search_path to '' as $f$
  select coalesce((select a.role in ('admin','verifier')
      or exists (select 1 from public.penugasan pn where pn.user_id = a.user_id
                  and (p_project = pn.project or p_project = any(coalesce(pn.proyek_tambahan, '{}'::text[]))))
    from public.app_user a where a.user_id = (select auth.uid()) and a.role <> 'nonaktif'), false) $f$;

-- 1. Daftar paket kerja (SOW) per proyek
create table if not exists public.project_sow (
  id uuid primary key default gen_random_uuid(),
  project text not null references public.project(code) on update cascade on delete cascade,
  stage text,                                   -- mis. S2, S3 (sama dengan RAB per stage)
  jenis text not null check (jenis in ('pemboran','mapping','test_pit','topografi','geofisika','lainnya')),
  nama text not null,
  target numeric, satuan text,                  -- target utama, mis. 120 stasiun
  target_sampel integer,                        -- sampel yang dianalisis (mapping)
  mulai date, selesai date,
  status text not null default 'RENCANA' check (status in ('RENCANA','BERJALAN','SELESAI','BATAL')),
  catatan text, urutan integer default 0,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists project_sow_project_idx on public.project_sow(project);
alter table public.project_sow enable row level security;
drop policy if exists "sow: baca" on public.project_sow;
create policy "sow: baca" on public.project_sow for select to authenticated using ((select private.sow_boleh(project)));
drop policy if exists "sow: admin tulis" on public.project_sow;
create policy "sow: admin tulis" on public.project_sow for all to authenticated
  using ((select private.my_role()) = 'admin') with check ((select private.my_role()) = 'admin');

-- 2. Unggahan hasil mapping (GPX/KML/KMZ/GeoJSON/CSV/SHP dibaca jadi geojson; gambar/PDF sebagai lampiran)
create table if not exists public.mapping_unggahan (
  id uuid primary key default gen_random_uuid(),
  client_uuid text unique not null,             -- idempoten untuk antrean offline
  project text not null references public.project(code) on update cascade,
  sow_id uuid references public.project_sow(id) on delete set null,
  tanggal date not null, tim text,
  jenis text not null,                          -- GPX, KML, KMZ, GeoJSON, CSV, SHP, Gambar, PDF
  nama_file text not null, file_path text, ukuran bigint,
  geojson jsonb,                                -- lintasan + titik (WGS84), sudah diringkas di aplikasi
  n_titik integer not null default 0, n_lintasan integer not null default 0, panjang_km numeric not null default 0,
  catatan text,
  created_by uuid not null default auth.uid() references auth.users(id),
  status text not null default 'DRAFT' check (status in ('DRAFT','DIPERIKSA')),
  diperiksa_oleh uuid, diperiksa_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index if not exists mapping_unggahan_project_idx on public.mapping_unggahan(project, tanggal);
alter table public.mapping_unggahan enable row level security;
-- Tracking tim = data internal: hanya staf (geologist/verifier/admin) proyek terkait, tidak untuk klien
drop policy if exists "mapping: baca" on public.mapping_unggahan;
create policy "mapping: baca" on public.mapping_unggahan for select to authenticated
  using ((select private.is_staff()) and (select private.sow_boleh(project)));
drop policy if exists "mapping: unggah" on public.mapping_unggahan;
create policy "mapping: unggah" on public.mapping_unggahan for insert to authenticated
  with check (created_by = (select auth.uid()) and (select private.is_staff()) and (select private.sow_boleh(project)));
drop policy if exists "mapping: ubah" on public.mapping_unggahan;
create policy "mapping: ubah" on public.mapping_unggahan for update to authenticated
  using ((select private.sow_boleh(project)) and ((created_by = (select auth.uid()) and status = 'DRAFT') or (select private.my_role()) in ('admin','verifier')))
  with check ((select private.sow_boleh(project)) and (status = 'DRAFT' or (select private.my_role()) in ('admin','verifier')));
drop policy if exists "mapping: hapus" on public.mapping_unggahan;
create policy "mapping: hapus" on public.mapping_unggahan for delete to authenticated
  using ((select private.my_role()) = 'admin' or (created_by = (select auth.uid()) and status = 'DRAFT'));

-- 2b. Stasiun pengamatan (formulir di lapangan)
create table if not exists public.mapping_stasiun (
  id uuid primary key default gen_random_uuid(),
  client_uuid text unique not null,
  project text not null references public.project(code) on update cascade,
  sow_id uuid references public.project_sow(id) on delete set null,
  kode text not null, tanggal date not null, waktu timestamptz, tim text,
  created_by uuid not null default auth.uid() references auth.users(id),
  lat double precision, lon double precision, x_utm numeric, y_utm numeric, elev numeric, akurasi numeric,
  jenis_pengamatan text, litologi text, satuan_batuan text, pelapukan text, deskripsi text,
  struktur text, strike numeric check (strike between 0 and 360), dip numeric check (dip between 0 and 90), dip_dir numeric check (dip_dir between 0 and 360),
  sampel_kode text, sampel_jenis text, sampel_analisis boolean not null default false,
  foto text[] not null default '{}', catatan text,
  status text not null default 'DRAFT' check (status in ('DRAFT','DIPERIKSA')),
  diperiksa_oleh uuid, diperiksa_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (project, kode)
);
create index if not exists mapping_stasiun_project_idx on public.mapping_stasiun(project, tanggal);
alter table public.mapping_stasiun enable row level security;
drop policy if exists "stasiun: baca" on public.mapping_stasiun;
create policy "stasiun: baca" on public.mapping_stasiun for select to authenticated
  using ((select private.is_staff()) and (select private.sow_boleh(project)));
drop policy if exists "stasiun: catat" on public.mapping_stasiun;
create policy "stasiun: catat" on public.mapping_stasiun for insert to authenticated
  with check (created_by = (select auth.uid()) and (select private.is_staff()) and (select private.sow_boleh(project)));
drop policy if exists "stasiun: ubah" on public.mapping_stasiun;
create policy "stasiun: ubah" on public.mapping_stasiun for update to authenticated
  using ((select private.sow_boleh(project)) and ((created_by = (select auth.uid()) and status = 'DRAFT') or (select private.my_role()) in ('admin','verifier')))
  with check ((select private.sow_boleh(project)) and (status = 'DRAFT' or (select private.my_role()) in ('admin','verifier')));
drop policy if exists "stasiun: hapus" on public.mapping_stasiun;
create policy "stasiun: hapus" on public.mapping_stasiun for delete to authenticated
  using ((select private.my_role()) = 'admin' or (created_by = (select auth.uid()) and status = 'DRAFT'));

create or replace function private.sentuh_updated_at() returns trigger language plpgsql set search_path to '' as $f$
begin new.updated_at := now(); return new; end $f$;
drop trigger if exists sentuh on public.project_sow;
create trigger sentuh before update on public.project_sow for each row execute function private.sentuh_updated_at();
drop trigger if exists sentuh on public.mapping_unggahan;
create trigger sentuh before update on public.mapping_unggahan for each row execute function private.sentuh_updated_at();
drop trigger if exists sentuh on public.mapping_stasiun;
create trigger sentuh before update on public.mapping_stasiun for each row execute function private.sentuh_updated_at();

-- 3. File asli: bucket privat, folder pertama = user id pengunggah
insert into storage.buckets (id, name, public, file_size_limit) values ('mapping-files','mapping-files', false, 26214400)
  on conflict (id) do nothing;
drop policy if exists "mapping foto: unggah sendiri" on storage.objects;
create policy "mapping foto: unggah sendiri" on storage.objects for insert to authenticated
  with check (bucket_id = 'mapping-files' and (storage.foldername(name))[1] = (select auth.uid())::text and (select private.is_staff()));
drop policy if exists "mapping foto: baca" on storage.objects;
drop policy if exists "mapping foto: hapus" on storage.objects;
create policy "mapping foto: hapus" on storage.objects for delete to authenticated
  using (bucket_id = 'mapping-files' and ((storage.foldername(name))[1] = (select auth.uid())::text or (select private.my_role()) = 'admin'));
create policy "mapping foto: baca" on storage.objects for select to authenticated
  using (bucket_id = 'mapping-files' and (select private.is_staff()));

-- 4. Isi awal SOW DSN (sesuai proposal berlaku: S2 mapping + S3 pemboran). Target mapping diisi admin di aplikasi.
insert into public.project_sow (project, stage, jenis, nama, target, satuan, target_sampel, urutan)
select 'DSN', 'S2', 'mapping', 'Pemetaan geologi permukaan', null, 'km', 50, 1
 where exists (select 1 from public.project where code = 'DSN')
   and not exists (select 1 from public.project_sow where project = 'DSN' and jenis = 'mapping');
insert into public.project_sow (project, stage, jenis, nama, target, satuan, urutan)
select 'DSN', 'S3', 'pemboran', 'Pemboran inti (twin, infill, BT1, BT2)', 565, 'm', 2
 where exists (select 1 from public.project where code = 'DSN')
   and not exists (select 1 from public.project_sow where project = 'DSN' and jenis = 'pemboran');

-- Cek: select project, stage, jenis, nama, target, satuan from public.project_sow order by project, urutan;
-- ROLLBACK: drop table public.mapping_stasiun; drop table public.mapping_unggahan; drop table public.project_sow; drop function private.sow_boleh(text);
--           drop policy "mapping foto: unggah sendiri" on storage.objects; drop policy "mapping foto: baca" on storage.objects;
--           (bucket mapping-files dihapus dari dasbor Storage bila kosong)
