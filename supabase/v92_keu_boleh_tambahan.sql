-- v92: admin lapangan boleh mengakses Keuangan & Absensi tim untuk proyek utama
--      DAN proyek tambahan (penugasan.proyek_tambahan, SQL v90). Admin tetap semua proyek.
-- Jalankan di Supabase SQL Editor. Aman dijalankan ulang.
create or replace function private.keu_boleh(p_project text)
 returns boolean
 language sql
 stable security definer
 set search_path to ''
as $function$
  select coalesce((
    select a.role = 'admin'
        or (a.role = 'admin_lapangan' and exists (
              select 1 from public.penugasan pn
               where pn.user_id = a.user_id
                 and (p_project = pn.project or p_project = any(coalesce(pn.proyek_tambahan, '{}'::text[])))))
      from public.app_user a where a.user_id = (select auth.uid())), false)
$function$;

-- Cek: harus true untuk TGEP dan DSN bagi Syarah (jalankan setelah fungsi diganti)
-- select pn.project, pn.proyek_tambahan from public.penugasan pn join public.app_user a using (user_id) where a.role = 'admin_lapangan';

-- ROLLBACK (definisi sebelum v92):
-- create or replace function private.keu_boleh(p_project text) returns boolean language sql stable security definer set search_path to '' as $f$
--   select coalesce((select a.role = 'admin' or (a.role = 'admin_lapangan' and p_project = (select project from public.penugasan where user_id = a.user_id))
--                    from public.app_user a where a.user_id = (select auth.uid())), false) $f$;
