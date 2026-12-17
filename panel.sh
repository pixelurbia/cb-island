#!/usr/bin/env bash
# panel.sh: put CB Island at the top centre of a screen (or take it away), using Plasma's desktop scripting.
# Works on its own; the CB Monitor theme's `cb-theme island ...` commands do the same.
#
#   ./panel.sh on              add the island panel (on the primary monitor, or the one you picked)
#   ./panel.sh off             remove it
#   ./panel.sh screen          list monitors as Plasma numbers them (the primary is marked)
#   ./panel.sh screen N        move the island to monitor N (remembered)
#   ./panel.sh screen auto     follow the primary monitor again (the default)
set -euo pipefail

ISLAND_ID="org.cbmonitor.island"
PANEL_ID="org.cbmonitor.islandpanel"
STATE_DIR="$HOME/.config/cb-monitor"          # shared with the CB Monitor theme and the widget
SCREEN_PREF="$STATE_DIR/island-screen"
HEIGHT=35
SAVED="$STATE_DIR/island-settings.json"       # the widget's settings, kept across off/on
IGNORE="${CB_ISLAND_IGNORE:-0}"                # first run: the dropped copy that's about to be removed
[[ "$IGNORE" =~ ^[0-9]+$ ]] || IGNORE=0

# Plasma forgets a widget's settings when its panel is removed, so `off` saves them and `on` puts them back.
# (searchShortcutSet is left out so the new widget registers Meta+Space again.)
save_js="var out={};var p=panels();for(var i=0;i<p.length;i++){var w=p[i].widgets('$ISLAND_ID');if(w.length){w[0].currentConfigGroup=['General'];var k=w[0].configKeys;for(var j=0;j<k.length;j++)if(k[j]!='searchShortcutSet')out[k[j]]=w[0].readConfig(k[j]);}}print(JSON.stringify(out));"
OLD_IDS="$STATE_DIR/island-old-widgets"       # removed widgets whose shortcut (Meta+Space) is cleaned up later
drop_old_shortcuts() { # Plasma keeps a removed panel around for "Undo" a while, so its shortcut lingers
  local id
  for id in $(cat "$OLD_IDS" 2>/dev/null); do
    [[ "$id" =~ ^[0-9]+$ ]] && dbus-send --session --print-reply --dest=org.kde.kglobalaccel /kglobalaccel org.kde.KGlobalAccel.unregister \
      string:plasmashell "string:activate widget $id" >/dev/null 2>&1 || true
  done
  rm -f "$OLD_IDS"
}

restore_js() { # JS that writes the saved settings into widget `w`
  local j; j="$(cat "$SAVED" 2>/dev/null || true)"
  python3 -I -c 'import json,sys; json.loads(sys.argv[1])' "$j" >/dev/null 2>&1 || j="{}"
  printf 'w.currentConfigGroup=["General"];var s=%s;for(var k in s)w.writeConfig(k,s[k]);' "$j"
}

say()  { printf '[island] %s\n' "$*"; }
warn() { printf '[island] %s\n' "$*" >&2; }

plasma_eval() { # run a Plasma desktop script, print what it print()ed
  local out
  out="$(dbus-send --session --print-reply --dest=org.kde.plasmashell /PlasmaShell \
    org.kde.PlasmaShell.evaluateScript "string:$1" 2>&1)" || { warn "Plasma didn't answer: is plasmashell running?"; return 1; }
  printf '%s\n' "$out" | grep -v '^method return' | sed -n 's/^ *string "//; s/"$//; p' | sed 's/\\n/\n/g'
}

primary_js() { # JS that sets `var prim` to Plasma's number for the primary monitor (its screen 0 isn't always it)
  local pos x y
  pos="$(kscreen-doctor -j 2>/dev/null | python3 -I -c '
import json, sys
try:
    o = [o for o in json.load(sys.stdin)["outputs"] if o.get("enabled")]
    p = min(o, key=lambda o: o.get("priority") or 99)["pos"]
    print(p["x"], p["y"])
except Exception:
    pass' 2>/dev/null)"
  read -r x y <<< "$pos"
  if [[ "${x:-}" =~ ^-?[0-9]+$ && "${y:-}" =~ ^-?[0-9]+$ ]]; then
    printf 'var prim=0;for(var si=0;si<screenCount;si++){var sg=screenGeometry(si);if(sg.x==%s&&sg.y==%s)prim=si;}' "$x" "$y"
  else
    printf 'var prim=0;'
  fi
}

