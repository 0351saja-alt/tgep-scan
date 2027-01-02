const CACHE = "tgep-scan-v373";
const SHELL = ["./", "index.html", "daftar.html", "daftar.js", "vendor/fonts/great-vibes-latin-400-normal.woff2", "vendor/fonts/dancing-script-latin-400-normal.woff2", "vendor/fonts/sacramento-latin-400-normal.woff2", "vendor/fonts/allura-latin-400-normal.woff2", "vendor/fonts/caladea-latin-400-normal.woff2", "vendor/fonts/caladea-latin-700-normal.woff2", "vendor/fonts/caladea-latin-400-italic.woff2", "logo-terra.png", "logo-npg-peta.png", "app.js", "peta-a3.mjs", "sketsa.mjs", "config.js", "vendor/supabase.js", "manifest.webmanifest", "icon-192.png", "icon-512.png"];
self.addEventListener("install", (e) => { e.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL))); self.skipWaiting(); });
self.addEventListener("activate", (e) => { e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE && !k.startsWith("tgep-dokumen") && k !== "tgep-auth" && k !== "tgep-draf-foto" && k !== "tgep-sketsa" && k !== "tgep-peta" && k !== "tgep-peta-luar").map((k) => caches.delete(k))))); self.clients.claim(); });
// Peta & pustaka: disimpan di cache tetap "tgep-peta" (tidak terhapus saat aplikasi diperbarui) begitu pernah tampil,
// sehingga saat offline otomatis tersedia. Ubin luar (citra satelit Esri, OSM) disimpan di "tgep-peta-luar" (dibatasi jumlahnya).
const LUAR = /(^|\.)(arcgisonline\.com|tile\.openstreetmap\.org)$/;
const MAKS_LUAR = 6000;
async function rapikanLuar() { const c = await caches.open("tgep-peta-luar"), k = await c.keys(); if (k.length > MAKS_LUAR) for (const r of k.slice(0, k.length - MAKS_LUAR)) await c.delete(r); }
// v.209: file peta (folder peta/) disimpan di bucket PRIVAT Supabase "peta" (SQL v104) — hanya bisa diunduh dengan login pengguna terdaftar.
// Aplikasi mengirim token login ke sini (postMessage); token disimpan di cache "tgep-auth" agar tetap ada saat service worker dihidupkan ulang.
const SB_URL = "https://ytrvezripgkzuwyjvmnb.supabase.co", SB_KEY = "sb_publishable__JSdlRPPSMJT9buYOgayZQ_X0rjwdLx";
let TOKEN = null, BUCKET_KOSONG = 0;
const KUNCI_TOKEN = new Request("/__tgep_token__");
async function ambilToken() { if (TOKEN) return TOKEN; try { const r = await (await caches.open("tgep-auth")).match(KUNCI_TOKEN); TOKEN = r ? await r.text() : null; } catch {} return TOKEN; }
self.addEventListener("message", (e) => {
  const d = e.data || {};
  if (d.t === "token") { TOKEN = d.v || null; e.waitUntil(caches.open("tgep-auth").then((c) => (TOKEN ? c.put(KUNCI_TOKEN, new Response(TOKEN)) : c.delete(KUNCI_TOKEN)))); }
  if (d.t === "keluar") { TOKEN = null; e.waitUntil(Promise.all([caches.delete("tgep-auth"), caches.delete("tgep-peta")])); } // keluar akun: file peta di HP ikut dihapus
});
// Ambil satu file peta: dari bucket privat (dengan token). Selama masa peralihan, bila belum ada di bucket, ambil dari situs (yang nanti dikosongkan).
async function ambilPeta(req, u) {
  const tok = await ambilToken(), jalur = decodeURIComponent(u.pathname.slice(u.pathname.indexOf("/peta/") + 6));
  // v.213: bucket "peta" masih kosong (file belum dipindahkan) → setelah satu kali "tidak ada", lewati bucket 10 menit agar peta tidak lambat (tiap ubin diminta dua kali)
  if (tok && Date.now() - BUCKET_KOSONG > 10 * 60e3) { try { const r = await fetch(`${SB_URL}/storage/v1/object/authenticated/peta/${jalur.split("/").map(encodeURIComponent).join("/")}`, { headers: { Authorization: "Bearer " + tok, apikey: SB_KEY }, cache: "no-store" });
    if (r.ok) { const tipe = /\.json$|\.geojson$/.test(jalur) ? "application/json" : r.headers.get("Content-Type") || "application/octet-stream";
      return new Response(await r.blob(), { status: 200, headers: { "Content-Type": tipe } }); }
    if ((r.status === 400 || r.status === 404) && /(^|\/)(index|area)\.json$/.test(jalur)) BUCKET_KOSONG = Date.now(); } catch {} }
  return fetch(req, { cache: "no-cache" });
}
// v.231: versi terbaru dari jaringan dulu, tetapi paling lama 3 detik bila salinan di HP sudah ada. Pada "sinyal semu" (HP merasa online,
// server tidak menjawab) permintaan menggantung tanpa gagal, sehingga aplikasi tidak pernah terbuka. Unduhan tetap diteruskan di belakang
// layar untuk pembukaan berikutnya; setelah satu kali lambat, berkas lain langsung dari HP selama 20 detik agar tidak menunggu satu per satu.
const TUNGGU_MS = 3000; let lambatSampai = 0;
async function jaringanAtauCache(e, ambil, simpanan) {
  const net = ambil(); e.waitUntil(net.catch(() => {}));
  const ada = await simpanan(); if (!ada) return net;
  if (Date.now() < lambatSampai) { net.catch(() => {}); return ada; }
  const r = await Promise.race([net.catch(() => ada), new Promise((ok) => setTimeout(() => ok(null), TUNGGU_MS))]);
  if (!r) lambatSampai = Date.now() + 20e3;
  return r && (r.ok || r.type === "opaqueredirect") ? r : ada;
}
self.addEventListener("fetch", (e) => {
  const u = new URL(e.request.url);
  if (e.request.method !== "GET") return;
  if (u.origin === location.origin && u.pathname.includes("/peta/") && u.searchParams.has("asli")) return; // alat pemindahan Owner: ambil file asli dari situs, tanpa cache
  if (u.origin !== location.origin) {
    if (!LUAR.test(u.hostname)) return; // panggilan Supabase dll. tidak di-cache
    e.respondWith(caches.open("tgep-peta-luar").then(async (c) => { const ada = await c.match(e.request); if (ada) return ada;
      const r = await fetch(e.request); if (r.ok || r.type === "opaque") { c.put(e.request, r.clone()); if (Math.random() < 0.02) rapikanLuar(); } return r; }));
    return;
  }
  // v.175: daftar lapisan/dokumen/citra peta (index.json, area.json) selalu ambil versi terbaru dulu (network-first), cache hanya cadangan offline —
  // sebelumnya stale-while-revalidate membuat lapisan baru (mis. Camp DSN) baru muncul setelah aplikasi dibuka dua kali
  if (/\/peta\/.*(index|area)\.json$/.test(u.pathname)) {
    e.respondWith(jaringanAtauCache(e, async () => { const r = await ambilPeta(e.request, u); if (r.ok) await (await caches.open("tgep-peta")).put(e.request, r.clone()); return r; },
      async () => (await caches.open("tgep-peta")).match(e.request)).catch(() => new Response("[]", { status: 200, headers: { "Content-Type": "application/json" } })));
    return;
  }
  if (/\/(peta|vendor)\//.test(u.pathname)) { // stale-while-revalidate ke cache tetap
    e.respondWith(caches.open("tgep-peta").then(async (c) => { const ada = await c.match(e.request);
      const baru = (/\/peta\//.test(u.pathname) ? ambilPeta(e.request, u) : fetch(e.request, { cache: "no-cache" })).then((r) => { if (r.ok) c.put(e.request, r.clone()); return r; }).catch(() => null);
      return ada ?? (await caches.match(e.request)) ?? (await baru) ?? new Response("", { status: 504 }); })); // v.231: salinan bawaan aplikasi dulu, tidak menunggu jaringan
    return;
  }
  const buka = e.request.mode === "navigate"; // halaman: abaikan ?proyek=… saat mencari di cache, cadangan terakhir index.html
  e.respondWith(jaringanAtauCache(e, async () => { const r = await fetch(e.request, { cache: "no-cache" }); if (r.ok) await (await caches.open(CACHE)).put(e.request, r.clone()); return r; },
    async () => (await caches.match(e.request, { ignoreSearch: buka })) || (buka ? caches.match("index.html") : undefined)));
});
