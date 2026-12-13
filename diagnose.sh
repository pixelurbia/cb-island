#!/usr/bin/env bash
# diagnose.sh: collect what's needed to troubleshoot CB Island placement on another distro.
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
  | grep -iE "cbmonitor|cb island|island|islandpanel|frame\.py" \
  | grep -v "Setting initial properties failed" | sort -u | tail -60
} > "$OUT" 2>&1

echo "Wrote $OUT. Please check it, then send it along with a screenshot of the top of the screen."
