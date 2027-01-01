#!/usr/bin/env python3
"""Citra dasar Sentinel-2 (10 m) untuk peta offline X-Terra.

Kenapa: citra Esri dan peta OSM di menu Peta tidak boleh diunduh massal untuk dipakai offline
(kebijakan OSM: https://operations.osmfoundation.org/policies/tiles/). Data Copernicus Sentinel-2 bebas disimpan
dan dibagikan asalkan sumbernya disebut, sehingga ubinnya boleh ikut paket offline.

Cara: pilih citra paling bersih (SCL) dari arsip publik s3://sentinel-cogs, buang awan & bayangan, ambil persentil 35 per piksel (menekan kabut),
simpan ubin WebP z10-14 + tiles.json di peta/citra/sentinel_<proyek>/.
Pakai: pip install rasterio numpy pillow scipy ; python3 buat_citra_sentinel.py DSN|TGEP <folder repo>
"""
import concurrent.futures as F, io, json, math, os, re, sys, urllib.request, warnings
import numpy as np, rasterio
from PIL import Image
from rasterio.enums import Resampling
from rasterio.transform import from_bounds
from rasterio.vrt import WarpedVRT
from scipy.ndimage import binary_dilation

B = "https://sentinel-cogs.s3.us-west-2.amazonaws.com/"
AREA = {"DSN": ("51/M/UT", (121.68, -2.56, 121.92, -2.34)), "TGEP": ("51/M/UU", (121.68, -1.80, 121.88, -1.60))}
ZMIN, ZMAX, NSCENE = 10, 14, 16
ENV = dict(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR", GDAL_HTTP_MAX_RETRY="3", GDAL_HTTP_TIMEOUT="60")
if os.environ.get("SSL_CERT_FILE"): ENV["GDAL_CURL_CA_BUNDLE"] = os.environ["SSL_CERT_FILE"]
R = 20037508.342789244
xt = lambda lon, z: (lon + 180) / 360 * 2**z
yt = lambda lat, z: (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * 2**z

def daftar(p):
    x = urllib.request.urlopen(B + "?list-type=2&delimiter=/&prefix=" + p, timeout=60).read().decode()
    return re.findall("<CommonPrefixes><Prefix>([^<]*)", x)

def persentil(a, q):
    a = np.sort(a, axis=0); n = np.isfinite(a).sum(0)  # NaN terurut di akhir
    return np.take_along_axis(a, np.maximum(0, np.round((n - 1) * q).astype(int))[None], 0)[0]

def main(kode, repo):
    grid, (w, s, e, n) = AREA[kode]
    x0, x1, y0, y1 = int(xt(w, ZMAX)), int(xt(e, ZMAX)), int(yt(n, ZMAX)), int(yt(s, ZMAX))
    k = 2 * R / 2**ZMAX
    W, H = (x1 - x0 + 1) * 256, (y1 - y0 + 1) * 256
    T = from_bounds(x0 * k - R, R - (y1 + 1) * k, (x1 + 1) * k - R, R - y0 * k, W, H)
    def baca(url, h, wd, res):
        with rasterio.Env(**ENV), rasterio.open("/vsicurl/" + B + url) as d, WarpedVRT(d, crs="EPSG:3857", transform=T, width=W, height=H, resampling=res) as v:
            return v.read(out_shape=(v.count, h, wd))
    def bersih(p):
        try: return float(np.isin(baca(p + "SCL.tif", H // 32, W // 32, Resampling.nearest), [4, 5, 6, 7]).mean()), p
        except Exception: return -1.0, p
    with F.ThreadPoolExecutor(32) as ex:
        S = sum(ex.map(daftar, [f"sentinel-s2-l2a-cogs/{grid}/{y}/{m}/" for y in (2025, 2026) for m in range(1, 13)]), [])
        top = sorted(ex.map(bersih, S), reverse=True)[:NSCENE]
        for c, p in top: print(f"{c:.2f} {p.split('/')[-2]}")
        def ambil(a):
            scl = baca(a[1] + "SCL.tif", H, W, Resampling.nearest)[0]
            tci = baca(a[1] + "TCI.tif", H, W, Resampling.cubic)
            buruk = binary_dilation(~np.isin(scl, [4, 5, 6, 7]), iterations=12) | (tci.sum(0) == 0)
            return tci, buruk
    with F.ThreadPoolExecutor(4) as ex: A = list(ex.map(ambil, top))
    # per potongan baris agar hemat memori; persentil 35 menekan kabut tipis, piksel yang selalu berawan memakai nilai tergelap (persentil 12)
    M = np.empty((3, H, W), "float32"); warnings.simplefilter("ignore")
    for a in range(0, H, 256):
        t = np.stack([x[0][:, a:a + 256] for x in A]).astype("float32"); b = np.stack([x[1][a:a + 256] for x in A])
        t[t.sum(1, keepdims=True).repeat(3, 1) == 0] = np.nan; u = t.copy(); u[b[:, None].repeat(3, 1)] = np.nan
        m = persentil(u, 0.35); M[:, a:a + 256] = np.where(np.isnan(m), persentil(t, 0.12), m)
    kosong = np.isnan(M[0]); print("piksel tanpa data bersih: %.2f %%" % (kosong.mean() * 100))
    M = np.clip(255 * (np.nan_to_num(M) / 255) ** 0.72 * 1.12, 0, 255).astype("uint8")  # cerahkan hutan agar terbaca di lapangan
    img = Image.fromarray(np.moveaxis(np.concatenate([M, np.where(kosong, 0, 255).astype("uint8")[None]]), 0, 2), "RGBA")
    dasar, D = f"peta/citra/sentinel_{kode.lower()}", []
    for z in range(ZMAX, ZMIN - 1, -1):
        f = 2 ** (ZMAX - z); X0, Y0, X1, Y1 = x0 // f, y0 // f, x1 // f, y1 // f
        cv = Image.new("RGBA", ((X1 - X0 + 1) * 256, (Y1 - Y0 + 1) * 256))
        im = img if f == 1 else img.resize((W // f, H // f), Image.LANCZOS)
        cv.paste(im, (round((x0 / f - X0) * 256), round((y0 / f - Y0) * 256)))
        for x in range(X0, X1 + 1):
            for y in range(Y0, Y1 + 1):
                t = cv.crop(((x - X0) * 256, (y - Y0) * 256, (x - X0 + 1) * 256, (y - Y0 + 1) * 256))
                if not t.getchannel("A").getbbox(): continue
                p = f"{dasar}/{z}/{x}/{y}.webp"; os.makedirs(os.path.dirname(os.path.join(repo, p)), exist_ok=True)
                t.save(os.path.join(repo, p), "WEBP", quality=82, method=6); D.append(p)
    json.dump(D, open(os.path.join(repo, dasar, "tiles.json"), "w"))
    lon = lambda x: x / 2**ZMAX * 360 - 180
    lat = lambda y: math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * y / 2**ZMAX))))
    print(len(D), "ubin; bbox", [round(v, 5) for v in (lon(x0), lat(y1 + 1), lon(x1 + 1), lat(y0))])
    print("tanggal", sorted(re.search(r"_(20\d{6})_", p).group(1) for _, p in top))

main(sys.argv[1], sys.argv[2])
