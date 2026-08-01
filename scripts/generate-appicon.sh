#!/usr/bin/env bash
# Rebuild AppIcon.icns from design/tally-master.png (or a path you pass).
#
# Usage:
#   ./scripts/generate-appicon.sh
#   ./scripts/generate-appicon.sh path/to/1024.png
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${1:-$REPO_ROOT/design/tally-master.png}"
ICONSET="$REPO_ROOT/design/AppIcon.iconset"
ICNS="$REPO_ROOT/Apps/Tally/Sources/Tally/Resources/AppIcon.icns"

if [ ! -f "$SRC" ]; then
  echo "error: source PNG not found: $SRC" >&2
  exit 1
fi

python3 - "$SRC" "$ICONSET" "$ICNS" <<'PY'
import subprocess, shutil, sys
from pathlib import Path

src, iconset_s, icns_s = map(Path, sys.argv[1:4])
iconset = iconset_s
if iconset.exists():
    shutil.rmtree(iconset)
iconset.mkdir(parents=True)
icns_s.parent.mkdir(parents=True, exist_ok=True)

at = chr(64)
sizes = [
    (f"icon_16x16.png", 16),
    (f"icon_16x16{at}2x.png", 32),
    (f"icon_32x32.png", 32),
    (f"icon_32x32{at}2x.png", 64),
    (f"icon_128x128.png", 128),
    (f"icon_128x128{at}2x.png", 256),
    (f"icon_256x256.png", 256),
    (f"icon_256x256{at}2x.png", 512),
    (f"icon_512x512.png", 512),
    (f"icon_512x512{at}2x.png", 1024),
]

for name, px in sizes:
    tmp = iconset / f"tmp_{px}.png"
    subprocess.check_call(
        ["sips", "-z", str(px), str(px), str(src), "--out", str(tmp)],
        stdout=subprocess.DEVNULL,
    )
    subprocess.check_call(
        ["sips", "-s", "dpiWidth", "72", "-s", "dpiHeight", "72", str(tmp)],
        stdout=subprocess.DEVNULL,
    )
    tmp.rename(iconset / name)
    print(f"  {name} ({px}x{px})")

subprocess.check_call(["iconutil", "-c", "icns", str(iconset), "-o", str(icns_s)])
print(f"wrote {icns_s}")
PY
