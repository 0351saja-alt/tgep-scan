import { createClient } from "./vendor/supabase.js";
import { SUPABASE_URL, SUPABASE_KEY } from "./config.js";
const sb = createClient(SUPABASE_URL, SUPABASE_KEY, { auth: { persistSession: false } });
const $ = (s) => document.querySelector(s);
const esc = (x) => String(x ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
let PJ = [];
const multi = () => $("#rl").value === "geologist";   // wellsite bisa mengawasi lebih dari satu rig
const isiRig = () => {
  const p = PJ.find((x) => x.code === $("#pj").value), rs = p?.rigs ?? [], t = multi() ? "checkbox" : "radio";
  $("#rgLbl").textContent = multi() ? "Rig (boleh lebih dari satu)" : "Rig";
  $("#rgBox").innerHTML = rs.map((r) => `<label style="flex:0;white-space:nowrap;margin:0"><input type="${t}" name="rg" value="${esc(r)}" style="width:auto"> ${esc(r)}</label>`).join("") || `<span class="muted">${p ? "proyek tanpa rig" : "pilih proyek dulu"}</span>`;
};
// v.177: link daftar khusus proyek — daftar.html?proyek=KODE → proyek terkunci (pendaftar hanya untuk proyek itu)
const PJ_LINK = (new URLSearchParams(location.search).get("proyek") || "").trim().toUpperCase();
sb.rpc("daftar_proyek").then(({ data }) => {
  PJ = data ?? [];
  if (PJ_LINK && !PJ.some((p) => p.code === PJ_LINK)) PJ.push({ code: PJ_LINK, nama: "Proyek " + PJ_LINK, rigs: [] });
  $("#pj").innerHTML = `<option value="">— pilih proyek —</option>` + PJ.map((p) => `<option value="${esc(p.code)}">${esc(p.nama)} (${esc(p.code)})</option>`).join("");
  if (PJ_LINK) { $("#pj").value = PJ_LINK; $("#pj").disabled = true; const p = PJ.find((x) => x.code === PJ_LINK);
    const bn = document.createElement("div"); bn.className = "card"; bn.style.background = "#DCEFE4"; bn.innerHTML = `<b>Pendaftaran tim proyek ${esc(p?.nama ?? PJ_LINK)} (${esc(PJ_LINK)})</b><br><span class="muted">Akun dari link ini hanya untuk proyek ini. Sudah punya akun X-Terra dari proyek lain? Jangan daftar ulang; minta admin menambahkan akses proyek ini ke akun Anda.</span>`;
    $("#app").prepend(bn); document.querySelectorAll('a[href="./"]').forEach((x) => (x.href = "./?proyek=" + encodeURIComponent(PJ_LINK))); }
  else if (PJ.length === 1) $("#pj").value = PJ[0].code;
  isiRig();
});
$("#pj").onchange = isiRig;
const umum = () => $("#rl").value === "admin";   // v.160: General admin memilih proyek sendiri di aplikasi (semua proyek)
const aturPeran = () => { const kl = ["client", "admin_lapangan", "admin", "database"].includes($("#rl").value); ["#rgLbl", "#rgBox", "#rgTip"].forEach((id) => ($(id).style.display = kl ? "none" : ""));
  $("#pjLbl").innerHTML = umum() ? `Proyek utama <span class="muted">(opsional — General admin dapat membuka semua proyek)</span>` : `Nama proyek * <span class="muted">(daftar disiapkan admin)</span>`;
  $("#pjTip").textContent = umum() ? "General admin memilih proyek di kepala aplikasi. Peran ini hanya dapat disetujui Owner." : "Setelah disetujui, akun Anda hanya melihat data dan peta proyek ini; proyek tidak bisa diubah sendiri."; isiRig(); };
$("#rl").addEventListener("change", aturPeran); aturPeran();
$("#go").onclick = async () => {
  const v = (id) => $(id).value.trim();
  const d = { full_name: v("#fn"), phone: v("#ph"), company: v("#co"), position: v("#po"), requested_role: $("#rl").value, reason: v("#rs") };
  if (PJ.length && !$("#pj").value && !umum()) return ($("#e").textContent = "Pilih nama proyek tempat Anda bertugas. Bila proyek belum ada di daftar, hubungi admin.");
  if ($("#pj").value) { d.project = $("#pj").value; d.rigs = ["client", "admin_lapangan", "admin", "database"].includes($("#rl").value) ? [] : [...document.querySelectorAll('[name="rg"]:checked')].map((x) => x.value); }
  const email = v("#em").toLowerCase(), pw = $("#pw").value;
  if (!d.full_name || !email || !d.phone || !d.company || !d.position) return ($("#e").textContent = "Lengkapi semua kolom bertanda *.");
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return ($("#e").textContent = "Format email tidak benar.");
  if (pw.length < 8) return ($("#e").textContent = "Kata sandi minimal 8 karakter.");
  if (pw !== $("#pw2").value) return ($("#e").textContent = "Ulangan kata sandi tidak sama.");
  $("#go").disabled = true; $("#e").textContent = "";
  const { error } = await sb.auth.signUp({ email, password: pw, options: { data: d, emailRedirectTo: new URL("./", location.href).href } });
  $("#go").disabled = false;
  if (error) return ($("#e").textContent = /registered|exists/i.test(error.message) ? "Email ini sudah terdaftar. Silakan masuk. Bila akun Anda dinonaktifkan admin, hubungi admin agar pendaftaran Anda ditinjau ulang." : /not allowed|disabled/i.test(error.message) ? "Pendaftaran sedang ditutup admin." : error.message);
  try { localStorage.removeItem("aksesDicabut"); } catch {}
  location.href = "./?daftar=ok&email=" + encodeURIComponent(email) + (PJ_LINK ? "&proyek=" + encodeURIComponent(PJ_LINK) : "");
};
