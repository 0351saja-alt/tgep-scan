-- v102 (13 Des 2026): formulir F-BOR v3 dan Panduan Pengisian Form Logging v3 kini berjudul "TERRA GRAPH" dengan logo Terra.
-- Nama file tidak berubah; uploaded_at diperbarui agar salinan lama di HP (cache "tgep-dokumen") dibuang dan file baru diunduh.
-- Jalankan SETELAH PR yang memuat PDF baru di-merge (GitHub Pages sudah menayangkan file baru).
begin;
update document set size_bytes = 124526, uploaded_at = now() where id = '6c8d673b-b1f9-45a1-b9d1-ec2c9f6406dc';
update document set size_bytes = 1130916, uploaded_at = now() where id = 'cace9e10-2dde-458e-80c4-59fbb49b7c2e';
commit;
select judul, versi, url, size_bytes, uploaded_at from document where id in ('6c8d673b-b1f9-45a1-b9d1-ec2c9f6406dc', 'cace9e10-2dde-458e-80c4-59fbb49b7c2e');
