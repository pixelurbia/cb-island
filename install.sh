#!/usr/bin/env bash
# install.sh: install the CB Island widget for CB Monitor.
#
# Usage (run from project root):
#   ./install.sh              # install or update
#   ./install.sh --remove     # remove
#   ./install.sh --help       # help

set -euo pipefail

BASE="$(cd "$(dirname "$0")" && pwd)"
WIDGET_ID="org.cbmonitor.island"
WIDGET_SRC="$BASE/widgets/island"
PLASMOIDS="$HOME/.local/share/plasma/plasmoids"
WIDGET_DST="$PLASMOIDS/$WIDGET_ID"
# The panel layout the island sits in: a panel without a background, so the glass pill floats.
PANEL_ID="org.cbmonitor.islandpanel"
PANEL_SRC="$BASE/widgets/island-panel"
STATE_DIR="$HOME/.config/cb-monitor"
ISLAND_PREF="$STATE_DIR/island-pref"

say()  { printf '[island] %s\n' "$*"; }
warn() { printf '[island] %s\n' "$*" >&2; }

check_source() {
  [ -f "$WIDGET_SRC/metadata.json" ] || { warn "no metadata.json in $WIDGET_SRC"; exit 1; }
  [ -f "$WIDGET_SRC/contents/ui/main.qml" ] || { warn "no contents/ui/main.qml in $WIDGET_SRC"; exit 1; }
  python3 -I -c 'import json,sys; d=json.load(open(sys.argv[1])); assert d["KPlugin"]["Id"]==sys.argv[2], "KPlugin.Id must be "+sys.argv[2]' \
    "$WIDGET_SRC/metadata.json" "$WIDGET_ID" || { warn "metadata.json is invalid"; exit 1; }
}

install_widget() {
  check_source
  if command -v kpackagetool6 >/dev/null 2>&1; then
    # KDE's own installer: validates the package and registers it.
    if kpackagetool6 --type Plasma/Applet --show "$WIDGET_ID" >/dev/null 2>&1; then
      kpackagetool6 --type Plasma/Applet --upgrade "$WIDGET_SRC"
    else
      kpackagetool6 --type Plasma/Applet --install "$WIDGET_SRC"
    fi
  else
    mkdir -p "$PLASMOIDS"
    rm -rf "$WIDGET_DST"
    cp -r "$WIDGET_SRC" "$WIDGET_DST"
  fi
  [ -f "$WIDGET_DST/metadata.json" ] || { warn "install failed: $WIDGET_DST/metadata.json is missing"; exit 1; }

  if [ -f "$PANEL_SRC/metadata.json" ]; then
    if command -v kpackagetool6 >/dev/null 2>&1; then
      if kpackagetool6 --type Plasma/Applet --show "$PANEL_ID" >/dev/null 2>&1; then
        kpackagetool6 --type Plasma/Applet --upgrade "$PANEL_SRC"
      else
        kpackagetool6 --type Plasma/Applet --install "$PANEL_SRC"
      fi
    else
      rm -rf "$PLASMOIDS/$PANEL_ID"; cp -r "$PANEL_SRC" "$PLASMOIDS/$PANEL_ID"
    fi
  fi

  mkdir -p "$STATE_DIR"
  echo on > "$ISLAND_PREF"

  say "Installed to $WIDGET_DST"
  say "Test it in a window (doesn't touch your desktop):"
  say "  plasmawindowed $WIDGET_ID"
  say "If plasmashell was already showing an older copy, reload it once:"
  say "  systemctl --user restart plasma-plasmashell"
}

remove_widget() {
  if command -v kpackagetool6 >/dev/null 2>&1 && kpackagetool6 --type Plasma/Applet --show "$WIDGET_ID" >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --remove "$WIDGET_ID"
  fi
  rm -rf "$WIDGET_DST"
  # The background-free panel layout goes too; run `cb-theme island off` first so no panel still uses it.
  if command -v kpackagetool6 >/dev/null 2>&1 && kpackagetool6 --type Plasma/Applet --show "$PANEL_ID" >/dev/null 2>&1; then
    kpackagetool6 --type Plasma/Applet --remove "$PANEL_ID"
  fi
  rm -rf "$PLASMOIDS/$PANEL_ID"
  rm -f "$ISLAND_PREF"
  say "Removed."
}

case "${1:-install}" in
  --remove|-r) remove_widget ;;
  --help|-h|help) sed -n '3,7p' "$0" | sed 's/^# \{0,1\}//' ;;
  *) install_widget ;;
esac
