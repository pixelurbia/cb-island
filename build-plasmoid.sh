#!/usr/bin/env bash
# build-plasmoid.sh: build dist/cb-island-VERSION.plasmoid, one file to install from
# Add Widgets → Get New Widgets → Install Widget From Local File (or: kpackagetool6 -i FILE).
#
# The island's package carries the panel layout (contents/panel), panel.sh and diagnose.sh (contents/code), so
# on first run it can put itself in its own panel at the top of the screen. The Proton bridge (pcb) is built by
# .github/workflows/bridge.yml and attached to each release; Settings → General → Extras installs it.
set -euo pipefail

BASE="$(cd "$(dirname "$0")" && pwd)"
VERSION="$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["KPlugin"]["Version"])' "$BASE/widgets/island/metadata.json")"
OUT="$BASE/dist/cb-island-$VERSION.plasmoid"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

cp -r "$BASE/widgets/island" "$WORK/pkg"
cp -r "$BASE/widgets/island-panel" "$WORK/pkg/contents/panel"
install -m 755 "$BASE/panel.sh" "$WORK/pkg/contents/code/panel.sh"
install -m 755 "$BASE/diagnose.sh" "$WORK/pkg/contents/code/diagnose.sh"
find "$WORK/pkg" \( -name __pycache__ -o -name '*.pyc' \) -prune -exec rm -rf {} +

mkdir -p "$BASE/dist"
rm -f "$OUT"
(cd "$WORK/pkg" && zip -qr -X "$OUT" metadata.json contents)
echo "Built $OUT ($(du -h "$OUT" | cut -f1))"
