"""Adendum Panduan Pengisian Form Logging v2 -> kode v98 (zona SED, litologi sedimen & ultramafik, % LITO2).

Pakai:  python3 buat_adendum_kode.py FOLDER_FONT_DEJAVU KELUARAN.pdf
"""
import os
import sys

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle

FONT_DIR, OUT = sys.argv[1], sys.argv[2]
pdfmetrics.registerFont(TTFont("DV", os.path.join(FONT_DIR, "DejaVuSans.ttf")))
pdfmetrics.registerFont(TTFont("DVB", os.path.join(FONT_DIR, "DejaVuSans-Bold.ttf")))
pdfmetrics.registerFont(TTFont("DVC", os.path.join(FONT_DIR, "DejaVuSansCondensed.ttf")))
pdfmetrics.registerFont(TTFont("DVCB", os.path.join(FONT_DIR, "DejaVuSansCondensed-Bold.ttf")))
pdfmetrics.registerFontFamily("DV", normal="DV", bold="DVB")
pdfmetrics.registerFontFamily("DVC", normal="DVC", bold="DVCB")
HIJAU = colors.Color(0.12, 0.42, 0.31)

J = ParagraphStyle("j", fontName="DVB", fontSize=12.5, leading=16, textColor=HIJAU, spaceAfter=2)
H = ParagraphStyle("h", fontName="DVB", fontSize=9.5, leading=12, textColor=HIJAU, spaceBefore=7, spaceAfter=3)
P = ParagraphStyle("p", fontName="DV", fontSize=8.2, leading=11, spaceAfter=3)
S = ParagraphStyle("s", fontName="DVC", fontSize=7.2, leading=9)
SB = ParagraphStyle("sb", parent=S, fontName="DVCB", textColor=colors.white)


def tabel(baris, lebar):
    t = Table([[Paragraph(str(x), SB if i == 0 else S) for x in r] for i, r in enumerate(baris)], colWidths=[w * mm for w in lebar], repeatRows=1)
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, 0), HIJAU), ("GRID", (0, 0), (-1, -1), 0.4, colors.grey),
                           ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.Color(0.95, 0.96, 0.95)]),
                           ("VALIGN", (0, 0), (-1, -1), "TOP"), ("TOPPADDING", (0, 0), (-1, -1), 1.5), ("BOTTOMPADDING", (0, 0), (-1, -1), 1.5)]))
    return t


