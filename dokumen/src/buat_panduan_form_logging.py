"""Panduan Pengisian Form Logging (F-BOR) — versi 3.

Disusun ulang dari Panduan v2 (18-11-2026; PDF ReportLab tanpa sumber) dengan kalimat yang sama, kecuali bagian yang
berubah karena Formulir F-BOR versi 3 / kode v98 (12-12-2026):
  * Gambar 1 = Formulir F-BOR versi 3 (kolom % LITO2 setelah LITO 2);
  * % LITO2 ditulis geologist (bagian 6, 7, 8, 13, 16);
  * kode zona SED dan kode litologi tambahan v98 (bagian 6, 8, 13, 15, 16);
  * tabel contoh "Deskripsi geologi" diberi kolom % LITO2 dan lebar kolom diatur agar judul kolom tidak terpotong;
  * (13-12-2026) logo Terra di judul, formulir berjudul "(TERRA GRAPH)".

Pakai:  python3 buat_panduan_form_logging.py FOLDER_FONT_DEJAVU FOLDER_GAMBAR KELUARAN.pdf
FOLDER_FONT_DEJAVU berisi DejaVuSans.ttf, DejaVuSans-Bold.ttf, DejaVuSans-Oblique.ttf.
FOLDER_GAMBAR = dokumen/src/gambar_panduan (form_v3.png = render TGEP_Formulir_Lapangan_1Lembar_v3.pdf 220 dpi;
im-001.jpg … im-004.jpg = gambar SOP Percontohan yang diambil dari panduan v2).
"""
import os
import sys

from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import (Image, KeepTogether, Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle)

FONT_DIR, IMG_DIR, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
for nama, berkas in [("DV", "DejaVuSans.ttf"), ("DVB", "DejaVuSans-Bold.ttf"), ("DVI", "DejaVuSans-Oblique.ttf")]:
    pdfmetrics.registerFont(TTFont(nama, os.path.join(FONT_DIR, berkas)))
pdfmetrics.registerFontFamily("DV", normal="DV", bold="DVB", italic="DVI", boldItalic="DVB")

VERSI, TGL = 3, "13-12-2026"
GELAP = colors.Color(0.070588, 0.145098, 0.117647)
HIJAU_SUMBER = colors.Color(0.117647, 0.478431, 0.333333)
LATAR = colors.Color(0.862745, 0.937255, 0.894118)
ZEBRA = colors.Color(0.952941, 0.960784, 0.94902)
L, R, LEBAR = 45.4, 45.4, 504.6

ST = dict(
    judul=ParagraphStyle("judul", fontName="DVB", fontSize=18, leading=22, textColor=GELAP, spaceAfter=6),
    sub=ParagraphStyle("sub", fontName="DV", fontSize=9.5, leading=13, textColor=colors.Color(0.267, 0.267, 0.267), spaceAfter=8),
    h=ParagraphStyle("h", fontName="DVB", fontSize=12.5, leading=16, textColor=GELAP, spaceBefore=10, spaceAfter=4, keepWithNext=1),
    h3=ParagraphStyle("h3", fontName="DVB", fontSize=9.5, leading=12, textColor=GELAP, spaceBefore=4, spaceAfter=3, keepWithNext=1),
    src=ParagraphStyle("src", fontName="DVI", fontSize=8.3, leading=11, textColor=HIJAU_SUMBER, spaceAfter=6, keepWithNext=1),
    p=ParagraphStyle("p", fontName="DV", fontSize=9.5, leading=13.4, spaceAfter=6, alignment=TA_LEFT),
    li=ParagraphStyle("li", fontName="DV", fontSize=9.5, leading=13.4, leftIndent=18, spaceAfter=4),
    cap=ParagraphStyle("cap", fontName="DVI", fontSize=8.3, leading=11, textColor=colors.Color(0.333, 0.333, 0.333), spaceBefore=3, spaceAfter=8),
    note=ParagraphStyle("note", fontName="DVI", fontSize=8.3, leading=11, textColor=colors.Color(0.333, 0.333, 0.333), spaceAfter=6),
    sel=ParagraphStyle("sel", fontName="DV", fontSize=8.3, leading=10.4),
    selh=ParagraphStyle("selh", fontName="DVB", fontSize=8.3, leading=10.4, textColor=colors.white),
)


def P(t, s="p"):
    return Paragraph(t, ST[s])


def kotak(t):
    """Paragraf berlatar hijau muda (catatan penting)."""
    tb = Table([[Paragraph(t, ST["p"])]], colWidths=[LEBAR])
    tb.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, -1), LATAR), ("LEFTPADDING", (0, 0), (-1, -1), 6), ("RIGHTPADDING", (0, 0), (-1, -1), 6),
                            ("TOPPADDING", (0, 0), (-1, -1), 4), ("BOTTOMPADDING", (0, 0), (-1, -1), 0)]))
    return [tb, Spacer(1, 6)]


def daftar(items, mulai=1):
    out = []
    for i, t in enumerate(items, mulai):
        out.append(Table([[Paragraph(str(i), ST["sel"]), Paragraph(t, ST["p"])]], colWidths=[18, LEBAR - 18],
                         style=[("VALIGN", (0, 0), (-1, -1), "TOP"), ("LEFTPADDING", (0, 0), (-1, -1), 2), ("RIGHTPADDING", (0, 0), (-1, -1), 0),
                                ("TOPPADDING", (0, 0), (-1, -1), 0), ("BOTTOMPADDING", (0, 0), (-1, -1), 0)]))
    return out


def tabel(baris, lebar, tengah=()):
    """baris[0] = judul kolom. lebar dalam proporsi; dijumlah = LEBAR."""
    k = LEBAR / sum(lebar)
    data = [[Paragraph(str(x), ST["selh"] if i == 0 else ST["sel"]) for x in r] for i, r in enumerate(baris)]
    t = Table(data, colWidths=[w * k for w in lebar], repeatRows=1)
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, 0), GELAP), ("GRID", (0, 0), (-1, -1), 0.4, colors.Color(0.7, 0.72, 0.7)),
                           ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, ZEBRA]), ("VALIGN", (0, 0), (-1, -1), "TOP"),
                           ("TOPPADDING", (0, 0), (-1, -1), 3), ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
                           ("LEFTPADDING", (0, 0), (-1, -1), 4), ("RIGHTPADDING", (0, 0), (-1, -1), 3)]))
    return [KeepTogether([t]) if len(baris) <= 12 else t, Spacer(1, 6)]


