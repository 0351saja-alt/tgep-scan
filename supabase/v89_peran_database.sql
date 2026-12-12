-- v89 (12/12/2026): peran "Database" = hak akses General admin (role 'admin') TANPA menambah/menghapus proyek.
--   Disimpan sebagai app_user.role = 'admin' + batas_proyek = true, sehingga semua RLS/RPC admin yang ada otomatis berlaku.
--   Server menolak INSERT/DELETE tabel project dari akun Database; admin_set_project hanya boleh mengubah proyek yang sudah ada.
--   Hanya Owner yang dapat memberi/mencabut peran Database (jaga_owner — sama seperti General admin).
-- BELUM TERPASANG saat ditulis (perubahan database diblok auto-mode). Jalankan di SQL Editor: https://supabase.com/dashboard/project/ytrvezripgkzuwyjvmnb/sql/new
alter table public.app_user add column if not exists batas_proyek boolean not null default false;

create or replace function private.batas_proyek() returns boolean
language sql stable security definer set search_path to '' as $$
  select coalesce((select batas_proyek and not coalesce(is_owner, false) from public.app_user where user_id = (select auth.uid())), false) $$;

drop policy if exists "project: database tidak tambah" on public.project;
drop policy if exists "project: database tidak hapus" on public.project;
create policy "project: database tidak tambah" on public.project as restrictive for insert to authenticated with check (not (select private.batas_proyek()));
create policy "project: database tidak hapus" on public.project as restrictive for delete to authenticated using (not (select private.batas_proyek()));

create or replace function public.admin_set_project(p_code text, p_nama text, p_rigs text[] default '{}'::text[], p_aktif boolean default true, p_target_lubang integer default null::integer, p_target_meter numeric default null::numeric)
returns jsonb language plpgsql set search_path to '' as $$
declare c text := upper(trim(p_code)); rg text[];
begin
  perform private.cek_admin();
  if coalesce(c,'') = '' then raise exception 'Kode proyek wajib diisi'; end if;
  rg := coalesce((select array_agg(distinct upper(trim(x))) from unnest(p_rigs) x where trim(x) <> ''), '{}');
  if (select private.batas_proyek()) then
    if not exists (select 1 from public.project where code = c) then raise exception 'Akun Database tidak boleh menambah proyek'; end if;
    update public.project set nama = p_nama, rigs = rg, aktif = coalesce(p_aktif, true), target_lubang = p_target_lubang, target_meter = p_target_meter where code = c;
  else
    insert into public.project(code, nama, rigs, aktif, target_lubang, target_meter)
    values (c, p_nama, rg, coalesce(p_aktif, true), p_target_lubang, p_target_meter)
    on conflict (code) do update set nama = excluded.nama, rigs = excluded.rigs, aktif = excluded.aktif,
      target_lubang = excluded.target_lubang, target_meter = excluded.target_meter;
  end if;
  return (select to_jsonb(p) from public.project p where p.code = c);
end $$;

create or replace function private.jaga_owner() returns trigger
language plpgsql security definer set search_path to '' as $$
declare saya uuid := (select auth.uid()); owner boolean;
begin
  if saya is null then return coalesce(new, old); end if;
  owner := private.is_owner();
  if tg_op = 'INSERT' then
    if (new.role = 'admin' or new.is_owner) and not owner then
      raise exception 'Hanya Owner yang dapat menambah General admin / Database' using errcode = '42501'; end if;
    return new;
  elsif tg_op = 'DELETE' then
    if old.is_owner then raise exception 'Akun Owner tidak dapat dihapus' using errcode = '42501'; end if;
    if old.role = 'admin' and not owner then
      raise exception 'Hanya Owner yang dapat menghapus General admin / Database' using errcode = '42501'; end if;
    return old;
  end if;
  if new.is_owner is distinct from old.is_owner then
    if not owner then raise exception 'Hanya Owner yang dapat mengubah status Owner' using errcode = '42501'; end if;
    if old.user_id = saya and not new.is_owner and not exists (select 1 from public.app_user x where x.is_owner and x.user_id <> saya) then
      raise exception 'Owner terakhir tidak dapat melepas status Owner' using errcode = '42501'; end if;
  end if;
  if new.batas_proyek is distinct from old.batas_proyek and not owner then
    raise exception 'Hanya Owner yang dapat mengubah peran Database' using errcode = '42501'; end if;
  if new.is_owner and new.role <> 'admin' then
    raise exception 'Owner harus tetap ber-peran admin' using errcode = '42501'; end if;
  if new.role = 'admin' and old.role is distinct from 'admin' and not owner then
    raise exception 'Hanya Owner yang dapat menjadikan pengguna General admin / Database' using errcode = '42501'; end if;
  if (old.role = 'admin' or old.is_owner) and old.user_id <> saya and not owner
     and (new.role, new.nonaktif_at, new.dihapus_at, new.wajib_ganti_pw, new.email, new.full_name)
         is distinct from (old.role, old.nonaktif_at, old.dihapus_at, old.wajib_ganti_pw, old.email, old.full_name) then
    raise exception 'Hanya Owner yang dapat mengubah, menonaktifkan, menghapus atau me-reset sandi akun General admin / Database' using errcode = '42501'; end if;
  return new;
