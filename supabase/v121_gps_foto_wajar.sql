-- v121 (27 Des 2026): GPS foto yang jauh dari koordinat yang diinput tidak lagi memindahkan titik lubang di Peta.
-- Masalah: v_peta_lubang memakai GPS foto (mis. data foto galeri) bila lubang belum punya koordinat lapangan / marking,
--   tanpa memeriksa letaknya. HP dengan GPS foto rusak membuat titik tergambar ribuan km dari lokasi.
-- Perbaikan: GPS foto hanya dipakai bila
--   (a) berada di wilayah kerja UTM 51S (lat -11…0, lon 119…127, sama dengan v59), dan
--   (b) jaraknya dari koordinat acuan <= 30 m (DSN) atau <= 300 m (proyek lain), sama dengan batas marking di aplikasi.
--   Acuan = koordinat lubang yang diinput (borehole / DDR); bila kosong, titik rencana. Lubang tanpa acuan: hanya syarat (a).
--   Bila tidak lolos, titik memakai koordinat rencana dan tetap berstatus belum terukur.
-- Tidak ada data yang diubah: GPS asli tetap tersimpan di drill_event. Kolom & urutan view tidak berubah.
-- Rollback: hapus syarat "wajar" dari CTE gps_r.
do $$
declare
  d text := pg_get_viewdef('public.v_peta_lubang'::regclass, true);
  pola text := 'g.lon <= 180::double precision AND NOT (EXISTS';
begin
  if (length(d) - length(replace(d, pola, ''))) / length(pola) <> 1 then
    raise exception 'Pola penyaring GPS tidak ditemukan tepat satu kali; view mungkin sudah diubah.';
  end if;
  d := replace(d, pola, $f$g.lon <= 180::double precision
            AND g.lat BETWEEN -11 AND 0 AND g.lon BETWEEN 119 AND 127
            AND COALESCE(( SELECT sqrt((f.x - COALESCE(bk.xgps, rk.x))::float8 ^ 2 + (f.y - COALESCE(bk.ygps, rk.y))::float8 ^ 2)
                             <= CASE WHEN COALESCE(ra.project, g.project) = 'DSN' THEN 30 ELSE 300 END
                   FROM private.ll_ke_utm(g.lat, g.lon) f(x, y)
                     LEFT JOIN public.borehole bk ON bk.bhid = g.bhid AND bk.xgps IS NOT NULL AND bk.ygps IS NOT NULL
                     LEFT JOIN public.rencana_lubang ra ON ra.bhid = g.bhid
                     LEFT JOIN LATERAL private.ll_ke_utm(ra.lat, ra.lon) rk(x, y) ON true), true)
            AND NOT (EXISTS$f$);
  d := replace(d, E'SELECT e.bhid,\n            e.event_type,\n            e.captured_at,', E'SELECT e.bhid,\n            e.project,\n            e.event_type,\n            e.captured_at,');
  if position(E'e.project,\n            e.event_type' in d) = 0 then raise exception 'Kolom proyek GPS gagal ditambahkan.'; end if;
  execute 'create or replace view public.v_peta_lubang as ' || d;
end $$;
