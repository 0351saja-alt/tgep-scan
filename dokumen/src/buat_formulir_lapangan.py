"""Formulir Lapangan Lubang Bor F-BOR (TGEP) — versi 3.

Tata letak mengikuti versi 2 (dokumen/TGEP_Formulir_Lapangan_1Lembar_v2.pdf): A4 lanskap, 4 kotak hitam di sudut,
QR "TGEP|F-BOR|v3", 15 baris. Perubahan versi 3:
  * kolom baru "% LITO2" setelah LITO 2 (dulu dihitung sistem); lebar diambil dari kolom KOMENTAR;
  * kode zona SED dan kode litologi tambahan (v98) di legenda bawah;
  * tinggi baris 23,5 -> 22,5 pt agar legenda yang lebih panjang muat di atas kotak paraf.
  * (13-12-2026, permintaan user) judul "(TGEP)" -> "(TERRA GRAPH)" dan logo Terra (dokumen/src/logo_terra.png) di kiri judul.
    Isi QR tetap "TGEP|F-BOR|v3" karena dipakai pemindai; kolom dan posisi tabel tidak berubah.

Pakai:  python3 buat_formulir_lapangan.py FOLDER_FONT_DEJAVU KELUARAN.pdf
FOLDER_FONT_DEJAVU berisi DejaVuSans(-Bold).ttf dan DejaVuSansCondensed(-Bold).ttf
(rilis resmi: https://github.com/dejavu-fonts/dejavu-fonts/releases, versi 2.37).
"""
import os
import sys

from reportlab.graphics import renderPDF
from reportlab.graphics.barcode.qr import QrCodeWidget
from reportlab.graphics.shapes import Drawing
from reportlab.lib.pagesizes import A4, landscape
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

FONT_DIR, OUT = sys.argv[1], sys.argv[2]
for nama, berkas in [("DV", "DejaVuSans.ttf"), ("DVB", "DejaVuSans-Bold.ttf"),
                     ("DVC", "DejaVuSansCondensed.ttf"), ("DVCB", "DejaVuSansCondensed-Bold.ttf")]:
    pdfmetrics.registerFont(TTFont(nama, os.path.join(FONT_DIR, berkas)))

W, H = landscape(A4)
HIJAU = (0.12, 0.42, 0.31)
ZEBRA = (0.95, 0.96, 0.95)
VERSI = 3

c = canvas.Canvas(OUT, pagesize=(W, H))
c.setTitle(f"Formulir Lapangan Drill Log Terra Graph v{VERSI} (1 lembar)")
c.setAuthor("PT Terra Grapindo Eco Prima")
y = lambda top: H - top  # koordinat dari atas (seperti hasil ukur v2)

# kotak hitam sudut (penanda potret)
for x0, t0 in [(17.0, 17.0), (802.2, 17.0), (17.0, 555.6), (802.2, 555.6)]:
    c.rect(x0, y(t0 + 22.7), 22.7, 22.7, stroke=0, fill=1)

# judul
LOGO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "logo_terra.png")
c.drawImage(LOGO, 51.0, y(24.0 + 36.0), width=35.0, height=36.0, mask="auto")  # logo Terra di kiri judul (300 x 308 px)
XJ = 91.0  # judul dan petunjuk digeser ke kanan logo
c.setFillColorRGB(*HIJAU); c.setFont("DVB", 13); c.drawString(XJ, y(27.0 + 11.5), "FORMULIR LAPANGAN LUBANG BOR (TERRA GRAPH)")
c.setFillColorRGB(0, 0, 0); c.setFont("DV", 7.2)
PET = ["Desimal pakai KOMA (0,40). Satu nilai per kotak. Salah tulis: coret satu garis, tulis di sampingnya. Kosongkan bila tidak ada.",
       "Saat memotret, keempat kotak hitam harus terlihat."]
for i, t in enumerate(PET):
    c.drawString(XJ, y(44.7 + 8.5 * i + 6.5), t)
    assert XJ + pdfmetrics.stringWidth(t, "DV", 7.2) < 733.0 - pdfmetrics.stringWidth("PT Terra Grapindo Eco Prima", "DV", 6.5) - 12, "petunjuk menabrak teks kanan"