def gambar(berkas, lebar, cap):
    from PIL import Image as PI
    w, h = PI.open(os.path.join(IMG_DIR, berkas)).size
    return [KeepTogether([Image(os.path.join(IMG_DIR, berkas), width=lebar, height=lebar * h / w), P(cap, "cap")])]


def bagian(judul, sumber):
    return [P(judul, "h"), P(f"Sumber: {sumber}", "src")]


isi = []
LOGO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo_terra.png")
_kop = Table([[Image(LOGO, width=40, height=41), [P("Panduan Pengisian Form Logging (F-BOR)", "judul"), P("Terra Graph · PT Terra Grapindo Eco Prima", "sub")]]],
             colWidths=[50, LEBAR - 50], style=[("VALIGN", (0, 0), (-1, -1), "MIDDLE"), ("LEFTPADDING", (0, 0), (-1, -1), 0),
                                                ("TOPPADDING", (0, 0), (-1, -1), 0), ("BOTTOMPADDING", (0, 0), (-1, -1), 0)])
isi += [_kop, Spacer(1, 4),
        P(f"Lembar lapangan logging + density · versi formulir {VERSI} · untuk geologist / wellsite, logger dan verifier", "sub"),
        P("Form Logging diisi di lokasi bor dengan pulpen hitam, satu baris per conto, 15 conto per lembar. Isi kolom dari kiri ke kanan sesuai urutan "
          "di bawah; urutan ini sama dengan urutan kolom di lembar.")]
isi += kotak("Panduan ini disusun dari dua dokumen: <b>SOP Pengisian Aplikasi &amp; Form Logging – X-Terra</b> (aturan umum, Prosedur D, Prosedur E, "
             "kesalahan umum, lampiran kode) dan <b>SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log</b> PT Terra Grapindo Eco Prima "
             "(penyusunan core, koordinat, density, sampling, timbang, validasi data dan contoh isian). Kalimat diambil dari kedua dokumen; sumber tiap "
             "bagian ditulis di bawah judulnya. Formulir kosong untuk dicetak: <i>TGEP_Formulir_Lapangan_1Lembar_v3.pdf</i> di menu Dokumen. "
             "Di lembar tercetak judul <b>FORMULIR LAPANGAN LUBANG BOR (TERRA GRAPH)</b> dan logo Terra, dengan kode <b>F-BOR</b>; di aplikasi lembar ini disebut <b>Form Logging</b>.")
isi += kotak("<b>Perubahan versi 3 (12/12/2026):</b> kolom <b>% LITO2</b> kini ditulis geologist di lembar, tepat setelah LITO 2 (dulu dihitung sistem); "
             "kode zona <b>SED</b> dan kode litologi sedimen serta batuan ultramafik tambahan (kode v98) masuk ke baris kode di bawah tabel. "
             "Ciri lapangan setiap kode baru ada di <i>TGEP_Adendum_Kode_Logging_v98.pdf</i>. Lembar versi 2 yang sudah terisi tetap terbaca: "
             "% LITO2 yang kosong dihitung sistem = 100 − % LITO1.")
isi += gambar("form_v3.png", LEBAR, f"Gambar 1. Form Logging F-BOR versi {VERSI} (A4 mendatar). Kepala lembar di atas, tabel 15 baris conto, baris kode baku di "
              "bawah tabel, kotak DIISI OLEH dan DIPERIKSA OLEH, serta empat kotak hitam di sudut yang wajib terlihat saat difoto.")

# 1
isi += bagian("1. Alur kerja dan posisi Form Logging", "SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, Alur Kerja dan bagian 17 Alur Data")
isi += tabel([["No", "Langkah", "Pelaksana"], ["1", "Mulai", ""], ["2", "Percontohan core nikel", "Prospektor"], ["3", "Isi Form Logging", "Geologist"],
              ["4", "Labeling, packaging &amp; sisipan QAQC", "Geologist"], ["5", "Pengiriman conto ke sample house", "Prospektor"],
              ["6", "Pengiriman conto ke lab preparasi", ""], ["7", "Foto Form Logging, scan &amp; verifikasi di aplikasi", "Geologist → Verifier"],
              ["8", "Selesai", ""]], [7, 75, 23])
isi += tabel([["Tipe conto", "Dokumen pendukung"],
              ["Half core — semi detail: spasi 400 m; detail: spasi 200/100 m.<br/>Whole core — spasi infill [≤ 50 m — konfirmasi].",
               "Form Logging (1 lembar = 15 conto), foto core, checklist. Dokumen Chain of Custody conto (lihat bagian Pengiriman)."]], [55, 55])
isi.append(P("<b>Alur data dari kertas ke database:</b> isi Form Logging di lokasi bor → foto Form Logging di aplikasi HP (bisa tanpa sinyal: antre di HP) "
             "→ dibaca 2 kali oleh AI di server (baris-demi-baris &amp; kolom-demi-kolom) → dibandingkan per sel + cek aturan (kuning = beda baca; merah = "
             "melanggar aturan) → diperiksa terhadap foto &amp; disetujui verifier → koreksi bila salah (wajib alasan, riwayat tercatat) → masuk database, "
             "hitung otomatis (recovery, density, cek CHK_) → ekspor / pemodelan."))

