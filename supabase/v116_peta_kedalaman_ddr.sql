-- v116 (21 Des 2026): kedalaman lubang di Peta & tabel Progres (v_peta_lubang) ikut DDR.
-- Masalah: kolom kedalaman = COALESCE(borehole.total_depth, max(drill_event.depth_to)).
--   Rig yang hanya mengisi DDR (DSN RIG 3 PH06, RIG 4 PH07) → kedalaman kosong;
--   RIG 2 PH05 hanya 5,4 m (event lama) padahal DDR 19,5 m. RIG 1 PH02 kebetulan sama (6,25 m).
-- Perbaikan: kedalaman = COALESCE(total_depth, GREATEST(max depth_to event, max sampai_m DDR)),
--   sama seperti eoh di v_dash_hole. Kolom & urutan view tidak berubah (RPC peta_lubang tetap jalan).
-- Rollback: ganti kembali baris kedalaman menjadi COALESCE(b.total_depth, ev.kedalaman) AS kedalaman.
do $$
declare d text := pg_get_viewdef('public.v_peta_lubang'::regclass, true);
begin
  if position('COALESCE(b.total_depth, ev.kedalaman) AS kedalaman' in d) = 0 then
    raise exception 'Pola kedalaman lama tidak ditemukan — view mungkin sudah diubah.';
  end if;
  d := replace(d, 'COALESCE(b.total_depth, ev.kedalaman) AS kedalaman',
    'COALESCE(b.total_depth, GREATEST(ev.kedalaman, ( SELECT max(x.sampai_m) AS max FROM public.v_ddr_baris x WHERE x.bhid = s.bhid))) AS kedalaman');
  execute 'create or replace view public.v_peta_lubang as ' || d;
end $$;

-- Cek: PH02 6.25, PH05 19.5, PH06 16, PH07 13.8
select bhid, rig, status, kedalaman, rencana_kedalaman from public.v_peta_lubang where bhid ~ '^PH' and status <> 'RENCANA' order by rig;
