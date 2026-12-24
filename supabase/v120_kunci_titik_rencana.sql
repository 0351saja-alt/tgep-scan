-- v120 (24 Des 2026) — Kunci titik rencana bor lama.
-- Yang dikunci hanya titik lama yang BELUM dibor; titik yang sudah dibor tetap bisa dipilih dan diisi.
-- Titik terkunci tidak bisa diisi / diubah lagi oleh tim lapangan (geologist, driller, admin lapangan): DDR, progres bor, marking,
-- foto core, Form Logging, arsip foto, koordinat lubang. Verifier & admin tetap bisa. Data lama TIDAK dihapus dan tetap terbaca.
-- Antrean offline: data yang DIAMBIL sebelum titik dikunci masih diterima selama 7 hari, supaya tidak ada data HP yang hilang.
-- Tanda tangan DDR lama (perubahan status) dan konfirmasi aktivitas tetap boleh. Pengiriman sampel tidak terpengaruh.
begin;

alter table public.rencana_lubang
  add column if not exists terkunci boolean not null default false,
  add column if not exists dikunci_at timestamptz,
  add column if not exists alasan_kunci text;

-- Waktu kunci selalu diisi server saat titik dikunci, dikosongkan saat dibuka
create or replace function private.isi_waktu_kunci() returns trigger language plpgsql set search_path to '' as $$
begin
  if not new.terkunci then new.dikunci_at := null; new.alasan_kunci := null;
  elsif tg_op = 'INSERT' or not old.terkunci or new.dikunci_at is null then new.dikunci_at := now(); end if;
  return new;
end $$;
drop trigger if exists isi_waktu_kunci on public.rencana_lubang;
create trigger isi_waktu_kunci before insert or update on public.rencana_lubang for each row execute function private.isi_waktu_kunci();

-- Kapan titik ini dikunci (null = tidak terkunci). Ejaan diabaikan ("ph 01" = PH01); redrill (PH01R) ikut lubang asalnya.
create or replace function private.titik_dikunci_at(p_bh text, p_project text) returns timestamptz
language sql stable security definer set search_path to '' as $$
  with k as (select regexp_replace(upper(coalesce(p_bh, '')), '[^A-Z0-9]', '', 'g') as a)
  select max(r.dikunci_at) from public.rencana_lubang r, k
   where r.terkunci and k.a <> '' and (p_project is null or r.project = p_project)
     and regexp_replace(upper(r.bhid), '[^A-Z0-9]', '', 'g') in (k.a, regexp_replace(k.a, '([0-9])R[0-9]*$', '\1'))
$$;

create or replace function private.jaga_titik_terkunci() returns trigger
language plpgsql security definer set search_path to '' as $$
declare ro text := private.my_role(); n jsonb := to_jsonb(new); o jsonb; b text; t timestamptz; ambil timestamptz; bhs text[];
  bebas text[] := array['status','konfirmasi_at','konfirmasi_oleh','konfirmasi_ket'];
begin
  -- server (tanpa pengguna), verifier dan admin tidak dibatasi
  if ro is null or ro in ('verifier','admin') then return new; end if;
  if tg_op = 'UPDATE' then
    o := to_jsonb(old);
    if (n - bebas) = (o - bebas) then return new; end if;
  end if;
  bhs := array[coalesce(n->>'bhid', n->>'bhid_hint'), coalesce(o->>'bhid', o->>'bhid_hint')];
  if tg_table_name = 'ddr' then -- titik ke-2 dan baris meter milik lubang lain di DDR yang sama
    bhs := bhs || array(select e->>'bhid' from unnest(array['coring','open_hole','titik_lain']) kol,
      lateral jsonb_array_elements(case when jsonb_typeof(n->kol) = 'array' then n->kol else '[]'::jsonb end) e where jsonb_typeof(e) = 'object');
  end if;
  ambil := (n->>'captured_at')::timestamptz;
  foreach b in array bhs loop
    if b is null then continue; end if;
    t := private.titik_dikunci_at(b, n->>'project');
    if t is null then continue; end if;
    if ambil < t and now() < t + interval '7 days'
       and (tg_op = 'INSERT' or (tg_table_name = 'ddr' and n->>'captured_at' is distinct from o->>'captured_at')) then continue; end if;
    raise exception 'Titik % sudah dikunci (rencana lama). Pakai titik rencana baru, atau hubungi admin.', b;
  end loop;
  return new;
end $$;

-- Nama "zya_": sesudah ejaan Hole ID disamakan (baku_bhid, zy_isi_jenis_bor), sebelum rekap lubang (zz_) dan gabung DDR ganda (zzz_)
do $$ declare t text; begin
  foreach t in array array['drill_event','ddr','marking','core_photo','form_photo','scan_job'] loop
    execute format('drop trigger if exists zya_jaga_titik_terkunci on public.%I', t);
    execute format('create trigger zya_jaga_titik_terkunci before insert or update on public.%I for each row execute function private.jaga_titik_terkunci()', t);
  end loop;
end $$;

-- 🧭 Koordinat lubang: perubahan langsung oleh tim lapangan ditolak; perubahan ikutan dari trigger DDR/marking (sudah diperiksa di atas) dibiarkan
create or replace function private.jaga_borehole_terkunci() returns trigger
language plpgsql security definer set search_path to '' as $$
begin
  if pg_trigger_depth() > 1 or coalesce(private.my_role(), 'admin') in ('verifier','admin') then return new; end if;
  if private.titik_dikunci_at(new.bhid, null) is not null then
    raise exception 'Titik % sudah dikunci (rencana lama). Koordinatnya hanya bisa diubah verifier/admin.', new.bhid; end if;
  return new;
end $$;
drop trigger if exists aa_jaga_titik_terkunci on public.borehole;
create trigger aa_jaga_titik_terkunci before update of xgps, ygps, zgps on public.borehole for each row execute function private.jaga_borehole_terkunci();

revoke all on function private.isi_waktu_kunci(), private.titik_dikunci_at(text, text), private.jaga_titik_terkunci(), private.jaga_borehole_terkunci() from public;

-- Peringatan "titik rencana belum di-marking": titik terkunci tidak ditagih lagi
do $$ declare d text := pg_get_viewdef('public.v_titik_belum_marking'::regclass, true); baru text; begin
  if d !~ 'terkunci' then
    baru := regexp_replace(d, '(FROM rencana_lubang r\s+WHERE )', '\1NOT r.terkunci AND ');
    if baru = d then raise exception 'v_titik_belum_marking tidak dikenali, periksa manual'; end if;
    execute 'create or replace view public.v_titik_belum_marking with (security_invoker = true) as ' || baru;
  end if;
end $$;

commit;
