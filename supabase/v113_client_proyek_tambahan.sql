-- v113 (17 Des 2026): akun client melihat data PROYEK TAMBAHAN (mis. DSN), bukan hanya proyek utama.
--
-- Masalah: klien NPG (Irfan, Haryo, Lilly) berproyek utama TGEP (rig RIG 1/RIG 2) + proyek tambahan DSN.
-- Fungsi private.client_rigs() / client_bhids() hanya membaca penugasan.project + penugasan.rigs,
-- sehingga rig "DSN RIG 1–4" dan lubang PH01/PH05/PH06/PH07 tidak pernah masuk daftar klien.
-- Akibatnya aktivitas bor, DDR, foto core, arsip formulir, scan, data geologi/assay DSN kosong
-- di akun client walau sudah dirilis (client_release terisi otomatis).
--
-- Perbaikan: rig & lubang klien = proyek utama (perilaku lama, termasuk pembatasan pn.rigs)
--            + SEMUA rig/lubang dari setiap proyek di penugasan.proyek_tambahan.
-- Klien tanpa proyek tambahan: hasil sama persis seperti sebelumnya.
-- Tidak mengubah tabel atau data; hanya CREATE OR REPLACE 5 fungsi (tanda tangan sama),
-- ditambah private.isi_project(): baris tanpa penugasan pengguna mengambil proyek dari nama rig.

begin;

-- rig klien: proyek utama (pn.rigs bila diisi, selain itu semua rig proyek) + semua rig proyek tambahan
create or replace function private.client_rigs()
 returns text[] language sql stable security definer set search_path to ''
as $function$
  select coalesce(array_agg(distinct x), '{}') from (
    select unnest(case when cardinality(pn.rigs) > 0 then pn.rigs else p.rigs end) x
    from public.penugasan pn join public.project p on p.code = pn.project
    where pn.user_id = (select auth.uid())
    union
    select unnest(p.rigs)
    from public.penugasan pn join public.project p on p.code = any(coalesce(pn.proyek_tambahan, '{}'::text[]))
    where pn.user_id = (select auth.uid())) s
  where x is not null
$function$;

-- lubang klien: lewat rig (utama + tambahan) dan lewat kolom project untuk proyek tambahan
create or replace function private.client_bhids()
 returns setof text language sql stable security definer set search_path to ''
as $function$
  with pn as (select project, rig, coalesce(proyek_tambahan, '{}'::text[]) tambahan, private.client_rigs() rigs
              from public.penugasan where user_id = (select auth.uid()))
  select distinct b from (
    select e.bhid b from public.drill_event e, pn where e.rig = any(pn.rigs)
    union select d.bhid from public.ddr d, pn where d.rig = any(pn.rigs)
    union select e.bhid from public.drill_event e, pn where pn.project is not null and pn.rig is null and e.project = pn.project
    union select c.bhid from public.core_photo c, pn where pn.project is not null and pn.rig is null and c.project = pn.project
    union select e.bhid from public.drill_event e, pn where e.project = any(pn.tambahan)
    union select d.bhid from public.ddr d, pn where d.project = any(pn.tambahan)
    union select c.bhid from public.core_photo c, pn where c.project = any(pn.tambahan)
  ) x where b is not null
$function$;

-- versi per pengguna (dipakai admin / pratinjau akses klien)
create or replace function private.client_bhids_untuk(p_user uuid)
 returns setof text language sql stable security definer set search_path to ''
