-- v118 (22 Des 2026): SWELLING dihitung 100 % — core recovery tidak pernah lebih dari 100 % (keputusan user; menggantikan aturan v81).
-- Batas dipasang PER RUN / PER INTERVAL sebelum dijumlahkan: core dihitung = panjang core, maksimal sepanjang interval bor.
--   Jadi swelling di satu interval tidak menutupi kehilangan core di interval lain.
-- HANYA mengubah rumus kolom recovery di 7 view. Tidak ada data yang diubah: panjang core asli (core_length, core_m), kolom total core,
--   selisih uji silang dan tanda "OK-SW" tetap apa adanya. Kolom, urutan, hak akses dan security_invoker view tidak berubah.
-- Core yang kosong tetap dianggap kosong (memakai CASE, bukan LEAST, karena LEAST mengabaikan NULL).
-- Aman dijalankan ulang: view yang sudah dibatasi dilewati. Bila definisi view tidak seperti yang diharapkan, seluruh skrip batal.

begin;
set local search_path = public;

do $$
declare
  r record; d text; n int;
begin
  for r in select * from (values
    ('v_sample_qc', 'round(((s.core_length / NULLIF(s.run, (0)::numeric)) * (100)::numeric), 1) AS core_recovery',
                    'round(((CASE WHEN s.core_length > s.run THEN s.run ELSE s.core_length END / NULLIF(s.run, (0)::numeric)) * (100)::numeric), 1) AS core_recovery', 1),
    ('v_dash_hole', '(100)::numeric * sum(q.core_length)',
                    '(100)::numeric * sum(CASE WHEN q.core_length > q.run THEN q.run ELSE q.core_length END)', 1),
    ('v_dash_hole', '(100)::numeric * sum(x.core_m)',
                    '(100)::numeric * sum(CASE WHEN x.core_m > x.meter THEN x.meter ELSE x.core_m END)', 2),
    ('v_dash_rig_day', 'sum(v_ddr_baris.core_m) FILTER',
                    'sum(CASE WHEN v_ddr_baris.core_m > v_ddr_baris.meter THEN v_ddr_baris.meter ELSE v_ddr_baris.core_m END) FILTER', 1),
    ('v_ddr_list', '(100)::numeric * sum(((x.value ->> ''core''::text))::numeric)',
                    '(100)::numeric * sum(CASE WHEN (x.value ->> ''core'')::numeric > (x.value ->> ''to'')::numeric - (x.value ->> ''from'')::numeric THEN (x.value ->> ''to'')::numeric - (x.value ->> ''from'')::numeric ELSE (x.value ->> ''core'')::numeric END)', 1),
    ('v_drill_progress_daily', '(100)::numeric * sum(q.core_length) FILTER',
                    '(100)::numeric * sum(CASE WHEN q.core_length > q.run_m THEN q.run_m ELSE q.core_length END) FILTER', 1),
    ('v_uji_silang_interval', '(100)::numeric * core_ddr_m',
                    '(100)::numeric * CASE WHEN core_ddr_m > interval_m THEN interval_m ELSE core_ddr_m END', 1),
    ('v_uji_silang_interval', '(100)::numeric * core_log_m',
                    '(100)::numeric * CASE WHEN core_log_m > interval_m THEN interval_m ELSE core_log_m END', 1),
    ('v_uji_silang_lubang', '(100)::numeric * sum(x.core_m) FILTER',
                    '(100)::numeric * sum(CASE WHEN x.core_m > x.meter THEN x.meter ELSE x.core_m END) FILTER', 1)
  ) t(v, lama, baru, jml)
  loop
    d := pg_get_viewdef(('public.' || r.v)::regclass);
    n := (length(d) - length(replace(d, r.lama, ''))) / length(r.lama);
    if n = 0 and obj_description(('public.' || r.v)::regclass) like '%v118%' then
      raise notice '%: sudah dibatasi, dilewati', r.v; continue;
    end if;
    if n <> r.jml then raise exception 'v118 batal: rumus recovery di % ditemukan % kali (seharusnya %)', r.v, n, r.jml; end if;
    execute format('create or replace view public.%I with (security_invoker = true) as %s', r.v, replace(d, r.lama, r.baru));
  end loop;
  -- penanda agar skrip aman dijalankan ulang
  for r in select unnest(array['v_sample_qc','v_dash_hole','v_dash_rig_day','v_ddr_list','v_drill_progress_daily','v_uji_silang_interval','v_uji_silang_lubang']) v loop
    if coalesce(obj_description(('public.' || r.v)::regclass), '') not like '%v118%' then
      execute format('comment on view public.%I is %L', r.v,
        concat_ws(' · ', obj_description(('public.' || r.v)::regclass), 'v118: recovery maks 100 % (swelling dihitung 100 %)'));
    end if;
  end loop;
end $$;

commit;

-- Verifikasi: kolom "lebih" harus 0 semua
select 'v_sample_qc' as view, count(*) filter (where core_recovery > 100) as lebih from public.v_sample_qc
union all select 'v_dash_hole', count(*) filter (where recovery_pct > 100 or recovery_ddr_pct > 100) from public.v_dash_hole
union all select 'v_dash_rig_day', count(*) filter (where recovery_pct > 100) from public.v_dash_rig_day
union all select 'v_ddr_list', count(*) filter (where recovery_pct > 100) from public.v_ddr_list
union all select 'v_drill_progress_daily', count(*) filter (where recovery_pct > 100) from public.v_drill_progress_daily
union all select 'v_uji_silang_interval', count(*) filter (where recovery_ddr_pct > 100 or recovery_log_pct > 100) from public.v_uji_silang_interval
union all select 'v_uji_silang_lubang', count(*) filter (where ddr_recovery_pct > 100) from public.v_uji_silang_lubang;
