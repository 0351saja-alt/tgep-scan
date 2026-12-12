-- v96 (12/12/2026): Data karyawan untuk HR (12 kolom) — di menu "💰 Rekap salary".
--  No ID karyawan, nama, posisi/jabatan, POH, join date, status karyawan (KONTRAK/HARIAN), tempat & tanggal lahir,
--  NIK (KTP), alamat, no HP, email, rekening bank (nama bank, no rek, pemilik rek).
--  DATA SENSITIF: tabel terpisah dari "personil" (personil dibaca semua staf). Baca/tulis HANYA admin (semua proyek)
--  dan admin_lapangan untuk proyek utama/tambahannya (private.keu_boleh). Client, driller, geologist, verifier tidak bisa membaca.
--  Foto KTP/identitas di bucket privat "karyawan" dengan hak yang sama; dibaca otomatis oleh Edge Function baca-ktp.
--  Jalankan SETELAH v95. Aman dijalankan ulang. Rollback di bawah.

create table if not exists public.karyawan_hr (
  id uuid primary key default gen_random_uuid(),
  project text not null,
  id_karyawan text,
  nama text not null,
  jabatan text,
  poh text,                       -- point of hire
  join_date date,
  status_karyawan text check (status_karyawan is null or status_karyawan in ('KONTRAK', 'HARIAN')),
  tempat_lahir text,
  tanggal_lahir date,
  nik text check (nik is null or nik ~ '^[0-9]{16}$'),
  alamat text,
  no_hp text,
  email text,
  bank_nama text,
  bank_norek text,
  bank_pemilik text,
  aktif boolean not null default true,
  catatan text,
  created_by uuid default auth.uid(),
  updated_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now());
create unique index if not exists karyawan_hr_nama on public.karyawan_hr (project, upper(regexp_replace(btrim(nama), '\s+', ' ', 'g')));
create unique index if not exists karyawan_hr_idk on public.karyawan_hr (project, id_karyawan) where id_karyawan is not null and id_karyawan <> '';

alter table public.karyawan_hr enable row level security;
revoke all on public.karyawan_hr from anon;
grant select, insert, update, delete on public.karyawan_hr to authenticated;
drop policy if exists "karyawan hr: keu" on public.karyawan_hr;
create policy "karyawan hr: keu" on public.karyawan_hr for all to authenticated
  using ((select private.keu_boleh(project))) with check ((select private.keu_boleh(project)));

create or replace function private.karyawan_hr_stempel() returns trigger language plpgsql set search_path to '' as $f$
begin new.updated_at := now(); new.updated_by := (select auth.uid()); return new; end $f$;
drop trigger if exists karyawan_hr_stempel on public.karyawan_hr;
create trigger karyawan_hr_stempel before update on public.karyawan_hr for each row execute function private.karyawan_hr_stempel();

-- Foto KTP / identitas / buku tabungan per karyawan: bucket PRIVAT "karyawan", path <proyek>/<id karyawan>/<jenis>_<waktu>.jpg.
-- Hak sama dengan tabel: keu_boleh(proyek) dari folder pertama path. Daftar file di kolom dokumen [{jenis, path, at}].
alter table public.karyawan_hr add column if not exists dokumen jsonb not null default '[]'::jsonb;
insert into storage.buckets (id, name, public) values ('karyawan', 'karyawan', false) on conflict (id) do update set public = false;
drop policy if exists "karyawan: keu baca" on storage.objects;
create policy "karyawan: keu baca" on storage.objects for select to authenticated
  using (bucket_id = 'karyawan' and (select private.keu_boleh((storage.foldername(name))[1])));
drop policy if exists "karyawan: keu unggah" on storage.objects;
create policy "karyawan: keu unggah" on storage.objects for insert to authenticated
  with check (bucket_id = 'karyawan' and (select private.keu_boleh((storage.foldername(name))[1])));
drop policy if exists "karyawan: keu hapus" on storage.objects;
create policy "karyawan: keu hapus" on storage.objects for delete to authenticated
  using (bucket_id = 'karyawan' and (select private.keu_boleh((storage.foldername(name))[1])));

-- Cek (harus 0 baris untuk akun client/driller):  select count(*) from public.karyawan_hr;
-- ROLLBACK:
-- drop policy if exists "karyawan: keu baca" on storage.objects; drop policy if exists "karyawan: keu unggah" on storage.objects; drop policy if exists "karyawan: keu hapus" on storage.objects;
-- (hapus isi bucket karyawan di Storage dulu bila perlu)
-- drop table if exists public.karyawan_hr; drop function if exists private.karyawan_hr_stempel();
