// baca-ktp: membaca SATU foto KTP / identitas lain (SIM, KK, paspor) atau buku tabungan / kartu rekening untuk mengisi
// Data karyawan (HR). Hanya admin & admin_lapangan. Hasil = usulan; admin memeriksa sebelum menyimpan.
// Privasi: isi dokumen TIDAK ditulis ke log. Gambar tidak disimpan oleh fungsi ini (foto disimpan aplikasi di bucket privat "karyawan").
// Kunci & model sama dengan baca-nota (x-terra-baca-nota / NOTA_ANTHROPIC_API_KEY / ANTHROPIC_API_KEY, NOTA_MODEL).
import { createClient } from "npm:@supabase/supabase-js@2.119.0";

const SERVICE = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}")["default"];
const admin = createClient(Deno.env.get("SUPABASE_URL")!, SERVICE, { auth: { persistSession: false } });
const bersih = (v?: string) => (v ?? "").trim().replace(/^["']|["']$/g, "").trim();
const KEYS = ([["x-terra-baca-nota", bersih(Deno.env.get("x-terra-baca-nota") ?? Deno.env.get("X_TERRA_BACA_NOTA"))], ["NOTA_ANTHROPIC_API_KEY", bersih(Deno.env.get("NOTA_ANTHROPIC_API_KEY"))], ["ANTHROPIC_API_KEY", bersih(Deno.env.get("ANTHROPIC_API_KEY"))]] as [string, string][])
  .filter(([, v], i, a) => v && a.findIndex(([, w]) => w === v) === i);
const MODEL = Deno.env.get("KTP_MODEL") ?? Deno.env.get("NOTA_MODEL") ?? Deno.env.get("SCAN_MODEL_A") ?? "claude-sonnet-5-5";
const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const json = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...cors, "Content-Type": "application/json" } });

const TOOL = { name: "isi_data_karyawan", description: "WAJIB dipanggil tepat satu kali untuk mengirim hasil pembacaan dokumen identitas", input_schema: { type: "object", properties: {
  jenis_dokumen: { type: "string", enum: ["KTP", "SIM", "KK", "PASPOR", "BUKU_TABUNGAN", "LAINNYA"], description: "BUKU_TABUNGAN juga untuk kartu ATM/kartu rekening/screenshot rekening" },
  nik: { type: "string", description: "NIK 16 angka tanpa spasi (KTP/KK). Kosong bila tidak ada" },
  nama: { type: "string", description: "Nama lengkap pemilik identitas, huruf seperti tertulis" },
  tempat_lahir: { type: "string" },
  tanggal_lahir: { type: "string", description: "YYYY-MM-DD" },
  alamat: { type: "string", description: "Alamat lengkap dalam satu baris: jalan/dusun, RT/RW, kel/desa, kecamatan, kab/kota, provinsi bila tertulis" },
  bank_nama: { type: "string", description: "Nama bank (buku tabungan/kartu rekening saja)" },
  bank_norek: { type: "string", description: "Nomor rekening, angka saja" },
  bank_pemilik: { type: "string", description: "Nama pemilik rekening" },
  keyakinan: { type: "object", properties: { nik: { type: "string", enum: ["tinggi", "sedang", "rendah"] }, nama: { type: "string", enum: ["tinggi", "sedang", "rendah"] }, tanggal_lahir: { type: "string", enum: ["tinggi", "sedang", "rendah"] }, bank_norek: { type: "string", enum: ["tinggi", "sedang", "rendah"] } } },
  catatan: { type: "string", description: "Hal yang perlu dicek manusia: buram, terpotong, silau, bukan dokumen identitas, dsb." },
}, required: ["jenis_dokumen", "nama"] } };

