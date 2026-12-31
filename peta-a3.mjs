// Peta A3 standar (v.236). Satu sumber dengan plugin "peta-a3-standar": warna, simbol, huruf, tata letak, logo, dan peta situasi dibaca dari
// vendor/peta-a3/standar/ (salinan persis folder standar plugin) dan dicocokkan dengan sidik di kunci.json. Jangan menulis warna/ukuran di sini:
// ubah lewat plugin (kunci.py --naik), lalu salin folder standar + kunci.json dan naikkan VERSI.
// Hasil: PDF vektor A3 berkoordinat (GeoPDF ISO 32000, terbaca Avenza) + SVG untuk pratinjau/PNG. Tidak bergantung pada app.js.
export const VERSI = "1.1.0";
const DASAR = "vendor/peta-a3/", PT = 25.4 / 72;
const BULAN = ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"];
export class Tolak extends Error {}
const ribu = (v) => Math.round(v).toString().replace(/\B(?=(\d{3})+$)/g, ".");
const angka = (v) => String(+(+v).toFixed(4)).replace(".", ",");
const hex = async (b) => [...new Uint8Array(await crypto.subtle.digest("SHA-256", b))].map((x) => x.toString(16).padStart(2, "0")).join("");
const rgb = (c) => { const N = { black: "#000000", white: "#ffffff" }; c = N[c] ?? c; if (c.length === 4) c = "#" + [...c.slice(1)].map((x) => x + x).join(""); return [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16)); };
const campur = (c, a) => "#" + rgb(c).map((v) => Math.round(v * a + 255 * (1 - a)).toString(16).padStart(2, "0")).join("");

// ---------- huruf: lebar & nomor glif langsung dari TTF standar
class Huruf {
  constructor(buf) {
    const d = new DataView(buf); this.buf = new Uint8Array(buf); const T = {};
    for (let i = 0; i < d.getUint16(4); i++) { const o = 12 + i * 16; T[String.fromCharCode(...this.buf.subarray(o, o + 4))] = d.getUint32(o + 8); }
    this.em = d.getUint16(T.head + 18); this.bbox = [36, 38, 40, 42].map((o) => (d.getInt16(T.head + o) * 1000) / this.em); this.asc = d.getInt16(T.hhea + 4); this.desc = d.getInt16(T.hhea + 6);
    const nh = d.getUint16(T.hhea + 34); this.lebarGlif = (g) => (d.getUint16(T.hmtx + Math.min(g, nh - 1) * 4) * 1000) / this.em;
    let c = 0; for (let i = 0; i < d.getUint16(T.cmap + 2); i++) { const o = T.cmap + d.getUint32(T.cmap + 4 + i * 8 + 4); if (d.getUint16(o) === 4) c = o; }
    const n = d.getUint16(c + 6) / 2, e = c + 14, s = e + n * 2 + 2, dl = s + n * 2, ro = dl + n * 2; this.peta = new Map();
    for (let i = 0; i < n; i++) for (let k = d.getUint16(s + i * 2), z = d.getUint16(e + i * 2); k <= z && k < 65535; k++) { const r = d.getUint16(ro + i * 2);
      let g = r ? d.getUint16(ro + i * 2 + r + (k - d.getUint16(s + i * 2)) * 2) : k; if (g || !r) g = (g + d.getUint16(dl + i * 2)) & 65535; if (g) this.peta.set(k, g); }
  }
  glif(t) { return [...t].map((c) => this.peta.get(c.codePointAt(0)) ?? this.peta.get(63) ?? 0); }
  lebar(t, pt) { return (this.glif(t).reduce((s, g) => s + this.lebarGlif(g), 0) / 1000) * pt * PT; } // mm
}

// ---------- standar terkunci
let _std = null;
export async function muatStandar(dasar = DASAR) {
  if (_std) return _std;
  const ambil = async (f) => { const r = await fetch(`${dasar}${f}?v=${VERSI}`); if (!r.ok) throw new Error(`Berkas standar ${f} belum bisa diunduh (perlu sinyal pertama kali)`); return r.arrayBuffer(); };
  const teks = (b) => new TextDecoder().decode(b), K = JSON.parse(teks(await ambil("kunci.json")));
  if (K.versi !== VERSI) throw new Tolak(`versi standar ${K.versi} tidak sama dengan aplikasi (${VERSI})`);
  const F = ["gaya.json", "tata_letak.json", "huruf/Caladea-Regular.ttf", "huruf/Caladea-Bold.ttf", "huruf/Caladea-Italic.ttf", "huruf/Caladea-BoldItalic.ttf", "logo/terra.png", "situasi/kabupaten.geojson", "situasi/provinsi.geojson", "situasi/pulau.json"], B = {};
  await Promise.all(F.map(async (f) => { const b = await ambil("standar/" + f); if ((await hex(b)) !== K.berkas["standar/" + f]) throw new Tolak(`berkas standar ${f} berubah dari versi terkunci ${K.versi}`); B[f] = b; }));
  const kj = Object.keys(K.berkas).sort(), sidik = (await hex(new TextEncoder().encode("{" + kj.map((k) => `"${k}": "${K.berkas[k]}"`).join(", ") + "}"))).slice(0, 12), j = (f) => JSON.parse(teks(B[f]));
  return (_std = { G: j("gaya.json"), TL: j("tata_letak.json"), H: { n: new Huruf(B["huruf/Caladea-Regular.ttf"]), b: new Huruf(B["huruf/Caladea-Bold.ttf"]), i: new Huruf(B["huruf/Caladea-Italic.ttf"]), bi: new Huruf(B["huruf/Caladea-BoldItalic.ttf"]) },
    terra: new Blob([B["logo/terra.png"]], { type: "image/png" }), kab: j("situasi/kabupaten.geojson"), prov: j("situasi/provinsi.geojson"), pulau: j("situasi/pulau.json"), versi: K.versi, sidik });
}

