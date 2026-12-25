#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
W3L="$REPO_ROOT/war3-linux"
cd "$REPO_ROOT"

WORK="$(mktemp -d /tmp/war3_linux_ci_XXXXXX)"
trap 'rm -rf "$WORK"' EXIT

export WAR3_LINUX_HOME="$WORK/runtime"

echo "============================================================"
echo " Warcraft3-Linux — 10-Stage Automated Verification Suite    "
echo "============================================================"

echo "[1/10] Checking CLI usage & unknown command handling..."
/bin/bash "$W3L" --help | grep "Warcraft3-Linux" >/dev/null
! /bin/bash "$W3L" invalid-cmd >/dev/null 2>&1

echo "[2/10] Checking PE VS_FIXEDFILEINFO (0xFEEF04BD) & MPQ v1 binary inspector..."
python3 - "$WORK/mock_client" <<'PYMOCK'
import struct, sys
from pathlib import Path

cdir = Path(sys.argv[1])
cdir.mkdir(parents=True, exist_ok=True)

ms = (1 << 16) | 27
ls = (0 << 16) | 52240
pe_blob = b"MZ" + b"\x00" * 128 + struct.pack("<IIII", 0xFEEF04BD, 0x00010000, ms, ls) + b"\x00" * 64
(cdir / "War3.exe").write_bytes(pe_blob)
(cdir / "Game.dll").write_bytes(pe_blob)
(cdir / "worldedit.exe").write_bytes(pe_blob)

mpq_blob = b"MPQ\x1a" + struct.pack("<IIHHIIII", 32, 1024, 0, 3, 64, 128, 16, 10) + b"\x00" * 992
for name in ("war3.mpq", "War3x.mpq", "War3xLocal.mpq", "War3Patch.mpq"):
    (cdir / name).write_bytes(mpq_blob)

(cdir / "sample_test_map.w3x").write_bytes(b"HM3W" + b"\x00" * 508 + mpq_blob)
PYMOCK

python3 "$REPO_ROOT/scripts/pe_mpq_inspector.py" --client-dir "$WORK/mock_client" | grep "1.27.0.52240" >/dev/null

echo "[3/10] Testing 'war3-linux import' on directory & .tar.gz archive..."
/bin/bash "$W3L" import "$WORK/mock_client" --link | grep "1.27.0.52240" >/dev/null
tar -czf "$WORK/mock_war3_127a.tar.gz" -C "$WORK" mock_client
/bin/bash "$W3L" import "$WORK/mock_war3_127a.tar.gz" --dest "$WORK/extracted_client" | grep "4 mounted" >/dev/null
/bin/bash "$W3L" import "$WORK/mock_war3_127a.tar.gz" --dest "$WORK/extracted_slash/" | grep "4 mounted" >/dev/null

echo "[4/10] Testing 'war3-linux version' & 'config show'..."
/bin/bash "$W3L" version | grep "1.27.0.52240" >/dev/null
/bin/bash "$W3L" config show | grep "CLIENT_DIR=" >/dev/null

echo "[5/10] Testing 'war3-linux doctor'..."
/bin/bash "$W3L" doctor | grep "Warcraft III" >/dev/null

echo "[6/10] Testing 'war3-linux fetch-release --dry-run' private GitHub Release client pull..."
/bin/bash "$W3L" fetch-release --repo "user/Warcraft3-1.27a-Vault" --tag "v1.27a" --sha256 "8a18b4325c8a840aa1869550f1ec7cc26eb59021ea02091c45803db3ddf54edf" --dry-run | grep "Verify SHA256: 8a18b4325c8a" >/dev/null
! /bin/bash "$W3L" fetch-release --repo "invalid_repo_format" >/dev/null 2>&1
mkdir -p "$WORK/dl_pick"
touch "$WORK/dl_pick/_1.27.KK.rar"
sleep 0.02
touch "$WORK/dl_pick/SHA256SUMS_v1.27a.txt"
PICKED_ARC="$(python3 - "$WORK/dl_pick" <<'PYPICKTEST'
import os, sys
d = sys.argv[1]
exts = (".rar", ".tar.zst", ".tzst", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".zip", ".7z")
for nm in sorted(os.listdir(d), key=lambda n: os.path.getmtime(os.path.join(d, n)), reverse=True):
    if nm.lower().endswith(exts):
        print(nm); break
