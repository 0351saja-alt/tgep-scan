-- v91 (12/12/2026): RLS per proyek — pengguna non-admin hanya bisa MEMBACA baris proyek yang ditugaskan kepadanya
--   (penugasan.project + penugasan.proyek_tambahan). Admin (termasuk peran Database) dan verifier tetap melihat semua proyek.
--   Baris lama dengan project NULL dianggap milik proyek induk (proyek pertama, saat ini TGEP).
--   Caranya: policy RESTRICTIVE untuk SELECT (to authenticated) ditambahkan di atas policy yang sudah ada,
--   jadi aturan lama (client hanya data rilis, dll.) tetap berlaku; yang baru hanya MEMPERSEMPIT ke proyek.
--   Role tgep_baca (software kantor) dan fungsi SECURITY DEFINER tidak terpengaruh.
-- TINJAU DULU sebelum dijalankan. Jalankan di SQL Editor: https://supabase.com/dashboard/project/ytrvezripgkzuwyjvmnb/sql/new
-- Batal (rollback): bagian paling bawah file ini.

create or replace function private.proyek_induk() returns text
language sql stable security definer set search_path to '' as $$
  select code from public.project order by created_at limit 1 $$;

create or replace function private.my_projects() returns text[]
language sql stable security definer set search_path to '' as $$
  select coalesce((select array[p.project] || coalesce(p.proyek_tambahan, '{}') from public.penugasan p where p.user_id = (select auth.uid())), '{}') $$;

-- true bila pengguna boleh membaca baris proyek p
create or replace function private.boleh_proyek(p text) returns boolean
language sql stable security definer set search_path to '' as $$
  select coalesce((select private.my_role()) in ('admin', 'verifier'), false)
      or coalesce(p, (select private.proyek_induk())) = any((select private.my_projects())) $$;

do $$
declare t text;
begin
  foreach t in array array['berita_acara','core_photo','ddr','dokumen_final','drill_event','form_photo','kirim_preparasi',
                           'marking','p2h_check','personil','peta_layer','rencana_lubang','scan_job','wilayah'] loop
    if exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = t and column_name = 'project') then
      execute format('drop policy if exists "v91 proyek: batasi baca" on public.%I', t);
      execute format('create policy "v91 proyek: batasi baca" on public.%I as restrictive for select to authenticated using ((select private.boleh_proyek(project)))', t);
    end if;
  end loop;
end $$;

-- rencana_lubang: policy lama hanya mengenal proyek utama → ikut proyek tambahan
drop policy if exists "rencana: baca" on public.rencana_lubang;
create policy "rencana: baca" on public.rencana_lubang for select to authenticated using ((select private.my_role()) is not null);

-- client: Hole ID proyek ikut proyek tambahan (dulu hanya proyek utama)
create or replace function private.client_bhids() returns setof text
language sql stable security definer set search_path to '' as $$
  with pn as (select project, rig, private.client_rigs() rigs, private.my_projects() pjs from public.penugasan where user_id = (select auth.uid()))
  select distinct b from (
    select e.bhid b from public.drill_event e, pn where e.rig = any(pn.rigs)
    union select d.bhid from public.ddr d, pn where d.rig = any(pn.rigs)
    union select e.bhid from public.drill_event e, pn where pn.project is not null and pn.rig is null and e.project = any(pn.pjs)
    union select c.bhid from public.core_photo c, pn where pn.project is not null and pn.rig is null and c.project = any(pn.pjs)
  ) x where b is not null $$;

-- ===================== ROLLBACK (jalankan bila ada masalah) =====================
-- do $$ declare t text; begin
--   foreach t in array array['berita_acara','core_photo','ddr','dokumen_final','drill_event','form_photo','kirim_preparasi',
--                            'marking','p2h_check','personil','peta_layer','rencana_lubang','scan_job','wilayah'] loop
--     execute format('drop policy if exists "v91 proyek: batasi baca" on public.%I', t); end loop; end $$;
-- drop policy if exists "rencana: baca" on public.rencana_lubang;
-- create policy "rencana: baca" on public.rencana_lubang for select to authenticated
--   using (((select private.my_role()) is not null) and (((select private.my_project()) is null) or (project = (select private.my_project()))));
-- create or replace function private.client_bhids() returns setof text language sql stable security definer set search_path to '' as $$
--   with pn as (select project, rig, private.client_rigs() rigs from public.penugasan where user_id = (select auth.uid()))
--   select distinct b from (
--     select e.bhid b from public.drill_event e, pn where e.rig = any(pn.rigs)
--     union select d.bhid from public.ddr d, pn where d.rig = any(pn.rigs)
--     union select e.bhid from public.drill_event e, pn where pn.project is not null and pn.rig is null and e.project = pn.project
--     union select c.bhid from public.core_photo c, pn where pn.project is not null and pn.rig is null and c.project = pn.project
--   ) x where b is not null $$;
