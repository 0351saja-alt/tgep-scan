-- v66 (06-12-2026): ZONA WAKTU OTOMATIS di database — pasangan aplikasi v.165.
-- Semua 'Asia/Jakarta' (WIB) di view, fungsi dan default kolom diganti public.zona_proyek():
-- zona dari koordinat foto drill_event TERBARU (WIB / WITA / WIT, batas provinsi disederhanakan, sama dengan zonaKoordinat() di app.js);
-- cadangan 'Asia/Makassar' (WITA). Nama kolom lama (mis. jam_wib di v_survey_marking) dibiarkan agar aplikasi tidak rusak.
-- Definisi lama disimpan di private.backup_def_v66 (untuk kembali: jalankan ulang def lama dari tabel itu).

create or replace function public.zona_lokal(lat double precision, lon double precision)
returns text language sql immutable as $$
  select case
    when lat is null or lon is null or (lat = 0 and lon = 0) then null
    when lon < 94 or lon > 141.5 or lat < -11.5 or lat > 6.5 then null
    when lon >= 127 or (lon >= 124.2 and lat < -1.2 and lat > -7.6) then 'Asia/Jayapura'
    when lat > -4.3 and lat < 4.6 and lon >= 108 and lon < 119.6 then
      case when lon >= 115.6 or (lat < -2.6 and lon >= 114.45) or (lat > 0 and lon >= 114.5) then 'Asia/Makassar' else 'Asia/Jakarta' end
    when lon >= 114.42 then 'Asia/Makassar'
    else 'Asia/Jakarta' end
$$;

create or replace function public.zona_proyek()
returns text language sql stable security definer set search_path = public as $$
  select coalesce((select public.zona_lokal(e.lat, e.lon) from public.drill_event e
                   where e.lat is not null and e.lon is not null and public.zona_lokal(e.lat, e.lon) is not null
                   order by e.captured_at desc limit 1), 'Asia/Makassar')
$$;
grant execute on function public.zona_lokal(double precision, double precision), public.zona_proyek() to anon, authenticated, service_role;

create table if not exists private.backup_def_v66 (nama text, jenis text, def text, disimpan timestamptz default now());

do $$
declare r record; d text;
begin
  -- view (security_invoker dipertahankan)
  for r in select c.oid, c.relname, c.reloptions from pg_class c join pg_namespace n on n.oid = c.relnamespace
           where n.nspname = 'public' and c.relkind = 'v' and pg_get_viewdef(c.oid) ilike '%Asia/Jakarta%' loop
    insert into private.backup_def_v66(nama, jenis, def)
      values (r.relname, 'view', format('create or replace view public.%I %s as %s', r.relname,
              case when r.reloptions is not null then 'with (' || array_to_string(r.reloptions, ',') || ')' else '' end, pg_get_viewdef(r.oid)));
    d := replace(pg_get_viewdef(r.oid), '''Asia/Jakarta''::text', 'public.zona_proyek()');
    execute format('create or replace view public.%I %s as %s', r.relname,
                   case when r.reloptions is not null then 'with (' || array_to_string(r.reloptions, ',') || ')' else '' end, d);
  end loop;
  -- fungsi
  for r in select p.oid, p.proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
           where n.nspname = 'public' and p.prosrc ilike '%Asia/Jakarta%' and p.proname not in ('zona_lokal', 'zona_proyek') loop
    insert into private.backup_def_v66(nama, jenis, def) values (r.proname, 'function', pg_get_functiondef(r.oid));
    execute replace(pg_get_functiondef(r.oid), '''Asia/Jakarta''', 'public.zona_proyek()');
  end loop;
end $$;

insert into private.backup_def_v66(nama, jenis, def)
  values ('kirim_preparasi.tanggal', 'default', 'alter table public.kirim_preparasi alter column tanggal set default ((now() at time zone ''Asia/Jakarta''))::date');
alter table public.kirim_preparasi alter column tanggal set default ((now() at time zone public.zona_proyek()))::date;
