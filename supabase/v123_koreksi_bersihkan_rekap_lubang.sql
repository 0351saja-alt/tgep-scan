-- v123 (31 Des 2026): koreksi admin pada progres bor / DDR otomatis merapikan data lubang ASAL.
-- Sebab: private.rekap_lubang hanya MENGISI borehole yang kosong. Bila foto "Selesai bor" salah lubang lalu
-- dipindah, tanggal selesai & kedalaman akhir tertinggal di lubang asal → lubang tampil EOH di peta (NPG-DSN-05).
-- Aturan: hanya nilai yang memang berasal dari pengisian otomatis yang dirapikan. Nilai yang diketik manual,
-- berasal dari Form Logging (scan disetujui), atau lubang yang sudah punya BA stop bor TIDAK dikosongkan.
-- Setiap perubahan tercatat di data_edit_log dengan nama 'Otomatis (sistem)'.
-- Batalkan: drop trigger aa_catat_rekap_lama, zz_koreksi_rekap on drill_event & ddr; drop 5 fungsi di bawah.

create or replace function private.hitung_rekap(p_bhid text) returns jsonb
language plpgsql security definer set search_path to '' as $f$
declare v_mulai date; v_stop date; v_dalam numeric; v_eoh numeric; v_ev date;
begin
  select min(tanggal), max(sampai_m) into v_mulai, v_dalam from public.v_ddr_baris where bhid = p_bhid;
  select min((captured_at at time zone 'Asia/Jakarta')::date) into v_ev from public.drill_event
    where bhid = p_bhid and event_type in ('MULAI_BOR','RUN','TAMBAH_STANG','GANTI_MATA_BOR');
  select (captured_at at time zone 'Asia/Jakarta')::date, depth_to into v_stop, v_eoh from public.drill_event
    where bhid = p_bhid and event_type = 'SELESAI_BOR' order by captured_at desc limit 1;
  return jsonb_build_object('mulai', least(v_mulai, v_ev), 'stop', v_stop, 'eoh', v_eoh,
    'td', case when v_stop is not null then nullif(greatest(coalesce(v_eoh, 0), coalesce(v_dalam, 0)), 0) end);
end $f$;

-- true bila nilai kolom ini diketik orang atau berasal dari Form Logging yang disetujui
create or replace function private.rekap_manual(p_bhid text, p_kolom text, p_nilai text) returns boolean
language plpgsql security definer set search_path to '' as $f$
declare l record;
begin
  select nilai_baru, nama into l from public.data_edit_log
    where tabel = 'borehole' and ref = p_bhid and kolom = p_kolom order by id desc limit 1;
  if found and l.nama is distinct from 'Otomatis (sistem)' and l.nilai_baru is not null then return true; end if;
  return exists (select 1 from public.scan_job s where s.status = 'APPROVED'
    and private.baku_bhid(coalesce(s.merged->'header'->>'bhid', s.bhid_hint)) = p_bhid
    and case when p_kolom = 'total_depth'
          then case when s.merged->'header'->>p_kolom ~ '^\d+(\.\d+)?$' then (s.merged->'header'->>p_kolom)::numeric = p_nilai::numeric else false end
          else left(s.merged->'header'->>p_kolom, 10) = p_nilai end);
end $f$;