// ---------- kumpulan gambar: satuan mm kertas, y ke atas; dikeluarkan sebagai PDF vektor dan SVG
class Kanvas {
  constructor(std) { this.s = std; this.o = []; this.klip = null; }
  tambah(z, op) { this.o.push({ z, n: this.o.length, klip: this.klip, ...op }); }
  bentuk(z, sub, o) { if (sub.length) this.tambah(z, { t: "p", sub, tutup: true, ...o }); }
  garis(z, pts, o) { if (pts.length > 1) this.tambah(z, { t: "p", sub: [pts], tutup: false, ...o }); }
  kotak(z, x, y, w, h, o) { this.bentuk(z, [[[x, y], [x + w, y], [x + w, y + h], [x, y + h]]], o); }
  gambar(z, x, y, w, h, im) { this.tambah(z, { t: "g", x, y, w, h, im }); }
  h(o) { return (o.tebal ? "b" : "") + (o.miring ? "i" : "") || "n"; }
  lebar(t, pt, o = {}) { return this.s.H[this.h(o)].lebar(t, pt); }
  // va: tengah = pusat kotak huruf l–p seperti matplotlib
  teks(z, x, y, t, pt, o = {}) {
    t = String(t); if (!t) return; const f = this.h(o), w = this.s.H[f].lebar(t, pt), a = ((o.rot ?? 0) * Math.PI) / 180, dx = -w * ({ kiri: 0, tengah: 0.5, kanan: 1 }[o.ha ?? "kiri"]), dy = o.dasar ? 0 : -0.243 * pt * PT;
    this.tambah(z, { t: "t", x: x + dx * Math.cos(a) - dy * Math.sin(a), y: y + dx * Math.sin(a) + dy * Math.cos(a), a, s: t, pt, f, warna: o.warna ?? "black", halo: o.halo, alfa: o.alfa });
  }
  // simbol matplotlib: s = luas (pt²)
  simbol(z, b, x, y, s, o) {
    const r = (Math.sqrt(s) / 2) * PT, q = r * Math.SQRT2, P = (l) => [l.map(([a, c]) => [x + a * r, y + c * r])];
    if (b === "o") return this.tambah(z, { t: "c", x, y, r, ...o });
    if (b === "+") { this.garis(z, [[x - r, y], [x + r, y]], o); return this.garis(z, [[x, y - r], [x, y + r]], o); }
    const S = { s: P([[-1, -1], [1, -1], [1, 1], [-1, 1]]), D: [[[x, y - q], [x + q, y], [x, y + q], [x - q, y]]], "^": P([[0, 1], [-1, -1], [1, -1]]), v: P([[0, -1], [-1, 1], [1, 1]]),
      P: P([[-1 / 3, -1], [1 / 3, -1], [1 / 3, -1 / 3], [1, -1 / 3], [1, 1 / 3], [1 / 3, 1 / 3], [1 / 3, 1], [-1 / 3, 1], [-1 / 3, 1 / 3], [-1, 1 / 3], [-1, -1 / 3], [-1 / 3, -1 / 3]]) }[b];
    if (!S) throw new Tolak(`bentuk simbol "${b}" belum dikenal`); this.bentuk(z, S, o);
  }
  urut() { return [...this.o].sort((a, b) => a.z - b.z || a.n - b.n); }
  svg(W, H, hurufCSS = "") {
    const e = (t) => t.replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`), n = (v) => +v.toFixed(3), kl = new Map(), isi = [];
    const st = (o) => `fill="${o.isi ?? "none"}"${o.isi && o.alfa != null ? ` fill-opacity="${o.alfa}"` : ""} fill-rule="evenodd"` + (o.garis ? ` stroke="${o.garis}" stroke-width="${n(o.lw * PT)}" stroke-linejoin="round"${o.alfaGaris != null ? ` stroke-opacity="${o.alfaGaris}"` : ""}${o.pola ? ` stroke-dasharray="${o.pola.map((v) => n(v * o.lw * PT)).join(" ")}"` : ""}` : "");
    for (const o of this.urut()) { let g = "";
      if (o.t === "p") g = `<path d="${o.sub.map((r) => "M" + r.map(([x, y]) => `${n(x)} ${n(H - y)}`).join("L") + (o.tutup ? "Z" : "")).join("")}" ${st(o)}/>`;
      else if (o.t === "c") g = `<circle cx="${n(o.x)}" cy="${n(H - o.y)}" r="${n(o.r)}" ${st(o)}/>`;
      else if (o.t === "g") g = `<image href="${o.im.url}" x="${n(o.x)}" y="${n(H - o.y - o.h)}" width="${n(o.w)}" height="${n(o.h)}" preserveAspectRatio="none"/>`;
      else g = `<text transform="translate(${n(o.x)} ${n(H - o.y)}) rotate(${n((-o.a * 180) / Math.PI)})" font-size="${n(o.pt * PT)}" fill="${o.warna}"${/b/.test(o.f) ? ' font-weight="700"' : ""}${/i/.test(o.f) ? ' font-style="italic"' : ""}${o.alfa != null ? ` opacity="${o.alfa}"` : ""}${o.halo ? ` stroke="#fff" stroke-width="${n(o.halo * PT)}" stroke-linejoin="round" paint-order="stroke"` : ""}>${e(o.s)}</text>`;
      if (o.klip) { const k = o.klip.join(); if (!kl.has(k)) kl.set(k, kl.size); g = `<g clip-path="url(#k${kl.get(k)})">${g}</g>`; } isi.push(g); }
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" width="${W}mm" height="${H}mm" font-family="CaladeaA3">${hurufCSS ? `<style>${hurufCSS}</style>` : ""}<defs>${[...kl].map(([k, i]) => { const [x, y, w, h] = k.split(",").map(Number); return `<clipPath id="k${i}"><rect x="${x}" y="${H - y - h}" width="${w}" height="${h}"/></clipPath>`; }).join("")}</defs><rect width="${W}" height="${H}" fill="#fff"/>${isi.join("")}</svg>`;
  }
  async pdf(W, H, vp, info) {
    const n = (v) => String(+(v / PT).toFixed(2)), w3 = (c) => rgb(c).map((v) => +(v / 255).toFixed(3)).join(" "), alfa = new Map(), im = new Map(), pakai = {}, L = []; let klip = "";
    const gs = (f, s) => { const k = `${f ?? 1} ${s ?? 1}`; if (!alfa.has(k)) alfa.set(k, "A" + alfa.size); return `/${alfa.get(k)} gs`; };
    const cat = (o, d) => `${o.isi ? w3(o.isi) + " rg " : ""}${o.garis ? `${w3(o.garis)} RG ${o.lw} w ${o.pola ? "0 J" : "1 J"} [${(o.pola ?? []).map((v) => +(v * o.lw).toFixed(2)).join(" ")}] 0 d ` : ""}${o.alfa != null || o.alfaGaris != null ? gs(o.alfa, o.alfaGaris) + " " : ""}${d} ${o.isi ? (o.garis ? "B*" : "f*") : "S"}${o.alfa != null || o.alfaGaris != null ? " " + gs(1, 1) : ""}`;
    L.push("1 j 1 J");
    for (const o of this.urut()) { const k = o.klip?.join() ?? "";
      if (k !== klip) { if (klip) L.push("Q"); if (k) L.push(`q ${o.klip.map(n).join(" ")} re W n`); klip = k; }
      if (o.t === "p") L.push(cat(o, o.sub.map((r) => r.map(([x, y], i) => `${n(x)} ${n(y)} ${i ? "l" : "m"}`).join(" ") + (o.tutup ? " h" : "")).join(" ")));
      else if (o.t === "c") { const c = o.r * 0.5523, { x, y, r } = o, b = (...v) => v.map(n).join(" ") + " c"; L.push(cat(o, `${n(x + r)} ${n(y)} m ${b(x + r, y + c, x + c, y + r, x, y + r)} ${b(x - c, y + r, x - r, y + c, x - r, y)} ${b(x - r, y - c, x - c, y - r, x, y - r)} ${b(x + c, y - r, x + r, y - c, x + r, y)} h`)); }
      else if (o.t === "g") { if (!im.has(o.im)) im.set(o.im, "G" + im.size); L.push(`q ${n(o.w)} 0 0 ${n(o.h)} ${n(o.x)} ${n(o.y)} cm /${im.get(o.im)} Do Q`); }
      else { const F = this.s.H[o.f], gl = F.glif(o.s), P = (pakai[o.f] ??= new Map()); [...o.s].forEach((c, i) => P.set(gl[i], c)); const c = Math.cos(o.a), s = Math.sin(o.a), hx = gl.map((g) => g.toString(16).padStart(4, "0")).join(""), tm = `BT /F${o.f} ${o.pt} Tf ${c.toFixed(5)} ${s.toFixed(5)} ${(-s).toFixed(5)} ${c.toFixed(5)} ${n(o.x)} ${n(o.y)} Tm`;
        if (o.halo) L.push(`1 1 1 RG ${o.halo} w [] 0 d ${tm} 1 Tr <${hx}> Tj ET`); L.push(`${w3(o.warna)} rg ${o.alfa != null ? gs(o.alfa, 1) + " " : ""}${tm} 0 Tr <${hx}> Tj ET${o.alfa != null ? " " + gs(1, 1) : ""}`); } }
    if (klip) L.push("Q");
    // susun berkas
    const enc = new TextEncoder(), parts = [], off = [0]; let len = 0, no = 0; const tulis = (x) => { const b = typeof x === "string" ? enc.encode(x) : x; parts.push(b); len += b.length; };
    const baru = () => ++no, obj = (i, ...isi) => { off[i] = len; tulis(`${i} 0 obj\n`); isi.forEach(tulis); tulis("\nendobj\n"); };
    const alir = async (i, kamus, b) => { if (typeof b === "string") b = enc.encode(b); if (typeof CompressionStream !== "undefined" && !/DCTDecode/.test(kamus)) { b = new Uint8Array(await new Response(new Blob([b]).stream().pipeThrough(new CompressionStream("deflate"))).arrayBuffer()); kamus += "/Filter/FlateDecode"; } obj(i, `<<${kamus}/Length ${b.length}>>\nstream\n`, b, "\nendstream"); };
    const str = (t) => "<FEFF" + [...Array(t.length)].map((_, i) => t.charCodeAt(i).toString(16).padStart(4, "0")).join("") + ">";
    tulis("%PDF-1.7\n"); tulis(new Uint8Array([37, 226, 227, 207, 211, 10])); const kat = baru(), hal = baru(), pg = baru(), ct = baru(), inf = baru(), fo = {}, io = {};
    for (const f in pakai) { const F = this.s.H[f], nm = "Caladea-" + { n: "Regular", b: "Bold", i: "Italic", bi: "BoldItalic" }[f], g = [...pakai[f]].sort((a, b) => a[0] - b[0]), [a, b, c, d, e] = [baru(), baru(), baru(), baru(), baru()]; fo[f] = a;
      obj(a, `<</Type/Font/Subtype/Type0/BaseFont/${nm}/Encoding/Identity-H/DescendantFonts[${b} 0 R]/ToUnicode ${e} 0 R>>`);
      obj(b, `<</Type/Font/Subtype/CIDFontType2/BaseFont/${nm}/CIDSystemInfo<</Registry(Adobe)/Ordering(Identity)/Supplement 0>>/CIDToGIDMap/Identity/FontDescriptor ${c} 0 R/W[${g.map(([k]) => `${k}[${Math.round(F.lebarGlif(k))}]`).join("")}]>>`);
      obj(c, `<</Type/FontDescriptor/FontName/${nm}/Flags 4/FontBBox[${F.bbox.map(Math.round).join(" ")}]/ItalicAngle ${/i/.test(f) ? -10 : 0}/Ascent ${F.asc}/Descent ${F.desc}/CapHeight 670/StemV 80/FontFile2 ${d} 0 R>>`); await alir(d, `/Length1 ${F.buf.length}`, F.buf);
      const u = (v) => v.toString(16).padStart(4, "0"), bg = []; for (let i = 0; i < g.length; i += 100) bg.push(g.slice(i, i + 100));
      await alir(e, "", `/CIDInit/ProcSet findresource begin 12 dict begin begincmap/CMapType 2 def/CMapName/X def 1 begincodespacerange<0000><FFFF>endcodespacerange\n${bg.map((q) => `${q.length} beginbfchar\n${q.map(([k, ch]) => `<${u(k)}><${u(ch.charCodeAt(0))}>`).join("\n")}\nendbfchar`).join("\n")}\nendcmap CMapName currentdict/CMap defineresource pop end end`); }
    for (const [m, nm] of im) { io[nm] = baru(); await alir(io[nm], `/Type/XObject/Subtype/Image/Width ${m.W}/Height ${m.H}/ColorSpace/DeviceRGB/BitsPerComponent 8/Filter/DCTDecode`, m.jpg); }
    obj(kat, `<</Type/Catalog/Pages ${hal} 0 R>>`); obj(hal, `<</Type/Pages/Kids[${pg} 0 R]/Count 1>>`);
    obj(pg, `<</Type/Page/Parent ${hal} 0 R/MediaBox[0 0 ${n(W)} ${n(H)}]/Contents ${ct} 0 R/Resources<</Font<<${Object.entries(fo).map(([f, i]) => `/F${f} ${i} 0 R`).join("")}>>/XObject<<${Object.entries(io).map(([f, i]) => `/${f} ${i} 0 R`).join("")}>>/ExtGState<<${[...alfa].map(([k, a]) => { const [f, s] = k.split(" "); return `/${a}<</ca ${f}/CA ${s}>>`; }).join("")}>>>>/VP[${vp}]>>`);
    await alir(ct, "", L.join("\n")); obj(inf, `<<${Object.entries(info).map(([k, v]) => `/${k} ${str(String(v))}`).join("")}/CreationDate(D:${new Date().toISOString().replace(/[-:T]/g, "").slice(0, 14)}Z)>>`);
    const xr = len; tulis(`xref\n0 ${no + 1}\n0000000000 65535 f \n${off.slice(1).map((v) => String(v).padStart(10, "0") + " 00000 n \n").join("")}trailer\n<</Size ${no + 1}/Root ${kat} 0 R/Info ${inf} 0 R>>\nstartxref\n${xr}\n%%EOF`);
    return new Blob(parts, { type: "application/pdf" });
  }
}

// ---------- gambar & ubin
const kanvasBaru = (w, h) => Object.assign(document.createElement("canvas"), { width: w, height: h });
async function keGambar(c, mutu = 0.92) { const b = await new Promise((r) => c.toBlob(r, "image/jpeg", mutu)); if (!b) throw new Error("Memori tidak cukup untuk menggambar peta");
  const url = await new Promise((r) => { const f = new FileReader(); f.onload = () => r(f.result); f.readAsDataURL(b); }); return { url, W: c.width, H: c.height, jpg: new Uint8Array(await b.arrayBuffer()) }; }
