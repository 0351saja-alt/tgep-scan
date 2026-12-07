-- v86 (07/12/2026): tujuan titik rencana (Twin Hole/verifikasi, Infill, Block Test, ...) untuk warna & filter di Peta
alter table public.rencana_lubang add column if not exists tujuan text;

-- isi dari catatan impor awal DSN ("Infill · X ...")
update public.rencana_lubang set tujuan = trim(split_part(catatan, '·', 1))
 where tujuan is null and sumber_file = 'PROPOSED DRILLHOLE DSN.xlsx';

-- v_peta_lubang: tambah kolom tujuan di akhir (definisi lain tidak berubah; opsi view dipertahankan)
do $$
declare d text; opt text[];
begin
  select reloptions into opt from pg_class where oid = 'public.v_peta_lubang'::regclass;
  d := pg_get_viewdef('public.v_peta_lubang'::regclass);
  if d not like '%r.tujuan%' then
    d := replace(d, 'COALESCE(r.project, ev.project) AS project', 'COALESCE(r.project, ev.project) AS project,' || chr(10) || '    r.tujuan');
    execute 'create or replace view public.v_peta_lubang as ' || d;
    if opt is not null then execute format('alter view public.v_peta_lubang set (%s)', array_to_string(opt, ',')); end if;
  end if;
end $$;

-- admin_ubah_data: kolom tujuan boleh diedit verifier/admin
do $$
declare d text;
begin
  d := pg_get_functiondef('public.admin_ubah_data(text,text,jsonb,text)'::regprocedure);
  if d not like '%''azimuth'',''tujuan''%' then
    d := replace(d, 'when ''rencana_lubang'' then array[''bhid'',''lat'',''lon'',''rencana_kedalaman'',''rig'',''catatan'',''dip'',''azimuth'']',
                    'when ''rencana_lubang'' then array[''bhid'',''lat'',''lon'',''rencana_kedalaman'',''rig'',''catatan'',''dip'',''azimuth'',''tujuan'']');
    execute d;
  end if;
end $$;

notify pgrst, 'reload schema';
