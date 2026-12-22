-- v119 (22 Des 2026): sampel PEMETAAN — jawaban "ada sampel / tidak ada" di stasiun + daftar/form pengiriman sampel pemetaan.
--  1) mapping_stasiun.sampel_ada: true = ada sampel (kode wajib), false = tidak ada, NULL = belum dikonfirmasi (stasiun lama, tidak diubah).
--  2) kirim_preparasi.jenis BOR/PEMETAAN; item pemetaan menunjuk stasiun (stasiun_id) + kode_sampel, bukan tabel sample (conto bor).
--  3) view v_kirim_preparasi & RPC kirim_sample_isi ikut menampilkan item pemetaan; kolom & urutannya tetap.
--  4) v_dokumen_perlu: kolom baru tidak dihitung ke versi dokumen, supaya PDF kiriman lama tidak dibuat ulang di Drive.
--  5) RPC simpan_kirim_sampel_pemetaan.
-- Tidak ada baris data yang diubah. Aman dijalankan ulang.

begin;
set local search_path = public;
set local lock_timeout = '10s';

-- 1) stasiun
alter table public.mapping_stasiun add column if not exists sampel_ada boolean;
comment on column public.mapping_stasiun.sampel_ada is 'true = ada sampel (sampel_kode wajib), false = tidak ada, NULL = belum dikonfirmasi';
alter table public.mapping_stasiun drop constraint if exists mapping_stasiun_sampel_ada_check;
alter table public.mapping_stasiun add constraint mapping_stasiun_sampel_ada_check check (sampel_ada is not true or nullif(btrim(sampel_kode), '') is not null);

-- 2) form pengiriman
alter table public.kirim_preparasi add column if not exists jenis text not null default 'BOR';
alter table public.kirim_preparasi drop constraint if exists kirim_preparasi_jenis_check;
alter table public.kirim_preparasi add constraint kirim_preparasi_jenis_check check (jenis in ('BOR', 'PEMETAAN'));

alter table public.kirim_preparasi_item alter column sample_no drop not null;
alter table public.kirim_preparasi_item add column if not exists stasiun_id uuid references public.mapping_stasiun(id);
alter table public.kirim_preparasi_item add column if not exists kode_sampel text;
alter table public.kirim_preparasi_item add column if not exists stasiun text;
alter table public.kirim_preparasi_item add column if not exists litologi text;
-- satu item = conto bor ATAU sampel pemetaan, tidak keduanya
alter table public.kirim_preparasi_item drop constraint if exists kirim_preparasi_item_asal_check;
alter table public.kirim_preparasi_item add constraint kirim_preparasi_item_asal_check
  check ((sample_no is not null and stasiun_id is null and kode_sampel is null) or (sample_no is null and stasiun_id is not null and kode_sampel is not null));
create unique index if not exists kirim_preparasi_item_stasiun_kode_key on public.kirim_preparasi_item (stasiun_id, kode_sampel) where stasiun_id is not null;

-- 3) view & RPC isi form (bhid = kode stasiun, sample_no = kode sampel, geozone_id = litologi untuk item pemetaan)
create or replace view public.v_kirim_preparasi with (security_invoker = on) as
 select k.no_kirim, k.tanggal, k.tujuan, k.status, k.pengirim, k.penerima, k.jumlah_karung, k.no_segel, i.urut,
    coalesce(s.bhid, i.stasiun) as bhid,
    coalesce(i.sample_no, i.kode_sampel) as sample_no,
    s.seq::text || coalesce(s.geozone_id, ''::text) as sample_id,
    s.depth_from, s.depth_to,
    coalesce(s.geozone_id, i.litologi) as geozone_id,
    s.core_length, i.no_kantong, i.berat_kg, i.catatan, k.catatan as catatan_kirim, k.project, k.created_at, k.id as kirim_id
   from public.kirim_preparasi k
     join public.kirim_preparasi_item i on i.kirim_id = k.id
     left join public.sample s on s.sample_no = i.sample_no;

create or replace function public.kirim_sample_isi(p_kirim uuid)
 returns table(urut integer, bhid text, sample_no text, sample_id text, depth_from numeric, depth_to numeric, geozone_id text, core_length numeric, no_kantong text, berat_kg numeric, catatan text)
 language plpgsql stable security definer set search_path to ''
as $function$
declare k public.kirim_preparasi;
begin
  select * into k from public.kirim_preparasi where id = p_kirim;
  if not found then return; end if;
  if not ((select private.is_staff()) or (select private.client_boleh_kirim(k.project))) then raise exception 'Tidak berhak'; end if;
  return query select i.urut::int, coalesce(s.bhid, i.stasiun), coalesce(i.sample_no, i.kode_sampel), (s.seq::text || coalesce(s.geozone_id, '')), s.depth_from::numeric, s.depth_to::numeric,
      coalesce(s.geozone_id, i.litologi), s.core_length::numeric, i.no_kantong, i.berat_kg::numeric, i.catatan
    from public.kirim_preparasi_item i left join public.sample s on s.sample_no = i.sample_no where i.kirim_id = p_kirim order by i.urut;
end $function$;

