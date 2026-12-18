-- v100 (18/12/2026): posisi titik bor di peta jujur soal sumbernya + elevasi (Z) dengan sumbernya.
-- Masalah yang ditemukan di data 18/12:
--   * PH07 (sedang dibor) diplot dari titik RENCANA walau sudah ada foto aktivitas: v_peta_lubang hanya
--     mengambil GPS dari foto MULAI_BOR.
--   * PH06 berlabel COLLAR padahal borehole.koordinat_sumber = 'RENCANA' (koordinat rencana disalin ke collar).
--   * Foto dari GALERI menyimpan lat/lon = koordinat lubang/rencana (v.35), GPS asli foto hanya di catatan.
--     Bila diperlakukan sebagai "GPS", titik rencana terlihat seolah sudah terukur (lingkaran setan).
--   * Marking titik (GPS + akurasi) belum dipakai bila collar kosong.
--   * Z/elevasi tidak ikut ke peta; DDR sering tanpa elevasi.
-- Perbaikan (urutan sumber posisi):
--   1. COLLAR        borehole.xgps/ygps, kecuali koordinat_sumber = 'RENCANA'
--   2. MARKING       rata-rata marking terbaik (private.acuan_marking, sama dengan penjaga v87)
--   3. GPS MULAI BOR / GPS FOTO  GPS nyata dari foto aktivitas: GPS HP saat memotret (ada akurasi) atau GPS EXIF foto galeri.
--                    Koordinat yang hanya salinan koordinat lubang/rencana TIDAK dihitung.
--   4. RENCANA       titik rencana (atau collar yang berasal dari rencana)
-- Kolom baru di akhir view: posisi_terukur, akurasi_m, z, sumber_z.
--   z = zgps collar (bila collar terukur) → z_dem/z_gps rata-rata marking → null (aplikasi lalu memakai DEMNAS).
-- Batal (rollback): jalankan ulang definisi v_peta_lubang lama (lihat riwayat migrasi), kolom baru di akhir boleh tetap ada.