async function pikselBlob(blob) { const b = await createImageBitmap(blob, { colorSpaceConversion: "none", premultiplyAlpha: "none" }), c = kanvasBaru(b.width, b.height), g = c.getContext("2d", { willReadFrequently: true }); g.drawImage(b, 0, 0); return { W: b.width, H: b.height, d: g.getImageData(0, 0, b.width, b.height).data }; }
const tinggiRGB = (d, i) => -10000 + (d[i] * 65536 + d[i + 1] * 256 + d[i + 2]) * 0.1;
// mosaik ubin XYZ → fungsi piksel(lon,lat); z terbesar yang jumlah ubinnya masih wajar
async function mosaik(tpl, bb, zMaks, maks = 64) {
  const tx = (lon, z) => ((lon + 180) / 360) * 2 ** z, ty = (lat, z) => ((1 - Math.asinh(Math.tan((lat * Math.PI) / 180)) / Math.PI) / 2) * 2 ** z; let z = zMaks, K;
  for (; z > 5; z--) { K = [tx(bb[0], z), ty(bb[3], z), tx(bb[2], z), ty(bb[1], z)].map(Math.floor); if ((K[2] - K[0] + 1) * (K[3] - K[1] + 1) <= maks) break; }
  const nx = K[2] - K[0] + 1, ny = K[3] - K[1] + 1, c = kanvasBaru(nx * 256, ny * 256), g = c.getContext("2d", { willReadFrequently: true }); let ada = 0;
  await Promise.all(Array.from({ length: nx * ny }, async (_, i) => { const x = K[0] + (i % nx), y = K[1] + Math.floor(i / nx); try { const r = await fetch(tpl.replace("{z}", z).replace("{x}", x).replace("{y}", y)); if (!r.ok) return; g.drawImage(await createImageBitmap(await r.blob(), { colorSpaceConversion: "none", premultiplyAlpha: "none" }), (x - K[0]) * 256, (y - K[1]) * 256); ada++; } catch {} }));
  return { ada, n: nx * ny, W: c.width, H: c.height, d: ada ? g.getImageData(0, 0, c.width, c.height).data : null, px: (lon, lat) => [(tx(lon, z) - K[0]) * 256 - 0.5, (ty(lat, z) - K[1]) * 256 - 0.5] };
}

// ---------- geometri
const poligon = (g) => (g?.type === "Polygon" ? [g.coordinates] : g?.type === "MultiPolygon" ? g.coordinates : []);
const garisGeo = (g) => (g?.type === "LineString" ? [g.coordinates] : g?.type === "MultiLineString" ? g.coordinates : []);
const dalamRing = (x, y, r) => { let d = false; for (let i = 0, j = r.length - 1; i < r.length; j = i++) if (r[i][1] > y !== r[j][1] > y && x < ((r[j][0] - r[i][0]) * (y - r[i][1])) / (r[j][1] - r[i][1]) + r[i][0]) d = !d; return d; };
const dalamPoli = (x, y, P) => P.some((p) => p.reduce((a, r) => a !== dalamRing(x, y, r), false));
const luasRing = (r) => { let a = 0; for (let i = 0, j = r.length - 1; i < r.length; j = i++) a += r[j][0] * r[i][1] - r[i][0] * r[j][1]; return Math.abs(a) / 2; };
const kotakRing = (R) => R.reduce((b, r) => { for (const [x, y] of r) { if (x < b[0]) b[0] = x; if (y < b[1]) b[1] = y; if (x > b[2]) b[2] = x; if (y > b[3]) b[3] = y; } return b; }, [1e99, 1e99, -1e99, -1e99]);
// titik di dalam poligon yang paling jauh dari tepi (kisi kasar): tempat nama area
function titikNama(P) { const p = P.reduce((a, b) => (luasRing(b[0]) > luasRing(a[0]) ? b : a)), [x0, y0, x1, y1] = kotakRing([p[0]]); let t = [(x0 + x1) / 2, (y0 + y1) / 2], m = -1;
  for (let i = 1; i < 24; i++) for (let j = 1; j < 24; j++) { const x = x0 + ((x1 - x0) * i) / 24, y = y0 + ((y1 - y0) * j) / 24; if (!dalamPoli(x, y, [p])) continue; let d = 1e99;
    for (const r of p) for (let k = 0, l = r.length - 1; k < r.length; l = k++) { const [ax, ay] = r[l], vx = r[k][0] - ax, vy = r[k][1] - ay, u = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); d = Math.min(d, Math.hypot(x - ax - u * vx, y - ay - u * vy)); } if (d > m) { m = d; t = [x, y]; } } return t; }
