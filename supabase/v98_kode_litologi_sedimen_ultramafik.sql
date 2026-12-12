-- v98: Kode zona SEDIMEN + litologi sedimen dan batuan ultramafik/ofiolit untuk Form Logging
-- HANYA MENAMBAH. Kode lama (TP, L, S, BD, BR; FC, LM, RL ... CO) tidak diubah, tidak dihapus, nama dan urutannya tetap.
-- Aman dijalankan ulang (on conflict do nothing).
--
-- Rujukan:
--  * Profil laterit & material terangkut: Elias (2002), Brand dkk. (1998), Freyssinet dkk. (2005),
--    Marsh dkk. (2013, USGS SIR 2010-5070-H), Butt & Cluzel (2013).
--  * Penamaan batuan ultramafik (dunit, harzburgit, lherzolit, wehrlit, piroksenit): IUGS, Le Maitre dkk. (2002),
--    Streckeisen (1976).
--  * Satuan batuan sekitar (Kompleks Ultramafik, Formasi Tokala, Matano, Bongka, Aluvium): Peta Geologi Lembar Batui, Surono dkk. (1993).

-- 1) Kode ZONA baru: SED. Sudah dipakai di data (DH-NPG 10, 6,00-10,62 m) dan sudah punya warna di zona_warna,
--    tetapi belum ada di daftar pilihan ZONE sehingga tidak muncul di form/Excel/validasi.
--    extra = peringkat urutan zona untuk cek ZONA TERBALIK (TP 1, L 2, S 3, BD/BR 4). SED = 1 (setara tanah penutup):
--    sedimen di atas laterit tidak di-flag; sedimen DI BAWAH L/S di-flag bila tanpa komentar (perlu penjelasan geologist).
insert into public.lookup_code (list_name, code, name, extra, sort) values
  ('ZONE', 'SED', 'SEDIMENT (SEDIMEN / MATERIAL TERANGKUT)', '1', 6)
on conflict (list_name, code) do nothing;

-- warna SED sudah ada (v zona_warna); pastikan tetap ada bila tabel dibuat ulang
insert into public.zona_warna (code, nama, warna, urut, status)
values ('SED', 'Sedimen', '#111111', 2, 'TERKONFIRMASI')
on conflict (code) do nothing;

-- 2) LITHO baru (sort 28 dst., setelah CO = 27)
insert into public.lookup_code (list_name, code, name, sort) values
  -- sedimen lepas & material terangkut (zona SED; TL juga boleh di L)
  ('LITHO', 'CL',  'CLAY (LEMPUNG)', 28),                         -- sudah dipakai di data DH-NPG 10
  ('LITHO', 'SI',  'SILT (LANAU)', 29),
  ('LITHO', 'SA',  'SAND (PASIR)', 30),
  ('LITHO', 'GV',  'GRAVEL (KERIKIL)', 31),
  ('LITHO', 'AL',  'ALLUVIUM (ALUVIUM)', 32),
  ('LITHO', 'CU',  'COLLUVIUM (KOLUVIUM / ROMBAKAN LERENG)', 33),
  ('LITHO', 'TL',  'TRANSPORTED LATERITE (LATERIT TERANGKUT)', 34),
  ('LITHO', 'LG',  'LIGNITE (LIGNIT)', 35),
  -- batuan sedimen (zona SED, atau BR bila batuan dasar berupa sedimen)
  ('LITHO', 'MD',  'MUDSTONE / CLAYSTONE (BATULEMPUNG)', 36),
  ('LITHO', 'SS',  'SANDSTONE (BATUPASIR)', 37),
  ('LITHO', 'CG',  'CONGLOMERATE, POLYMICT (KONGLOMERAT ANEKA BAHAN)', 38),
  ('LITHO', 'BX',  'BRECCIA, SEDIMENTARY (BREKSI SEDIMEN)', 39),
  ('LITHO', 'ML',  'MARL (NAPAL)', 40),
  ('LITHO', 'LS',  'LIMESTONE / CALCILUTITE (BATUGAMPING)', 41),
  ('LITHO', 'CH',  'CHERT / RADIOLARITE (RIJANG)', 42),
  -- ultramafik (IUGS) di luar DN, PT, HZ, LH, SP yang sudah ada
  ('LITHO', 'WH',  'WEHRLITE (WEHRLIT)', 43),
  ('LITHO', 'PX',  'PYROXENITE, UNDIFF. (PIROKSENIT)', 44),
  ('LITHO', 'WB',  'WEBSTERITE (WEBSTERIT)', 45),
  ('LITHO', 'OW',  'OLIVINE WEBSTERITE', 46),
  ('LITHO', 'OP',  'ORTHOPYROXENITE (ORTOPIROKSENIT)', 47),
  ('LITHO', 'OO',  'OLIVINE ORTHOPYROXENITE', 48),
  ('LITHO', 'CP',  'CLINOPYROXENITE (KLINOPIROKSENIT)', 49),
  ('LITHO', 'OC',  'OLIVINE CLINOPYROXENITE', 50),
  ('LITHO', 'SPT', 'SERPENTINIZED PERIDOTITE (PERIDOTIT TERSERPENTINISASI)', 51),
  ('LITHO', 'CT',  'CHROMITITE (KROMITIT)', 52),
  ('LITHO', 'UX',  'ULTRAMAFIC BRECCIA (BREKSI ULTRAMAFIK / SESAR)', 53),
  ('LITHO', 'RO',  'RODINGITE (RODINGIT)', 54),
  -- mafik / kompleks ofiolit di luar BS, GB yang sudah ada
  ('LITHO', 'TT',  'TROCTOLITE (TROKTOLIT)', 55),
  ('LITHO', 'DL',  'DOLERITE / DIABASE', 56),
  ('LITHO', 'AM',  'AMPHIBOLITE (AMFIBOLIT)', 57)
on conflict (list_name, code) do nothing;

-- 3) BRTYPE (kepala lubang form lama F01) — tambahan saja
insert into public.lookup_code (list_name, code, name, sort) values
  ('BRTYPE', 'WHR', 'WEHRLITE', 8),
  ('BRTYPE', 'WBS', 'WEBSTERITE', 9),
  ('BRTYPE', 'SPD', 'SERPENTINIZED PERIDOTITE', 10),
  ('BRTYPE', 'GAB', 'GABBRO', 11),
  ('BRTYPE', 'BSL', 'BASALT', 12),
  ('BRTYPE', 'CGL', 'CONGLOMERATE', 13),
  ('BRTYPE', 'LST', 'LIMESTONE', 14),
  ('BRTYPE', 'CHT', 'CHERT', 15)
on conflict (list_name, code) do nothing;

-- Periksa:
-- select list_name, code, name, sort from public.lookup_code where list_name in ('ZONE','LITHO','BRTYPE') order by list_name, sort;