-- 4) versi dokumen: abaikan kolom baru
create or replace view public.v_dokumen_perlu as
 select jenis, ref_id, versi, rig, tanggal, bhid, project, waktu
   from ( select 'DDR'::text as jenis, d.id as ref_id,
            "left"(md5(((to_jsonb(d.*) - 'client_uuid'::text) - 'ganti_id'::text)::text || coalesce(( select string_agg(concat_ws(';'::text, s.slot, s.signed_at, s.signature_path, s.signer_name), '|'::text order by s.slot)
                   from public.ddr_signature s where s.ddr_id = d.id), ''::text)), 12) as versi,
            d.rig, d.report_date as tanggal, d.bhid, d.project, coalesce(d.captured_at, d.created_at) as waktu
           from public.ddr d where d.status = 'SIGNED'::text
        union all
         select 'KIRIM SAMPLE'::text, k.id,
            "left"(md5((to_jsonb(k.*) - 'jenis'::text)::text || coalesce(( select string_agg((to_jsonb(i.*) - array['id', 'stasiun_id', 'kode_sampel', 'stasiun', 'litologi'])::text, '|'::text order by i.urut, i.sample_no)
                   from public.kirim_preparasi_item i where i.kirim_id = k.id), ''::text)), 12),
            null::text, k.tanggal, null::text, k.project, k.created_at
           from public.kirim_preparasi k where k.status = any (array['DIKIRIM'::text, 'DITERIMA'::text])) x
  where not (exists ( select 1 from public.dokumen_final f where f.jenis = x.jenis and f.ref_id = x.ref_id and f.versi = x.versi));

-- 5) simpan form pengiriman sampel pemetaan (hak akses mengikuti RLS kirim_preparasi & mapping_stasiun pemanggil)
create or replace function public.simpan_kirim_sampel_pemetaan(p jsonb)
 returns jsonb language plpgsql set search_path to ''
as $function$
declare v_id uuid; v_no text; v_tgl date; v_pj text := nullif(btrim(p->>'project'), ''); v_salah text; n int; n_item int := jsonb_array_length(coalesce(p->'items', '[]'::jsonb));
begin
  if not (select private.is_staff()) then raise exception 'Hanya geologist/verifier/admin'; end if;
  if v_pj is null then raise exception 'Proyek kosong'; end if;
  if n_item = 0 then raise exception 'Pilih minimal satu sampel'; end if;
  -- setiap sampel harus benar-benar tercatat di stasiunnya, di proyek ini
  select string_agg(coalesce(x->>'kode_sampel', '?'), ', ') into v_salah from jsonb_array_elements(p->'items') x
   where not exists (select 1 from public.mapping_stasiun m where m.id = (x->>'stasiun_id')::uuid and m.project = v_pj
      and upper(btrim(x->>'kode_sampel')) = any (regexp_split_to_array(upper(btrim(m.sampel_kode)), '\s*[,;]\s*')));
  if v_salah is not null then raise exception 'Sampel tidak tercatat di stasiunnya: %. Muat ulang daftar.', v_salah; end if;
  v_tgl := coalesce(nullif(p->>'tanggal', '')::date, (now() at time zone public.zona_proyek())::date);
  v_no := private.no_kirim_sample('MAP-' || v_pj, v_tgl);
  insert into public.kirim_preparasi(no_kirim, tanggal, tujuan, pengirim, penerima, jumlah_karung, no_segel, catatan, status, project, jenis)
  values (v_no, v_tgl, coalesce(nullif(btrim(p->>'tujuan'), ''), 'PT NUSA PRIMA GEMILANG'), nullif(btrim(p->>'pengirim'), ''), nullif(btrim(p->>'penerima'), ''),
    nullif(btrim(p->>'jumlah_karung'), '')::int, nullif(btrim(p->>'no_segel'), ''), coalesce(nullif(btrim(p->>'catatan'), ''), 'Sampel pemetaan ' || v_pj), 'DRAFT', v_pj, 'PEMETAAN')
  returning id into v_id;
  insert into public.kirim_preparasi_item(kirim_id, urut, stasiun_id, kode_sampel, stasiun, litologi, no_kantong, berat_kg, catatan)
  select v_id, x.ord, m.id, upper(btrim(x.v->>'kode_sampel')), m.kode, m.litologi, nullif(btrim(x.v->>'no_kantong'), ''), nullif(replace(btrim(x.v->>'berat_kg'), ',', '.'), '')::numeric, nullif(btrim(x.v->>'catatan'), '')
    from jsonb_array_elements(p->'items') with ordinality x(v, ord) join public.mapping_stasiun m on m.id = (x.v->>'stasiun_id')::uuid;
  get diagnostics n = row_count;
  if n <> n_item then raise exception 'Sebagian sampel gagal disimpan. Muat ulang daftar.'; end if;
  return jsonb_build_object('id', v_id, 'no_kirim', v_no, 'jumlah', n);
exception when unique_violation then
  raise exception 'Ada sampel yang sudah masuk form pengiriman lain (atau no. kirim sudah dipakai). Muat ulang daftar.';
end $function$;
revoke all on function public.simpan_kirim_sampel_pemetaan(jsonb) from public, anon;
grant execute on function public.simpan_kirim_sampel_pemetaan(jsonb) to authenticated, service_role;

notify pgrst, 'reload schema';
commit;
