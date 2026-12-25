package id.tgep.xterra;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.AlertDialog;
import android.app.DownloadManager;
import android.content.ActivityNotFoundException;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.location.LocationManager;
import android.net.Uri;
import android.os.*;
import android.print.*;
import android.provider.MediaStore;
import android.provider.Settings;
import android.util.Base64;
import android.view.View;
import android.view.ViewGroup;
import android.webkit.*;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.Toast;
import androidx.activity.ComponentActivity;
import androidx.activity.OnBackPressedCallback;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.core.content.FileProvider;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.webkit.WebViewCompat;
import androidx.webkit.WebViewFeature;
import java.io.*;
import java.util.*;
import java.util.function.Consumer;
import org.json.JSONObject;

public class MainActivity extends ComponentActivity {
  private static final Set<String> ASAL = Collections.singleton("https://" + BerkasWeb.HOST);
  private FrameLayout akar; private BerkasWeb berkas; private String pembantu;
  private final ArrayDeque<WebView> tumpukan = new ArrayDeque<>(); // paling atas = yang tampil; paling bawah = aplikasi utama
  private ValueCallback<Uri[]> tungguBerkas; private File fotoKamera; private Consumer<Map<String, Boolean>> tungguIzin;
  private final Map<String, Unduhan> unduhan = new HashMap<>();
  private boolean sudahIngatkanAkurat = false;
  private ActivityResultLauncher<Intent> pilih, potret; private ActivityResultLauncher<String[]> izin;

