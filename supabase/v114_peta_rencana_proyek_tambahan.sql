-- v114 (17 Des 2026): titik bor peta & rencana lubang (Twin/Infill) terbaca di PROYEK TAMBAHAN.
--
-- Masalah: tampilan 🎯 Twin / Infill DSN hanya muncul di akun Owner.
--  * private.peta_lubang_impl() (RPC peta_lubang = titik bor di Peta) hanya memberi proyek UTAMA pengguna.
--    Syarah (admin, utama TGEP + tambahan DSN) dan klien NPG mendapat 0 titik DSN.
--  * Policy "rencana: baca" di rencana_lubang juga hanya proyek utama → klien tidak bisa membaca tujuan
--    (Twin/Infill/Block Test) titik DSN, jadi tombol 🎯 tidak muncul.
-- Owner tidak punya penugasan (my_project() NULL) sehingga selalu melihat semua.
--
-- Perbaikan: proyek utama ATAU salah satu proyek tambahan. Pengguna tanpa penugasan: tetap semua (perilaku lama).

begin;

create or replace function private.boleh_proyek_saya(p_project text)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select coalesce((select pn.project is null or p_project = pn.project or p_project = any(coalesce(pn.proyek_tambahan, '{}'::text[]))
                   from public.penugasan pn where pn.user_id = (select auth.uid())), true)
$function$;
revoke all on function private.boleh_proyek_saya(text) from public;
grant execute on function private.boleh_proyek_saya(text) to authenticated;

create or replace function private.peta_lubang_impl()
 returns setof public.v_peta_lubang language sql stable security definer set search_path to ''
as $function$
  select v.* from public.v_peta_lubang v
  where (select private.my_role()) is not null
    and private.boleh_proyek_saya(v.project) $function$;

drop policy if exists "rencana: baca" on public.rencana_lubang;
create policy "rencana: baca" on public.rencana_lubang for select to authenticated
  using ((select private.my_role()) is not null and (select private.boleh_proyek_saya(project)));

commit;

-- Cek: di aplikasi akun klien NPG / Syarah pilih proyek DSN → Peta → 🎯 Twin / Infill.

-- ROLLBACK:
-- create or replace function private.peta_lubang_impl() returns setof public.v_peta_lubang language sql stable security definer set search_path to '' as $f$
--   select v.* from public.v_peta_lubang v where (select private.my_role()) is not null
--     and ((select private.my_project()) is null or v.project = (select private.my_project())) $f$;
-- drop policy if exists "rencana: baca" on public.rencana_lubang;
-- create policy "rencana: baca" on public.rencana_lubang for select to authenticated using (((select private.my_role()) is not null)
--   and (((select private.my_project()) is null) or (project = (select private.my_project()))));
-- drop function if exists private.boleh_proyek_saya(text);
