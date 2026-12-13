#!/usr/bin/env bash
# diagnose.sh: collect what's needed to troubleshoot CB Island (placement, settings) on another distro.
# Read-only: it changes nothing. Writes cb-island-report.txt in the current folder.
# Check the file before sharing it: it includes your panel layout and recent Plasma log lines.
#
#   ./island/diagnose.sh
set -uo pipefail
OUT="${1:-cb-island-report.txt}"
ISL="org.cbmonitor.island"
PANEL="org.cbmonitor.islandpanel"
PLASMOIDS="$HOME/.local/share/plasma/plasmoids"

{
echo "== system"
. /etc/os-release 2>/dev/null; echo "OS: ${PRETTY_NAME:-unknown}"
echo "Session: ${XDG_SESSION_TYPE:-?}  Desktop: ${XDG_CURRENT_DESKTOP:-?}"
plasmashell --version 2>/dev/null || echo "plasmashell --version failed"
kwin_wayland --version 2>/dev/null | head -1
(qtpaths6 --qt-version || qtpaths --qt-version) 2>/dev/null | sed 's/^/Qt: /'
python3 --version 2>&1
echo "plasmashell managed by systemd: $(systemctl --user is-active plasma-plasmashell.service 2>/dev/null || echo no)"

echo; echo "== screens"
if command -v kscreen-doctor >/dev/null; then
  kscreen-doctor -o 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g' | grep -E "Output:|enabled|disabled|Geometry|Scale|priority" | head -30
else echo "kscreen-doctor not found"; fi

echo; echo "== installed widgets"
for id in "$ISL" "$PANEL"; do
  if [ -f "$PLASMOIDS/$id/metadata.json" ]; then
    v=$(python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1]))["KPlugin"].get("Version","?"))' "$PLASMOIDS/$id/metadata.json" 2>/dev/null)
    echo "$id: installed (version $v)"
  else echo "$id: NOT installed in $PLASMOIDS"; fi
done
for m in org/kde/plasma/plasma5support org/kde/ksvg org/kde/notificationmanager org/kde/notification \
         org/kde/plasma/private/mpris org/kde/plasma/private/volume org/kde/ksysguard/sensors \
         org/kde/taskmanager org/kde/plasma/private/keyboardindicator; do
  found=no
  for d in $(qtpaths6 --query QT_INSTALL_QML 2>/dev/null) /usr/lib/qt6/qml /usr/lib64/qt6/qml /usr/lib/x86_64-linux-gnu/qt6/qml; do
    [ -d "$d/$m" ] && { found="yes ($d)"; break; }
  done
  echo "QML module ${m//\//.}: $found"
done

echo; echo "== island version and settings"
inst="$HOME/.config/cb-monitor/island-installed"
if [ -f "$inst" ]; then
  icommit=$(sed -n 's/^commit=//p' "$inst"); itime=$(sed -n 's/^installed=//p' "$inst")
  echo "installed commit: $icommit at $(date -d "@$itime" '+%F %T' 2>/dev/null)"
else
  icommit=""; itime=""
  echo "installed commit: unknown (installed with an older install.sh)"
fi
here="$(cd "$(dirname "$0")" && git rev-parse --short HEAD 2>/dev/null)"
[ -n "$here" ] && echo "this folder's commit: $here$([ -n "$icommit" ] && [ "${icommit%%+*}" != "$here" ] && echo '  <-- DIFFERENT from installed: run ./island/install.sh')"
ppid=$(pgrep -xo plasmashell)
if [ -n "$ppid" ]; then
  pstart=$(date -d "$(ps -o lstart= -p "$ppid")" +%s 2>/dev/null)
  echo "plasmashell started: $(date -d "@$pstart" '+%F %T' 2>/dev/null)"
  if [ -n "$itime" ] && [ -n "$pstart" ] && [ "$pstart" -lt "$itime" ]; then
    echo "  <-- STALE: Plasma started BEFORE the last install, so it still runs the old island and new settings can't be saved."
    echo "      Fix: systemctl --user restart plasma-plasmashell   (or log out and back in)"
  fi