screen_js() { # JS that sets `var isc`: the screen you picked, or the primary
  local n; n="$(cat "$SCREEN_PREF" 2>/dev/null || true)"
  if [[ "$n" =~ ^[0-9]+$ ]]; then printf '%svar isc=(%s<screenCount)?%s:prim;' "$(primary_js)" "$n" "$n"
  else printf '%svar isc=prim;' "$(primary_js)"; fi
}

installed() { kpackagetool6 --type Plasma/Applet --show "$ISLAND_ID" >/dev/null 2>&1 || [ -d "$HOME/.local/share/plasma/plasmoids/$ISLAND_ID" ]; }

case "${1:-}" in
  on)
    installed || { warn "CB Island isn't installed: run ./install.sh first"; exit 1; }
    drop_old_shortcuts
    r="$(plasma_eval "$(screen_js)var p=panels(),found=false;for(var i=0;i<p.length;i++){var ws=p[i].widgets('$ISLAND_ID');for(var j=0;j<ws.length;j++)if(ws[j].id!=${IGNORE})found=true;}if(found)print('exists');else{var top=null;try{top=new Panel('$PANEL_ID');}catch(e){}if(!top||top instanceof Error||typeof top.addWidget!=='function'){top=new Panel('org.kde.panel');print('fallback');}top.screen=isc;top.location='top';top.height=$HEIGHT;top.floating=false;top.lengthMode='fit';top.alignment='center';top.hiding='windowsgobelow';var w=top.addWidget('$ISLAND_ID');$(restore_js)print('added');}")" || exit 1
    case "$r" in
      *exists*) say "The island is already on screen." ;;
      *fallback*added*) say "Island added at the top centre, in a plain Plasma panel: Plasma hasn't loaded CB Island's own see-through panel yet."
                        say "Log out and back in, then run: cb-island-panel off && cb-island-panel on" ;;
      *added*)  say "Island added at the top centre." ;;
      *)        warn "Plasma didn't add the island: $r"; exit 1 ;;
    esac
    mkdir -p "$STATE_DIR"; echo on > "$STATE_DIR/island-pref" ;;
  off)
    mkdir -p "$STATE_DIR"
    j="$(plasma_eval "$save_js" 2>/dev/null | tail -1)"
    if python3 -I -c 'import json,sys; assert json.loads(sys.argv[1])' "$j" >/dev/null 2>&1; then printf '%s\n' "$j" > "$SAVED"; fi
    ids="$(plasma_eval "var o=[];var p=panels();for(var i=0;i<p.length;i++){var w=p[i].widgets('$ISLAND_ID');for(var j=0;j<w.length;j++)o.push(w[j].id);}print(o.join(' '));" 2>/dev/null | tail -1)"
    plasma_eval "var p=panels();for(var i=0;i<p.length;i++)if(p[i].widgets('$ISLAND_ID').length)p[i].remove();" >/dev/null && say "Island removed."
    [ -n "$ids" ] && printf '%s\n' $ids >> "$OLD_IDS"
    mkdir -p "$STATE_DIR"; echo off > "$STATE_DIR/island-pref" ;;
  screen)
    if [ "${2:-}" = auto ]; then
      rm -f "$SCREEN_PREF"
      plasma_eval "$(primary_js)var p=panels();for(var i=0;i<p.length;i++)if(p[i].widgets('$ISLAND_ID').length)p[i].screen=prim;" >/dev/null
      say "The island follows the primary monitor."
    elif [[ "${2:-}" =~ ^[0-9]+$ ]]; then
      r="$(plasma_eval "if($2<screenCount){var p=panels();for(var i=0;i<p.length;i++)if(p[i].widgets('$ISLAND_ID').length)p[i].screen=$2;print('ok')}else print('no')")"
      [[ "$r" == *ok* ]] || { warn "There's no screen $2 (see ./panel.sh screen)."; exit 1; }
      mkdir -p "$STATE_DIR"; echo "$2" > "$SCREEN_PREF"; say "Island moved to screen $2."
    else
      echo "Screens (./panel.sh screen N):"
      plasma_eval "$(primary_js)var o=[];for(var i=0;i<screenCount;i++){var g=screenGeometry(i);o.push('  '+i+(i==prim?' (primary)':'')+': '+g.width+'x'+g.height+' at '+g.x+','+g.y)}print(o.join('\\n'))"
      echo "Island screen: $(cat "$SCREEN_PREF" 2>/dev/null || echo auto)  (auto = the primary monitor)"
    fi ;;
  *) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//' ;;
esac