end $$;

create or replace function public.admin_set_user(p_user uuid, p_role text, p_note text default null::text)
returns jsonb language plpgsql set search_path to 'public' as $$
declare r public.registration_request; pr public.project; v_role text; v_batas boolean;
begin
  if (select private.my_role()) is distinct from 'admin' then raise exception 'Hanya admin'; end if;
  if p_user = (select auth.uid()) and coalesce(p_role,'') not in ('admin','database') then raise exception 'Admin tidak boleh menurunkan/menonaktifkan akunnya sendiri'; end if;
  select * into r from public.registration_request where user_id = p_user;
  if p_role is null then
    if exists (select 1 from public.app_user where user_id = p_user) then
      return private.admin_nonaktif_impl(p_user, coalesce(p_note, 'Dinonaktifkan admin'));
    end if;
    update public.registration_request set status = 'REJECTED', decided_by = (select auth.uid()), decided_at = now(), decision_note = p_note where user_id = p_user;
    return jsonb_build_object('user', p_user, 'status', 'DITOLAK');
  end if;
  if p_role not in ('driller','geologist','verifier','admin','database','client','admin_lapangan') then raise exception 'Peran tidak dikenal'; end if;
  v_role := case when p_role = 'database' then 'admin' else p_role end;
  v_batas := p_role = 'database';
  insert into public.app_user(user_id, full_name, role, email, phone, company, batas_proyek)
  values (p_user, coalesce(r.full_name, 'Pengguna'), v_role, r.email, r.phone, r.company, v_batas)
  on conflict (user_id) do update set role = excluded.role, batas_proyek = excluded.batas_proyek, role_sebelum = null, nonaktif_at = null, nonaktif_by = null, nonaktif_alasan = null;
  perform private.buka_login(p_user);
  update public.registration_request set status = 'APPROVED', decided_by = (select auth.uid()), decided_at = now(), decision_note = p_note where user_id = p_user;
  if r.requested_project is not null and not exists (select 1 from public.penugasan where user_id = p_user) then
    select * into pr from public.project where code = r.requested_project and aktif;
    if found then
      insert into public.penugasan(user_id, project, rigs, updated_at, updated_by)
      values (p_user, pr.code,
              coalesce((select array_agg(x) from unnest(r.requested_rigs) x where cardinality(pr.rigs) = 0 or x = any(pr.rigs)), '{}'),
              now(), auth.uid());
    end if;
  end if;
  return jsonb_build_object('user', p_user, 'status', 'AKTIF', 'role', p_role,
    'penugasan', (select to_jsonb(p) from public.penugasan p where p.user_id = p_user));
end $$;

alter table public.registration_request drop constraint if exists registration_request_requested_role_check;
alter table public.registration_request add constraint registration_request_requested_role_check
  check (requested_role = any (array['driller','geologist','verifier','admin','database','client','admin_lapangan']));

-- pendaftar boleh MEMINTA peran Database (tetap PENDING; hanya Owner yang dapat menyetujui)
create or replace function private.apply_invite() returns trigger
language plpgsql security definer set search_path to '' as $$
declare i private.user_invite; m jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb); rg text[];
begin
  rg := coalesce(
    (select array_agg(upper(trim(x))) from jsonb_array_elements_text(case when jsonb_typeof(m->'rigs') = 'array' then m->'rigs' else '[]'::jsonb end) x where trim(x) <> ''),
    case when nullif(trim(m->>'rig'), '') is not null then array[upper(trim(m->>'rig'))] end,
    '{}');
  select * into i from private.user_invite where lower(email) = lower(new.email);
  if found then
    insert into public.app_user(user_id, full_name, role, email) values (new.id, i.full_name, i.role, new.email) on conflict (user_id) do nothing;
    insert into public.registration_request(user_id, email, full_name, requested_role, status, decided_at, decision_note, requested_project, requested_rigs)
    values (new.id, new.email, i.full_name, i.role, 'APPROVED', now(), 'Diundang admin', nullif(upper(trim(m->>'project')), ''), rg) on conflict (user_id) do nothing;
  else
    insert into public.registration_request(user_id, email, full_name, phone, company, position, requested_role, reason, requested_project, requested_rigs)
    values (new.id, new.email, left(coalesce(nullif(trim(m->>'full_name'),''), new.email), 120), left(m->>'phone', 40), left(m->>'company', 120),
            left(m->>'position', 120),
            case when m->>'requested_role' in ('driller','geologist','verifier','admin','database','client','admin_lapangan') then m->>'requested_role' else 'geologist' end,
            left(m->>'reason', 500), nullif(upper(trim(m->>'project')), ''), rg)
    on conflict (user_id) do nothing;
  end if;
  return new;
end $$;