c.setFont("DVB", 9); c.drawRightString(733.0, y(30.0 + 8), "F-BOR")
c.setFont("DV", 6.5)
c.drawRightString(733.0, y(46.0 + 5.5), "PT Terra Grapindo Eco Prima")
c.drawRightString(733.0, y(54.0 + 5.5), f"versi formulir {VERSI}")
qr = QrCodeWidget(f"TGEP|F-BOR|v{VERSI}"); b = qr.getBounds(); s = 37.0
d = Drawing(s, s, transform=[s / (b[2] - b[0]), 0, 0, s / (b[3] - b[1]), 0, 0]); d.add(qr)
renderPDF.draw(d, c, 742.0, y(25.0 + s))

# kotak kepala
c.setLineWidth(1.0)
for x0, w, lab in [(51.0, 101.6, "BHID"), (152.6, 74.5, "TANGGAL"), (227.2, 61.0, "HAL. ke- / dari"), (288.1, 101.6, "LOGGER"),
                   (389.8, 54.2, "RIG"), (444.0, 88.1, "X GPS (6 digit)"), (532.0, 94.8, "Y GPS (7 digit)"), (626.9, 47.4, "Z GPS"), (674.3, 54.2, "EOH (m)")]:
    c.setStrokeColorRGB(0, 0, 0); c.rect(x0, y(73.7 + 25.5), w, 25.5, stroke=1, fill=0)
    c.setFillColorRGB(0.25, 0.25, 0.25); c.setFont("DVC", 6.0); c.drawString(x0 + 2.9, y(76.5 + 5.2), lab)
c.setFillColorRGB(0, 0, 0); c.setFont("DVCB", 7.0); c.drawString(51.0, y(106.7 + 6), "CORE SIZE")
c.setFont("DVC", 7.0)
for x0, lab in [(96.6, "NQ"), (128.1, "HQ")]:
    c.rect(x0, y(105.7 + 9.1), 9.1, 9.1, stroke=1, fill=0); c.drawString(x0 + 11.5, y(106.7 + 6), lab)
c.drawString(165.0, y(106.7 + 6), "Archimedes: Vol 1 = 1.400 ml (tetap), tulis Vol 2 setelah conto dicelup  ·  % LITO1 + % LITO2 = 100  ·  Berat kering oven diinput terpisah di aplikasi")

# tabel
KOL = [("NO", "", 22.9), ("FROM", "(m)", 32.0), ("TO", "(m)", 32.0), ("CORE", "L (m)", 32.0), ("LOSS", "DARI", 30.5), ("LOSS", "SAMPAI", 30.5),
       ("ZONA", "", 24.4), ("LITO", "1", 24.4), ("%", "LITO1", 24.4), ("LITO", "2", 24.4), ("%", "LITO2", 24.4), ("WARNA", "", 29.0),
       ("HARD", "", 22.9), ("WTH", "", 22.9), ("SERP", "", 22.9), ("SIL", "%", 22.9), ("GAR", "%", 22.9), ("MIN", "1", 22.9), ("%", "", 19.8),
       ("MIN", "2", 22.9), ("%", "", 19.8), ("DENS.", "P (cm)", 29.0), ("DENS.", "D (cm)", 29.0), ("BERAT", "BASAH g", 35.1),
       ("ARCHIMEDES", "VOL 2 (ml)", 42.7), ("BERAT", "CONTO kg", 36.6)]
X0, XEND = 28.3, 813.5
KOL.append(("KOMENTAR", "(SW=swelling)", XEND - X0 - sum(k[2] for k in KOL)))
T_HDR, H_HDR, H_ROW, N_ROW = 124.7, 31.2, 22.5, 15
x = X0
for a, bb, w in KOL:
    c.setFillColorRGB(*HIJAU); c.setStrokeColorRGB(0, 0, 0); c.setLineWidth(1.0)
    c.rect(x, y(T_HDR + H_HDR), w, H_HDR, stroke=1, fill=1)
    c.setFillColorRGB(1, 1, 1); c.setFont("DVCB", 6.2)
    if bb:
        c.drawCentredString(x + w / 2, y(130.2 + 5.6), a); c.drawCentredString(x + w / 2, y(137.6 + 5.6), bb)
    else:
        c.drawCentredString(x + w / 2, y(133.9 + 5.6), a)
    x += w
