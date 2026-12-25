#!/usr/bin/env bash
# Menyalin berkas aplikasi web ke dalam APK. Folder peta/ (data lokasi) dan supabase/ sengaja TIDAK disalin.
set -euo pipefail
SUMBER=${1:?pakai: siapkan-web.sh /jalur/tgep-scan}
TUJUAN="$(cd "$(dirname "$0")" && pwd)/app/src/main/assets/web"
rm -rf "$TUJUAN"; mkdir -p "$TUJUAN"
cd "$SUMBER"
cp index.html daftar.html daftar.js app.js config.js sw.js manifest.webmanifest icon-192.png icon-512.png logo-terra.png logo-npg.png logo-npg-peta.png "$TUJUAN/"
cp -r vendor "$TUJUAN/"
cd "$TUJUAN"; find . -type f | sed 's|^\./||' | LC_ALL=C sort > ../web-daftar.txt
echo "$(wc -l < ../web-daftar.txt) berkas, $(grep -o 'tgep-scan-v[0-9]*' sw.js | head -1)"
