-- v90 (12/12/2026): General admin mengatur peran + proyek tiap pengguna; pengguna boleh punya PROYEK TAMBAHAN.
--   penugasan.project            = proyek utama (rig & kewajiban harian mengikuti proyek ini)
--   penugasan.proyek_tambahan    = proyek lain yang boleh dibuka (dipilih di kepala aplikasi)
--   Data lapangan yang dikirim tanpa kolom project tetap masuk proyek utama; bila aplikasi mengirim project
--   yang termasuk proyek tambahan, server menerimanya (kunci_penugasan).
-- BELUM TERPASANG saat ditulis. Jalankan di SQL Editor: https://supabase.com/dashboard/project/ytrvezripgkzuwyjvmnb/sql/new
alter table public.penugasan add column if not exists proyek_tambahan text[] not null default '{}';

create or replace function public.admin_set_akses_proyek(p_user uuid, p_project text, p_tambahan text[] default '{}'::text[])
returns jsonb language plpgsql set search_path to '' as $$
declare pr public.project; tb text[]; lama public.penugasan;
begin
  perform private.cek_admin();
  if not exists (select 1 from public.app_user where user_id = p_user) then
    raise exception 'Pengguna belum disetujui (aktifkan dulu)'; end if;
  if nullif(trim(p_project), '') is null then
    delete from public.penugasan where user_id = p_user;
    return jsonb_build_object('user', p_user, 'penugasan', null);
  end if;
  select * into pr from public.project where code = upper(trim(p_project)) and aktif;
  if not found then raise exception 'Proyek % tidak dikenal atau tidak aktif', p_project; end if;
  tb := coalesce((select array_agg(distinct p.code order by p.code) from unnest(coalesce(p_tambahan, '{}')) x
                  join public.project p on p.code = upper(trim(x)) and p.aktif where p.code <> pr.code), '{}');
  select * into lama from public.penugasan where user_id = p_user;
  insert into public.penugasan(user_id, project, rigs, proyek_tambahan, updated_at, updated_by)
  values (p_user, pr.code, '{}', tb, now(), auth.uid())
  on conflict (user_id) do update set project = excluded.project,
    rigs = case when public.penugasan.project = excluded.project then public.penugasan.rigs else '{}' end,
    proyek_tambahan = excluded.proyek_tambahan, updated_at = now(), updated_by = auth.uid();
  return (select to_jsonb(p) from public.penugasan p where p.user_id = p_user);
end $$;
revoke all on function public.admin_set_akses_proyek(uuid, text, text[]) from public, anon;
grant execute on function public.admin_set_akses_proyek(uuid, text, text[]) to authenticated;

create or replace function private.kunci_penugasan() returns trigger
language plpgsql security definer set search_path to '' as $$
declare ro text; a public.app_user; pn public.penugasan; boleh text[]; v_rig text; j jsonb; pj text;
begin
  select * into a from public.app_user where user_id = auth.uid();
  ro := a.role;
  if ro is null or ro in ('admin','verifier') then return new; end if;
  if tg_op = 'UPDATE' then
    new.project := old.project;
    if to_jsonb(old) ? 'rig' and (to_jsonb(new)->>'rig') is distinct from (to_jsonb(old)->>'rig') then
      select * into pn from public.penugasan where user_id = auth.uid();
      boleh := case when cardinality(coalesce(pn.rigs, '{}')) > 0 then pn.rigs else (select rigs from public.project where code = pn.project) end;
      if ro = 'driller' or pn.user_id is null or (cardinality(coalesce(boleh, '{}')) > 0 and not (upper(trim(to_jsonb(new)->>'rig')) = any(boleh))) then
        new := jsonb_populate_record(new, jsonb_build_object('rig', to_jsonb(old)->'rig'));
      end if;
    end if;
    return new;
  end if;
  select * into pn from public.penugasan where user_id = auth.uid();
  if not found then raise exception 'Belum ada penugasan proyek/rig dari admin'; end if;
  -- v90: project yang dikirim boleh salah satu proyek tambahan; selain itu dipaksa ke proyek utama
  pj := case when new.project is not null and new.project = any(coalesce(pn.proyek_tambahan, '{}')) then new.project else pn.project end;
  new.project := pj;
  j := to_jsonb(new);
  if j ? 'rig' then
    boleh := case when pj = pn.project and cardinality(pn.rigs) > 0 then pn.rigs else (select rigs from public.project where code = pj) end;
    v_rig := nullif(upper(trim(j->>'rig')), '');
    if v_rig is null and cardinality(boleh) = 1 then v_rig := boleh[1]; end if;
    if v_rig is not null and cardinality(boleh) > 0 and not (v_rig = any(boleh)) then
      raise exception 'Rig % bukan rig tugas Anda (%)', v_rig, array_to_string(boleh, ', ');
    end if;
    new := jsonb_populate_record(new, jsonb_build_object('rig', v_rig));
  end if;
  if tg_table_name = 'ddr' and ro = 'driller' then
    new.driller_name := a.full_name;
    new.contractor := coalesce(nullif(trim(new.contractor), ''), a.company);
  end if;
  return new;
end $$;