for i in range(N_ROW):
    t = T_HDR + H_HDR + i * H_ROW; x = X0
    for _, _, w in KOL:
        c.setLineWidth(0.5); c.setStrokeColorRGB(0, 0, 0)
        if i % 2: c.setFillColorRGB(*ZEBRA); c.rect(x, y(t + H_ROW), w, H_ROW, stroke=1, fill=1)
        else: c.rect(x, y(t + H_ROW), w, H_ROW, stroke=1, fill=0)
        x += w
    c.setFillColorRGB(0.55, 0.55, 0.55); c.setFont("DVC", 5.0); c.drawString(30.0, y(t + 2.1 + 4.2), str(i + 1))
t_leg = T_HDR + H_HDR + N_ROW * H_ROW + 5.0

# legenda kode (harus sama dengan lookup_code v98) — dibungkus otomatis di lebar tabel
FS, LH = 6.0, 7.4
def legenda(t, kelompok):
    xx, tt = X0, t
    for judul, isi in kelompok:
        if judul == "\n": xx, tt = X0, tt + LH; continue
        tok = [(judul, 1)] + [(w + ("  " if i < len(isi) - 1 else "      "), 0) for i, w in enumerate(isi)]
        for teks, tebal in tok:
            f = "DVCB" if tebal else "DVC"; lw = pdfmetrics.stringWidth(teks.rstrip(), f, FS)
            if xx + lw > XEND: xx, tt = X0 + 6, tt + LH
            c.setFont(f, FS); c.setFillColorRGB(0, 0, 0); c.drawString(xx, y(tt + FS - 0.8), teks)
            xx += pdfmetrics.stringWidth(teks, f, FS)
    return tt + LH

akhir = legenda(t_leg, [
    ("ZONA: ", ["TP", "SED", "L", "S", "BD", "BR"]), ("WARNA: ", ["AB AHJ AHT CHJ CHT CB C HJ HT KHJ KC K MC M"]), ("HARD: ", ["S M H"]),
    ("WTH: ", ["LW MW HW NW"]), ("SERP: ", ["LS MS HS US"]), ("MIN: ", ["Ab Cr Gi Gt Hm Mn Mt Ol Px Sm Sp Tl"]), ("\n", []),
    ("LITO laterit (TP/L/S): ", ["TP FC LM RL YL NT SB TR MN ST ES RS SR"]),
    ("sedimen (zona SED): ", ["CL lempung", "SI lanau", "SA pasir", "GV kerikil", "AL aluvium", "CU koluvium", "TL laterit terangkut", "LG lignit",
                             "CO batubara/organik", "MD batulempung", "SS batupasir", "CG konglomerat", "BX breksi", "ML napal", "LS batugamping", "CH rijang"]), ("\n", []),
    ("batuan dasar (BD/BR): ", ["DN dunit", "HZ harzburgit", "LH lherzolit", "WH wehrlit", "PT peridotit", "SPT peridotit terserpentinisasi", "SP serpentinit",
                               "PX piroksenit", "WB websterit", "OW ol-websterit", "OP ortopiroksenit", "OO ol-ortopiroksenit", "CP klinopiroksenit",
                               "OC ol-klinopiroksenit", "CT kromitit", "PC konglomerat fragmen ultramafik", "UX breksi ultramafik/sesar", "RO rodingit",
                               "GB gabro", "TT troktolit", "DL dolerit", "BS basal", "AM amfibolit", "AD andesit", "GR granitik", "CB karbonat",
                               "UB tak terdeskripsi", "CV rongga"]), ("\n", []),
    ("Density: ", ["P & D diukur 1 kali di tengah conto (5–15 cm). Loss core ditulis di LOSS DARI/SAMPAI, bukan di kolom lito. % LITO1 + % LITO2 = 100; LITO2 kosong → % LITO2 kosong."])])
assert akhir < 547.1, f"legenda menabrak kotak paraf ({akhir:.1f} pt)"

# kotak paraf
c.setLineWidth(0.9); c.setStrokeColorRGB(0, 0, 0)
for x0, lab in [(51.0, "DIISI OLEH (nama & paraf)"), (420.9, "DIPERIKSA OLEH (nama & paraf)")]:
    c.rect(x0, y(547.1 + 25.5), 358.6, 25.5, stroke=1, fill=0)
    c.setFillColorRGB(0.25, 0.25, 0.25); c.setFont("DVC", 6.0); c.drawString(x0 + 2.9, y(549.9 + 5.2), lab)
c.showPage(); c.save()
print("tersimpan", OUT, "| legenda", round(t_leg, 1), "–", round(akhir, 1), "pt dari atas; kotak paraf 547,1 pt")
