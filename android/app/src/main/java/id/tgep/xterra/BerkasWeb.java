package id.tgep.xterra;

import android.content.Context;
import android.net.Uri;
import android.os.SystemClock;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.*;
import java.util.concurrent.*;
import java.util.regex.*;

/**
 * Berkas aplikasi web: versi terbaru dari internet bila ada sinyal, selain itu salinan di HP.
 * Urutan salinan: unduhan terakhir (files/web), lalu berkas bawaan APK (assets/web). Jadi aplikasi terbuka
 * tanpa sinyal sejak pertama dipasang, dan pembaruan web tetap sampai tanpa memasang APK baru.
 */
final class BerkasWeb {
  static final String HOST = "0351saja-alt.github.io", AKAR = "/tgep-scan/", ALAMAT = "https://" + HOST + AKAR;
  private static final long TUNGGU_MS = 2500, LEWATI_MS = 20000; // lebih pendek dari batas 3 detik di sw.js
  private final Context ctx; private final File dir; private final Set<String> bawaan = new HashSet<>();
  private final ExecutorService kerja = Executors.newFixedThreadPool(6);
  private final ConcurrentHashMap<String, Object> kunci = new ConcurrentHashMap<>();
  private volatile long lambatSampai = 0;

  BerkasWeb(Context c) {
    ctx = c.getApplicationContext(); dir = new File(ctx.getFilesDir(), "web");
    try (BufferedReader r = new BufferedReader(new InputStreamReader(ctx.getAssets().open("web-daftar.txt"), StandardCharsets.UTF_8))) {
      for (String s; (s = r.readLine()) != null; ) if (!s.isEmpty()) bawaan.add(s);
    } catch (IOException e) { throw new IllegalStateException("Berkas bawaan aplikasi tidak ada", e); }
    // APK baru membawa versi web yang sama/lebih baru daripada unduhan terakhir -> unduhan lama dibuang agar versinya tidak bercampur
    if (dir.exists() && versi(aliran(true, "sw.js")) >= versi(aliran(false, "sw.js"))) hapus(dir);
  }

  /** null = biarkan WebView mengambil sendiri (peta, dokumen, server data). */
  WebResourceResponse jawab(WebResourceRequest q) {
    Uri u = q.getUrl();
    if (!"GET".equals(q.getMethod()) || !"https".equals(u.getScheme()) || !HOST.equals(u.getHost())) return null;
    String p = u.getPath(); if (p == null || !p.startsWith(AKAR)) return null;
    String rel = p.substring(AKAR.length()); if (rel.isEmpty()) rel = "index.html";
    if (!bawaan.contains(rel)) return null;
    for (String h : q.getRequestHeaders().keySet()) if ("range".equalsIgnoreCase(h)) return null;
    InputStream in = ambil(rel);
    if (in == null) return null;
    Map<String, String> h = new HashMap<>(); h.put("Cache-Control", "no-cache"); h.put("Access-Control-Allow-Origin", "*");
    String m = mime(rel); boolean teks = m.startsWith("text/") || m.endsWith("json") || m.endsWith("javascript");
    return new WebResourceResponse(m, teks ? "utf-8" : null, 200, "OK", h, in);
  }

  private InputStream ambil(String rel) {
    if (SystemClock.elapsedRealtime() >= lambatSampai) {
      Future<?> f = kerja.submit(() -> { perbarui(rel); return null; });
      try { f.get(TUNGGU_MS, TimeUnit.MILLISECONDS); lambatSampai = 0; }
      catch (TimeoutException e) { lambatSampai = SystemClock.elapsedRealtime() + LEWATI_MS; } // sinyal semu: unduhan diteruskan di belakang layar
      catch (InterruptedException | ExecutionException ignored) { } // tanpa sinyal: pakai salinan di HP
    }
    InputStream in = aliran(false, rel);
    return in != null ? in : aliran(true, rel);
  }

  private void perbarui(String rel) throws IOException {
    synchronized (kunci.computeIfAbsent(rel, k -> new Object())) {
      File f = new File(dir, rel), tag = new File(dir, rel + ".etag");
      HttpURLConnection c = (HttpURLConnection) new URL(ALAMAT + rel).openConnection();
      try {
        c.setConnectTimeout(8000); c.setReadTimeout(15000); c.setUseCaches(false);
        if (f.exists() && tag.exists()) c.setRequestProperty("If-None-Match", baca(new FileInputStream(tag)));
        if (c.getResponseCode() != 200) { if (c.getResponseCode() == 304) return; throw new IOException("HTTP " + c.getResponseCode()); }
        f.getParentFile().mkdirs();
        File t = new File(dir, rel + ".unduh");
        try (InputStream in = c.getInputStream(); OutputStream out = new FileOutputStream(t)) { salin(in, out); }
        tag.delete();
        if (!t.renameTo(f)) throw new IOException("gagal menyimpan " + rel);
        String e = c.getHeaderField("ETag");
        if (e != null) try (OutputStream out = new FileOutputStream(tag)) { out.write(e.getBytes(StandardCharsets.UTF_8)); }
      } finally { c.disconnect(); }
    }
  }

  private InputStream aliran(boolean dariApk, String rel) {
    try { return dariApk ? ctx.getAssets().open("web/" + rel) : new FileInputStream(new File(dir, rel)); } catch (IOException e) { return null; }
  }
  private static int versi(InputStream sw) {
    if (sw == null) return -1;
    try { Matcher m = Pattern.compile("tgep-scan-v(\\d+)").matcher(baca(sw)); return m.find() ? Integer.parseInt(m.group(1)) : -1; } catch (IOException e) { return -1; }
  }
  static String baca(InputStream in) throws IOException { try (InputStream i = in) { ByteArrayOutputStream o = new ByteArrayOutputStream(); salin(i, o); return o.toString("UTF-8"); } }
  static void salin(InputStream in, OutputStream out) throws IOException { byte[] b = new byte[65536]; for (int n; (n = in.read(b)) > 0; ) out.write(b, 0, n); }
  private static void hapus(File f) { File[] xs = f.listFiles(); if (xs != null) for (File x : xs) hapus(x); f.delete(); }
  static String mime(String n) {
    n = n.toLowerCase(Locale.ROOT); String x = n.substring(n.lastIndexOf('.') + 1);
    switch (x) {
      case "html": return "text/html"; case "js": case "mjs": return "text/javascript"; case "css": return "text/css";
      case "webmanifest": return "application/manifest+json"; case "json": return "application/json"; case "png": return "image/png";
      case "woff2": return "font/woff2"; case "txt": case "md": return "text/plain"; default: return "application/octet-stream";
    }
  }
}
