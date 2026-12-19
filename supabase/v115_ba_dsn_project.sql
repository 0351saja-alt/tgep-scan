-- v115 (19 Des 2026): BA stop bor DSN tersimpan dengan project NULL
-- Penyebab: Owner/admin tanpa baris penugasan → trigger isi_project tidak bisa menentukan proyek →
-- BA PH01 tersimpan project NULL (dianggap TGEP) → di proyek DSN tidak terbaca →
-- "Cannot coerce the result to a single JSON object". Setiap klik ulang membuat BA baru (8 draf PH01).
-- Aplikasi v.219 kini mengirim project = proyek aktif. SQL ini merapikan data yang sudah terlanjur.

-- 1) Cek dulu (hanya baca)
select id, nomor, bhid, status, project, created_by, created_at,
       (select count(*) from public.ba_signature s where s.ba_id = b.id) as n_ttd
from public.berita_acara b
where b.bhid like 'PH%' and b.project is null
order by b.created_at;

-- 2) Pindahkan semua BA titik PH (titik DSN) ke proyek DSN
update public.berita_acara set project = 'DSN'
where bhid like 'PH%' and project is null;

-- 3) Hapus draf ganda PH01: sisakan SATU (yang paling akhir dibuat), hanya yang masih DRAFT dan belum ber-TTD
delete from public.berita_acara b
where b.bhid = 'PH01' and b.jenis = 'BA_STOP' and b.status = 'DRAFT'
  and not exists (select 1 from public.ba_signature s where s.ba_id = b.id)
  and b.id <> (select id from public.berita_acara where bhid = 'PH01' and jenis = 'BA_STOP' order by created_at desc limit 1);

-- 4) Verifikasi: harus 1 baris PH01, project DSN
select id, nomor, bhid, status, project, created_at from public.berita_acara where bhid like 'PH%';

-- Rollback langkah 2 (bila perlu): update public.berita_acara set project = null where bhid like 'PH%';
