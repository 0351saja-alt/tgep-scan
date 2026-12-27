-- v122 (27 Des 2026): koordinat DDR bersumber "RENCANA" tidak lagi menimpa koordinat lapangan / drill log.
-- Masalah: tombol titik rencana di DDR menulis ulang borehole walau lubang sudah punya koordinat GPS genggam, marking,
--   Form Logging atau yang diketik; titik di Peta kembali ke rencana.
-- Perbaikan: DDR bersumber RENCANA hanya mengisi lubang yang koordinatnya kosong atau masih bersumber RENCANA.
--   DDR-nya sendiri tetap tersimpan lengkap. Kembali ke rencana dengan sengaja: formulir Koordinat lubang.
-- Rollback: hapus baris bertanda v122 dari private.terapkan_koordinat_ddr.
do $$
declare
  d text := replace(pg_get_functiondef('private.terapkan_koordinat_ddr(text,numeric,numeric,numeric,text,text,date,text)'::regprocedure), E'\r', '');
  pola text := E'select * into b from public.borehole where bhid = bh for update;\n';
begin
  if position('v122' in d) > 0 then return; end if;
  if (length(d) - length(replace(d, pola, ''))) / length(pola) <> 1 then raise exception 'Pola fungsi tidak ditemukan tepat satu kali.'; end if;
  execute replace(d, pola, pola || $f$  -- v122: titik rencana tidak menimpa koordinat lapangan / drill log
  if upper(trim(coalesce(p_sumber, ''))) = 'RENCANA' and b.xgps is not null and b.ygps is not null and coalesce(b.koordinat_sumber, '') <> 'RENCANA' then return; end if;
$f$);
end $$;
