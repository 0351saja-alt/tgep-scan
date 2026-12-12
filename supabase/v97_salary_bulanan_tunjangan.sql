-- v97 (12/12/2026): Rekap salary — jenis gaji HARIAN atau BULANAN (per jabatan atau per orang), prorata gaji bulanan,
--   dan tunjangan opsional. Menambah kolom pada tabel upah_tarif (SQL v95). Data lama otomatis HARIAN.
--   HARIAN : upah = hari kerja × upah_harian; tunjangan (bila diisi) = hari kerja × tunjangan.
--   BULANAN: gaji = gaji_bulanan × faktor per bulan kalender; prorata aktif → faktor = min(1, hari kerja bulan itu ÷ basis_hari),
--            basis_hari kosong = jumlah hari kalender bulan itu; prorata mati → faktor 1 bila ada hari kerja di bulan itu.
--            Tunjangan bulanan ikut faktor yang sama.
-- Jalankan di Supabase SQL Editor. Aman dijalankan ulang. Rollback di bawah.
alter table public.upah_tarif add column if not exists jenis text not null default 'HARIAN';
alter table public.upah_tarif add column if not exists gaji_bulanan numeric;
alter table public.upah_tarif add column if not exists basis_hari integer default 26;
alter table public.upah_tarif add column if not exists prorata boolean not null default true;
alter table public.upah_tarif add column if not exists tunjangan numeric;
alter table public.upah_tarif add column if not exists tunjangan_ket text;
alter table public.upah_tarif drop constraint if exists upah_tarif_jenis_cek;
alter table public.upah_tarif add constraint upah_tarif_jenis_cek check (jenis in ('HARIAN', 'BULANAN')
  and (gaji_bulanan is null or gaji_bulanan >= 0) and (tunjangan is null or tunjangan >= 0) and (basis_hari is null or basis_hari between 1 and 31));

-- Cek: select jabatan, nama, jenis, upah_harian, gaji_bulanan, basis_hari, prorata, tunjangan from public.upah_tarif;
-- ROLLBACK:
-- alter table public.upah_tarif drop constraint if exists upah_tarif_jenis_cek, drop column if exists jenis, drop column if exists gaji_bulanan,
--   drop column if exists basis_hari, drop column if exists prorata, drop column if exists tunjangan, drop column if exists tunjangan_ket;
