-- v95 (12/12/2026): Rekap salary harian untuk HR (menu "💰 Rekap salary" admin lapangan & admin).
--  • Hari kerja diambil dari absensi yang sudah ada (v_absensi_lapangan_cek: Absensi tim admin + crew DDR + Masuk/Keluar shift).
--  • upah_tarif   : upah harian per proyek per jabatan, dan tarif khusus per orang (kolom nama). NULL = belum diisi.
--  • bonus_aturan : bonus per proyek, bisa lebih dari satu (mis. DSN "Bonus tim moving"). Tidak ada yang di-hardcode di aplikasi.
--      dasar KEGIATAN   = dibayar per kegiatan yang dicatat admin (mis. tiap pindah titik), nilai × jumlah per orang yang ikut.
--      dasar HARI_HADIR = dibayar per hari hadir untuk jabatan tertentu (kolom jabatan; kosong = semua jabatan).
--      kegiatan_event   = jenis kegiatan Progres bor yang dipakai sebagai saran tanggal (mis. PINDAH_TITIK).
--  • bonus_kegiatan : catatan kegiatan bonus (tanggal, rig, titik, nama-nama tim yang ikut).
--  • v_kegiatan_progres : daftar kegiatan Progres bor (pindah titik dll.) untuk saran, hanya proyek yang boleh diakses.
-- Akses semua tabel = private.keu_boleh(project): admin (semua proyek) dan admin_lapangan (proyek utama + tambahan).
-- Jalankan di Supabase SQL Editor. Aman dijalankan ulang. Rollback di bagian bawah.

create table if not exists public.upah_tarif (
  id uuid primary key default gen_random_uuid(),
  project text not null,
  jabatan text not null default '',      -- '' bila baris ini tarif khusus orang
  nama text not null default '',         -- '' = tarif jabatan; diisi = tarif khusus orang (huruf besar, spasi tunggal)
  upah_harian numeric check (upah_harian is null or upah_harian >= 0),
  catatan text,
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  unique (project, jabatan, nama));

create table if not exists public.bonus_aturan (
  id uuid primary key default gen_random_uuid(),
  project text not null,
  kode text not null,
  nama text not null,
  dasar text not null default 'KEGIATAN' check (dasar in ('KEGIATAN', 'HARI_HADIR')),
  nilai numeric check (nilai is null or nilai >= 0),   -- rupiah per kegiatan / per hari; NULL = belum diisi
  jabatan text[] not null default '{}',                -- HARI_HADIR: jabatan yang berhak (kosong = semua)
  kegiatan_event text,                                 -- KEGIATAN: event_type Progres bor untuk saran (mis. PINDAH_TITIK)
  aktif boolean not null default true,
  catatan text,
  updated_by uuid default auth.uid(),
  updated_at timestamptz not null default now(),
  unique (project, kode));

create table if not exists public.bonus_kegiatan (
  id uuid primary key default gen_random_uuid(),
  client_uuid uuid unique,
  project text not null,
  aturan_id uuid not null references public.bonus_aturan(id) on delete cascade,
  tanggal date not null,
  rig text,
  keterangan text,                                     -- mis. "PH03 → PH07"
  jumlah numeric not null default 1 check (jumlah > 0),-- jumlah kegiatan (mis. 2 kali pindah di hari itu)
  personil jsonb not null default '[]'::jsonb,         -- [{nama, jabatan}]
  event_id uuid,                                       -- drill_event sumber saran (boleh kosong)
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now());
create index if not exists bonus_kegiatan_proj_tgl on public.bonus_kegiatan (project, tanggal);

alter table public.upah_tarif enable row level security;
alter table public.bonus_aturan enable row level security;
alter table public.bonus_kegiatan enable row level security;

drop policy if exists "upah tarif: keu" on public.upah_tarif;
create policy "upah tarif: keu" on public.upah_tarif for all to authenticated
  using ((select private.keu_boleh(project))) with check ((select private.keu_boleh(project)));
drop policy if exists "bonus aturan: keu" on public.bonus_aturan;
create policy "bonus aturan: keu" on public.bonus_aturan for all to authenticated
  using ((select private.keu_boleh(project))) with check ((select private.keu_boleh(project)));
drop policy if exists "bonus kegiatan: keu" on public.bonus_kegiatan;
create policy "bonus kegiatan: keu" on public.bonus_kegiatan for all to authenticated
  using ((select private.keu_boleh(project))) with check ((select private.keu_boleh(project)));

grant select, insert, update, delete on public.upah_tarif, public.bonus_aturan, public.bonus_kegiatan to authenticated;

-- Saran kegiatan dari Progres bor (tanggal shift WITA/WIB proyek). Pola sama dengan v_absensi_lapangan_cek.
create or replace view public.v_kegiatan_progres as
  select ev.id, ev.project, private.tgl_shift(ev.captured_at) as tanggal, private.nama_shift(ev.captured_at) as shift,
         ev.rig, ev.event_type, ev.bhid, ev.note, ev.captured_at, ev.personil
    from public.drill_event ev
   where ev.event_type not in ('RUN', 'TAMBAH_STANG', 'FOTO_PATOK', 'FOTO_DRILL_PAD')
     and private.keu_boleh(ev.project);
grant select on public.v_kegiatan_progres to authenticated;

-- Bonus bawaan proyek DSN (nilai sengaja kosong — diisi admin di aplikasi). Proyek lain bisa menambah aturan sendiri.
insert into public.bonus_aturan (project, kode, nama, dasar, nilai, kegiatan_event, catatan)
values ('DSN', 'MOVING', 'Bonus tim moving (pindah rig manual antar titik)', 'KEGIATAN', null, 'PINDAH_TITIK',
        'RAB DSN: tim moving C4/E6, 30 hari. Isi nilai rupiah per kegiatan pindah titik per orang.')
on conflict (project, kode) do nothing;

-- Cek:
-- select * from public.bonus_aturan;
-- select count(*) from public.v_kegiatan_progres;

-- ROLLBACK:
-- drop view if exists public.v_kegiatan_progres;
-- drop table if exists public.bonus_kegiatan; drop table if exists public.bonus_aturan; drop table if exists public.upah_tarif;