isi = [
    Paragraph("ADENDUM PANDUAN PENGISIAN FORM LOGGING — KODE v98", J),
    Paragraph("Berlaku mulai Formulir F-BOR versi 3 dan X-Terra versi 2026-12-12.204. Melengkapi (tidak mengganti) Panduan Pengisian Form Logging v2. "
              "Semua kode lama tetap berlaku dan artinya tidak berubah.", P),
    Paragraph("1. Ringkasan perubahan", H),
    Paragraph("<b>a. Kode zona SED.</b> Dipakai untuk material terangkut atau batuan sedimen yang ditembus pemboran, baik di atas profil laterit "
              "(aluvium, koluvium, laterit terangkut) maupun bila lubang menembus satuan sedimen di sekitar Kompleks Ultramafik. "
              "Urutan zona yang diperiksa sistem: TP/SED → L → S → BD/BR. SED di bawah L atau S tetap boleh, tetapi wajib diberi KOMENTAR alasannya.", P),
    Paragraph("<b>b. Kolom % LITO2.</b> Sekarang ditulis geologist di formulir (versi 3) dan di templat Excel. % LITO1 + % LITO2 = 100 dan tidak boleh lebih. "
              "Bila % LITO2 dikosongkan, sistem mengisinya 100 − % LITO1 (formulir versi 2 tetap terbaca). Bila LITO2 kosong, % LITO2 juga kosong.", P),
    Paragraph("<b>c. Kode litologi tambahan</b> untuk sedimen dan batuan ultramafik/ofiolit (tabel 2 dan 3). Penamaan ultramafik mengikuti klasifikasi IUGS "
              "berdasarkan proporsi olivin, ortopiroksen dan klinopiroksen (Le Maitre dkk., 2002).", P),
    Paragraph("2. Litologi sedimen dan material terangkut (zona SED)", H),
    tabel([["Kode", "Nama", "Ciri lapangan singkat"],
           ["CL", "Lempung (clay)", "Plastis, butir tidak teraba. Sudah dipakai di DH-NPG 10."],
           ["SI", "Lanau (silt)", "Terasa kasar halus di gigi/jari, tidak plastis."],
           ["SA", "Pasir (sand)", "Butir 0,06–2 mm terlihat; catat bila membundar/terpilah."],
           ["GV", "Kerikil (gravel)", "Fragmen 2–64 mm, lepas."],
           ["AL", "Aluvium", "Campuran lempung–pasir–kerikil endapan sungai, fragmen membundar, berlapis."],
           ["CU", "Koluvium", "Rombakan lereng, fragmen menyudut aneka batuan, tanpa perlapisan, tidak menerus ke batuan dasar."],
           ["TL", "Laterit terangkut", "Material limonit/pisolit hasil rombakan; boleh di zona L bila tetap dihitung sebagai limonit."],
           ["LG", "Lignit", "Hitam-coklat, ringan, sisa tumbuhan. CO tetap dipakai untuk batubara/material organik umum."],
           ["MD", "Batulempung", "Lempung terkompaksi/berlapis (serpih termasuk di sini)."],
           ["SS", "Batupasir", "Pasir tersemen."],
           ["CG", "Konglomerat aneka bahan", "Fragmen membundar beragam jenis. Bila fragmen dominan ultramafik pakai PC."],
           ["BX", "Breksi sedimen", "Fragmen menyudut tersemen, aneka bahan."],
           ["ML", "Napal", "Lempung gampingan, bereaksi lemah dengan HCl."],
           ["LS", "Batugamping / kalsilutit", "Bereaksi kuat dengan HCl. CB tetap untuk urat/karbonat sekunder di profil laterit."],
           ["CH", "Rijang / radiolarit", "Sangat keras, pecahan konkoidal, sering merah/hijau."]], [12, 38, 120]),
    Paragraph("3. Batuan dasar ultramafik dan kompleks ofiolit (zona BD/BR)", H),
    tabel([["Kode", "Nama", "Keterangan"],
           ["DN, HZ, LH, PT, SP", "Dunit, harzburgit, lherzolit, peridotit, serpentinit", "Kode lama, tetap."],
           ["WH", "Wehrlit", "Peridotit olivin + klinopiroksen (olivin 40–90 %)."],
           ["PX", "Piroksenit (umum)", "Piroksen > 60 %, jenis piroksen belum dibedakan."],
           ["WB, OW", "Websterit, olivin websterit", "Ortopiroksen + klinopiroksen; OW bila olivin 10–40 %."],
           ["OP, OO", "Ortopiroksenit, olivin ortopiroksenit", "Didominasi ortopiroksen (bastit)."],
           ["CP, OC", "Klinopiroksenit, olivin klinopiroksenit", "Didominasi klinopiroksen."],
           ["SPT", "Peridotit terserpentinisasi", "Hanya bila jenis peridotit tidak dapat dikenali. Bila dapat dikenali, pakai kodenya (mis. HZ) dan isi kolom SERP."],
           ["CT", "Kromitit", "Kromit > 90 %, umumnya lensa di dalam dunit."],
           ["PC", "Konglomerat fragmen ultramafik", "Kode lama (PERIDOTITE CONGLOMERATE), juga boleh di zona SED."],
           ["UX", "Breksi ultramafik / sesar", "Fragmen ultramafik menyudut dalam matriks tergerus/serpentin."],
           ["RO", "Rodingit", "Batuan Ca-silikat putih-hijau pucat di dalam serpentinit."],
           ["GB, TT, DL, BS, AM", "Gabro, troktolit, dolerit, basal, amfibolit", "Batuan mafik kompleks ofiolit (GB, BS kode lama)."],
           ["MD, SS, CG, BX, ML, LS, CH", "Batuan sedimen sebagai batuan dasar", "Dipakai di BR bila lubang berakhir di satuan sedimen, bukan ultramafik."]], [32, 50, 88]),
    Paragraph("4. Membedakan sedimen (SED) dari saprolit bertekstur halus", H),
    Paragraph("Lempung atau pasir di dalam profil belum tentu sedimen. Pakai zona S bila tekstur batuan asal, fragmen ultramafik menyudut atau boxwork masih terlihat "
              "dan menerus ke bawah. Pakai SED bila ada fragmen membundar, pemilahan, perlapisan, sisa organik/lignit, atau fragmen batuan asing "
              "(batugamping, rijang, batupasir). Bila ragu, tulis di KOMENTAR dan tandai untuk uji XRD dan rasio MgO–Al₂O₃–Ni–Cr dari assay.", P),
    Paragraph("5. Rujukan", H),
    Paragraph("Brand, N.W., Butt, C.R.M. &amp; Elias, M. (1998). Nickel laterites: classification and features. <i>AGSO Journal of Australian Geology &amp; Geophysics</i> 17(4), 81–88. · "
              "Butt, C.R.M. &amp; Cluzel, D. (2013). Nickel laterite ore deposits: weathered serpentinites. <i>Elements</i> 9, 123–128. · "
              "Elias, M. (2002). Nickel laterite deposits — geological overview, resources and exploitation. <i>CODES Special Publication</i> 4, 205–220. · "
              "Freyssinet, Ph. dkk. (2005). Ore-forming processes related to lateritic weathering. <i>Economic Geology 100th Anniversary Volume</i>, 681–722. · "
              "Le Maitre, R.W. (ed.) (2002). <i>Igneous Rocks: A Classification and Glossary of Terms</i>, 2nd ed. Cambridge University Press. · "
              "Marsh, E.E., Anderson, E.D. &amp; Gray, F. (2013). Nickel-cobalt laterites — a deposit model. USGS SIR 2010-5070-H. · "
              "Surono dkk. (1993). Peta Geologi Lembar Batui, Sulawesi, skala 1:250.000. Pusat Penelitian dan Pengembangan Geologi, Bandung.", S),
]
SimpleDocTemplate(OUT, pagesize=A4, leftMargin=18 * mm, rightMargin=18 * mm, topMargin=12 * mm, bottomMargin=10 * mm,
                  title="Adendum Panduan Pengisian Form Logging - kode v98", author="PT Terra Grapindo Eco Prima").build(isi)
print("tersimpan", OUT)
