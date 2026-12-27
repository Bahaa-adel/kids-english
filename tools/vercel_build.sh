#!/usr/bin/env bash
set -euo pipefail

FLUTTER_DIR="/tmp/flutter"
if [ ! -d "$FLUTTER_DIR" ]; then
  git clone --depth 1 -b stable https://github.com/flutter/flutter.git "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
flutter config --enable-web
flutter pub get
flutter build web --release --no-wasm-dry-run --base-href /

rm -f build/web/.htaccess build/web/*.map

python3 - <<'PY'
import json
from pathlib import Path

web_dir = Path("build/web")
exclude = {".htaccess", "sw.js", "flutter_service_worker.js", "precache_manifest.json"}
precache = ["./"]
for p in sorted(web_dir.rglob("*")):
    if not p.is_file() or p.name in exclude or p.suffix == ".map" or p.name.startswith("."):
        continue
    precache.append("./" + p.relative_to(web_dir).as_posix())
(web_dir / "precache_manifest.json").write_text(json.dumps(precache, indent=2), encoding="utf-8")
print(f"Wrote precache_manifest.json ({len(precache)} entries)")
PY
