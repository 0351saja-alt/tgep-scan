-- v101 (13 Des 2026): menu Dokumen menunjuk ke Formulir F-BOR versi 3 (kolom % LITO2) dan Panduan Pengisian Form Logging v3.
-- Sebelumnya baris tabel document masih menunjuk file v2, sehingga formulir yang dibuka/dicetak dari aplikasi belum punya kolom % LITO2.
-- uploaded_at diperbarui agar salinan lama yang tersimpan di HP (cache "tgep-dokumen") otomatis dibuang dan file baru diunduh.
begin;

update document
   set versi = 'v3', file_name = 'TGEP_Formulir_Lapangan_1Lembar_v3.pdf', url = 'dokumen/TGEP_Formulir_Lapangan_1Lembar_v3.pdf',
       size_bytes = 79306, uploaded_at = now(),
       judul = 'Form Logging 1 lembar (kode F-BOR) — logging + density'
 where id = '6c8d673b-b1f9-45a1-b9d1-ec2c9f6406dc';

update document
   set versi = '2026-12-13 v3', file_name = 'TGEP_Panduan_Pengisian_Form_Logging_v3.pdf', url = 'dokumen/TGEP_Panduan_Pengisian_Form_Logging_v3.pdf',
       size_bytes = 1077770, uploaded_at = now()
 where id = 'cace9e10-2dde-458e-80c4-59fbb49b7c2e';

commit;

-- cek: kedua baris harus menunjuk file v3
select judul, versi, url, uploaded_at from document where id in ('6c8d673b-b1f9-45a1-b9d1-ec2c9f6406dc', 'cace9e10-2dde-458e-80c4-59fbb49b7c2e');