create or replace view public.v_peta_lubang as
 with gps as (
         -- GPS nyata per foto aktivitas
         select e.bhid, e.event_type, e.captured_at,
            coalesce(g.lat, e.lat) as lat, coalesce(g.lon, e.lon) as lon,
            case when coalesce(e.note, '') like '%FOTO GALERI%' then null else e.gps_accuracy_m end as akurasi
           from public.drill_event e
             left join lateral (
                  select (m[1])::double precision as lat, (m[2])::double precision as lon
                    from regexp_match(coalesce(e.note, ''), 'GPS data foto (-?[0-9.]+), (-?[0-9.]+)') m) g on true
          where e.bhid is not null
            and e.event_type <> 'KELUAR'
            and (
                 -- GPS HP saat memotret (bukan galeri): selalu punya akurasi; tanpa akurasi = koordinat ditimpa/manual
                 (coalesce(e.note, '') not like '%FOTO GALERI%' and e.gps_accuracy_m is not null and e.lat is not null)
                 -- galeri: lat/lon memang dari EXIF foto
              or (e.note like '%FOTO GALERI%' and (e.note like '%koordinat data foto%' or e.note like '%GPS dari data foto%') and e.lat is not null)
                 -- galeri: lat/lon = koordinat lubang, GPS EXIF asli tersimpan di catatan
              or g.lat is not null)
        ), gps_r as (
         select g.*, row_number() over (partition by g.bhid
                  order by (g.event_type = 'MULAI_BOR') desc, g.akurasi asc nulls last, g.captured_at) as rk
           from gps g
          where g.lat between -90 and 90 and g.lon between -180 and 180
            -- buang titik yang identik dengan titik rencana (koordinat salinan, bukan pengukuran)
            and not exists (select 1 from public.rencana_lubang r
                             where r.bhid = g.bhid and abs(r.lat - g.lat) < 0.000005 and abs(r.lon - g.lon) < 0.000005)
        ), ev as (
         select e.bhid,
            bool_or(e.event_type = any (array['MULAI_BOR'::text, 'RUN'::text, 'GANTI_MATA_BOR'::text, 'TAMBAH_STANG'::text])) as mulai,
            min(e.captured_at) filter (where e.event_type = 'MULAI_BOR'::text) as mulai_at,
            max(e.captured_at) filter (where e.event_type = 'SELESAI_BOR'::text) as selesai_at,
            (array_agg(e.status_akhir order by e.captured_at desc) filter (where e.event_type = 'SELESAI_BOR'::text))[1] as akhir,
            max(e.depth_to) as kedalaman,
            max(e.captured_at) as terakhir,
            (array_agg(e.rig order by e.captured_at desc))[1] as rig,
            (array_agg(e.dip order by e.captured_at desc) filter (where e.event_type = 'MULAI_BOR'::text and e.dip is not null))[1] as dip,
            (array_agg(e.azimuth order by e.captured_at desc) filter (where e.event_type = 'MULAI_BOR'::text and e.azimuth is not null))[1] as azimuth,
            (array_agg(e.project order by e.captured_at desc) filter (where e.project is not null))[1] as project
           from public.drill_event e
          where e.bhid is not null
          group by e.bhid
        ), ba as (
         select a.bhid,
            (array_agg(a.isi ->> 'alasan'::text order by a.created_at desc))[1] as alasan
           from public.berita_acara a
          where a.jenis = 'BA_STOP'::text and a.bhid is not null and coalesce(a.isi ->> 'stop'::text, ''::text) <> ''::text
          group by a.bhid
        ), semua as (
         select ev_1.bhid from ev ev_1
        union
         select rencana_lubang.bhid from public.rencana_lubang
        union
         select borehole.bhid from public.borehole where borehole.xgps is not null
        ), pos as (
         select s.bhid,
            (b.xgps is not null and coalesce(b.koordinat_sumber, '') <> 'RENCANA') as collar_ok,
            mk.x as mx, mk.y as my, mk.akurasi as makurasi, mk.z as mz, mk.zsumber as mzsumber,
            gp.lat as glat, gp.lon as glon, gp.akurasi as gakurasi, gp.event_type as gjenis
           from semua s
             left join public.borehole b on b.bhid = s.bhid
             left join lateral (
                  select a.x, a.y,
                    (select min(m.akurasi_m) from public.marking m where upper(m.bhid) = upper(s.bhid)) as akurasi,
                    (select avg(coalesce(m.z_dem, m.z_gps)) from public.marking m where upper(m.bhid) = upper(s.bhid)) as z,
                    (select case when bool_or(m.z_dem is not null) then 'DEMNAS (marking)' when bool_or(m.z_gps is not null) then 'GPS HP (marking)' end
                       from public.marking m where upper(m.bhid) = upper(s.bhid)) as zsumber
                    from private.acuan_marking(s.bhid) a
                   where a.x is not null) mk on true
             left join gps_r gp on gp.bhid = s.bhid and gp.rk = 1
        )
 select s.bhid,
        case
            when p.collar_ok then 'COLLAR'::text
            when p.mx is not null then 'MARKING'::text
            when p.glat is not null then case when p.gjenis = 'MULAI_BOR' then 'GPS MULAI BOR'::text else 'GPS FOTO'::text end
            else 'RENCANA'::text
        end as sumber_posisi,
        (case when p.collar_ok then b.xgps when p.mx is not null then p.mx
              when p.glat is null and r.lon is null then b.xgps end)::double precision as x,
        (case when p.collar_ok then b.ygps when p.mx is not null then p.my
              when p.glat is null and r.lon is null then b.ygps end)::double precision as y,
        case when p.collar_ok or p.mx is not null then null else coalesce(p.glon, r.lon) end as lon,
        case when p.collar_ok or p.mx is not null then null else coalesce(p.glat, r.lat) end as lat,
        case
            when ev.selesai_at is not null then coalesce(ev.akhir, case when b.stop_date is not null then 'EOH'::text else null::text end, 'SELESAI'::text)
            when b.stop_date is not null then 'EOH'::text
            when ba.bhid is not null then case when ba.alasan ~* '\(STB\)|^Dihentikan'::text then 'STB'::text else 'EOH'::text end
            when ev.bhid is not null or (exists (select 1 from public.ddr dd where dd.bhid = s.bhid)) then 'PROGRES'::text
            when r.bhid is not null then 'RENCANA'::text
            else 'PROGRES'::text
        end as status,
    coalesce(b.total_depth, ev.kedalaman) as kedalaman,
    r.rencana_kedalaman,
    coalesce(ev.rig, r.rig) as rig,
    ev.mulai_at,
    ev.selesai_at,
    ev.terakhir,
        case
            when p.collar_ok or p.mx is not null or (p.glat is null and r.lon is null and b.xgps is not null) then
              (select bool_or(private.di_dalam(
                  (case when p.collar_ok or (p.mx is null) then b.xgps else p.mx end)::double precision,
                  (case when p.collar_ok or (p.mx is null) then b.ygps else p.my end)::double precision, w.titik, true))
                 from public.wilayah w where w.aktif)
            else (select bool_or(private.di_dalam(coalesce(p.glon, r.lon), coalesce(p.glat, r.lat), w.titik, false))
                    from public.wilayah w where w.aktif)
        end as di_dalam_iup,
    coalesce(ev.dip, b.dip, r.dip) as dip,
    coalesce(ev.azimuth, b.azimuth, r.azimuth) as azimuth,
    coalesce(r.project, ev.project) as project,
    -- v100
    (p.collar_ok or p.mx is not null or p.glat is not null) as posisi_terukur,
    case when p.collar_ok then b.koordinat_akurasi_m when p.mx is not null then p.makurasi
         when p.glat is not null then p.gakurasi end as akurasi_m,
    case when p.collar_ok and b.zgps is not null then b.zgps
         when p.mz is not null then round(p.mz, 1) end as z,
    case when p.collar_ok and b.zgps is not null then 'COLLAR (' || coalesce(b.koordinat_sumber, '-') || ')'
         when p.mz is not null then p.mzsumber end as sumber_z
   from semua s
     join pos p on p.bhid = s.bhid
     left join ev on ev.bhid = s.bhid
     left join public.rencana_lubang r on r.bhid = s.bhid
     left join public.borehole b on b.bhid = s.bhid
     left join ba on ba.bhid = s.bhid;