as $function$
  with pn as (select pn.project, pn.rig, coalesce(pn.proyek_tambahan, '{}'::text[]) tambahan,
                coalesce((select array_agg(distinct x) from (
                    select unnest(case when cardinality(pn.rigs) > 0 then pn.rigs else p.rigs end) x from public.project p where p.code = pn.project
                    union select unnest(p.rigs) from public.project p where p.code = any(coalesce(pn.proyek_tambahan, '{}'::text[]))) r
                  where x is not null), '{}') rigs
              from public.penugasan pn where pn.user_id = p_user)
  select distinct b from (
    select e.bhid b from public.drill_event e, pn where e.rig = any(pn.rigs)
    union select d.bhid from public.ddr d, pn where d.rig = any(pn.rigs)
    union select e.bhid from public.drill_event e, pn where pn.project is not null and pn.rig is null and e.project = pn.project
    union select c.bhid from public.core_photo c, pn where pn.project is not null and pn.rig is null and c.project = pn.project
    union select e.bhid from public.drill_event e, pn where e.project = any(pn.tambahan)
    union select d.bhid from public.ddr d, pn where d.project = any(pn.tambahan)
    union select c.bhid from public.core_photo c, pn where c.project = any(pn.tambahan)
  ) x where b is not null $function$;

-- kiriman preparasi: proyek utama ATAU proyek tambahan
create or replace function private.client_boleh_kirim(p_project text)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select (select private.my_role()) = 'client' and exists (
    select 1 from public.penugasan pn where pn.user_id = (select auth.uid())
      and (pn.project is null or p_project is null or pn.project = p_project
           or p_project = any(coalesce(pn.proyek_tambahan, '{}'::text[]))))
$function$;

-- (ddr_proyek_client memakai client_rigs()/client_bhids() → otomatis ikut proyek tambahan)

-- Kolom project baris baru: bila pengguna tidak punya penugasan (mis. admin), ambil dari proyek pemilik rig.
-- 17 Des: 3 aktivitas DSN RIG 1/RIG 4 dari admin tanpa penugasan tersimpan project NULL → tampil di TGEP, hilang dari DSN.
-- Dipakai trigger isi_project di drill_event, ddr, core_photo, form_photo, scan_job, p2h_check, berita_acara.
create or replace function private.isi_project()
 returns trigger language plpgsql security definer set search_path to ''
as $function$
declare v_rig text;
begin
  if new.project is null then new.project := (select project from public.penugasan where user_id = auth.uid()); end if;
  if new.project is null then
    v_rig := nullif(trim(to_jsonb(new) ->> 'rig'), '');
    if v_rig is not null then
      new.project := (select p.code from public.project p where upper(v_rig) = any(array(select upper(x) from unnest(p.rigs) x)) order by p.code limit 1);
    end if;
  end if;
  return new;
end $function$;

commit;

-- Cek setelah dijalankan (harus memuat PH01, PH05, PH06, PH07 untuk klien NPG):
-- select u.full_name, array(select private.client_bhids_untuk(u.user_id) order by 1) lubang
--   from public.app_user u where u.role = 'client';

-- ROLLBACK (kembali ke definisi sebelum v113):
-- create or replace function private.client_rigs() returns text[] language sql stable security definer set search_path to '' as $f$
--   select coalesce(array_agg(distinct x), '{}') from (select unnest(case when cardinality(pn.rigs) > 0 then pn.rigs else p.rigs end) x
--   from public.penugasan pn join public.project p on p.code = pn.project where pn.user_id = (select auth.uid())) s $f$;
-- create or replace function private.client_bhids() returns setof text language sql stable security definer set search_path to '' as $f$
--   with pn as (select project, rig, private.client_rigs() rigs from public.penugasan where user_id = (select auth.uid()))
--   select distinct b from (select e.bhid b from public.drill_event e, pn where e.rig = any(pn.rigs)
--     union select d.bhid from public.ddr d, pn where d.rig = any(pn.rigs)
--     union select e.bhid from public.drill_event e, pn where pn.project is not null and pn.rig is null and e.project = pn.project
--     union select c.bhid from public.core_photo c, pn where pn.project is not null and pn.rig is null and c.project = pn.project) x where b is not null $f$;
-- create or replace function private.client_boleh_kirim(p_project text) returns boolean language sql stable security definer set search_path to '' as $f$
--   select (select private.my_role()) = 'client' and exists (select 1 from public.penugasan pn where pn.user_id = (select auth.uid())
--     and (pn.project is null or p_project is null or pn.project = p_project)) $f$;
-- (client_bhids_untuk lama: sama dengan client_bhids lama tetapi p_user menggantikan auth.uid())
