-- v88 (12/12/2026): 🔓 Buka TTD oleh penanda tangan sendiri + admin utama.
--   DDR: penanda tangan DDR itu (signer_id / diwakili_oleh), verifier, admin, atau owner (admin utama) boleh membuka TTD.
--   BA : penanda tangan BA itu, admin, atau owner boleh membuka TTD BA FINAL.
--   Membuka TTD selalu mencabut SEMUA TTD dokumen itu (isi bisa berubah → semua pihak tanda tangan ulang),
--   status kembali DRAFT, alasan wajib dan TTD lama tersimpan di log.
-- BELUM TERPASANG saat ditulis (diblok auto-mode). Jalankan di SQL Editor: https://supabase.com/dashboard/project/ytrvezripgkzuwyjvmnb/sql/new
create or replace function public.admin_buka_ttd(p_ddr uuid, p_alasan text)
returns void language plpgsql security definer set search_path to '' as $$
declare a public.app_user;
begin
  select * into a from public.app_user where user_id = (select auth.uid());
  if a.user_id is null then raise exception 'Belum masuk'; end if;
  if not (coalesce(a.role, '') in ('verifier','admin') or coalesce(a.is_owner, false)
          or exists (select 1 from public.ddr_signature s where s.ddr_id = p_ddr and (s.signer_id = a.user_id or s.diwakili_oleh = a.user_id))) then
    raise exception 'Hanya penanda tangan DDR ini, verifier, atau admin yang boleh membuka TTD'; end if;
  if coalesce(length(trim(p_alasan)), 0) < 5 then raise exception 'Alasan wajib diisi (minimal 5 huruf)'; end if;
  perform set_config('tgep.buka_kunci', '1', true);
  insert into private.ddr_buka_ttd(ddr_id, alasan, ttd_lama, oleh)
    select p_ddr, trim(p_alasan), coalesce(jsonb_agg(to_jsonb(s)), '[]'::jsonb), a.user_id from public.ddr_signature s where s.ddr_id = p_ddr;
  delete from public.ddr_signature where ddr_id = p_ddr;
  update public.ddr set status = 'DRAFT' where id = p_ddr;
end $$;

create or replace function public.buka_ttd_ba(p_ba uuid, p_alasan text)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare a public.app_user; lama jsonb;
begin
  select * into a from public.app_user where user_id = (select auth.uid());
  if a.user_id is null then raise exception 'Belum masuk'; end if;
  if not exists (select 1 from public.berita_acara where id = p_ba) then raise exception 'BA tidak ditemukan'; end if;
  if not (coalesce(a.role, '') = 'admin' or coalesce(a.is_owner, false)
          or exists (select 1 from public.ba_signature s where s.ba_id = p_ba and s.signer_id = a.user_id)) then
    raise exception 'Hanya penanda tangan BA ini atau admin yang boleh membuka TTD'; end if;
  if coalesce(length(trim(p_alasan)), 0) < 5 then raise exception 'Alasan wajib diisi (minimal 5 huruf)'; end if;
  perform set_config('tgep.buka_kunci', '1', true);
  select coalesce(jsonb_agg(to_jsonb(s) - 'signature_path'), '[]'::jsonb) into lama from public.ba_signature s where s.ba_id = p_ba;
  insert into public.data_edit_log(tabel, ref, kolom, nilai_lama, nilai_baru, alasan, diubah_oleh, nama, diubah_at)
    values ('berita_acara', p_ba::text, 'ttd', lama::text, 'DRAFT', 'Buka TTD: ' || trim(p_alasan), a.user_id, a.full_name, now());
  delete from public.ba_signature where ba_id = p_ba;
  update public.berita_acara set status = 'DRAFT', updated_at = now() where id = p_ba;
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.buka_ttd_ba(uuid, text) from public, anon;
grant execute on function public.buka_ttd_ba(uuid, text) to authenticated;