create or replace function private.rapikan_rekap(p_bhid text, p_lama jsonb) returns void
language plpgsql security definer set search_path to '' as $f$
declare b public.borehole; baru jsonb; ada_ba boolean; s_baru date; d_baru numeric; m_baru date;
begin
  if p_bhid is null or p_lama is null then return; end if;
  baru := private.hitung_rekap(p_bhid);
  if baru = p_lama then return; end if;
  select * into b from public.borehole where bhid = p_bhid for update;
  if not found then return; end if;
  s_baru := b.stop_date; d_baru := b.total_depth; m_baru := b.start_date;
  ada_ba := exists (select 1 from public.berita_acara a where a.jenis = 'BA_STOP' and a.bhid = p_bhid and coalesce(a.isi->>'stop', '') <> '');

  if b.stop_date is not null and b.stop_date = (p_lama->>'stop')::date and (baru->>'stop' is not null or not ada_ba)
     and not private.rekap_manual(p_bhid, 'stop_date', b.stop_date::text) then s_baru := (baru->>'stop')::date; end if;
  if b.total_depth is not null and b.total_depth in ((p_lama->>'td')::numeric, (p_lama->>'eoh')::numeric) and (baru->>'td' is not null or (not ada_ba and s_baru is null))
     and not private.rekap_manual(p_bhid, 'total_depth', b.total_depth::text) then d_baru := (baru->>'td')::numeric; end if;
  if b.start_date is not null and b.start_date = (p_lama->>'mulai')::date
     and not private.rekap_manual(p_bhid, 'start_date', b.start_date::text) then m_baru := (baru->>'mulai')::date; end if;

  if row(s_baru, d_baru, m_baru) is not distinct from row(b.stop_date, b.total_depth, b.start_date) then return; end if;
  update public.borehole set stop_date = s_baru, total_depth = d_baru, start_date = m_baru, date_updated = now() where bhid = p_bhid;
  insert into public.data_edit_log(tabel, ref, kolom, nilai_lama, nilai_baru, alasan, nama)
  select 'borehole', p_bhid, k, l, n, 'Mengikuti koreksi progres bor / DDR', 'Otomatis (sistem)'
  from (values ('stop_date', b.stop_date::text, s_baru::text), ('total_depth', b.total_depth::text, d_baru::text), ('start_date', b.start_date::text, m_baru::text)) x(k, l, n)
  where l is distinct from n;
end $f$;

-- sebelum baris berubah: catat hasil rekap lubang asal
create or replace function private.trg_catat_rekap_lama() returns trigger
language plpgsql security definer set search_path to '' as $f$
declare j jsonb := '{}'::jsonb; b text;
begin
  begin
    if tg_table_name = 'ddr' then
      for b in select distinct private.baku_bhid(x) from (select old.bhid x union all
        select e->>'bhid' from jsonb_array_elements(coalesce(old.coring,'[]'::jsonb) || coalesce(old.open_hole,'[]'::jsonb)) e) z where x is not null loop
        if b is not null then j := j || jsonb_build_object(b, private.hitung_rekap(b)); end if; end loop;
    elsif old.bhid is not null then
      j := jsonb_build_object(old.bhid, private.hitung_rekap(old.bhid));
    end if;
    perform set_config('rekap.l' || replace(old.id::text, '-', ''), j::text, true);
  exception when others then raise warning 'catat_rekap_lama gagal: %', sqlerrm;
  end;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $f$;

-- sesudah baris berubah: rapikan lubang asal
create or replace function private.trg_koreksi_rekap() returns trigger
language plpgsql security definer set search_path to '' as $f$
declare r record;
begin
  begin
    for r in select key, value from jsonb_each(coalesce(nullif(current_setting('rekap.l' || replace(old.id::text, '-', ''), true), ''), '{}')::jsonb) loop
      perform private.rapikan_rekap(r.key, r.value);
    end loop;
    perform set_config('rekap.l' || replace(old.id::text, '-', ''), '', true);
  exception when others then raise warning 'koreksi_rekap gagal: %', sqlerrm;
  end;
  return null;
end $f$;

revoke all on function private.hitung_rekap(text), private.rekap_manual(text, text, text), private.rapikan_rekap(text, jsonb),
  private.trg_catat_rekap_lama(), private.trg_koreksi_rekap() from public;

drop trigger if exists aa_catat_rekap_lama on public.drill_event;
create trigger aa_catat_rekap_lama before update of bhid, event_type, depth_to, captured_at or delete on public.drill_event
  for each row execute function private.trg_catat_rekap_lama();
drop trigger if exists zz_koreksi_rekap on public.drill_event;
create trigger zz_koreksi_rekap after update of bhid, event_type, depth_to, captured_at or delete on public.drill_event
  for each row execute function private.trg_koreksi_rekap();
drop trigger if exists aa_catat_rekap_lama on public.ddr;
create trigger aa_catat_rekap_lama before update of bhid, coring, open_hole, report_date or delete on public.ddr
  for each row execute function private.trg_catat_rekap_lama();
drop trigger if exists zz_koreksi_rekap on public.ddr;
create trigger zz_koreksi_rekap after update of bhid, coring, open_hole, report_date or delete on public.ddr
  for each row execute function private.trg_koreksi_rekap();