const PROMPT = `Anda membaca SATU foto dokumen identitas karyawan lapangan di Indonesia (KTP, SIM, KK, paspor) atau buku tabungan / kartu rekening, untuk data HR perusahaan.
Salin persis yang tertulis; JANGAN menebak huruf/angka yang tidak terbaca — kosongkan dan beri keyakinan "rendah", jelaskan di catatan.
KTP: NIK 16 angka; "Tempat/Tgl Lahir" dipisah menjadi tempat_lahir dan tanggal_lahir (format Indonesia hari-bulan-tahun → YYYY-MM-DD); alamat digabung dengan RT/RW, Kel/Desa, Kecamatan, dan kab/kota-provinsi di kepala KTP.
Buku tabungan / kartu rekening: isi bank_nama, bank_norek (angka saja), bank_pemilik; nama = nama pemilik.
Bila KK berisi banyak orang, ambil kepala keluarga dan tulis di catatan bahwa perlu dipilih orangnya.
KIRIM HASIL HANYA dengan memanggil alat isi_data_karyawan tepat satu kali.`;

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const token = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    const { data: u } = await admin.auth.getUser(token);
    if (!u?.user) return json({ error: "Tidak terautentikasi" }, 401);
    const { data: me } = await admin.from("app_user").select("role").eq("user_id", u.user.id).maybeSingle();
    if (!me || !["admin", "admin_lapangan"].includes(me.role)) return json({ error: "Hanya admin lapangan / admin" }, 403);
    if (!KEYS.length) return json({ error: "Pembaca KTP belum aktif: kunci AI belum diisi di Supabase → Edge Functions → Secrets. Isi data manual.", kode: "KUNCI_KOSONG" }, 500);
    const b = await req.json();
    const img = String(b?.image_b64 ?? ""), mime = b?.mime === "image/png" ? "image/png" : "image/jpeg";
    if (img.length < 1000) return json({ error: "Gambar kosong" }, 400);
    if (img.length > 6_500_000) return json({ error: "Gambar terlalu besar" }, 413);
    const body = JSON.stringify({ model: MODEL, max_tokens: 2000, tools: [TOOL], tool_choice: { type: "auto" },
      messages: [{ role: "user", content: [{ type: "image", source: { type: "base64", media_type: mime, data: img } }, { type: "text", text: PROMPT }] }] });
    let r: Response | null = null;
    for (const [nama, kunci] of KEYS) {
      r = await fetch("https://api.anthropic.com/v1/messages", { method: "POST", headers: { "x-api-key": kunci, "anthropic-version": "2023-06-01", "content-type": "application/json" }, body });
      if (r.ok) break;
      console.error(`baca-ktp: ${nama} model=${MODEL} → HTTP ${r.status}`); // isi respons tidak dicatat (bisa memuat data pribadi)
      if (r.status !== 401 && r.status !== 403) break;
    }
    if (!r!.ok) {
      const st = r!.status;
      if (st === 401 || st === 403) return json({ error: `Pembaca KTP belum aktif: kunci AI ditolak (HTTP ${st}). Isi data manual.`, kode: "KUNCI_TIDAK_VALID" }, 502);
      if (st === 429 || st === 529) return json({ error: "Layanan baca KTP sedang sibuk, coba lagi sebentar atau isi manual.", kode: "SIBUK" }, 503);
      return json({ error: `Gagal membaca (${st}). Isi data manual.` }, 502);
    }
    const j = await r!.json(), tu = (j.content ?? []).find((c: { type: string }) => c.type === "tool_use");
    const o = tu?.input; if (!o) return json({ error: "Hasil baca tidak terstruktur — coba lagi atau isi manual." }, 502);
    o.keyakinan ??= {}; const peringatan: string[] = [];
    o.nik = String(o.nik ?? "").replace(/\D/g, ""); if (o.nik && o.nik.length !== 16) { peringatan.push(`NIK terbaca ${o.nik.length} angka (harus 16) — periksa.`); o.keyakinan.nik = "rendah"; }
    if (o.tanggal_lahir && !/^\d{4}-\d{2}-\d{2}$/.test(o.tanggal_lahir)) { o.tanggal_lahir = ""; o.keyakinan.tanggal_lahir = "rendah"; }
    o.bank_norek = String(o.bank_norek ?? "").replace(/[^\d]/g, "");
    return json({ ok: true, hasil: o, peringatan, model: MODEL });
  } catch (e) { console.error("baca-ktp: galat", (e as Error).name); return json({ error: String((e as Error).message ?? e) }, 500); }
});