PYPICKTEST
)"
[[ "$PICKED_ARC" == "_1.27.KK.rar" ]] || { echo "Expected _1.27.KK.rar, got $PICKED_ARC"; exit 1; }

echo "[7/10] Testing 'war3-linux run --dry-run' (<54-char -loadfile staging & renderer flags)..."
FAKE_WINE="$WORK/fake_wine"
printf '#!/bin/sh\nexit 0\n' > "$FAKE_WINE"
chmod +x "$FAKE_WINE"
WAR3_WINE_RUNNER="$FAKE_WINE" /bin/bash "$W3L" run "$WORK/mock_client/sample_test_map.w3x" --dry-run --xvfb --opengl --window --timeout 10 | grep 'Maps\\Test\\WorldEditTestMap.w3x' >/dev/null
WAR3_WINE_RUNNER="$FAKE_WINE" /bin/bash "$W3L" run "$WORK/mock_client/sample_test_map.w3x" --dry-run --d3d --fullscreen | grep -- '-d3d' >/dev/null
WAR3_WINE_RUNNER="$FAKE_WINE" /bin/bash "$W3L" worldedit --dry-run | grep 'worldedit.exe' >/dev/null

echo "[8/10] Testing pure-Python X11 XWD -> PNG screenshot converter..."
python3 - "$WORK" <<'PYXWD'
import struct, subprocess, sys
from pathlib import Path

work = Path(sys.argv[1])
w, h = 16, 12
bpl = w * 4
hdr = struct.pack(">25I",
    100, 7, 2, 24, w, h, 0, 1, 32, 1, 32, 32, bpl, 4,
    0x00FF0000, 0x0000FF00, 0x000000FF, 8, 256, 0, w, h, 0, 0, 0)
pixels = struct.pack(">I", 0x002288EE) * (w * h)
xwd_p = work / "frame.xwd"
png_p = work / "frame.png"
xwd_p.write_bytes(hdr + pixels)
subprocess.run(["python3", "scripts/xwd_to_png.py", str(xwd_p), str(png_p)], check=True)
assert png_p.exists() and png_p.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n"
PYXWD

echo "[9/10] Testing setup input validation & Wine WoW64 SHA-256 tamper guards..."
! /bin/bash "$W3L" setup --renderer vulkan >/dev/null 2>&1
! /bin/bash "$W3L" setup --resolution invalid >/dev/null 2>&1
printf 'corrupted-archive' > "$WORK/bad_wine.tar.xz"
! YDWE_WOW64_TAR="$WORK/bad_wine.tar.xz" YDWE_WOW64_SHA256="0000000000000000000000000000000000000000000000000000000000000000" /bin/bash "$W3L" setup --install-wow64 --wow64-dir "$WORK/wow64_bad" >/dev/null 2>&1

echo "[10/10] Verifying zero proprietary Blizzard binaries (.mpq/.exe/.dll) are tracked in repository..."
FOUND_BINS="$(find "$REPO_ROOT" -maxdepth 3 \( -iname "*.mpq" -o -iname "*.exe" -o -iname "*.dll" -o -iname "*.rar" \) | wc -l)"
[[ "$FOUND_BINS" -eq 0 ]] || { echo "[FAIL] Found proprietary binary inside repo!"; exit 1; }

echo "============================================================"
echo " ALL 10/10 WARCRAFT3-LINUX VERIFICATION STAGES PASSED!      "
echo "============================================================"