  private static final class Unduhan { String nama, tipe; File f; OutputStream out; }

  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
    WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView()).setAppearanceLightStatusBars(false);
    if (b != null && b.getString("foto") != null) fotoKamera = new File(b.getString("foto"));
    pilih = registerForActivityResult(new ActivityResultContracts.StartActivityForResult(), r -> {
      List<Uri> us = new ArrayList<>(); Intent d = r.getData();
      if (r.getResultCode() == RESULT_OK && d != null) {
        if (d.getClipData() != null) for (int i = 0; i < d.getClipData().getItemCount(); i++) us.add(d.getClipData().getItemAt(i).getUri());
        else if (d.getData() != null) us.add(d.getData());
      }
      jawabBerkas(us.isEmpty() ? null : us.toArray(new Uri[0]));
    });
    potret = registerForActivityResult(new ActivityResultContracts.StartActivityForResult(), r -> {
      File f = fotoKamera; fotoKamera = null;
      boolean ada = r.getResultCode() == RESULT_OK && f != null && f.length() > 0;
      if (tungguBerkas == null && ada) selamatkanFoto(f); // aplikasi sempat dimatikan Android saat kamera terbuka: foto jangan sampai hilang
      else jawabBerkas(ada ? new Uri[]{ uri(f) } : null);
    });
    izin = registerForActivityResult(new ActivityResultContracts.RequestMultiplePermissions(), h -> { Consumer<Map<String, Boolean>> t = tungguIzin; tungguIzin = null; if (t != null) t.accept(h); });

    berkas = new BerkasWeb(this);
    try { pembantu = BerkasWeb.baca(getAssets().open("pembantu.js")); } catch (IOException e) { throw new IllegalStateException(e); }
    bersihkanFotoLama();
    ServiceWorkerController.getInstance().setServiceWorkerClient(new ServiceWorkerClient() {
      @Override public WebResourceResponse shouldInterceptRequest(WebResourceRequest q) { return berkas.jawab(q); }
    });
    WebView.setWebContentsDebuggingEnabled(BuildConfig.DEBUG);

    akar = new FrameLayout(this); akar.setBackgroundColor(Color.rgb(0x12, 0x25, 0x1E)); setContentView(akar);
    ViewCompat.setOnApplyWindowInsetsListener(akar, (v, i) -> {
      Insets s = i.getInsets(WindowInsetsCompat.Type.systemBars() | WindowInsetsCompat.Type.displayCutout() | WindowInsetsCompat.Type.ime());
      v.setPadding(s.left, s.top, s.right, s.bottom); return WindowInsetsCompat.CONSUMED;
    });
    getOnBackPressedDispatcher().addCallback(this, new OnBackPressedCallback(true) { @Override public void handleOnBackPressed() { kembali(); } });
    mulaiUtama(); cekMesin();
  }
  /** Kode X-Terra memakai fitur Chrome 103 ke atas; di mesin yang lebih tua layar hanya kosong, jadi beri tahu cara memperbaruinya. */
  private void cekMesin() {
    android.content.pm.PackageInfo p = WebViewCompat.getCurrentWebViewPackage(this); if (p == null || p.versionName == null) return;
    int v; try { v = Integer.parseInt(p.versionName.split("\\.")[0]); } catch (NumberFormatException e) { return; }
    if (v >= 103) return;
    new AlertDialog.Builder(this).setTitle("Perbarui mesin tampilan HP").setMessage("X-Terra perlu \"Android System WebView\" versi 103 atau lebih baru, sedangkan HP ini memakai versi " + v + ". Perbarui lewat Play Store (perlu internet), lalu buka X-Terra lagi.")
      .setPositiveButton("Perbarui", (d, x) -> mulai(new Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=" + p.packageName)))).setNegativeButton("Nanti", null).show();
  }
  @Override protected void onSaveInstanceState(Bundle b) { super.onSaveInstanceState(b); if (fotoKamera != null) b.putString("foto", fotoKamera.getPath()); }
  @Override protected void onResume() { super.onResume(); for (WebView w : tumpukan) w.onResume(); }
  @Override protected void onDestroy() { for (WebView w : tumpukan) { akar.removeView(w); w.destroy(); } tumpukan.clear(); super.onDestroy(); }

  private final ArrayDeque<Long> matiPada = new ArrayDeque<>();
  /** Android mematikan mesin tampilan (biasanya memori HP habis saat kamera terbuka): muat ulang halaman, aplikasi tidak ikut tertutup. */
  private void mesinMati() {
    tungguBerkas = null; // halaman lama sudah hilang; foto kamera yang sedang diambil diselamatkan ke galeri
    for (WebView w : tumpukan) { akar.removeView(w); w.destroy(); } tumpukan.clear();
    long kini = SystemClock.elapsedRealtime(); matiPada.add(kini); while (kini - matiPada.peek() > 60000) matiPada.poll();
    if (matiPada.size() > 2) { new AlertDialog.Builder(this).setTitle("X-Terra tidak bisa ditampilkan").setMessage("Mesin tampilan HP (Android System WebView) terus berhenti. Tutup aplikasi lain, lalu perbarui \"Android System WebView\" dan Chrome di Play Store. Data yang belum terkirim tetap tersimpan.").setPositiveButton("Coba lagi", (d, x) -> { matiPada.clear(); mulaiUtama(); }).setCancelable(false).show(); return; }
    mulaiUtama();
  }
  private void mulaiUtama() { WebView w = buatWeb(); tumpukan.push(w); akar.addView(w); String uji = BuildConfig.DEBUG ? getIntent().getStringExtra("url") : null; w.loadUrl(uji != null ? uji : BerkasWeb.ALAMAT); }

  private void kembali() {
    WebView w = tumpukan.peek();
    if (w != null && w.canGoBack()) w.goBack(); else if (tumpukan.size() > 1) tutup(w); else moveTaskToBack(true); // tidak menutup aplikasi: isian yang belum disimpan tetap ada
  }
  private void tutup(WebView w) { if (tumpukan.size() > 1 && w != tumpukan.peekLast() && tumpukan.remove(w)) { akar.removeView(w); w.destroy(); } }

  @SuppressLint("SetJavaScriptEnabled") private WebView buatWeb() {
    WebView w = new WebView(this); WebSettings s = w.getSettings();
    w.setLayoutParams(new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
    s.setJavaScriptEnabled(true); s.setDomStorageEnabled(true); s.setGeolocationEnabled(true); s.setSupportMultipleWindows(true); s.setJavaScriptCanOpenWindowsAutomatically(true);
    s.setAllowFileAccess(false); s.setAllowContentAccess(true); s.setMediaPlaybackRequiresUserGesture(false); s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
    s.setUseWideViewPort(true); s.setLoadWithOverviewMode(true); s.setBuiltInZoomControls(true); s.setDisplayZoomControls(false);
    w.setBackgroundColor(Color.rgb(0xF6, 0xF7, 0xF2)); // warna latar X-Terra, agar tidak berkedip putih
    if (Build.VERSION.SDK_INT >= 26) w.setRendererPriorityPolicy(WebView.RENDERER_PRIORITY_IMPORTANT, false);
    s.setUserAgentString(s.getUserAgentString() + " XTerraAndroid/" + BuildConfig.VERSION_NAME);
    if (WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER))
      WebViewCompat.addWebMessageListener(w, "XTAndroid", ASAL, (v, m, asal, utama, balas) -> { if (utama && m.getData() != null) pesan(v, m.getData()); });
    boolean awal = WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT);
    if (awal && !(BuildConfig.DEBUG && getIntent().hasExtra("tanpaPembantu"))) WebViewCompat.addDocumentStartJavaScript(w, pembantu, Collections.singleton("*"));
    w.setWebViewClient(new WebViewClient() {
      @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest q) { return berkas.jawab(q); }
      @Override public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest q) {
        Uri u = q.getUrl(); String sk = u.getScheme();
        if (!q.isForMainFrame() || "blob".equals(sk) || "about".equals(sk) || "data".equals(sk)) return false;
        if (BerkasWeb.HOST.equals(u.getHost()) && u.getPath() != null && u.getPath().startsWith(BerkasWeb.AKAR)) return false;
        bukaLuar(u); if (v.getUrl() == null || "about:blank".equals(v.getUrl())) v.post(() -> tutup(v)); return true;
      }
      @Override public void onPageStarted(WebView v, String url, android.graphics.Bitmap f) { if (!awal) v.evaluateJavascript(pembantu, null); }
      @Override public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) { mesinMati(); return true; }
    });
    w.setWebChromeClient(new Krom());
    w.setDownloadListener((url, ua, cd, mime, n) -> {
      if (url.startsWith("blob:")) { // file yang dibuat di HP (mis. PDF): ambil lewat halaman utama
        tumpukan.peekLast().evaluateJavascript("window.__xtUnduh(" + JSONObject.quote(url) + ",'')", null);
      } else unduhUrl(url, ua, cd, mime);
      if (w != tumpukan.peekLast() && !w.canGoBack()) w.postDelayed(() -> tutup(w), 300);
    });
    return w;
  }

  private final class Krom extends WebChromeClient {
    @Override public boolean onCreateWindow(WebView v, boolean dialog, boolean klik, Message m) {
      WebView w = buatWeb(); w.setBackgroundColor(Color.WHITE); tumpukan.push(w); akar.addView(w);
      ((WebView.WebViewTransport) m.obj).setWebView(w); m.sendToTarget(); return true;
    }
    @Override public void onCloseWindow(WebView w) { tutup(w); }
    @Override public void onGeolocationPermissionsShowPrompt(String asal, GeolocationPermissions.Callback cb) {
      if (!asal.startsWith("https://" + BerkasWeb.HOST)) { cb.invoke(asal, false, false); return; }
      if (punya(Manifest.permission.ACCESS_FINE_LOCATION)) { cekGps(); cb.invoke(asal, true, false); return; }
      minta(new String[]{ Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION }, h -> {
        boolean tepat = punya(Manifest.permission.ACCESS_FINE_LOCATION), kasar = punya(Manifest.permission.ACCESS_COARSE_LOCATION);
        // izin "perkiraan" (±2 km) ditolak ke halaman: bila diteruskan, WebView tetap memakai posisi kasar sampai aplikasi ditutup walau izin sudah diganti ke akurat
        cb.invoke(asal, tepat, false);
        if (tepat) cekGps(); else if (!sudahIngatkanAkurat) { sudahIngatkanAkurat = true; tawarkan(kasar ? "Lokasi masih \"perkiraan\"" : "Izin lokasi belum diberikan",
          "Marking titik bor perlu lokasi akurat. Buka Izin > Lokasi, pilih \"Izinkan saat aplikasi digunakan\" dan aktifkan \"Gunakan lokasi akurat\", lalu kembali ke X-Terra dan buka Marking lagi.", new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName()))); }
      });
    }
    @Override public void onPermissionRequest(PermissionRequest q) {
      if (!BerkasWeb.HOST.equals(q.getOrigin().getHost()) || !Arrays.asList(q.getResources()).contains(PermissionRequest.RESOURCE_VIDEO_CAPTURE)) { q.deny(); return; }
      Runnable ok = () -> q.grant(new String[]{ PermissionRequest.RESOURCE_VIDEO_CAPTURE });
      if (punya(Manifest.permission.CAMERA)) ok.run(); else minta(new String[]{ Manifest.permission.CAMERA }, h -> { if (punya(Manifest.permission.CAMERA)) ok.run(); else q.deny(); });
    }
    @Override public boolean onShowFileChooser(WebView v, ValueCallback<Uri[]> cb, FileChooserParams p) {
      jawabBerkas(null); tungguBerkas = cb;
      if (p.isCaptureEnabled()) {
        if (punya(Manifest.permission.CAMERA)) kamera();
        else minta(new String[]{ Manifest.permission.CAMERA }, h -> { if (punya(Manifest.permission.CAMERA)) kamera(); else { jawabBerkas(null); tawarkan("Izin kamera belum diberikan", "Foto lapangan perlu izin kamera. Buka Izin > Kamera lalu izinkan.", new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + getPackageName()))); } });
        return true;
      }
      LinkedHashSet<String> tipe = new LinkedHashSet<>(); boolean semua = false;
      for (String t : p.getAcceptTypes()) for (String x : t.split(",")) { x = x.trim(); if (x.isEmpty()) continue;
        if (x.startsWith(".")) { String m = MimeTypeMap.getSingleton().getMimeTypeFromExtension(x.substring(1).toLowerCase(Locale.ROOT)); if (m == null) semua = true; else tipe.add(m); } else tipe.add(x); }
      // ACTION_OPEN_DOCUMENT, bukan pemilih foto: pemilih foto Android membuang GPS dari foto, padahal X-Terra membaca jam & GPS foto galeri
      Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).putExtra(Intent.EXTRA_ALLOW_MULTIPLE, p.getMode() == FileChooserParams.MODE_OPEN_MULTIPLE);
      if (semua || tipe.isEmpty()) i.setType("*/*"); else if (tipe.size() == 1) i.setType(tipe.iterator().next()); else i.setType("*/*").putExtra(Intent.EXTRA_MIME_TYPES, tipe.toArray(new String[0]));
      try { pilih.launch(i); } catch (ActivityNotFoundException e) { jawabBerkas(null); pesanSingkat("Tidak ada aplikasi untuk memilih file"); }
      return true;
    }
    @Override public boolean onJsAlert(WebView v, String u, String m, JsResult r) { new AlertDialog.Builder(MainActivity.this).setMessage(m).setPositiveButton("OK", (d, x) -> r.confirm()).setOnCancelListener(d -> r.cancel()).show(); return true; }
    @Override public boolean onJsConfirm(WebView v, String u, String m, JsResult r) { new AlertDialog.Builder(MainActivity.this).setMessage(m).setPositiveButton("OK", (d, x) -> r.confirm()).setNegativeButton("Batal", (d, x) -> r.cancel()).setOnCancelListener(d -> r.cancel()).show(); return true; }
    @Override public boolean onJsPrompt(WebView v, String u, String m, String isi, JsPromptResult r) {
      EditText e = new EditText(MainActivity.this); e.setText(isi); int p = (int) (20 * getResources().getDisplayMetrics().density); FrameLayout f = new FrameLayout(MainActivity.this); f.setPadding(p, 0, p, 0); f.addView(e);
      new AlertDialog.Builder(MainActivity.this).setMessage(m).setView(f).setPositiveButton("OK", (d, x) -> r.confirm(e.getText().toString())).setNegativeButton("Batal", (d, x) -> r.cancel()).setOnCancelListener(d -> r.cancel()).show(); return true;
    }
  }

  // ---------- izin, kamera, file ----------
  private boolean punya(String p) { return checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED; }
  private void minta(String[] p, Consumer<Map<String, Boolean>> cb) { Consumer<Map<String, Boolean>> lama = tungguIzin; if (lama != null) { tungguIzin = h -> { lama.accept(h); cb.accept(h); }; return; } tungguIzin = cb; izin.launch(p); }
  private void tawarkan(String judul, String isi, Intent i) { new AlertDialog.Builder(this).setTitle(judul).setMessage(isi).setPositiveButton("Buka pengaturan", (d, x) -> mulai(i)).setNegativeButton("Nanti", null).show(); }
  private void cekGps() {
    LocationManager l = (LocationManager) getSystemService(Context.LOCATION_SERVICE);
    if (Build.VERSION.SDK_INT >= 28 && !l.isLocationEnabled()) tawarkan("Lokasi HP sedang mati", "Nyalakan Lokasi (GPS) di HP agar koordinat bisa dibaca.", new Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS));
  }
  private void jawabBerkas(Uri[] u) { ValueCallback<Uri[]> cb = tungguBerkas; tungguBerkas = null; if (cb != null) cb.onReceiveValue(u); }
  private Uri uri(File f) { return FileProvider.getUriForFile(this, getPackageName() + ".berkas", f); }
  private void kamera() {
    File d = new File(getCacheDir(), "kamera"); d.mkdirs(); fotoKamera = new File(d, "XTerra_" + System.currentTimeMillis() + ".jpg");
    Intent i = new Intent(MediaStore.ACTION_IMAGE_CAPTURE).putExtra(MediaStore.EXTRA_OUTPUT, uri(fotoKamera)).addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION | Intent.FLAG_GRANT_READ_URI_PERMISSION);
    i.setClipData(android.content.ClipData.newRawUri("", uri(fotoKamera)));
    try { potret.launch(i); } catch (ActivityNotFoundException e) { fotoKamera = null; jawabBerkas(null); pesanSingkat("Aplikasi kamera tidak ditemukan"); }
  }
  private void bersihkanFotoLama() { File[] xs = new File(getCacheDir(), "kamera").listFiles(); if (xs != null) for (File x : xs) if (System.currentTimeMillis() - x.lastModified() > 3 * 86400000L) x.delete(); }
  private void selamatkanFoto(File f) {
    try {
      ContentValues v = new ContentValues(); v.put(MediaStore.MediaColumns.DISPLAY_NAME, f.getName()); v.put(MediaStore.MediaColumns.MIME_TYPE, "image/jpeg");
      if (Build.VERSION.SDK_INT >= 29) v.put(MediaStore.MediaColumns.RELATIVE_PATH, "Pictures/X-Terra"); else return;
      Uri u = getContentResolver().insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, v);
      try (InputStream in = new FileInputStream(f); OutputStream out = getContentResolver().openOutputStream(u)) { BerkasWeb.salin(in, out); }
      new AlertDialog.Builder(this).setMessage("Foto terakhir disimpan di galeri (album X-Terra) karena aplikasi sempat ditutup Android. Unggah lagi lewat pilihan galeri.").setPositiveButton("OK", null).show();
    } catch (IOException | RuntimeException e) { pesanSingkat("Foto terakhir gagal disimpan, silakan potret ulang"); }
  }

  // ---------- pesan dari halaman: unduhan & cetak ----------
  private void pesan(WebView v, String isi) {
    try {
      JSONObject o = new JSONObject(isi); String id = o.optString("id"); Unduhan u = unduhan.get(id);
      switch (o.getString("t")) {
        case "mulai": {
          u = new Unduhan(); u.tipe = o.optString("tipe").split(";")[0]; u.nama = namaAman(o.optString("nama"), u.tipe);
          File d = new File(getCacheDir(), "unduhan"); d.mkdirs(); u.f = File.createTempFile("unduh", null, d); u.out = new FileOutputStream(u.f); unduhan.put(id, u); break; }
        case "isi": if (u != null) u.out.write(Base64.decode(o.getString("d"), Base64.DEFAULT)); break;
        case "selesai": if (u != null) { unduhan.remove(id); u.out.close(); simpan(u); } break;
        case "gagal": if (u != null) { unduhan.remove(id); u.out.close(); u.f.delete(); } pesanSingkat("Unduhan gagal: " + o.optString("pesan")); break;
        case "cetak": cetak(v, o.optString("ukuran"), o.optString("judul")); break;
      }
    } catch (Exception e) { pesanSingkat("Gagal: " + e.getMessage()); }
  }
  private static String namaAman(String n, String tipe) {
    n = n.replaceAll("[\\\\/:*?\"<>|\\p{Cntrl}]", "_").trim();
    if (n.isEmpty()) n = "XTerra_" + new java.text.SimpleDateFormat("yyyyMMdd_HHmmss", Locale.ROOT).format(new Date());
    if (!n.contains(".")) { String x = MimeTypeMap.getSingleton().getExtensionFromMimeType(tipe); if (x != null) n += "." + x; }
    return n;
  }
  private void simpan(Unduhan u) throws IOException {
    String x = MimeTypeMap.getSingleton().getMimeTypeFromExtension(u.nama.substring(u.nama.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT));
    String tipe = u.tipe.isEmpty() ? (x != null ? x : "application/octet-stream") : u.tipe; Uri hasil;
    if (Build.VERSION.SDK_INT >= 29) {
      ContentValues v = new ContentValues(); v.put(MediaStore.MediaColumns.DISPLAY_NAME, u.nama); v.put(MediaStore.MediaColumns.MIME_TYPE, tipe);
      hasil = getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v); if (hasil == null) throw new IOException("folder Download tidak bisa ditulis");
      try (InputStream in = new FileInputStream(u.f); OutputStream out = getContentResolver().openOutputStream(hasil)) { BerkasWeb.salin(in, out); }
    } else {
      File f = new File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), u.nama);
      try (InputStream in = new FileInputStream(u.f); OutputStream out = new FileOutputStream(f)) { BerkasWeb.salin(in, out); }
      hasil = uri(f);
    }
    u.f.delete(); if (isFinishing()) return;
    Intent buka = new Intent(Intent.ACTION_VIEW).setDataAndType(hasil, tipe).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
    Intent bagi = new Intent(Intent.ACTION_SEND).setType(tipe).putExtra(Intent.EXTRA_STREAM, hasil).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION); bagi.setClipData(android.content.ClipData.newRawUri("", hasil));
    new AlertDialog.Builder(this).setTitle("File tersimpan").setMessage(u.nama + (Build.VERSION.SDK_INT >= 29 ? "\ndi folder Download" : ""))
      .setPositiveButton("Buka", (d, y) -> mulai(buka)).setNeutralButton("Bagikan", (d, y) -> mulai(Intent.createChooser(bagi, u.nama))).setNegativeButton("Tutup", null).show();
  }
  private void unduhUrl(String url, String ua, String cd, String mime) {
    if (!url.startsWith("https://")) return;
    String n = URLUtil.guessFileName(url, cd, mime);
    DownloadManager.Request q = new DownloadManager.Request(Uri.parse(url)).setMimeType(mime).setTitle(n).setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED);
    if (Build.VERSION.SDK_INT >= 29) q.setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, n); else q.setDestinationInExternalFilesDir(this, Environment.DIRECTORY_DOWNLOADS, n);
    ((DownloadManager) getSystemService(DOWNLOAD_SERVICE)).enqueue(q); pesanSingkat("Mengunduh " + n + " (lihat notifikasi)");
  }
  private void cetak(WebView v, String ukuran, String judul) {
    String nama = judul.isEmpty() ? "X-Terra" : judul; PrintDocumentAdapter a = v.createPrintDocumentAdapter(nama);
    PrintDocumentAdapter bungkus = new PrintDocumentAdapter() {
      @Override public void onStart() { a.onStart(); }
      @Override public void onLayout(PrintAttributes l, PrintAttributes b, CancellationSignal c, LayoutResultCallback cb, Bundle x) { a.onLayout(l, b, c, cb, x); }
      @Override public void onWrite(PageRange[] p, ParcelFileDescriptor f, CancellationSignal c, WriteResultCallback cb) { a.onWrite(p, f, c, cb); }
      @Override public void onFinish() { a.onFinish(); v.evaluateJavascript("window.__xtCetakSelesai&&window.__xtCetakSelesai()", null); }
    };
    ((PrintManager) getSystemService(PRINT_SERVICE)).print(nama, bungkus, new PrintAttributes.Builder().setMediaSize(kertas(ukuran)).setMinMargins(PrintAttributes.Margins.NO_MARGINS).build());
  }
  static PrintAttributes.MediaSize kertas(String s) {
    s = s.toLowerCase(Locale.ROOT); java.util.regex.Matcher m = java.util.regex.Pattern.compile("([\\d.]+)mm\\s+([\\d.]+)mm").matcher(s);
    if (m.find()) { double l = Double.parseDouble(m.group(1)), t = Double.parseDouble(m.group(2));
      if (Math.round(l) == 420 && Math.round(t) == 297) return PrintAttributes.MediaSize.ISO_A3.asLandscape();
      if (Math.round(l) == 297 && Math.round(t) == 210) return PrintAttributes.MediaSize.ISO_A4.asLandscape();
      if (Math.round(l) != 210) return new PrintAttributes.MediaSize("xterra_" + Math.round(l) + "x" + Math.round(t), Math.round(l) + " x " + Math.round(t) + " mm", (int) Math.round(l / 25.4 * 1000), (int) Math.round(t / 25.4 * 1000)); }
    PrintAttributes.MediaSize u = s.contains("a3") ? PrintAttributes.MediaSize.ISO_A3 : PrintAttributes.MediaSize.ISO_A4;
    return s.contains("landscape") ? u.asLandscape() : u;
  }
  private void bukaLuar(Uri u) { String s = u.getScheme(); if ("https".equals(s) || "http".equals(s) || "mailto".equals(s) || "tel".equals(s) || "geo".equals(s) || "whatsapp".equals(s)) mulai(new Intent(Intent.ACTION_VIEW, u)); }
  private void mulai(Intent i) { try { startActivity(i); } catch (ActivityNotFoundException | SecurityException e) { pesanSingkat("Tidak ada aplikasi untuk membuka ini"); } }
  private void pesanSingkat(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }
}
