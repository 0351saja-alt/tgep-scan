// Dijalankan di setiap halaman sebelum kode X-Terra: unduhan (blob) dan cetak tidak didukung WebView, jadi diteruskan ke Android.
(() => {
  if (window.__xt) return; window.__xt = true;
  let atas = null; try { atas = window.top !== window && window.top.__xtUnduh ? window.top : null; } catch {}
  const kirim = (o) => window.XTAndroid?.postMessage(JSON.stringify(o));
  let no = 0;
  const unduh = atas ? atas.__xtUnduh : async (url, nama) => {
    const id = Date.now() + "-" + ++no, janji = fetch(url); // fetch dimulai sekarang, sebelum URL sempat dicabut
    try {
      const b = await (await janji).blob(), POT = 3 * 256 * 1024;
      kirim({ t: "mulai", id, nama: nama || "", tipe: b.type || "" });
      for (let i = 0; i < b.size; i += POT) {
        const d = await new Promise((ok, no) => { const r = new FileReader(); r.onload = () => ok(r.result.slice(r.result.indexOf(",") + 1)); r.onerror = () => no(r.error); r.readAsDataURL(b.slice(i, i + POT)); });
        kirim({ t: "isi", id, d });
      }
      kirim({ t: "selesai", id });
    } catch (e) { kirim({ t: "gagal", id, pesan: String(e?.message ?? e) }); }
  };
  const lokal = (a) => a.hasAttribute("download") && /^(blob|data):/i.test(a.href);
  const klik = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () { if (lokal(this)) unduh(this.href, this.download); else klik.call(this); };
  document.addEventListener("click", (e) => { const a = e.composedPath().find((x) => x instanceof HTMLAnchorElement); if (a && lokal(a) && !e.defaultPrevented) { e.preventDefault(); unduh(a.href, a.download); } });
  // ukuran halaman dari aturan @page dokumen (A4, A3 lanskap, 16:9)
  const ukuran = (d) => { let u = ""; for (const s of d.querySelectorAll("style")) { const m = [...s.textContent.matchAll(/@page[^{]*\{[^}]*?size:\s*([^;}]+)/g)].pop(); if (m) u = m[1].trim(); } return u; };
  let pulih = null;
  const cetak = atas ? atas.__xtCetak : (w) => {
    pulih?.(); pulih = null;
    if (w && w !== window) { // cetak isi bingkai pratinjau: hanya bingkai itu yang tampil di kertas
      const f = w.frameElement, gaya = f.getAttribute("style"), st = document.createElement("style"), jalur = [];
      for (let x = f; x && x !== document.body; x = x.parentElement) { x.setAttribute("data-xtc", ""); jalur.push(x); }
      st.textContent = "@media print{body *:not([data-xtc]){display:none!important}[data-xtc]{display:block!important;position:static!important;margin:0!important;padding:0!important;border:0!important;overflow:visible!important;max-height:none!important}}";
      document.head.append(st); f.style.width = "100%"; f.style.height = w.document.documentElement.scrollHeight + "px";
      pulih = () => { st.remove(); jalur.forEach((x) => x.removeAttribute("data-xtc")); gaya === null ? f.removeAttribute("style") : f.setAttribute("style", gaya); };
    }
    kirim({ t: "cetak", ukuran: ukuran((w ?? window).document), judul: (w ?? window).document.title || document.title });
  };
  window.print = () => cetak(window);
  if (!atas) { window.__xtUnduh = unduh; window.__xtCetak = cetak; window.__xtCetakSelesai = () => { pulih?.(); pulih = null; window.dispatchEvent(new Event("afterprint")); }; }
})();