fi
mx="$PLASMOIDS/$ISL/contents/config/main.xml"
for k in islandColor textSize pillWidth tabOrder; do
  grep -q "name=\"$k\"" "$mx" 2>/dev/null && echo "setting '$k' in installed widget: yes" || echo "setting '$k' in installed widget: NO (old copy installed)"
done
echo "island widgets and their saved look settings (only these keys are shown):"
python3 -I - "$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc" <<'PY'
import re, sys
keys = {"islandColor","textColor","accentColor","islandRadius","pillRadius","pillWidth","pillHeight","textSize",
        "pillTextSize","glassStyle","tabOrder","hiddenTabs","tabHeights","islandScreen"}
try:
    lines = open(sys.argv[1], encoding="utf-8", errors="replace").read().splitlines()
except OSError as e:
    print("  can't read appletsrc:", e); sys.exit()
group, plugin, islands, cfg = None, {}, [], {}
for ln in lines:
    m = re.match(r"^\[(.*)\]$", ln)
    if m: group = m.group(1); continue
    if "=" not in ln or group is None: continue
    k, v = ln.split("=", 1)
    a = re.match(r"^Containments\]\[(\d+)\]\[Applets\]\[(\d+)$", group)
    if a and k == "plugin" and v == "org.cbmonitor.island": islands.append(a.groups())
    c = re.match(r"^Containments\]\[(\d+)\]\[Applets\]\[(\d+)\]\[Configuration\]\[General$", group)
    if c and k in keys: cfg.setdefault(c.groups(), []).append(f"{k}={v}")
print(f"  {len(islands)} island widget(s)" + ("  <-- more than one: settings changed on one won't show on the other" if len(islands) > 1 else ""))
for cid, aid in islands:
    print(f"  containment {cid} applet {aid}: " + (", ".join(cfg.get((cid, aid), [])) or "(all defaults)"))
PY

echo; echo "== CB Monitor state"
for f in current dock island-pref glass-pref; do
  printf '%s: %s\n' "$f" "$(cat "$HOME/.config/cb-monitor/$f" 2>/dev/null || echo '(none)')"
done

echo; echo "== panels (from plasmashell)"
js='var p=panels(),o=[];for(var i=0;i<p.length;i++){var q=p[i];var w=q.widgets().map(function(x){return x.type}).join(",");o.push("panel "+i+": type="+q.type+" screen="+q.screen+" location="+q.location+" height="+q.height+" floating="+q.floating+" lengthMode="+q.lengthMode+" alignment="+q.alignment+" hiding="+q.hiding+" widgets=["+w+"]");}print(o.join("\n"))'
dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$js" 2>&1 \
  | sed -n 's/^ *string "//; s/"$//; p' | sed 's/\\n/\n/g' | grep -v "^method return"

echo; echo "== pill blur shape (frame.py)"
fp="$PLASMOIDS/$PANEL/contents/code/frame.py"
if [ -f "$fp" ]; then python3 -I "$fp" 15 4 0 4 0 2>&1; else echo "frame.py missing"; fi

echo; echo "== KWin blur"
echo "blurEnabled=$(kreadconfig6 --file kwinrc --group Plugins --key blurEnabled 2>/dev/null || echo '?') (empty = default on)"

echo; echo "== plasmashell log lines about the island (this boot)"
{ journalctl --user -b -u plasma-plasmashell --no-pager 2>/dev/null; journalctl --user -b _COMM=plasmashell --no-pager 2>/dev/null; } \
  | grep -iE "cbmonitor|cb island|island|islandpanel|frame\.py|config[A-Z][a-zA-Z]*\.qml|LivePreview" \
  | grep -v "Setting initial properties failed" | sort -u | tail -60
} > "$OUT" 2>&1

echo "Wrote $OUT. Please check it, then send it along with a screenshot of the top of the screen."