# 2
isi += bagian("2. Aturan umum penulisan", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, bagian 2")
isi.append(P("Aturan ini berlaku di kertas dan di aplikasi. Data yang melanggar aturan ini ditolak verifier atau ditandai merah oleh sistem."))
isi += tabel([["No", "Aturan", "Benar", "Salah"],
              ["1", "Desimal memakai koma", "0,40", "0.40 · 40"],
              ["2", "Kedalaman dan panjang dalam meter, 2 angka di belakang koma", "12,35", "1235 · 12,3 m"],
              ["3", "Satu nilai per kotak", "0,95", "0,95/1,00"],
              ["4", "Salah tulis dicoret satu garis, nilai benar ditulis di sampingnya", "<strike>1,20</strike> 1,02", "dihapus tip-ex · ditimpa"],
              ["5", "Kotak yang tidak berlaku dikosongkan", "(kosong)", "- · 0 · n/a"],
              ["6", "Kode memakai daftar baku (bagian 15), huruf besar-kecil persis seperti daftar", "RL, MW", "rl · GT · \"Limonit merah\""],
              ["7", "BHID ditulis persis sama di kertas, aplikasi dan corebox; di aplikasi kolom ini bernama Hole ID, mengikuti kolom Hole_Id di SHP "
                    "rencana bor, dan dipilih dari titik rencana", "DH-NPG 01", "DHNPG01 · DH-NPG 1"],
              ["8", "Tanggal ditulis dd/mm/yyyy", "16/11/2026", "16-11-26"]], [6, 62, 18, 24])

# 3
isi += bagian("3. Persiapan", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, D.1")
isi += daftar([f"Ambil Form Logging versi {VERSI} (kode F-BOR dan tulisan <i>versi formulir {VERSI}</i> tercetak di kanan atas). Jangan memakai fotokopi versi lama.",
               "Pastikan keempat kotak hitam di sudut lembar tidak tertutup, terlipat atau tercoret.",
               "Siapkan meteran, jangka sorong, timbangan, gelas ukur 2.000 ml berisi air 1.400 ml, kantong conto dan label."])

# 4
isi += bagian("4. Menerima dan menyusun core di corebox", "SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 01 Menerima Core")
isi.append(P("Isian FROM, TO, CORE L, LOSS DARI/SAMPAI dan batas zona di Form Logging dibaca dari corebox yang disusun dengan langkah ini."))
isi += daftar(["Siapkan corebox dan paralon. Bersihkan corebox dan paralon terlebih dahulu.", "Pasang paralon pada corebox. Pastikan paralon tidak miring.",
               "Letakkan corebox di tempat yang datar. Pasang penyangga untuk posisi corebox.",
               "Siapkan kode BHID dan keterangan kedalaman bor. Tulis kode BHID dan keterangan kedalaman bor pada flagging tape atau coreblock dimulai dari "
               "kedalaman 0,00 m, 1,00 m, dst."])
isi += gambar("im-001.jpg", 400, "Gambar 2. Penyusunan core (SOP Percontohan, hlm. 4).")
isi += tabel([["Langkah di corebox", "Masuk ke kolom Form Logging"],
              ["Susun core secara berurutan dari permukaan ke bawah; core tanah dikeruk dengan sendok semen, core batu dicuci sampai terlihat warna batuan asli",
               "WARNA, LITO1/LITO2, HARD dideskripsi dari core yang sudah bersih"],
              ["Core mengembang (swelling): sisa core diletakkan pada baris setelahnya; meter selanjutnya diletakkan pada baris di bawahnya",
               "CORE L dicatat apa adanya; KOMENTAR diberi SW; recovery maksimal 100% (dihitung sistem)"],
              ["Loss core: core diberi jeda sepanjang ukuran loss core dan keterangan flagging tape (contoh: LC: 0,20 m)",
               "LOSS DARI / SAMPAI (kedalaman awal dan akhir core hilang)"],
              ["Keterangan batas zona, contoh: BZ 11,30 m", "Conto dipotong di batas zona; KOMENTAR: BZ"],
              ["Tulisan BHID di bagian tengah corebox", "BHID di kepala lembar, ejaan sama"]], [55, 45])
isi.append(P("Batas zona terjadi apabila dalam 1 meter yang sama terdapat 2 atau lebih zona yang berbeda, dengan minimal panjang masing-masing zona 30 cm. "
             "Revisi: istilah BNF diganti BZ (batas zona)."))
isi += gambar("im-002.jpg", 400, "Gambar 3. Keterangan kedalaman, loss core, BHID dan batas zona pada corebox (SOP Percontohan, hlm. 5).")

# 5
isi += bagian("5. Kepala lembar", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, D.2; SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 03 dan 12")
isi.append(P("Diisi di setiap lembar, termasuk lembar lanjutan."))
isi += tabel([["Kotak", "Cara mengisi", "Contoh"],
              ["BHID", "Nomor lubang persis seperti di rencana bor", "DH-NPG 01"],
              ["TANGGAL", "Tanggal logging lembar ini", "16/11/2026"],
              ["HAL. ke- / dari", "Nomor lembar / jumlah lembar lubang ini. Jumlah lembar diisi setelah lubang selesai. 1 lembar = 15 conto; lubang lebih dari "
                                  "15 conto memakai lembar lanjutan", "1/2"],
              ["LOGGER", "Nama pendeskripsi; hanya Divisi Geologi", "Fauzy R."],
              ["RIG", "Jenis dan nomor alat bor", "RIG 2"],
              ["X GPS", "Easting UTM dari GPS genggam, tepat 6 digit, tanpa desimal", "412356"],
              ["Y GPS", "Northing UTM, tepat 7 digit, tanpa desimal", "9628741"],
              ["Z GPS", "Elevasi GPS (m). Elevasi resmi tetap dari survei", "125"],
              ["EOH (m)", "Kedalaman akhir lubang (kedalaman stop bor). Hanya di lembar terakhir; lembar lain dikosongkan", "18,60"],
              ["CORE SIZE", "Centang satu: NQ atau HQ", "☑ HQ"]], [20, 63, 17])
isi.append(P("Mengambil koordinat X, Y, Z (plotting GPS titik bor):"))
isi += daftar(["Siapkan GPS dan kamera.", "Hidupkan GPS.", "Tunggu sampai deviasi ≤ 3 meter.", "Letakkan GPS di atas lubang bor.", "Mark koordinat lubang bor.",
               "Beri nama sesuai BHID.", "Tulis koordinat X, Y, dan Z di kepala lembar Form Logging: X 6 digit, Y 7 digit.",
               "Foto patok dengan pembanding GPS: koordinat terlihat; altag tidak terpantul cahaya."])
isi.append(P("XGPS/YGPS/ZGPS dari kepala Form Logging (GPS genggam) bersifat sementara. Koordinat resmi collar adalah X_SURVEY/Y_SURVEY/Z_SURVEY dari survei "
             "postdrill total station/RTK; elevasi GPS tidak dipakai untuk pemodelan. DXY_GPS_SURVEY &gt; 10 m: cek ulang di lapangan (CHK_BOREHOLE)."))
isi.append(P("Data header lubang yang tidak ditulis di Form Logging", "h3"))
isi += tabel([["Kolom database", "Sumber data"],
              ["AREA, PROSPECT, GRID, SPACING, DRILLING PURPOSE, SAMPLE TYPE, CORE BARREL", "Rencana bor; diinput admin sekali per lubang."],
              ["TEAM LEADER, OPERATOR", "Daftar regu bor harian; diinput admin."],
              ["DATE OF START / FINISH", "Tanggal lembar pertama dan terakhir Form Logging; dicek admin."],
              ["DEPTH OF TP / L / S, TOTAL SAMPLE", "Dihitung otomatis dari kolom ZONA dan TO (v_borehole_summary)."],
              ["TOTAL DEPTH", "EOH di kepala lembar, dicocokkan otomatis dengan TO terakhir."],
              ["WATER TABLE", "Diukur ≥ 1 minggu setelah bor; diinput admin."],
              ["MORPHOLOGY, WEATHER, VEGETATION", "Tidak wajib; bila penting tulis di KOMENTAR."],
              ["BEDROCK TYPE", "LITO 1 pada zona BD/BR di baris terakhir."]], [45, 55])
isi.append(P("Revisi: geologist tidak lagi menulis ulang data rencana bor dan kedalaman zona; kedalaman zona dihitung dari logging sehingga tidak bisa berbeda "
             "dengan datanya.", "note"))

# 6
isi += bagian("6. Tabel conto", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, D.3; SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 03")
isi.append(P("Satu baris = satu conto. Urutan kolom di bawah sama dengan urutan kolom di lembar, dari kiri ke kanan."))
isi += tabel([["Kolom", "Cara mengisi", "Contoh"],
              ["NO", "Nomor urut conto dari permukaan, lanjut di lembar berikut (lembar 2 mulai 16). Nomor conto database = BHID + NO dua digit", "3 → DH-NPG 0103"],
              ["FROM (m)", "Kedalaman awal conto = TO baris sebelumnya", "2,00"],
              ["TO (m)", "Kedalaman akhir conto. Interval baku 1,00 m; dipotong di batas zona", "3,00"],
              ["CORE L (m)", "Panjang core yang terambil di interval ini, diukur dengan meteran", "0,90"],
              ["LOSS DARI / SAMPAI (m)", "Kedalaman awal dan akhir core yang hilang. Kosong bila tidak ada loss. Panjang loss dihitung sistem", "2,90 / 3,00"],
              ["ZONA", "Satu kode: TP, SED, L, S, BD, BR. SED untuk material terangkut atau batuan sedimen (aluvium, koluvium, laterit terangkut, "
                       "satuan sedimen yang ditembus bor)", "L"],
              ["LITO1", "Litologi utama (kode baku)", "RL"],
              ["% LITO1", "Persen litologi utama, bilangan bulat. % LITO1 + % LITO2 = 100", "70"],
              ["LITO2", "Litologi kedua. Kosong bila % LITO1 = 100", "YL"],
              ["% LITO2", "Persen litologi kedua, bilangan bulat = 100 − % LITO1. Kosong bila LITO2 kosong. Bila dikosongkan padahal LITO2 diisi, "
                          "sistem mengisi 100 − % LITO1", "30"],
              ["WARNA", "Kenampakan warna conto; satu kode warna baku", "CHT"],
              ["HARD", "Kekerasan: S, M, H", "S"],
              ["WTH", "Pelapukan: LW, MW, HW, NW. Hanya bila ada batuan relatif segar", "MW"],
              ["SERP", "Serpentinisasi: LS, MS, HS, US. Hanya bila ada batuan relatif segar", "MS"],
              ["SIL % / GAR %", "Persen silika / garnierit pada conto. Kosong bila tidak ada", "5 / 2"],
              ["MIN1, %, MIN2, %", "Mineral (kode baku) dan persennya. Jumlah % ≤ 100", "Gt 10, Mn 5"],
              ["DENS. P (cm)", "Panjang spesimen density, diukur 1 kali dengan jangka sorong di tengah. Spesimen 5–15 cm (bagian 9)", "10,2"],
              ["DENS. D (cm)", "Diameter spesimen, diukur 1 kali dengan jangka sorong di tengah", "6,1"],
              ["BERAT BASAH g", "Berat spesimen density sebelum dicelup (gram)", "452"],
              ["ARCHIMEDES VOL 2 (ml)", "Tinggi air di gelas ukur setelah spesimen dicelup. Vol 1 tetap 1.400 ml, tidak ditulis", "1.574"],
              ["BERAT CONTO kg", "Berat seluruh conto dalam kantong (kg) (bagian 10)", "4,35"],
              ["KOMENTAR", "Singkatan baku: SW (swelling, core &gt; run), BZ (batas zona), EOH. Mineral di luar daftar ditulis di sini", "SW; BZ L/S 3,60"]],
             [21, 60, 19])
isi.append(P("Revisi: Rock %, Fractures, Grain Size dan Mineral 3 tidak lagi di formulir lapangan (kolom database tetap ada); loss core tidak dicatat sebagai "
             "litologi. Versi 3: % LITO2 ditulis di lembar.", "note"))
isi += kotak("<b>Keputusan 17/11/2026:</b> BHID (di aplikasi: Hole ID) mengikuti kolom Hole_Id data rencana bor NPG persis. Kotak BHID di lembar hanya label; "
             "yang dibaca dan masuk database adalah nama lubang yang ditulis di sebelahnya, dengan ejaan persis termasuk spasi (DH-NPG 01). Nomor conto = BHID + "
             "NO dua digit, mis. DH-NPG 0103. Ejaan lain dengan huruf dan angka yang sama (DHNPG01, DH NPG 01) disamakan otomatis oleh server, termasuk BHID "
             "yang dibaca dari scan Form Logging; nomor tanpa nol depan (DH-NPG 1) tidak disamakan.")
isi.append(P("<b>Core Recovery</b> (dihitung sistem) = Core L ÷ (TO − FROM) × 100%. Maksimal 100% (core mengembang: komentar SW). Recovery &lt; 80% diberi flag. "
             "Contoh baris 3: Core L 0,90 m + loss 2,90–3,00 m = run 1,00 m → 90%."))
isi += tabel([["Dari Form Logging", "Ke database (tabel Sample)"],
              ["NO", "SEQ; SAMPLE_NO = BHID + NO"], ["FROM, TO, CORE L", "FROM, TO, CORE_LENGTH"], ["LOSS DARI / SAMPAI", "LOSE_FROM / LOSE_TO"],
              ["LITO 1, % LITO1, LITO 2, % LITO2", "GEOLITHCODE_ID_1, GEOLITHCODE_PRC_1, GEOLITHCODE_ID_2, GEOLITHCODE_PRC_2"],
              ["BERAT CONTO kg", "D_WET_WEIGHT"],
              ["(tidak ditulis)", "Dihitung sistem: Run, CORE_RECOVERY, LOSE_LENGTH, CHK_INTERVAL, CHK_RECOVERY"]], [45, 55])

# 7
isi += bagian("7. Aturan pemotongan conto", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, D.4; SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 01 dan 07")
isi += daftar(["Mulai dari 0,00 m. Setiap conto 1,00 m.",
               "Bila ada batas zona di dalam satu meter, potong conto di batas itu. Contoh: batas L/S di 3,60 m → conto 3,00–3,60 (L) dan 3,60–4,00 (S). "
               "Batas zona dipakai bila panjang masing-masing zona minimal 30 cm.",
               "Core yang hilang ditulis di LOSS DARI/SAMPAI, tidak pernah sebagai litologi.",
               "Core lebih panjang dari interval (mengembang): tulis CORE L sebenarnya dan SW di KOMENTAR. Recovery dibatasi sistem maksimal 100%.",
               "Tidak ditulis di lembar: recovery, density, berat kering oven. Semua dihitung sistem atau diinput dari laboratorium. "
               "% LITO2 ditulis di lembar sejak versi 3."])

# 8
isi += bagian("8. Contoh isian Form Logging", "SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, hlm. 10 dan 12 (contoh resmi)")
_judul_interval = P("Interval &amp; loss core", "h3")
isi += tabel([["NO", "FROM (m)", "TO (m)", "CORE L (m)", "LOSS DARI", "LOSS SAMPAI", "ZONA"],
              ["1", "0,00", "1,00", "0,95", "0,95", "1,00", "TP"], ["2", "1,00", "2,00", "1,00", "", "", "L"],
              ["3", "2,00", "3,00", "0,90", "2,90", "3,00", "L"], ["4", "3,00", "3,60", "0,60", "", "", "L"],
              ["5", "3,60", "4,60", "1,05", "", "", "S"], ["6", "4,60", "5,60", "0,95", "", "", "S"], ["7", "5,60", "6,20", "0,60", "", "", "BD"]],
             [8, 15, 15, 15, 15, 17, 10])
isi[-2] = KeepTogether([_judul_interval, isi[-2], P("Baris 5: core 1,05 m pada run 1,00 m dengan komentar SW → recovery dicatat 100%.", "note")])
isi.append(P("Deskripsi geologi", "h3"))
# judul kolom dua baris agar tidak terpotong di tengah kata; lebar dihitung dari judul terpanjang
isi += tabel([["NO", "ZONA", "LITO<br/>1", "%<br/>LITO1", "LITO<br/>2", "%<br/>LITO2", "WARNA", "HARD", "WTH", "SERP", "SIL<br/>%", "GAR<br/>%", "MIN<br/>1", "%", "MIN<br/>2", "%"],
              ["1", "TP", "TP", "100", "", "", "CHT", "S", "", "", "", "", "", "", "", ""],
              ["2", "L", "RL", "70", "YL", "30", "CHJ", "S", "", "", "", "", "Gt", "5", "", ""],
              ["3", "L", "YL", "100", "", "", "KC", "S", "", "", "", "", "Mn", "5", "Gt", "10"],
              ["4", "L", "RL", "100", "", "", "CHT", "S", "", "", "", "", "", "", "", ""],
              ["5", "S", "ES", "80", "RS", "20", "KHJ", "M", "HW", "LS", "5", "2", "Gi", "3", "", ""],
              ["6", "S", "RS", "60", "SR", "40", "HJ", "M", "HW", "MS", "10", "", "Sp", "5", "", ""],
              ["7", "BD", "PT", "100", "", "", "HT", "H", "LW", "HS", "", "", "Ol", "20", "Px", "10"]],
             [22, 34, 32, 36, 32, 36, 48, 34, 30, 32, 26, 28, 31, 22, 31, 22])
isi.append(P("<b>Pemeriksaan otomatis:</b> kode harus dari daftar baku (CHK_CODE); LITO 1 harus cocok dengan ZONA, mis. RL hanya di zona L; urutan zona "
             "TP/SED → L → S → BD/BR (CHK_ZONE); % LITO1 + % LITO2 = 100 dan mineral total ≤ 100% (CHK_LITH)."))
isi += kotak("<b>Perlu diputuskan:</b> contoh resmi di atas memotong conto setelah batas zona menjadi 3,60–4,60 dan seterusnya (meter berikutnya bergeser), "
             "sedangkan aturan pemotongan di SOP Aplikasi (bagian 7 butir 2) memotong 3,60–4,00 lalu kembali ke meter bulat 4,00–5,00. Keduanya dikutip apa "
             "adanya dari dokumen sumber; pilih satu cara dan samakan di kedua SOP sebelum panduan ini dibagikan ke lapangan.")

# 9
isi += bagian("9. Pengukuran density", "SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 05 Density")
isi += gambar("im-003.jpg", 400, "Gambar 4. Pengukuran density langkah 1–6 (SOP Percontohan, hlm. 15).")
isi += gambar("im-004.jpg", 400, "Gambar 5. Pengukuran density langkah 7–12 (SOP Percontohan, hlm. 16).")
isi += tabel([["Hasil pengukuran", "Ditulis di kolom"],
              ["Panjang dan diameter core (jangka sorong, 1 kali di bagian tengah conto)", "DENS. P (cm) dan DENS. D (cm)"],
              ["Berat conto core (berat basah)", "BERAT BASAH g"],
              ["Bacaan gelas ukur setelah conto dimasukkan dan gelembung hilang (Volume 2)", "ARCHIMEDES VOL 2 (ml)"],
              ["Volume 1 = 1.400 ml (tetap)", "Tidak ditulis"]], [60, 40])
isi.append(P("<b>Rumus (dihitung sistem):</b> Vol. Jangka Sorong = ¼ × π × D² × P · Vol. Archimedes = Volume 2 − 1.400 ml · Wet Density = Berat basah ÷ Vol. "
             "Jangka Sorong · Wet Archimedes = Berat basah ÷ Vol. Archimedes · Dry Density = Berat kering ÷ Vol. Jangka Sorong · Kadar air (%) = (Basah − Kering) "
             "÷ Basah × 100."))
isi += kotak("Pengeringan oven dan penimbangan berat kering dilakukan di laboratorium. Berat kering oven tidak ditulis di Form Logging dan tidak diinput di "
             "lapangan; nilainya masuk database bersama hasil laboratorium. Sebelum hasil lab masuk, CHK_DENSITY berstatus MENUNGGU LAB. Selisih volume "
             "Archimedes vs jangka sorong &gt; 10% diberi flag (CHK_ARCH). Densitas untuk estimasi sumber daya memakai Dry Density.")

# 10
isi += bagian("10. Sampling dan timbang conto (kolom BERAT CONTO kg)", "SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 07 Sampling dan 08 Timbang")
isi.append(P("Sampling core", "h3"))
isi += daftar(["Siapkan kantong sample dan spidol permanen.",
               "Beri keterangan pada kantong sample: BHID, no. sample, kode zona TP/L/S/B, kedalaman; tulisan jelas dan tebal. No. sample = SAMPLE_NO database "
               "(BHID + nomor urut).",
               "Buatlah kantong sample menjadi 2 lapis. Kantong yang diberi keterangan berada di bagian dalam.",
               "Ambil core setiap 1 meter menjadi 1 conto. Bila ada batas zona dalam 1 meter, conto menjadi lebih dari 1.",
               "Masukkan core ke kantong bagian dalam: ujung paralon ke kantong, angkat paralon, dorong core hingga masuk.",
               "Urutkan sample sesuai kedalamannya, agar memudahkan pada saat penimbangan."])
isi.append(P("Timbang sample", "h3"))
isi += daftar(["Letakkan timbangan di tempat datar.", "Perhatikan nivo mata sapi: gelembung masuk dalam lingkaran hitam.", "Hidupkan timbangan: tekan tombol On/Off.",
               "Kalibrasi timbangan: anak timbangan 1 kg di tengah dan setiap sudut; layar harus 1 kg.", "Timbang kantong kosong 2 lapis, tekan tare.",
               "Angkat kantong sample kosong: angka pada layar menjadi minus.",
               "Timbang sample: lipat kantong berlebih; tunggu angka stabil; tidak ada tanah/daun menempel.",
               "Catat hasil di Form Logging kolom BERAT CONTO kg (→ D_WET_WEIGHT)."])
isi.append(P("Timbang ulang di sample house (crosscheck) diinput di aplikasi (Data &amp; cek), bukan di Form Logging. Selisih &gt; 0,05 kg: cek bersama geologist.", "note"))

# 11
isi += bagian("11. Penutupan lembar", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, D.5")
isi += daftar(["Isi EOH di lembar terakhir dan jumlah lembar di semua lembar.", "Logger menulis nama dan paraf di DIISI OLEH.",
               "Geologist pemeriksa membaca ulang setiap baris, lalu menulis nama dan paraf di DIPERIKSA OLEH.",
               "Lanjut ke bagian 12 (memotret dan mengirim) di hari yang sama."])

# 12
isi += bagian("12. Memotret dan mengirim Form Logging", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, Prosedur E")
isi.append(P("Setiap lembar Form Logging difoto satu kali di menu <b>Foto formulir</b>, di hari yang sama dengan pengisian. Satu lembar = satu foto; data baru masuk "
             "database setelah disetujui verifier."))
isi += daftar(["Buka menu <b>Foto formulir</b>.",
               "Ketik <b>BHID</b> yang sama dengan kepala lembar, dipilih dari titik rencana bor, dan <b>Halaman ke-</b> sesuai HAL. di lembar. BHID tersimpan "
               "untuk foto berikutnya; periksa ulang saat pindah lubang.",
               "Letakkan lembar di permukaan datar, di tempat teduh dengan cahaya merata. Jangan memotret di bawah sinar matahari langsung atau dengan lampu kilat.",
               "Pilih <b>Form Logging</b> di <i>Ini formulir apa?</i>, lalu tekan <b>Ambil foto</b>. File hasil CamScanner atau scanner boleh dikirim dengan "
               "<b>Unggah foto / PDF</b>, asal keempat kotak hitam utuh dan tanpa tanda air. Pegang HP sejajar lembar, tegak lurus dari atas.",
               "Pastikan keempat kotak hitam di sudut lembar masuk bingkai, tulisan tajam, tanpa bayangan tangan atau HP.",
               "Simpan foto. Tanpa sinyal, foto masuk <b>Antrean di HP</b> dengan status antre.", "Ulangi langkah 3–6 untuk setiap lembar lanjutan.",
               "Di tempat bersinyal, tekan <b>Kirim sekarang</b> sampai antrean kosong.", "Pantau <b>Kiriman saya</b>:"])
isi += tabel([["Status di Kiriman saya", "Arti", "Tindakan geologist"],
              ["antre", "Belum terkirim dari HP", "Cari sinyal, tekan Kirim sekarang"],
              ["PERIKSA", "Terbaca sistem, menunggu verifier", "Tidak ada; simpan lembar asli"],
              ["DISETUJUI", "Data sudah masuk database", "Arsipkan lembar asli"],
              ["DITOLAK", "Foto tidak terbaca atau data salah", "Baca alasan, perbaiki, potret ulang lembar yang sama"],
              ["ERROR", "Gagal diproses server", "Laporkan ke verifier; jangan potret ulang sebelum diminta"]], [21, 37, 42])
isi.append(P("<b>Selesai bila:</b> semua lembar lubang ini berstatus DISETUJUI dan lembar asli disimpan di map lubang."))
isi += kotak("<b>Batas 2 kali pembacaan otomatis (aturan aplikasi mulai 18/11/2026).</b> Setiap halaman (BHID + Halaman ke-) hanya dibaca otomatis paling "
             "banyak 2 kali, untuk menghemat saldo AI. Foto ke-3 untuk halaman yang sama tidak dibaca dan berstatus <b>ISI MANUAL</b>. Halaman yang sudah "
             "DISETUJUI tidak diproses lagi; koreksi dilakukan verifier. Jalur manual:")
isi += daftar(["Di menu Foto formulir, pilih Form Logging, isi BHID dan Halaman ke-, lalu tekan <b>⬇ Templat Excel</b>.",
               "Isi templat sesuai lembar kertas: aturan penulisan sama (koma desimal, satu nilai per sel, kode dari daftar pilihan di sel), termasuk kolom "
               "% LITO2. Jangan mengubah susunan kolom atau menghapus baris tersembunyi.",
               "Tekan <b>Kirim Excel + foto galeri</b>, pilih file Excel, lalu pilih <b>foto lembar terbaik dari galeri</b> (bukan memotret baru).",
               "Excel divalidasi dengan aturan yang sama tanpa AI; verifier mencocokkan setiap baris dengan foto lembar lalu menyetujui atau menolak."])
isi.append(P("Foto core memakai batas yang sama: setiap kotak (BHID + jenis UTUH/BELAH + FROM–TO) paling banyak 2 kali diperiksa otomatis. Setelah itu centang "
             "Foto ulang dan unggah foto terbaik dengan tombol <b>Dari galeri</b>; foto disimpan berstatus MANUAL dan diperiksa verifier.", "note"))

# 13
isi += bagian("13. Validasi otomatis dan pemeriksaan verifier", "SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 16 dan 17")
isi += tabel([["Aspek", "Aturan pemeriksaan", "Ditandai"],
              ["Pembacaan", "Dua pembacaan AI atas foto yang sama harus sama", "Kuning"],
              ["Interval", "FROM = TO baris sebelumnya; lubang mulai 0,00 m", "Merah + saran"],
              ["Recovery", "Core L ≤ run kecuali SW; &lt; 80% flag; Core L ≫ run = salah koma", "Merah + saran"],
              ["Litologi", "% LITO1 + % LITO2 = 100 (% LITO1 = 100 bila tanpa LITO 2); % LITO2 tanpa LITO 2 ditolak; LITO 1 cocok dengan ZONA", "Merah + saran"],
              ["Zona", "Urutan TP/SED → L → S → BD/BR; interval ≥ 0,30 m. SED di bawah L atau S wajib diberi KOMENTAR", "Merah"],
              ["Kode", "Hanya kode baku; salah 1 huruf diberi kode terdekat", "Merah + saran"],
              ["Density", "1,0–3,3 g/cm³; D ≤ diameter nominal; Archimedes vs jangka sorong ≤ 10%", "Merah"],
              ["Kepala", "BHID foto = BHID aplikasi; X 6 digit, Y 7 digit; EOH = TO terakhir", "Merah"]], [15, 67, 18])
isi.append(P("Memeriksa hasil scan (verifier)", "h3"))
isi += daftar(["Bandingkan tabel dengan foto (bisa diperbesar). Kuning = dua pembacaan berbeda; merah = melanggar aturan; hijau = sudah diubah.",
               "Tekan saran hanya setelah dicocokkan dengan foto; bila salah tulis di kertas, perbaiki sel dan tulis catatan.",
               "Setujui: data masuk database. Tolak bila foto tidak terbaca; geologist memotret ulang."])
isi.append(P("Mengoreksi data yang sudah tersimpan", "h3"))
isi += daftar(["Ketuk baris conto; ubah nilai yang salah baca atau salah tulis.", "Alasan wajib diisi; hanya verifier/admin yang bisa mengoreksi.",
               "Nilai lama, nilai baru, alasan, pengubah dan waktu tercatat; cek dihitung ulang otomatis."])

# 14
isi += bagian("14. Kesalahan umum dan penanganannya", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, bagian 11 (baris yang berkaitan dengan Form Logging)")
isi += tabel([["Gejala", "Penyebab paling sering", "Tindakan"],
              ["Foto lama di antrean, tidak terkirim", "Tidak ada sinyal", "Ke tempat bersinyal, tekan Kirim sekarang; jangan hapus aplikasi"],
              ["Scan DITOLAK \"tidak terbaca\"", "Kotak hitam sudut terpotong, bayangan, silau", "Potret ulang lembar yang sama sesuai bagian 12 langkah 3–5"],
              ["CORE L terbaca 90, bukan 0,90", "Koma tidak ditulis", "Selalu tulis koma; verifier memakai saran setelah cek foto"],
              ["Kode litologi ditandai merah", "Kode di luar daftar baku", "Pakai kode di bagian 15; tulis istilah lain di KOMENTAR"],
              ["% LITO1 + % LITO2 ditandai merah", "Jumlah lebih dari 100, atau % LITO2 diisi tanpa LITO 2", "Perbaiki sesuai lembar; % LITO2 = 100 − % LITO1"],
              ["Recovery &gt; 100%", "Core mengembang", "Tulis SW di KOMENTAR; sistem membatasi 100%"],
              ["BHID bertanda ⚠ \"tidak ada di daftar rencana\"", "Salah ketik, atau angka tanpa nol depan (DH-NPG 1)",
               "Pilih dari Pilih titik rencana; lubang baru dilaporkan ke admin"]], [33, 30, 37])

# 15
isi += bagian("15. Lampiran — Kode baku", "SOP Pengisian Aplikasi &amp; Form Logging – X-Terra, Lampiran 12; SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, bagian 04; "
              "Adendum Kode Logging v98")
isi.append(P(f"Kode ditulis persis seperti di tabel ini, termasuk huruf besar-kecil. Daftar ini sama dengan baris kode di bawah Form Logging versi {VERSI}. "
             "Kode baru v98 ditandai *; ciri lapangannya ada di Adendum Kode Logging v98."))
isi += tabel([["Kolom", "Kode · arti"],
              ["ZONA", "TP Top soil · SED* Sedimen / material terangkut · L Limonit · S Saprolit · BD Boulder · BR Bed rock"],
              ["LITO — laterit", "TP Top soil · FC Ferricrete/ironcap · LM Limonite (umum) · RL Red limonite · YL Yellow limonite · NT Nontronite · SB Silica boxwork · "
                                 "TR Transition · MN Manganese · ST Saprolite (umum) · ES Earthy saprolite · RS Rocky saprolite · SR Saprock"],
              ["LITO — sedimen (zona SED)*", "CL Lempung · SI Lanau · SA Pasir · GV Kerikil · AL Aluvium · CU Koluvium · TL Laterit terangkut · LG Lignit · "
                                             "CO Batubara/organik · MD Batulempung · SS Batupasir · CG Konglomerat · BX Breksi · ML Napal · LS Batugamping · CH Rijang"],
              ["LITO — batuan dasar", "DN Dunite · PT Peridotite · HZ Harzburgite · LH Lherzolite · SP Serpentinite · PC Peridotite conglomerate · UB Undescribed "
                                      "bedrock · WH* Wehrlit · SPT* Peridotit terserpentinisasi · PX* Piroksenit · WB* Websterit · OW* Olivin websterit · "
                                      "OP* Ortopiroksenit · OO* Olivin ortopiroksenit · CP* Klinopiroksenit · OC* Olivin klinopiroksenit · CT* Kromitit · "
                                      "UX* Breksi ultramafik/sesar · RO* Rodingit"],
              ["LITO — lainnya", "CB Carbonate · CV Cavity · BS Basalt · GB Gabbro · AD Andesite · GR Granitic rock · CO Coal/organic · TT* Troktolit · "
                                 "DL* Dolerit · AM* Amfibolit"],
              ["WARNA", "M Merah · MC Merah-coklat · C Coklat · CHJ Coklat-hijau · CHT Coklat-hitam · CB Coklat-biru · K Kuning · KC Kuning-coklat · "
                        "KHJ Kuning-hijau · HJ Hijau · HT Hitam · AB Abu-abu · AHJ Abu-hijau · AHT Abu-hitam"],
              ["HARD", "S Lunak (&lt; 3 Mohs) · M Sedang (3–6) · H Keras (&gt; 6)"],
              ["WTH", "LW Rendah · MW Sedang · HW Tinggi · NW Tidak lapuk"],
              ["SERP", "LS Rendah · MS Sedang · HS Tinggi · US Tidak terserpentinisasi"],
              ["MIN", "Ab Asbestos · Cr Chromite · Gi Garnierite · Gt Goethite · Hm Hematite · Mn Mangan oksida · Mt Magnetite · Ol Olivine · Px Pyroxene · "
                      "Sm Smectite · Sp Serpentine · Tl Talc"],
              ["KOMENTAR", "SW Swelling · BZ Batas zona · EOH End of hole"]], [22, 78])
isi.append(P("Kode database yang tidak ditulis di Form Logging (kolom tetap ada di database): Grain Size Cs Clay–Sand &lt; 2 mm · Gc Gravel 2–256 mm · Bd Boulder "
             "&gt; 256 mm; Fracture LF Low · MF Medium · HF High · NF Non Fracture. Revisi: kode serpentinisasi, pelapukan dan rekahan memakai dua huruf (mis. LS, "
             "MW, HF) agar tidak tertukar.", "note"))
isi.append(P("Catatan: kode CB dipakai untuk dua arti di kolom berbeda (LITO = Carbonate, WARNA = Coklat-biru); keduanya sah karena dibaca per kolom. Demikian "
             "pula LS (LITO = Batugamping, SERP = Rendah). Batuan sedimen MD, SS, CG, BX, ML, LS, CH boleh dipakai di BR bila lubang berakhir di satuan sedimen.", "note"))

# 16
isi += bagian("16. Revisi terhadap SOP rujukan yang memengaruhi pengisian", "SOP Percontohan Core Nikel Laterit &amp; Pengisian Drill Log, Lampiran Ringkasan Revisi")
isi += tabel([["No", "Bagian", "SOP rujukan", "Perubahan"],
              ["1", "Penyusunan core", "Benefisiasi (BNF)", "Batas zona (BZ)"],
              ["2", "Recovery", "Tidak diatur bila &gt; 100%", "Maksimal 100% + komentar SW; &lt; 80% diberi flag"],
              ["3", "Density", "Air 1.500 ml", "1.400 ml tetap (tidak ditulis)"],
              ["4", "Density", "\"Vol. Measure\" bermakna ganda", "Vol. Jangka Sorong dan Volume 2 dipisah"],
              ["5", "Density", "Hanya density basah", "Ditambah Dry Density, kadar air, cek Archimedes"],
              ["6", "Kode logging", "Kode 1 huruf (L/M/H)", "Kode 2 huruf (LS, MW, HF, …)"],
              ["7", "Grain size", "Gravel 2–265 mm", "Gravel 2–256 mm"],
              ["8", "Litologi", "LC termasuk litologi", "LC hanya di kolom Loss; % Lito 2 ditulis geologist (formulir versi 3)"],
              ["9", "Koordinat", "GPS genggam", "Survei total station/RTK = resmi"],
              ["12", "Formulir", "Drill log banyak kolom", "Form Logging 1 lembar (15 conto)"],
              ["13", "Header lubang", "Ditulis di lapangan", "Rencana bor (admin) + dihitung otomatis"],
              ["14", "Input data", "Diketik ulang", "Foto → dibaca 2 kali → disetujui verifier"],
              ["15", "Koreksi data", "Tanpa jejak", "Wajib alasan, riwayat tercatat"],
              ["16", "Berat kering &amp; timbang ulang", "Di drill log", "Berat kering dari laboratorium; timbang ulang tetap diinput di aplikasi (crosscheck)"],
              ["17", "Kode zona &amp; litologi", "TP, L, S, BD, BR; litologi laterit dan sebagian batuan dasar",
               "Zona SED + kode litologi sedimen dan ultramafik/ofiolit (v98, 12/12/2026)"]], [6, 22, 30, 42])
isi.append(P("Bagian SOP Percontohan yang tidak menyangkut pengisian Form Logging (foto core utuh/belah, labelling, sisipan QAQC, patok stop bor, pengiriman, "
             "crosscheck, progres bor, DDR, tanda tangan, dashboard, peta, Google Drive, struktur database) tidak dimuat di sini; lihat SOP tersebut dan "
             "Panduan Penggunaan Aplikasi X-Terra.", "note"))


def kaki(c, doc):
    c.saveState(); c.setFont("DV", 7.5); c.setFillColorRGB(0.4, 0.4, 0.4)
    c.drawString(L, 26, f"X-Terra · Panduan Pengisian Form Logging (F-BOR) · PT Terra Grapindo Eco Prima · versi {VERSI} · {TGL}")
    c.drawRightString(A4[0] - R, 26, f"hal. {doc.page}"); c.restoreState()


SimpleDocTemplate(OUT, pagesize=A4, leftMargin=L, rightMargin=R, topMargin=40, bottomMargin=48,
                  title="Panduan Pengisian Form Logging (F-BOR)", subject="X-Terra — Form Logging", author="PT Terra Grapindo Eco Prima"
                  ).build(isi, onFirstPage=kaki, onLaterPages=kaki)
print("tersimpan", OUT)