// letak nama kabupaten di peta situasi: di laut dekat kabupatennya; bila tak ada, di dalam kabupaten menjauhi kotak lokasi
function letakKab(kab, K, q, e, r) { const tepi = (x, y, P) => { let d = 1e9; for (const p of P) for (const g of p) for (let k = 0, l = g.length - 1; k < g.length; l = k++) { const [ax, ay] = g[l], vx = g[k][0] - ax, vy = g[k][1] - ay, u = Math.max(0, Math.min(1, ((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy || 1))); d = Math.min(d, Math.hypot(x - ax - u * vx, y - ay - u * vy)); } return d; }, jarak = (x, y, P) => (dalamPoli(x, y, P) ? 0 : tepi(x, y, P));
  const D = kab.flatMap((f) => poligon(f.geometry)).filter((p) => { const b = kotakRing([p[0]]); return b[2] >= e[0] && b[0] <= e[2] && b[3] >= e[1] && b[1] <= e[3]; }), T = [], G = 24; for (let i = 0; i <= G; i++) for (let j = 0; j <= G; j++) T.push([e[0] + 0.36 * r + ((e[2] - e[0] - 0.72 * r) * i) / G, e[1] + 0.2 * r + ((e[3] - e[1] - 0.4 * r) * j) / G]);
  const pilih = (L, f) => L.map((p) => [f(...p), p]).reduce((a, b) => (b[0] < a[0] ? b : a))[1], laut = T.filter((p) => jarak(...p, D) > 0.3 * r);
  return laut.length ? pilih(laut, (x, y) => jarak(x, y, K)) : pilih(T, (x, y) => (dalamPoli(x, y, K) ? -Math.min(tepi(x, y, K), Math.hypot(Math.max(q[0] - x, 0, x - q[2]), Math.max(q[1] - y, 0, y - q[3])) - 0.12 * r) : 9)); }
// Douglas-Peucker
function sederhana(c, tol) { if (c.length < 3) return c; const s = new Uint8Array(c.length), T = [[0, c.length - 1]]; s[0] = s[c.length - 1] = 1;
  while (T.length) { const [a, b] = T.pop(), [ax, ay] = c[a], vx = c[b][0] - ax, vy = c[b][1] - ay, L = vx * vx + vy * vy; let m = tol, k = 0; for (let i = a + 1; i < b; i++) { const u = L ? Math.max(0, Math.min(1, ((c[i][0] - ax) * vx + (c[i][1] - ay) * vy) / L)) : 0, d = Math.hypot(c[i][0] - ax - u * vx, c[i][1] - ay - u * vy); if (d > m) { m = d; k = i; } } if (k) { s[k] = 1; T.push([a, k], [k, b]); } }
  return c.filter((_, i) => s[i]); }
// garis kontur satu ketinggian (marching squares, ruas disambung lewat nomor sisi kisi)
function kontur(z, w, h, v) { const A = new Map(), tambah = (a, b) => { (A.get(a) ?? A.set(a, []).get(a)).push(b); (A.get(b) ?? A.set(b, []).get(b)).push(a); };
  for (let y = 0; y < h - 1; y++) for (let x = 0; x < w - 1; x++) { const i = y * w + x, a = z[i], b = z[i + 1], c = z[i + w + 1], d = z[i + w]; if (!(a === a && b === b && c === c && d === d)) continue; const k = (a >= v) | ((b >= v) << 1) | ((c >= v) << 2) | ((d >= v) << 3); if (!k || k === 15) continue;
    const at = 2 * i, ka = 2 * (i + 1) + 1, ba = 2 * (i + w), ki = 2 * i + 1, e = []; if ((a >= v) !== (b >= v)) e.push(at); if ((b >= v) !== (c >= v)) e.push(ka); if ((c >= v) !== (d >= v)) e.push(ba); if ((d >= v) !== (a >= v)) e.push(ki);
    if (e.length === 2) tambah(e[0], e[1]); else if (((a + b + c + d) / 4 >= v) === (a >= v)) { tambah(at, ka); tambah(ba, ki); } else { tambah(at, ki); tambah(ka, ba); } }
  const ttk = (e) => { const i = e >> 1, x = i % w, y = (i / w) | 0; if (e & 1) { const f = (v - z[i]) / (z[i + w] - z[i]); return [x, y + f]; } return [x + (v - z[i]) / (z[i + 1] - z[i]), y]; }, out = [];
  const jalan = (m) => { const l = [m]; let k = m; for (;;) { const n = A.get(k); if (!n?.length) break; const t = n.pop(), q = A.get(t); q.splice(q.indexOf(k), 1); l.push(t); k = t; } return l.map(ttk); };
  for (const [e, n] of A) if (n.length === 1) out.push(jalan(e)); for (const [e, n] of A) if (n.length) out.push(jalan(e)); return out; }

const bulatKe = (v, p) => p.reduce((a, b) => (Math.abs(Math.log(b / v)) < Math.abs(Math.log(a / v)) ? b : a));
function interval(S) { const p = []; for (let k = 0; k < 6; k++) for (const a of [1, 2, 5]) p.push(a * 10 ** k); const utm = bulatKe(S * 0.04, p), geo = bulatKe((S * 0.074) / 30.9, [1, 2, 5, 10, 15, 30, 60, 120, 300, 600, 900, 1800, 3600]); let T = 0;
  for (let k = 1; k < 6; k++) for (const a of [1, 1.2, 1.5, 2, 3, 4, 6, 8]) if (a * 10 ** k <= S * 0.062) T = Math.max(T, a * 10 ** k); const a = +(T / 10 ** Math.floor(Math.log10(T) + 1e-9)).toFixed(1);
  return { utm, geo, batang: ([1.2, 1.5, 3, 6].includes(a) ? [0, T / 6, T / 3, (2 * T) / 3, T] : [0, T / 4, T / 2, T]).map(Math.round) }; }
const teksGeo = (d) => (d >= 3600 ? `${d / 3600}°` : d >= 60 ? `${d / 60}′` : `${d}″`);

/* M: { judul, subjudul, tanggal (YYYY-MM-DD), revisi, lembar, dasar, sumber[], catatan[], tabel{judul,kolom,baris,catatan},
        titik[{nama,jenis,lon,lat|x,y}], lapisan[{gaya,label,fitur[],kolomNama}], namaArea(f)→teks, latar{nama:{gaya,kode,tanpa_papan}}, rig{nomor:nama}, tanggal_rig }
   P: isi peta/proyek/<KODE>/a3/proyek.json; bila tidak ada, cukup { kode, lokasi, wiup:{label} }
   alat: { wiup: [ring lon/lat], buatUTM, dem:{tpl,z}, sat: tpl, dasarProyek: folder } */
export async function buatPeta(M, P, alat, kabar = () => {}) {
  const std = await muatStandar(), { G, TL } = std, W = TL.lebar, H = TL.tinggi, [FX, FY, FW, FH] = TL.bingkai_peta, [PX, PW] = TL.panel, K = new Kanvas(std), ingat = [];
  if (!M.judul) throw new Tolak("judul wajib diisi"); if (!/^\d{4}-\d\d-\d\d$/.test(M.tanggal ?? "")) throw new Tolak("tanggal wajib diisi");
  for (const r of G.larangan_teks) if (new RegExp(r, "i").test([M.judul, M.subjudul, ...(M.sumber ?? []), ...(M.catatan ?? [])].join("\n"))) throw new Tolak(`teks memuat kata yang dilarang standar (${r.replace(/\\b/g, "")})`);
  // ---- lembar
  if (!alat.wiup?.length) throw new Tolak("batas IUP proyek ini belum ada di aplikasi");
  const semua = alat.wiup.flat(), lon0 = semua.reduce((s, q) => s + q[0], 0) / semua.length, lat0 = semua.reduce((s, q) => s + q[1], 0) / semua.length;
  const epsg = P.epsg ?? (lat0 < 0 ? 32700 : 32600) + Math.floor((lon0 + 180) / 6) + 1, zona = epsg % 100, sel = epsg >= 32700, U = alat.buatUTM(zona, sel), iup = alat.wiup.map((r) => r.map((q) => U.ke(q[0], q[1]))), [ix0, iy0, ix1, iy1] = kotakRing(iup), tp = TL.tepi_minimum_mm;
  const perlu = Math.max((ix1 - ix0) / (FW - 2 * tp), (iy1 - iy0) / (FH - 2 * tp)) * 1000, S = P.skala ?? TL.skala_baku.find((k) => k >= perlu); if (!TL.skala_baku.includes(S)) throw new Tolak("batas izin terlalu luas untuk skala baku");
  const [cx, cy] = P.pusat ?? [Math.round((ix0 + ix1) / 2), Math.round((iy0 + iy1) / 2)], mm = S / 1000, E0 = cx - (FW * mm) / 2, E1 = cx + (FW * mm) / 2, N0 = cy - (FH * mm) / 2, N1 = cy + (FH * mm) / 2;
  if (!(E0 < ix0 && ix1 < E1 && N0 < iy0 && iy1 < N1)) throw new Tolak("batas izin tidak tampil penuh di lembar; periksa skala dan pusat di berkas proyek");
  const X = (e) => FX + (e - E0) / mm, Y = (n) => FY + (n - N0) / mm, XY = (q) => [X(q[0]), Y(q[1])], LL = (q) => XY(U.ke(q[0], q[1])), iv = interval(S), leg = new Map(), catat = (id, isi) => { if (!leg.has(id)) leg.set(id, isi); }, susunan = Object.keys(M.latar ?? {}).length ? "geologi" : "umum"; // kelompok & urutan keterangan: G.susunan
  const q0 = TL.bingkai_luar; K.kotak(0, ...q0, { garis: "black", lw: 1.4 }); K.klip = [FX, FY, FW, FH];
  // ---- dasar peta
  const gw = Math.floor((FW * mm) / (S / 5000)), gh = Math.floor((FH * mm) / (S / 5000)), res = S / 5000, sudut = [[E0, N0], [E0, N1], [E1, N0], [E1, N1]].map((q) => U.dari(q[0], q[1])), bbLL = [Math.min(...sudut.map((q) => q[0])) - 0.002, Math.min(...sudut.map((q) => q[1])) - 0.002, Math.max(...sudut.map((q) => q[0])) + 0.002, Math.max(...sudut.map((q) => q[1])) + 0.002];
  // posisi piksel sumber dihitung tiap 32 kisi lalu diinterpolasi (proyeksi per piksel terlalu lambat di HP)
  const warp = (px, isi) => { const st = 32, nw = Math.ceil(gw / st) + 1, nh = Math.ceil(gh / st) + 1, T = new Float64Array(nw * nh * 2); for (let j = 0; j < nh; j++) for (let i = 0; i < nw; i++) { const q = px(E0 + (i * st + 0.5) * res, N1 - (j * st + 0.5) * res); T.set(q, (j * nw + i) * 2); }
    for (let y = 0; y < gh; y++) for (let x = 0; x < gw; x++) { const i = (x / st) | 0, j = (y / st) | 0, fx = x / st - i, fy = y / st - j, a = (j * nw + i) * 2, b = a + 2, c = a + nw * 2, d = c + 2, k = (o) => (T[a + o] * (1 - fx) + T[b + o] * fx) * (1 - fy) + (T[c + o] * (1 - fx) + T[d + o] * fx) * fy; isi(y * gw + x, k(0), k(1)); } };
  const dasar = M.dasar ?? "topografi"; let demSumber = null;
  if (dasar === "topografi") {
    kabar("Menggambar relief dan kontur…"); let sum, px;
    if (P.dem) { const r = await fetch(alat.dasarProyek + P.dem.berkas); if (!r.ok) throw new Error("Data ketinggian belum bisa diunduh (perlu sinyal)"); sum = await pikselBlob(await r.blob()); px = (e, n) => [(e - P.dem.kiri) / P.dem.res - 0.5, (P.dem.atas - n) / P.dem.res - 0.5]; }
    else { sum = await mosaik(alat.dem.tpl, bbLL, alat.dem.z);
      px = (e, n) => sum.px(...U.dari(e, n)); if (!sum.ada) throw new Error("Data ketinggian proyek ini belum bisa diunduh (perlu sinyal)"); }
    const { W: sw, H: sh, d } = sum; let z = new Float32Array(gw * gh), kos = 0, jum = 0; const bolong = new Uint8Array(gw * gh);
    warp(px, (i, x, y) => { const a = Math.floor(x), b = Math.floor(y), fx = x - a, fy = y - b, k = (b * sw + a) * 4; if (a < 0 || b < 0 || a + 1 >= sw || b + 1 >= sh || Math.min(d[k + 3], d[k + 7], d[k + sw * 4 + 3], d[k + sw * 4 + 7]) < 200) { bolong[i] = 1; kos++; return; } if (![k, k + 4, k + sw * 4, k + sw * 4 + 4].some((q) => tinggiRGB(d, q))) { bolong[i] = 1; kos++; return; } /* persis 0 m = di luar data (atau laut) */ z[i] = (tinggiRGB(d, k) * (1 - fx) + tinggiRGB(d, k + 4) * fx) * (1 - fy) + (tinggiRGB(d, k + sw * 4) * (1 - fx) + tinggiRGB(d, k + sw * 4 + 4) * fx) * fy; jum += z[i]; });
    if (kos > gw * gh * 0.5) throw new Tolak("data ketinggian tidak menutup lembar peta; pakai dasar polos"); if (kos) { const r = jum / (gw * gh - kos); for (let i = 0; i < z.length; i++) if (bolong[i]) z[i] = r; ingat.push(`Data ketinggian kosong (atau laut) di ${Math.round((kos / z.length) * 100)}% lembar.`); }
    const sg = 7.5 / res, R = Math.ceil(4 * sg), ker = Array.from({ length: 2 * R + 1 }, (_, i) => Math.exp(-((i - R) ** 2) / (2 * sg * sg))), kj = ker.reduce((a, b) => a + b, 0), jep = (v, m) => (v < 0 ? 0 : v > m ? m : v);
    for (const datar of [1, 0]) { const o = new Float32Array(z.length); for (let y = 0; y < gh; y++) for (let x = 0; x < gw; x++) { let t = 0; for (let k = -R; k <= R; k++) t += ker[k + R] * z[datar ? y * gw + jep(x + k, gw - 1) : jep(y + k, gh - 1) * gw + x]; o[y * gw + x] = t / kj; } z = o; }
    if (kos) for (const datar of [1, 0]) { const a = bolong.slice(); for (let y = 0; y < gh; y++) for (let x = 0; x < gw; x++) if (a[y * gw + x]) for (let k = -R; k <= R; k++) bolong[datar ? y * gw + jep(x + k, gw - 1) : jep(y + k, gh - 1) * gw + x] = 1; } // tepi data tercampur isian saat dihaluskan
    let [lo, hi] = P.elevasi ?? []; if (lo == null) { const u = Float32Array.from({ length: Math.floor(z.length / 50) }, (_, i) => z[i * 50]).sort(); lo = Math.floor(u[Math.floor(u.length * 0.02)] / 50) * 50; hi = Math.max(lo + 50, Math.ceil(u[Math.floor(u.length * 0.98)] / 50) * 50); }
    // cahaya barat laut 315°, tinggi 40°, relief ×2, campuran "soft" (sama dengan matplotlib LightSource.shade)
    const az = ((90 - 315) * Math.PI) / 180, al = (40 * Math.PI) / 180, D = [Math.cos(az) * Math.cos(al), Math.sin(az) * Math.cos(al), Math.sin(al)], I = new Float32Array(z.length); let i0 = 9, i1 = -9;
    for (let y = 0; y < gh; y++) for (let x = 0; x < gw; x++) { const i = y * gw + x, xa = Math.max(0, x - 1), xb = Math.min(gw - 1, x + 1), ya = Math.max(0, y - 1), yb = Math.min(gh - 1, y + 1), zx = (2 * (z[y * gw + xb] - z[y * gw + xa])) / ((xb - xa) * res), zy = (2 * (z[ya * gw + x] - z[yb * gw + x])) / ((yb - ya) * res), v = (-zx * D[0] - zy * D[1] + D[2]) / Math.hypot(zx, zy, 1); I[i] = v; if (v < i0) i0 = v; if (v > i1) i1 = v; }
    const c = kanvasBaru(gw, gh), g = c.getContext("2d"), im = g.createImageData(gw, gh), W6 = TL.relief.map((q) => rgb(q).map((v) => v / 255));
    for (let i = 0; i < z.length; i++) { const t = jep((z[i] - lo) / (hi - lo), 1) * (W6.length - 1), k = Math.min(W6.length - 2, t | 0), f = t - k, s = (I[i] - i0) / (i1 - i0 || 1); for (let b = 0; b < 3; b++) { const v = W6[k][b] * (1 - f) + W6[k + 1][b] * f; im.data[i * 4 + b] = bolong[i] ? 255 : jep((2 * s * v + (1 - 2 * s) * v * v) * 0.75 + 0.25, 1) * 255; } im.data[i * 4 + 3] = 255; }
    g.putImageData(im, 0, 0); K.gambar(0, FX, FY, FW, FH, await keGambar(c));
    const ci = Math.max(S / 2000, P.interval_kontur_min ?? 12.5), w2 = gw >> 1, h2 = gh >> 1, z2 = new Float32Array(w2 * h2); let mn = 1e9, mx = -1e9;
    for (let y = 0; y < h2; y++) for (let x = 0; x < w2; x++) { const i = y * 2 * gw + x * 2, v = bolong[i] ? NaN : z[i]; z2[y * w2 + x] = v; if (v < mn) mn = v; if (v > mx) mx = v; }
    const kX = (q) => [FX + ((q[0] * 2 + 0.5) / gw) * FW, FY + FH - ((q[1] * 2 + 0.5) / gh) * FH];
    for (let n = Math.floor(mn / ci / 4) * 4; n * ci <= mx; n++) { const idx = ((n % 4) + 4) % 4 === 0, ls = kontur(z2, w2, h2, n * ci).map((l) => sederhana(l.map(kX), 0.03)); if (!idx) { K.o.push({ z: 1, n: K.o.length, klip: K.klip, t: "p", sub: ls.filter((l) => l.length > 1), tutup: false, garis: TL.kontur, lw: 0.15, alfaGaris: 0.45 }); continue; }
      const tx = String(+(n * ci).toFixed(1)), lb = K.lebar(tx, 4) + 0.7, sub = []; // label indeks di ruas paling lurus, garis diputus di bawahnya
      for (const l of ls) { const J = [0]; for (let i = 1; i < l.length; i++) J.push(J[i - 1] + Math.hypot(l[i][0] - l[i - 1][0], l[i][1] - l[i - 1][1])); const pj = J[J.length - 1]; if (pj < 30) { if (l.length > 1) sub.push(l); continue; }
        const di = (s) => { let i = 1; while (i < J.length - 1 && J[i] < s) i++; const f = (s - J[i - 1]) / (J[i] - J[i - 1] || 1); return [l[i - 1][0] + (l[i][0] - l[i - 1][0]) * f, l[i - 1][1] + (l[i][1] - l[i - 1][1]) * f]; }; let s0 = 0;
        const banyak = Math.max(1, Math.floor(pj / 160)); for (let b = 0; b < banyak; b++) { let ter = null; for (let k = 1; k < 24; k++) { const s = ((b + k / 24) * pj) / banyak, a = s - lb / 2, e = s + lb / 2; if (a < s0 + 2 || e > pj - 2) continue; const A = di(a), B = di(e), lurus = Math.hypot(B[0] - A[0], B[1] - A[1]) / lb, C = [(A[0] + B[0]) / 2, (A[1] + B[1]) / 2]; if (C[0] < FX + 4 || C[0] > FX + FW - 4 || C[1] < FY + 4 || C[1] > FY + FH - 4) continue; if (!ter || lurus > ter.lurus + 0.01) ter = { lurus, a, e, A, B, C }; }
          if (!ter) continue; let r = (Math.atan2(ter.B[1] - ter.A[1], ter.B[0] - ter.A[0]) * 180) / Math.PI; if (r > 90) r -= 180; if (r < -90) r += 180; K.teks(1.1, ...ter.C, tx, 4, { ha: "tengah", rot: r, warna: TL.kontur_indeks, alfa: 0.8 });
          sub.push([di(s0), ...l.filter((_, i) => J[i] > s0 && J[i] < ter.a), ter.A]); s0 = ter.e; }
        sub.push([di(s0), ...l.filter((_, i) => J[i] > s0)]); }
      K.o.push({ z: 1, n: K.o.length, klip: K.klip, t: "p", sub, tutup: false, garis: TL.kontur_indeks, lw: 0.4, alfaGaris: 0.8 }); }
    catat("kontur", ["garis", { garis: TL.kontur_indeks, lw: 0.7 }, `Kontur ${angka(ci)} m (indeks ${angka(4 * ci)} m)`]); if (!P.sumber) demSumber = "DEM: DEMNAS (Badan Informasi Geospasial).";
  } else if (dasar === "citra") {
    kabar("Mengunduh citra satelit…"); const s = await mosaik(alat.sat, bbLL, 17, 150); if (s.ada < s.n) { if (s.ada < s.n * 0.9) throw new Error("Citra satelit belum lengkap terunduh (perlu sinyal)"); ingat.push("Sebagian kecil citra satelit tidak termuat."); }
    const c = kanvasBaru(gw, gh), g = c.getContext("2d"), im = g.createImageData(gw, gh); warp((e, n) => s.px(...U.dari(e, n)), (i, x, y) => { const k = (Math.max(0, Math.min(s.H - 1, Math.round(y))) * s.W + Math.max(0, Math.min(s.W - 1, Math.round(x)))) * 4; for (let b = 0; b < 3; b++) im.data[i * 4 + b] = s.d[k + 3] ? s.d[k + b] * 0.85 + 38.25 : 255; im.data[i * 4 + 3] = 255; });
    g.putImageData(im, 0, 0); K.gambar(0, FX, FY, FW, FH, await keGambar(c)); demSumber = "Citra: Esri World Imagery (Maxar, Earthstar Geographics).";
  } else if (dasar !== "polos") throw new Tolak("dasar harus topografi, citra, atau polos");
  if (P.sungai) try { for (const [km, l] of await (await fetch(alat.dasarProyek + P.sungai)).json()) K.garis(2, l.map(XY), { garis: TL.sungai, lw: +Math.max(0.35, Math.min(1.6, km ** 0.35 * 0.5)).toFixed(2) }); catat("sungai", ["garis", { garis: TL.sungai, lw: 1 }, "Sungai"]); } catch { ingat.push("Garis sungai belum bisa diunduh, jadi tidak tampil."); }
  const ringI = iup.map((r) => r.map(XY)); K.bentuk(3, ringI, { garis: "white", lw: 3 }); K.bentuk(3, ringI, { garis: TL.warna_wiup, lw: 1.5 }); catat("wiup", ["kotak", { isi: "white", garis: TL.warna_wiup, lw: 1.8 }, P.wiup.label]);
  // ---- lapisan
  const namaA = []; // nama area ditulis setelah letak nama titik diketahui, supaya tidak tertutup titik
  for (const L of M.lapisan ?? []) {
    const g = G.area[L.gaya] ?? G.garis[L.gaya]; if (!g) throw new Tolak(`gaya "${L.gaya}" tidak ada di standar`); if (g.label_bebas && !L.label) throw new Tolak(`lapisan ${L.gaya} wajib punya keterangan`); const lab = g.label_bebas ? L.label : P.label_lapisan?.[L.gaya] ?? g.label;
    if (G.area[L.gaya]) { for (const f of L.fitur) for (const p of poligon(f.geometry)) { const R = p.map((r) => r.map(LL)); if (g.isi !== "none") K.bentuk(g.z, R, { isi: g.isi, alfa: g.alfa }); if (g.garis !== "none") { if (g.halo) K.bentuk(3.4, R, { garis: "white", lw: g.halo }); K.bentuk(g.halo ? 3.5 : g.z, R, { garis: g.garis, lw: g.tebal, pola: g.pola, alfaGaris: g.halo ? undefined : 0.8 }); } }
      catat(L.gaya, g.isi === "none" ? ["garis", { garis: g.garis, lw: 0.8, pola: g.pola }, lab] : ["kotak", { isi: g.leg_isi ?? campur(g.isi, g.alfa), garis: g.leg_tepi ?? (g.garis !== "none" ? g.garis : "#555555"), lw: g.leg_tebal ?? Math.max(g.tebal, 0.5) }, lab]);
    } else { for (const f of L.fitur) for (const l of garisGeo(f.geometry)) { const c = sederhana(l.map(LL), 0.08); K.garis(g.z > 4 ? 4 : g.z - 0.1, c, { garis: "white", lw: g.halo }); K.garis(g.z, c, { garis: g.warna, lw: g.tebal, pola: g.pola }); } catat(L.gaya, ["garis", { garis: g.warna, lw: 1.6, pola: g.pola }, lab]); }
    if (L.nama) for (const f of L.fitur) { const t = L.nama(f), p = poligon(f.geometry); if (!t || !p.length) continue; const [x, y] = LL(titikNama(p)), br = String(t).split("\n"); if (g.nama_ukuran) br.forEach((b, i) => K.teks(g.z + 0.1, x, y + ((br.length - 1) / 2 - i) * 2.15, b, g.nama_ukuran, { ha: "tengah", tebal: true, warna: g.nama_warna ?? "#222222", alfa: g.nama_alfa })); else namaA.push({ x, y, br, g, R: p.map((q) => q.map((r) => r.map(LL))) }); }
  }
  // ---- titik: letak nama dari berkas proyek, sisanya otomatis
  const T = new Map(), kunci = (n) => n.toUpperCase().replace(/[^A-Z0-9]/g, ""), LN = Object.fromEntries(Object.entries(P.letak_nama ?? {}).map(([k, v]) => [kunci(k), v])), luar = [];
  for (const t of M.titik ?? []) { if (!G.titik[t.jenis]) throw new Tolak(`jenis titik "${t.jenis}" tidak ada di standar`); if (T.has(t.nama)) throw new Tolak(`titik ganda: ${t.nama}`); const [x, y] = t.x != null ? [t.x, t.y] : U.ke(t.lon, t.lat); if (!(E0 < x && x < E1 && N0 < y && y < N1)) { luar.push(t.nama); continue; } T.set(t.nama, { j: t.jenis, x: X(x), y: Y(y), E: x, N: y, l: LN[kunci(t.nama)] ?? null, nama: `${t.nama} ${M.latar?.[t.nama]?.kode ?? ""}`.trim() }); }
  if (luar.length) ingat.push(`Di luar lembar, tidak tampil: ${luar.join(", ")}.`);
  const kot = [], ku = (n, t, l) => { const f = susunan === "geologi" && ["stasiun", "gps", "air", "sampel"].includes(t.j) ? G.litologi_titik.huruf : G.titik[t.j].huruf, w = t.nama.length * f * 0.56, a = { left: 0, right: -w, center: -w / 2 }[l[2]] + l[0]; return [t.x + a * PT, t.y + (l[1] - f / 2) * PT, t.x + (a + w) * PT, t.y + (l[1] + f / 2) * PT]; }, tab = (a, b) => Math.max(0, Math.min(a[2], b[2]) - Math.max(a[0], b[0])) * Math.max(0, Math.min(a[3], b[3]) - Math.max(a[1], b[1]));
  for (const [n, t] of T) { const r = (Math.sqrt(G.titik[t.j].ukuran) / 2) * PT; kot.push([t.x - r, t.y - r, t.x + r, t.y + r]); if (t.l) kot.push(ku(n, t, t.l)); }
  for (const [n, t] of T) if (!t.l) { const b = Math.sqrt(G.titik[t.j].ukuran) / 2 + 2; let m = 1e99; for (const l of [[b, 0, "left"], [-b, 0, "right"], [0, b + 2, "center"], [0, -b - 2, "center"], [b, 4, "left"], [-b, 4, "right"], [b, -4, "left"], [-b, -4, "right"]]) { const v = kot.reduce((s, q) => s + tab(ku(n, t, l), q), 0); if (v < m - 0.01) { m = v; t.l = l; } } kot.push(ku(n, t, t.l)); }
  // nama area: di dalam areanya di tempat kosong terdekat dari tengah; bila penuh, tepat di luar batasnya
  const NA = G.nama_area[susunan], spasi = NA.ukuran * 0.4135;
  for (const a of namaA) { const w = Math.max(...a.br.map((b) => K.lebar(b, NA.ukuran, { tebal: true }))) / 2 + 0.6, h = (a.br.length * spasi) / 2 + 0.3, kt = (x, y) => [x - w, y - h, x + w, y + h], [x0, y0, x1, y1] = kotakRing(a.R.map((r) => r[0])), milik = (x, y) => dalamPoli(x, y, a.R), lain = namaA.filter((b) => b !== a && b.g !== G.area.brown_soil), calon = [];
    for (let x = x0 - w - 6; x <= x1 + w + 6; x += 1) for (let y = y0 - h - 6; y <= y1 + h + 6; y += 1) { const S = [[x, y], [x - w, y - h], [x + w, y - h], [x - w, y + h], [x + w, y + h], [x, y - h], [x, y + h], [x - w / 2, y - h], [x + w / 2, y - h], [x - w / 2, y + h], [x + w / 2, y + h]], n = S.filter((q) => milik(...q)).length; if (x - w < FX + 1 || x + w > FX + FW - 1 || y - h < FY + 1 || y + h > FY + FH - 1 || S.some((q) => lain.some((b) => dalamPoli(...q, b.R)))) continue;
      const v = kot.reduce((s, q) => s + tab(kt(x, y), q), 0); calon.push([v * 20 + (milik(x, y) ? (S.length - n) * 0.8 : 14 + n * 3) + Math.hypot(x - a.x, y - a.y) * 0.35, x, y]); }
    if (calon.length) [, a.x, a.y] = calon.reduce((p, q) => (q[0] < p[0] ? q : p)); kot.push(kt(a.x, a.y));
    a.br.forEach((b, i) => K.teks(9.5, a.x, a.y + ((a.br.length - 1) / 2 - i) * spasi, b, NA.ukuran, { ha: "tengah", tebal: true, warna: a.g.nama_warna ?? "#222222", alfa: a.g.nama_alfa, halo: NA.halo })); }
  const ha = { left: "kiri", right: "kanan", center: "tengah" }, gayaT = (g) => ({ isi: g.isi, garis: g.tepi, lw: g.tebal });
  const LT = G.litologi_titik, TP = G.tanpa_papan;
  for (const [n, t] of T) { const g = G.titik[t.j], v = M.latar?.[n], a = v && G.latar[v.gaya], lap = susunan === "geologi" && ["stasiun", "gps", "air", "sampel"].includes(t.j); if (v && !a) throw new Tolak(`latar "${v.gaya}" tidak ada di standar`);
    if (a) { const u = (a.ukuran / LT.pembagi_ukuran) * (t.j === "gps" ? LT.kali_gps : 1), tp = v.tanpa_papan; // simbol litologi penuh menggantikan simbol titik; nama + kode satu label
      K.simbol(9.8, a.bentuk, t.x, t.y, u + LT.halo, { isi: "white" }); K.simbol(10, a.bentuk, t.x, t.y, u, { isi: tp ? TP.isi : a.isi, garis: tp ? a.isi : LT.tepi, lw: tp ? TP.tebal : LT.tebal }); catat(v.gaya, ["titik", { bentuk: a.bentuk, s: a.ukuran * LT.kali_legenda, isi: a.isi, garis: "black", lw: 0.6 }, a.label]); if (tp) catat("tanpa_papan", ["titik", { bentuk: TP.leg_bentuk, s: TP.leg, isi: TP.isi, garis: TP.leg_tepi, lw: TP.leg_tebal }, TP.label]);
    } else { K.simbol(g.z, g.bentuk, t.x, t.y, g.ukuran, gayaT(g)); if (g.dalam === "plus") K.simbol(g.z + 0.1, "+", t.x, t.y, 22, { garis: "black", lw: 0.8 }); if (g.dalam === "centang") K.garis(g.z + 0.1, [[-0.62, 0], [-0.2, -0.5], [0.66, 0.6]].map(([a, b]) => [t.x + a, t.y + b]), { garis: "white", lw: 1.1 }); catat(t.j, ["titik", { bentuk: g.bentuk, s: g.leg, ...gayaT(g) }, P.label_titik?.[t.j] ?? g.label]); }
    const [dx, dy, r] = t.l; K.teks(g.z + 1, t.x + dx * PT, t.y + dy * PT, t.nama, lap ? LT.huruf : g.huruf, { ha: ha[r], tebal: lap || g.tebal_huruf, warna: lap ? LT.huruf_warna : g.huruf_warna, halo: t.j === "bor" ? 2 : susunan === "geologi" ? LT.huruf_halo : 1.4 }); }
  for (const [k, n] of Object.entries(M.rig ?? {})) { const c = G.rig[k], t = T.get(n); if (!c) throw new Tolak(`nomor rig ${k} tidak ada di standar`); if (!t) continue; K.simbol(14.4, "o", t.x, t.y, 150, { garis: "white", lw: 3.4 }); K.simbol(14.5, "o", t.x, t.y, 150, { garis: c, lw: 2 });
    const s = `RIG ${k}`, p = 0.28 * 7 * PT, w = K.lebar(s, 7, { tebal: true }) / 2 + p, h = 0.46 * 7 * PT + p, y = t.y + PT * [15, -15, 25].reduce((m, d) => { const v = kot.reduce((s, q) => s + tab([t.x - w, t.y + d * PT - h, t.x + w, t.y + d * PT + h], q), 0); return v < m[0] - 0.01 ? [v, d] : m; }, [1e99, 15])[1], b = p * 0.3; K.bentuk(15, [[[t.x - w + b, y - h], [t.x + w - b, y - h], [t.x + w, y - h + b], [t.x + w, y + h - b], [t.x + w - b, y + h], [t.x - w + b, y + h], [t.x - w, y + h - b], [t.x - w, y - h + b]]], { isi: c, garis: "white", lw: 0.8 }); K.teks(15.1, t.x, y, s, 7, { ha: "tengah", tebal: true, warna: "white" }); catat("posisi", ["titik", { bentuk: "o", s: 70, garis: "#333333", lw: 2 }, `Posisi rig ${M.tanggal_rig ?? ""}`.trim()]); }
  // ---- tabel di pojok yang paling sedikit menutup batas izin
  if (M.tabel) { const t = M.tabel, luas = t.jenis === "luas", Z2 = G.tabel_luas, h = luas ? Z2.tinggi_baris : 4.7, cat = t.catatan ? [t.catatan] : [], B = { tebal: true }, lk = t.kolom.map((k, i) => Math.max(K.lebar(k, 8, B), ...t.baris.map((b) => K.lebar(String(b[i]), 8))) + 5), L = luas ? Z2.lebar : Math.max(lk.reduce((a, b) => a + b, 3), K.lebar(t.judul, 10.5, B) + 6, ...cat.map((c) => K.lebar(c, 6.8, { miring: true }) + 6)), HT = (t.baris.length + (luas ? 2.55 + (cat.length ? 1.75 : 0) : 2.75 + 0.75 * cat.length)) * h;
    if (L > FW * 0.6 || HT > FH * 0.6) throw new Tolak("tabel terlalu besar untuk lembar"); const pj = [[FX + 4, FY + 4], [FX + 4, FY + FH - 4 - HT], [FX + FW - 4 - L, FY + 4], [FX + FW - 4 - L, FY + FH - 4 - HT]], tutup = pj.map(([a, b]) => { let n = 0; for (let i = 0; i < 40; i++) for (let j = 0; j < 40; j++) if (dalamPoli(a + (L * (i + 0.5)) / 40, b + (HT * (j + 0.5)) / 40, [ringI.slice(0, 1)])) n++; return n; }), [x0, y0] = pj[tutup.indexOf(Math.min(...tutup))], y1 = y0 + HT, Q = (x, b, v, pt = 8, o = {}) => K.teks(21, x0 + x, y1 - b * h, v, pt, o);
    if (Math.min(...tutup)) ingat.push("Tabel menutup sebagian batas izin."); K.kotak(20, x0, y0, L, HT, { isi: "white", garis: "black", lw: 0.9 }); Q(3, 0.85, t.judul, 10.5, B);
    if (luas) { const a = Z2.x_nama, b = Z2.x_luas, c = Z2.x_ket, ka = { ha: "kanan" }, n = t.baris.length, gar = (q, w, d) => K.garis(21, [[x0 + 2, y1 - q * h], [x0 + L - 2, y1 - q * h]], { garis: w, lw: d });
      if (t.kolom.length !== 3 || t.baris.some((v) => K.lebar(v[0], 8, B) + K.lebar(v[1], 8, B) > b - a - 2 || K.lebar(v[2], 7.4) > L - c - 2) || cat.some((v) => K.lebar(v, 6.8) > L - 4)) throw new Tolak("isi tabel luas terlalu panjang");
      Q(a, 2, t.kolom[0], 8, B); Q(b, 2, t.kolom[1], 8, { ...B, ...ka }); Q(c, 2, t.kolom[2], 8, B); gar(2.5, "black", 0.7); gar(1.55 + n, "#888888", 0.5); t.baris.forEach((v, j) => { const w = { tebal: j === n - 1 }; Q(a, 3.05 + j, v[0], 8, w); Q(b, 3.05 + j, v[1], 8, { ...w, ...ka }); Q(c, 3.05 + j, v[2], 7.4); }); cat.forEach((v) => Q(3, n + 3.45, v, 6.8, { miring: true }));
    } else { let x = 3; t.kolom.forEach((c, i) => { const num = t.baris.every((b) => /^[-–\d.,%*]+$/.test(String(b[i]))), px = num ? x + lk[i] - 4 : x, o = { ha: num ? "kanan" : "kiri" }; Q(px, 1.95, c, 8, { ...o, tebal: true }); t.baris.forEach((b, j) => Q(px, 3 + j, b[i], 8, o)); x += lk[i]; });
    K.garis(21, [[x0 + 2, y1 - 2.45 * h], [x0 + L - 2, y1 - 2.45 * h]], { garis: "black", lw: 0.7 }); cat.forEach((c, j) => Q(3, t.baris.length + 2.75 + 0.75 * j, c, 6.8, { miring: true })); } }
  // ---- bingkai koordinat
  const u = iv.utm, M1 = TL.warna_utm, tg = { ha: "tengah" }, naik = (a, b, s) => { const o = []; for (let v = Math.ceil(a / s); v * s < b; v++) o.push(v * s); return o; }, xs = naik(E0, E1, u), ys = naik(N0, N1, u); for (const x of xs) for (const y of ys) K.simbol(7, "+", X(x), Y(y), 34, { garis: "black", lw: 0.7 });
  const st = iv.geo / 3600, los = sudut.map((q) => q[0]), las = sudut.map((q) => q[1]), lo0 = Math.min(...los), lo1 = Math.max(...los), la0 = Math.min(...las), la1 = Math.max(...las), dms = (v, h) => { const q = Math.round(Math.abs(v) * 3600), d2 = (n) => String(n).padStart(2, "0"); return `${Math.floor(q / 3600)}°${d2(Math.floor((q % 3600) / 60))}′${d2(q % 60)}″ ${h[v >= 0 ? 0 : 1]}`; }, L30 = (a, b, f) => Array.from({ length: 30 }, (_, i) => XY(f(a + ((b - a) * i) / 29))), pot = (l, k, v) => { for (let i = 1; i < l.length; i++) { const a = l[i - 1], b = l[i]; if ((a[k] - v) * (b[k] - v) <= 0 && a[k] !== b[k]) return a[1 - k] + ((b[1 - k] - a[1 - k]) * (v - a[k])) / (b[k] - a[k]); } return NaN; }, lab = [];
  for (const v of naik(lo0, lo1, st)) { const l = L30(la0 - st / 4, la1 + st / 4, (q) => U.ke(v, q)); K.garis(6, l, { garis: TL.warna_geografis, lw: 0.5 }); for (const [y, d] of [[FY + FH, 1], [FY, -1]]) { const x = pot(l, 1, y); if (x > FX + 8 && x < FX + FW - 8) lab.push([x, y + d * 5.3, dms(v, ["BT", "BB"]), 0]); } }
  for (const v of naik(la0, la1, st)) { const l = L30(lo0 - st / 4, lo1 + st / 4, (q) => U.ke(q, v)); K.garis(6, l, { garis: TL.warna_geografis, lw: 0.5 }); for (const [x, d] of [[FX, -1], [FX + FW, 1]]) { const y = pot(l, 0, x); if (y > FY + 8 && y < FY + FH - 8) lab.push([x + d * 4.6, y, dms(v, ["LU", "LS"]), 90]); } }
  K.klip = null; for (const [x, y, t, r] of lab) K.teks(6, x, y, t, 6, { ...tg, rot: r });
  for (const e of xs) for (const [y, d] of [[FY + FH, 1], [FY, -1]]) { K.garis(20, [[X(e), y], [X(e), y - d * 2]], { garis: "black", lw: 0.8 }); K.teks(20, X(e), y + d * 2.1, String(e), 6.3, { ...tg, warna: M1 }); }
  for (const n of ys) for (const [x, d] of [[FX, -1], [FX + FW, 1]]) { K.garis(20, [[x, Y(n)], [x - d * 2, Y(n)]], { garis: "black", lw: 0.8 }); K.teks(20, x + d * 1.5, Y(n), String(n), 6.3, { ...tg, rot: 90, warna: M1 }); }
  K.kotak(30, FX, FY, FW, FH, { garis: "black", lw: 1.6 });
  // ---- panel keterangan (y = mm dari tepi atas kertas)
  kabar("Menyusun etiket dan peta situasi…"); const Z = 40, c = PX + PW / 2, yy = (y) => H - y, TX = (x, y, t, pt = 6.5, maks = 0, o = {}) => { if (maks && K.lebar(String(t ?? ""), pt, o) > maks) throw new Tolak(`teks terlalu panjang untuk panel: "${t}"`); K.teks(Z + 1, x, yy(y), t ?? "", pt, o); }, tb = { ha: "tengah", tebal: true }, hr = (y) => K.garis(Z, [[PX, yy(y)], [PX + PW, yy(y)]], { garis: "black", lw: 0.9 });
  K.kotak(Z, PX, FY, PW, FH, { isi: "white", garis: "black", lw: 2 }); for (const y of [48.9, 74.5, 187.9, 192.5, 228.7, 232, 264.5, 269.6, 274.6]) hr(y); K.garis(Z, [[c, yy(274.6)], [c, FY]], { garis: "black", lw: 0.9 });
  const lg = await Promise.all((P.logo ?? ["terra"]).slice(0, 3).map(async (f) => { const r = f === "terra" ? null : await fetch(alat.dasarProyek + f); if (r && !r.ok) throw new Error(`Logo ${f} belum bisa diunduh (perlu sinyal)`); const b = await createImageBitmap(r ? await r.blob() : std.terra), q = kanvasBaru(b.width * 2, b.height * 2), g = q.getContext("2d"); g.fillStyle = "#fff"; g.fillRect(0, 0, q.width, q.height); g.imageSmoothingQuality = "high"; g.drawImage(b, 0, 0, q.width, q.height); return { im: await keGambar(q, 0.95), r: b.width / b.height }; }));
  const uk = lg.map(({ r }) => { const h = r < 1.6 ? 12.6 : 10.2, f = Math.min(1, 28 / (h * r)); return [h * r * f, h * f]; }), tot = uk.reduce((s, q) => s + q[0], 5 * (uk.length - 1)), fs = Math.min(1, 69 / tot); let lx = c - (tot * fs) / 2; lg.forEach(({ im }, i) => { const [w, h] = uk[i]; K.gambar(Z, lx, H - 21.4 - (h * fs) / 2, w * fs, h * fs, im); lx += (w + 5) * fs; });
  TX(c, 31.4, M.judul.toUpperCase(), 13, 72, tb); TX(c, 36.3, M.subjudul, 7.6, 72, tg);
  TX(c, 52.5, "U", 8.5, 0, tb); for (const [d, f] of [[-2, "black"], [2, "white"]]) K.bentuk(Z + 1, [[[c, yy(54.6)], [c + d, yy(62)], [c, yy(60.6)]]], { isi: f, garis: "black", lw: 0.6 }); TX(c, 64.4, `Skala 1:${ribu(S)}`, 10.5, 0, tb);
  const b = iv.batang, bx = (a) => c + (a - b[b.length - 1] / 2) / mm; for (let i = 0; i < b.length - 1; i++) K.kotak(Z + 1, bx(b[i]), yy(71), bx(b[i + 1]) - bx(b[i]), 0.9, { isi: i % 2 ? "white" : "black", garis: "black", lw: 0.6 }); b.forEach((a) => TX(bx(a), 68.5, ribu(a), 6, 0, tg)); TX(c, 72.7, "Meter", 6, 0, tg);
  catat("grid_geografis", ["garis", { garis: "#8a8a8a", lw: 0.6 }, `Grid geografis (${teksGeo(iv.geo)})`]); catat("grid_utm", ["titik", { bentuk: "+", s: 30, garis: "black", lw: 0.8 }, `Grid UTM (${ribu(iv.utm)} m)`]);
  const kel = G.susunan[susunan].map(([g, l]) => [g, l.filter((q) => leg.has(q)).map((q) => leg.get(q))]).filter((q) => q[1].length), hilang = [...leg.keys()].filter((q) => !G.susunan[susunan].some(([, l]) => l.includes(q))); if (hilang.length) throw new Tolak(`keterangan tanpa kelompok di standar: ${hilang.join(", ")}`);
  TX(PX + 1.6, 77.8, "KETERANGAN", 9, 0, { tebal: true }); const dy = Math.min(3.5, (187.9 - 80.4 - 13.5 - kel.length * 4.2) / kel.reduce((s, q) => s + q[1].length, 0)); if (dy < 2.7) throw new Tolak("keterangan terlalu banyak untuk satu lembar; kurangi lapisan atau pecah jadi dua peta"); let y = 80.4;
  for (const [nm, isi] of kel) { y += 2.3; TX(PX + 1.6, y, nm, 7.6, 0, { tebal: true }); y += 1.9 + dy / 2 - 0.2; for (const [j, g, t] of isi) { if (j === "kotak") K.kotak(Z + 1, PX + 2.9, yy(y) - 1.15, 7.7, 2.3, g); else if (j === "garis") K.garis(Z + 1, [[PX + 2.9, yy(y)], [PX + 10.6, yy(y)]], g); else { const { bentuk, s, ...o } = g; K.simbol(Z + 1, bentuk, PX + 6.75, yy(y), s, o); } TX(PX + 12.5, y, t, 6.5, 61.5); y += dy; } y -= dy / 2 - 0.1; }
  y += 2.6; for (const [a, z] of [["Sistem Koordinat", `UTM Zona ${zona} ${sel ? "S" : "N"}`], ["Datum", "WGS 1984"], ["Proyeksi", "Transverse Mercator"], ["Satuan", "Meter"]]) { [[2.9, a], [20, ":"], [21.6, z]].forEach(([x, t]) => TX(PX + x, y, t, 6.1, 0, { tebal: true, miring: true })); y += 2.7; }
  // peta situasi
  TX(PX + 1.6, 190.3, "Peta Situasi", 8.8, 0, { tebal: true }); const [ilo, ila] = U.dari((ix0 + ix1) / 2, (iy0 + iy1) / 2), kf = P.situasi?.kabupaten ? std.kab.features.filter((f) => f.properties.nama === P.situasi.kabupaten) : std.kab.features.filter((f) => dalamPoli(ilo, ila, poligon(f.geometry)));
  if (kf.length !== 1) throw new Tolak("kabupaten lokasi izin tidak ditemukan di peta situasi"); const KB = kf[0], kp = poligon(KB.geometry), kb = kotakRing(kp.map((p) => p[0])); if (!(kb[0] - 0.1 < ilo && ilo < kb[2] + 0.1 && kb[1] - 0.1 < ila && ila < kb[3] + 0.1)) throw new Tolak(`lokasi izin tidak berada di ${KB.properties.nama}`);
  const pl = P.situasi?.pulau ?? Object.entries(std.pulau).filter(([, e]) => e[0] < ilo && ilo < e[2] && e[1] < ila && ila < e[3]).sort((p, q) => Math.hypot((p[1][0] + p[1][2]) / 2 - ilo, (p[1][1] + p[1][3]) / 2 - ila) - Math.hypot((q[1][0] + q[1][2]) / 2 - ilo, (q[1][1] + q[1][3]) / 2 - ila))[0]?.[0]; if (!std.pulau[pl]) throw new Tolak("pulau lokasi izin tidak ada di standar");
  const ARAH = { Central: "Tengah", North: "Utara", South: "Selatan", West: "Barat", East: "Timur", Southeast: "Tenggara" }, namaProv = (n) => ({ "Bangka-Belitung Islands": "Kepulauan Bangka Belitung", "Riau Islands": "Kepulauan Riau", "Special Region of Yogyakarta": "Daerah Istimewa Yogyakarta", "Jakarta Special Capital Region": "DKI Jakarta" })[n] ?? n.replace(/^(\w+) (.+)$/, (a, b, c) => (ARAH[b] ? `${c} ${ARAH[b]}` : a)).replace("Java", "Jawa").replace("Sumatra", "Sumatera");
  const PV = std.prov.features.find((f) => f.properties.negara === "Indonesia" && dalamPoli(ilo, ila, poligon(f.geometry))), nk = (/^Kota /.test(KB.properties.nama) ? "" : "Kabupaten ") + KB.properties.nama;
  (P.lokasi ?? [P.wiup.label.toUpperCase(), `${nk}${PV?.properties.nama ? ", " + namaProv(PV.properties.nama) : ""}`.toUpperCase()]).slice(0, 3).forEach((t, i) => TX(c, 39.7 + i * 3.3, t, 7.2, 72, tb));
  const rk = Math.max(kb[2] - kb[0], kb[3] - kb[1]) * 0.6, mx = (kb[0] + kb[2]) / 2, my = (kb[1] + kb[3]) / 2, kk = [mx - rk, my - rk, mx + rk, my + rk], SB = 33.6, sy = H - 228 + 0.6;
  for (const [sx, e] of [[339.6, std.pulau[pl]], [375.6, kk]]) { const sk = SB / (e[2] - e[0]), kf2 = SB / (e[3] - e[1]), pp = ([a, d]) => [sx + (a - e[0]) * sk, sy + (d - e[1]) * kf2]; K.klip = [sx, sy, SB, SB]; K.kotak(Z + 1, sx, sy, SB, SB, { isi: "#dceaf5" });
    const area = (f, isi, garis, lw) => { const R = []; for (const p of poligon(f.geometry)) { const q = kotakRing([p[0]]); if (q[2] < e[0] || q[0] > e[2] || q[3] < e[1] || q[1] > e[3]) continue; for (const r of p) { const l = sederhana(r.map(pp), 0.03); if (l.length > 3) R.push(l); } } K.bentuk(Z + 1, R, { isi, garis, lw }); };
    for (const f of std.prov.features) if (f.properties.negara !== "Indonesia") area(f, "#e6e6e6", "#aaaaaa", 0.25); for (const f of std.kab.features) area(f, "#f4f0ea", "#aaaaaa", 0.25); if (PV) area(PV, "#ead9b8", "#6b5a35", 0.5); area(KB, "#c98b4a", "black", 0.6);
    const s = rk * 0.055, [k0, k1, k2, k3] = sx < 360 ? kk : [ilo - s, ila - s, ilo + s, ila + s], [a0, b0] = pp([k0, k1]), [a1, b1] = pp([k2, k3]); K.kotak(Z + 2, a0, b0, a1 - a0, b1 - b0, { garis: "#e00000", lw: sx < 360 ? 1.2 : 1.3 });
    if (sx > 360) { const [nx0, ny] = pp(P.situasi?.letak_nama ?? letakKab(std.kab.features, kp, [k0, k1, k2, k3], kk, rk)), kota = /^Kota /.test(KB.properties.nama), lw = K.lebar(KB.properties.nama.replace(/^Kota /, ""), 6) / 2 + 0.6, nx = Math.max(sx + lw, Math.min(sx + SB - lw, nx0)); /* nama panjang tidak terpotong bingkai */ [kota ? "Kota" : "Kab.", KB.properties.nama.replace(/^Kota /, "")].forEach((t, i) => K.teks(Z + 4, nx, ny + (i ? -1.22 : 1.22), t, 6, { ha: "tengah", halo: 2 })); }
    K.klip = null; K.kotak(Z + 3, sx, sy, SB, SB, { garis: "black", lw: 0.8 }); }
  TX(PX + 19.1, 230.4, (/^(Sulawesi|Sumatera|Jawa|Kalimantan|Papua)$/.test(pl) ? "Pulau " : "") + pl, 6.8, 0, { ha: "tengah", miring: true }); TX(PX + 55.1, 230.4, nk, 6.8, 37, { ha: "tengah", miring: true });
  const bungkus = (l) => l.flatMap((t) => { const o = []; let k = ""; for (const w of String(t).split(/\s+/)) { const n = (k + " " + w).trim(); if (K.lebar(n, 5.8) > PW - 3.4 && k) { o.push(k); k = w; } else k = n; } return k ? [...o, k] : o; }), sb = bungkus([...(M.sumber ?? []), ...(P.sumber ?? []).map((s) => (dasar === "topografi" ? s : s.replace(/\s*DEM:.*$/, ""))).filter(Boolean), ...(demSumber ? [demSumber] : []), "Peta situasi: geoBoundaries (Runfola dkk., 2020), Natural Earth."]), ct = bungkus(M.catatan ?? []), y2 = 236.6 + 2.55 * sb.length + 1.6, akhir = ct.length ? y2 + 2 + 2.55 * ct.length : y2 - 1.6, bi = { tebal: true, miring: true };
  if (akhir > 264.5) throw new Tolak(`sumber + catatan kelebihan ${Math.ceil((akhir - 264.5) / 2.55)} baris; ringkas teksnya`); TX(PX + 1.6, 234.6, "Sumber data :", 7.2, 0, bi); sb.forEach((t, i) => TX(PX + 1.6, 237.6 + 2.45 * i, t, 5.8)); if (ct.length) { TX(PX + 1.6, y2, "Catatan :", 7.2, 0, bi); ct.forEach((t, i) => TX(PX + 1.6, y2 + 3 + 2.45 * i, t, 5.8)); }
  const [th, bl, hr2] = M.tanggal.split("-"); TX(PX + 1.6, 267.1, `Tanggal : ${hr2}-${bl}-${th}${M.revisi ? ` (rev ${M.revisi})` : ""}`, 7.4); TX(PX + 1.6, 272.2, `Dibuat oleh : ${M.dibuat ?? ""}`, 7.4, 72); TX(PX + 1.6, 277.5, `Lembar : ${M.lembar || "1/1"}`, 7.4); TX(PX + 1.6, 281.5, "Kertas  : A3", 7.4); TX(c + 1.6, 277.5, `Diperiksa oleh : ${M.diperiksa ?? ""}`, 7.4, 35); TX(c + 1.6, 281.5, `Disetujui oleh : ${M.disetujui ?? ""}`, 7.4, 35);
  // ---- keluar
  kabar("Menulis PDF…"); const gp = [[E0, N0], [E0, N1], [E1, N1], [E1, N0]].map((q) => { const [a, d] = U.dari(q[0], q[1]); return `${d.toFixed(9)} ${a.toFixed(9)}`; }).join(" "), nmz = `WGS 84 / UTM zone ${zona}${sel ? "S" : "N"}`;
  const wkt = `PROJCS["${nmz}",GEOGCS["WGS 84",DATUM["WGS_1984",SPHEROID["WGS 84",6378137,298.257223563,AUTHORITY["EPSG","7030"]],AUTHORITY["EPSG","6326"]],PRIMEM["Greenwich",0,AUTHORITY["EPSG","8901"]],UNIT["degree",0.0174532925199433,AUTHORITY["EPSG","9122"]],AUTHORITY["EPSG","4326"]],PROJECTION["Transverse_Mercator"],PARAMETER["latitude_of_origin",0],PARAMETER["central_meridian",${zona * 6 - 183}],PARAMETER["scale_factor",0.9996],PARAMETER["false_easting",500000],PARAMETER["false_northing",${sel ? 10000000 : 0}],UNIT["metre",1,AUTHORITY["EPSG","9001"]],AXIS["Easting",EAST],AXIS["Northing",NORTH],AUTHORITY["EPSG","${epsg}"]]`;
  const vp = `<</Type/Viewport/BBox[${[FX, FY, FX + FW, FY + FH].map((v) => (v / PT).toFixed(3)).join(" ")}]/Name(Peta)/Measure<</Type/Measure/Subtype/GEO/Bounds[0 0 0 1 1 1 1 0]/LPTS[0 0 0 1 1 1 1 0]/GPTS[${gp}]/PDU[/M/SQM/DEG]/GCS<</Type/PROJCS/EPSG ${epsg}/WKT(${wkt})>>>>>>`;
  const judul = M.judul.toLowerCase().replace(/[^a-z0-9]+/g, " ").trim().replace(/(^| )\w/g, (x) => x.toUpperCase()).replace(/ /g, "_").replace(/^Peta_/, ""), nama = `Peta_${judul}_A3_${P.kode}_${hr2}${BULAN[+bl - 1]}${th}${M.revisi ? `_rev${M.revisi}` : ""}`;
  const pdf = await K.pdf(W, H, vp, { Title: `${M.judul} - ${P.kode}`, Creator: "Standar Peta A3", Producer: "X-Terra", StandarPetaA3: `${std.versi} ${std.sidik}`, Skala: S, EPSG: epsg });
  return { nama, pdf, S, ingat, svg: (css) => K.svg(W, H, css), titik: T };
}
const b64 = (u) => { let s = ""; for (let i = 0; i < u.length; i += 32768) s += String.fromCharCode(...u.subarray(i, i + 32768)); return btoa(s); };
export async function hurufCSS() { const { H } = await muatStandar(); return Object.entries(H).map(([k, f]) => `@font-face{font-family:CaladeaA3;src:url(data:font/ttf;base64,${b64(f.buf)});font-weight:${/b/.test(k) ? 700 : 400};font-style:${/i/.test(k) ? "italic" : "normal"}}`).join(""); }
// SVG → PNG 200 dpi (seperti keluaran PNG plugin)
export async function keSVGurl(h) { return URL.createObjectURL(new Blob([h.svg(await hurufCSS())], { type: "image/svg+xml" })); }
export async function kePNG(h, dpi = 200) { const u = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(h.svg(await hurufCSS())), im = new Image(); await new Promise((r, x) => { im.onload = r; im.onerror = () => x(new Error("Gambar tidak bisa dibuat di browser ini")); im.src = u; });
  const c = kanvasBaru(Math.round((420 / 25.4) * dpi), Math.round((297 / 25.4) * dpi)), g = c.getContext("2d"); g.fillStyle = "#fff"; g.fillRect(0, 0, c.width, c.height); g.drawImage(im, 0, 0, c.width, c.height); await new Promise((r) => setTimeout(r, 300)); g.drawImage(im, 0, 0, c.width, c.height); return new Promise((r) => c.toBlob(r, "image/png")); }
