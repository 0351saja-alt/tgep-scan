-- v87 (11/12/2026): koordinat collar tidak lagi "pindah" ke lubang lain karena Hole ID salah pilih / header form disalin.
-- Kejadian LUGAS:
--   * 08/12 DDR RIG 1 PAGI mula-mula dikirim dgn Hole ID DH-NPG 10 + koordinat DH-NPG 05; setelah Hole ID diganti ke 05,
--     koordinat yang sudah tertulis ke DH-NPG 10 tidak dikembalikan.
--   * 10/12 Form Logging DH-NPG 05 (scan) memakai header salinan DH-NPG 10 (X/Y/Z, rig, EOH) → approve_scan menimpa collar 05,
--     tanpa catatan di koordinat_log.
-- Perbaikan:
--   1. koordinat_dari_ddr: bila Hole ID DDR diganti, koordinat yang ditulis DDR itu ke lubang lama dikembalikan.
--   2. Penjaga di borehole: koordinat baru yang jauh (>100 m) dari marking lubang itu sendiri, tetapi dekat (≤25 m)
--      marking lubang LAIN, ditolak (koordinat lama dipertahankan) dan dicatat 'DITOLAK' di koordinat_log.
--      Lubang redrill (08 / 08R) dihitung satu titik. Lubang tanpa marking tidak dijaga.
--   3. Setiap perubahan koordinat collar yang belum tercatat (mis. dari scan Form Logging) kini masuk koordinat_log.

-- 1 -----------------------------------------------------------------------------------------------
create or replace function private.koordinat_dari_ddr()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare t jsonb; al text; al_lama text; lg public.koordinat_log; b public.borehole; nm text;
begin
  if tg_op = 'UPDATE' and new.koord_x is not distinct from old.koord_x and new.koord_y is not distinct from old.koord_y
     and new.koord_z is not distinct from old.koord_z and new.bhid is not distinct from old.bhid and new.titik_lain is not distinct from old.titik_lain then return new; end if;

  -- v87: Hole ID diganti → batalkan koordinat yang DDR ini tulis ke lubang lama (hanya bila belum diubah sumber lain sesudahnya)
  if tg_op = 'UPDATE' and old.bhid is not null and new.bhid is distinct from old.bhid and old.koord_x is not null then
    al_lama := format('Koordinat pelaksanaan dari DDR %s %s %s', old.report_date, old.rig, old.shift);
    select * into lg from public.koordinat_log where bhid = old.bhid and alasan = al_lama order by diubah_at desc limit 1;
    select * into b from public.borehole where bhid = old.bhid for update;
    if lg.id is not null and b.bhid is not null and lg.x_lama is not null
       and round(b.xgps, 2) is not distinct from round(lg.x_baru, 2) and round(b.ygps, 2) is not distinct from round(lg.y_baru, 2) then
      select full_name into nm from public.app_user where user_id = auth.uid();
      insert into public.koordinat_log(bhid, x_lama, y_lama, z_lama, x_baru, y_baru, z_baru, sumber, alasan, nama)
        values (old.bhid, b.xgps, b.ygps, b.zgps, lg.x_lama, lg.y_lama, coalesce(lg.z_lama, b.zgps), 'DIBATALKAN',
                format('Hole ID DDR %s %s %s diganti %s → %s; koordinat dikembalikan', old.report_date, old.rig, old.shift, old.bhid, new.bhid), nm);
      update public.borehole set xgps = lg.x_lama, ygps = lg.y_lama, zgps = coalesce(lg.z_lama, zgps), date_updated = now() where bhid = old.bhid;
    end if;
  end if;

  al := format('Koordinat pelaksanaan dari DDR %s %s %s', new.report_date, new.rig, new.shift);
  perform private.terapkan_koordinat_ddr(new.bhid, new.koord_x, new.koord_y, new.koord_z, new.koord_sumber, new.rig, new.report_date, al);
  for t in select * from jsonb_array_elements(coalesce(new.titik_lain, '[]'::jsonb)) loop
    perform private.terapkan_koordinat_ddr(private.baku_bhid(t->>'bhid'), nullif(t->>'koord_x', '')::numeric, nullif(t->>'koord_y', '')::numeric,
      nullif(t->>'koord_z', '')::numeric, t->>'koord_sumber', new.rig, new.report_date, al || ' (titik ke-2)');
  end loop;
  return new;
end $function$;

