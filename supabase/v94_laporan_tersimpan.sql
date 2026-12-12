-- v94 (12/12/2026): laporan yang sudah dibuat (PDF/HTML dan Word) tersimpan otomatis di aplikasi.
--  • Satu baris per proyek + periode + rig + jenis; "Update" membuat ulang dari data terbaru dan menimpa file yang sama.
--  • File di bucket privat "laporan" (laporan/<proyek>/<dari>_<sampai>_<rig>.html|.docx); tidak ikut antrean Drive (bukan foto/scan).
--  • Akses: staf (geologist, verifier, admin) yang boleh melihat proyek tersebut.
insert into storage.buckets(id, name, public) values ('laporan', 'laporan', false) on conflict (id) do nothing;

create table if not exists public.laporan_tersimpan (
  id uuid primary key default gen_random_uuid(),
  project text not null,
  dari date not null,
  sampai date not null,
  rig text not null default '',
  jenis text not null check (jenis in ('HTML', 'DOCX')),
  path text not null,
  ukuran bigint,
  judul text,
  dibuat_oleh uuid default auth.uid(),
  dibuat_nama text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (project, dari, sampai, rig, jenis));
alter table public.laporan_tersimpan enable row level security;

drop policy if exists "laporan tersimpan: staf" on public.laporan_tersimpan;
create policy "laporan tersimpan: staf" on public.laporan_tersimpan for all to authenticated
  using ((select private.my_role()) in ('geologist', 'verifier', 'admin') and (select private.boleh_proyek(project)))
  with check ((select private.my_role()) in ('geologist', 'verifier', 'admin') and (select private.boleh_proyek(project)));

-- storage: path diawali kode proyek (laporan/<proyek>/...) → hak sama dengan baris tabel
drop policy if exists "laporan: staf baca" on storage.objects;
drop policy if exists "laporan: staf unggah" on storage.objects;
drop policy if exists "laporan: staf ubah" on storage.objects;
drop policy if exists "laporan: staf hapus" on storage.objects;
create policy "laporan: staf baca" on storage.objects for select to authenticated
  using (bucket_id = 'laporan' and (select private.my_role()) in ('geologist', 'verifier', 'admin') and private.boleh_proyek((storage.foldername(name))[1]));
create policy "laporan: staf unggah" on storage.objects for insert to authenticated
  with check (bucket_id = 'laporan' and (select private.my_role()) in ('geologist', 'verifier', 'admin') and private.boleh_proyek((storage.foldername(name))[1]));
create policy "laporan: staf ubah" on storage.objects for update to authenticated
  using (bucket_id = 'laporan' and (select private.my_role()) in ('geologist', 'verifier', 'admin') and private.boleh_proyek((storage.foldername(name))[1]));
create policy "laporan: staf hapus" on storage.objects for delete to authenticated
  using (bucket_id = 'laporan' and (select private.my_role()) in ('geologist', 'verifier', 'admin') and private.boleh_proyek((storage.foldername(name))[1]));
