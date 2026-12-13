-- v103: SOW mapping DSN dipecah per blok (14 blok, 7 per tim) — rencana S2 disetujui user 13 Des 2026
-- Jalankan di SQL Editor: https://supabase.com/dashboard/project/ytrvezripgkzuwyjvmnb/sql/new
begin;
-- 1) baris mapping lama menjadi Blok A1 (id tetap, agar unggahan/stasiun lama tidak putus)
update public.project_sow set nama='Blok A1 · Tim A', target=4.1, satuan='km', target_sampel=4, catatan='Tim A · TRJt 76%, Ku 24% · kontak · luas 107 ha · 2.6 km dari Camp Terra · titik bor: -', urutan=1, updated_at=now()
 where id='6532bd2d-5ffc-4d89-bcde-6dcddcdca7ae';
-- 2) 13 blok lainnya (lewati bila sudah ada dengan nama sama)
insert into public.project_sow (project,stage,jenis,nama,target,satuan,target_sampel,status,catatan,urutan)
select 'DSN','S2','mapping',v.nama,v.target,'km',v.sampel,'RENCANA',v.catatan,v.urutan from (values
  ('Blok A2 · Tim A',3.8,4,'Tim A · Ku 84%, TRJt 16% · kontak · luas 107 ha · 2.4 km dari Camp Terra · titik bor: -',2),
  ('Blok A3 · Tim A',3.3,3,'Tim A · Ku · luas 110 ha · 2.6 km dari Camp Terra · titik bor: -',3),
  ('Blok A4 · Tim A',3.1,3,'Tim A · Ku · luas 108 ha · 1.6 km dari Camp Terra · titik bor: PH01, PH02',4),
  ('Blok A5 · Tim A',4.1,4,'Tim A · Ku 95%, TRJt 5% · kontak · luas 108 ha · 1.4 km dari Camp Terra · titik bor: PH04, PH20',5),
  ('Blok A6 · Tim A',3.0,3,'Tim A · Ku · luas 108 ha · 0.6 km dari Camp Terra · titik bor: PH03, PH05, PH06, PH16, PH17, PH18, PH19',6),
  ('Blok A7 · Tim A',3.3,3,'Tim A · Ku · luas 107 ha · 1.3 km dari Camp Terra · titik bor: -',7),
  ('Blok B1 · Tim B',4.0,4,'Tim B · Ku 91%, TRJt 9% · kontak · luas 107 ha · 0.6 km dari Camp Terra · titik bor: -',8),
  ('Blok B2 · Tim B',2.8,3,'Tim B · Ku · luas 108 ha · 0.7 km dari Camp Terra · titik bor: PH07, PH08',9),
  ('Blok B3 · Tim B',4.0,4,'Tim B · Ku 70%, Km 30% · kontak · luas 107 ha · 1.5 km dari Camp Terra · titik bor: -',10),
  ('Blok B4 · Tim B',4.2,4,'Tim B · Ku 65%, TRJt 35% · kontak · luas 108 ha · 1.2 km dari Camp Terra · titik bor: PH09, PH10, PH11, PH12, PH13, PH21, PH22, PH23, PH24, PH25',11),
  ('Blok B5 · Tim B',3.2,3,'Tim B · Ku · luas 108 ha · 1.9 km dari Camp Terra · titik bor: -',12),
  ('Blok B6 · Tim B',4.7,4,'Tim B · Ku 54%, TRJt 46% · kontak · luas 108 ha · 2.1 km dari Camp Terra · titik bor: PH14, PH15',13),
  ('Blok B7 · Tim B',4.0,4,'Tim B · Km 72%, Ku 28% · kontak · luas 108 ha · 2.5 km dari Camp Terra · titik bor: -',14)
) as v(nama,target,sampel,catatan,urutan)
where not exists (select 1 from public.project_sow s where s.project='DSN' and s.nama=v.nama);
-- 3) pemboran di bawah blok mapping
update public.project_sow set urutan=20, updated_at=now() where project='DSN' and jenis='pemboran';
commit;

-- Cek (harus 14 baris mapping, total target ±51,6 km, total sampel 50):
-- select count(*), sum(target), sum(target_sampel) from public.project_sow where project='DSN' and jenis='mapping';

-- Rollback (bila perlu):
-- delete from public.project_sow where project='DSN' and jenis='mapping' and nama like 'Blok %' and id<>'6532bd2d-5ffc-4d89-bcde-6dcddcdca7ae';
-- update public.project_sow set nama='Pemetaan geologi permukaan', target=null, target_sampel=50, catatan=null, urutan=1 where id='6532bd2d-5ffc-4d89-bcde-6dcddcdca7ae';
-- update public.project_sow set urutan=2 where project='DSN' and jenis='pemboran';