-- 2 & 3 -------------------------------------------------------------------------------------------
-- titik acuan lubang = rata-rata marking terbaik (akurasi ≤ terbaik + 2 m); redrill tanpa marking memakai marking lubang asalnya
create or replace function private.acuan_marking(p_bh text, out x numeric, out y numeric)
language sql
stable
security definer
set search_path to ''
as $function$
  with c as (select bh, k from (values (p_bh, 1), (nullif(regexp_replace(upper(trim(p_bh)), '\s*R\d*$', ''), upper(trim(p_bh))), 2)) v(bh, k) where bh is not null),
  m as (select c.k, mk.x_utm, mk.y_utm, mk.akurasi_m, min(mk.akurasi_m) over (partition by c.k) best
          from c join public.marking mk on upper(mk.bhid) = upper(c.bh)
         where mk.x_utm between 100000 and 900000 and mk.y_utm between 1 and 10000000)
  select avg(x_utm), avg(y_utm) from m
   where k = (select min(k) from m) and coalesce(akurasi_m, 0) <= coalesce(best, 0) + 2;
$function$;

create or replace function private.jaga_koordinat_collar()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare a record; lain text; nm text; dasar text := regexp_replace(upper(trim(new.bhid)), '\s*R\d*$', '');
begin
  if new.xgps is null or new.ygps is null then return new; end if;
  if tg_op = 'UPDATE' and new.xgps is not distinct from old.xgps and new.ygps is not distinct from old.ygps then return new; end if;

  select * into a from private.acuan_marking(new.bhid);
  if a.x is not null and sqrt((new.xgps - a.x)^2 + (new.ygps - a.y)^2) > 100 then
    select mk.bhid into lain from public.marking mk
     where regexp_replace(upper(trim(mk.bhid)), '\s*R\d*$', '') <> dasar
       and mk.x_utm between 100000 and 900000 and mk.y_utm between 1 and 10000000
       and sqrt((new.xgps - mk.x_utm)^2 + (new.ygps - mk.y_utm)^2) <= 25
     order by sqrt((new.xgps - mk.x_utm)^2 + (new.ygps - mk.y_utm)^2) limit 1;
    if lain is not null then
      select full_name into nm from public.app_user where user_id = auth.uid();
      insert into public.koordinat_log(bhid, x_lama, y_lama, z_lama, x_baru, y_baru, z_baru, sumber, alasan, nama)
        values (new.bhid, case when tg_op = 'UPDATE' then old.xgps end, case when tg_op = 'UPDATE' then old.ygps end,
                case when tg_op = 'UPDATE' then old.zgps end, new.xgps, new.ygps, new.zgps, 'DITOLAK',
                format('Koordinat %s / %s jatuh di titik %s (marking), bukan di %s — dipertahankan koordinat lama. Cek Hole ID / header form.',
                       round(new.xgps), round(new.ygps), lain, new.bhid), nm);
      if tg_op = 'UPDATE' then
        new.xgps := old.xgps; new.ygps := old.ygps; new.zgps := old.zgps; new.koordinat_sumber := old.koordinat_sumber;
      else
        new.xgps := null; new.ygps := null; new.zgps := null; new.koordinat_sumber := null;
      end if;
      return new;
    end if;
  end if;

  -- 3: perubahan yang belum dicatat oleh pemanggil (terapkan_koordinat_ddr / plot marking mencatat sendiri)
  if tg_op = 'UPDATE' and not exists (select 1 from public.koordinat_log l where l.bhid = new.bhid and l.diubah_at = now()
                                        and round(l.x_baru, 2) = round(new.xgps, 2) and round(l.y_baru, 2) = round(new.ygps, 2)) then
    select full_name into nm from public.app_user where user_id = auth.uid();
    insert into public.koordinat_log(bhid, x_lama, y_lama, z_lama, x_baru, y_baru, z_baru, sumber, alasan, nama)
      values (new.bhid, old.xgps, old.ygps, old.zgps, new.xgps, new.ygps, new.zgps,
              case when new.source_scan is distinct from old.source_scan then 'FORM LOGGING (scan)' else coalesce(new.koordinat_sumber, 'LAINNYA') end,
              'Perubahan koordinat collar (tercatat otomatis)', nm);
  end if;
  return new;
end $function$;

-- nama "jaga_" < "reset_akurasi_" → jalan lebih dulu; reset akurasi tidak terpicu bila koordinat ditolak
create or replace trigger jaga_koordinat_collar before insert or update of xgps, ygps on public.borehole
  for each row execute function private.jaga_koordinat_collar();
