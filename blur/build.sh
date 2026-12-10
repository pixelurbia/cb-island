#!/usr/bin/env bash
# Build and install the CB Island live-blur plugin (org.cbmonitor.blur).
#
# It needs Qt 6 and KF6 WindowSystem development files matching your system. On an image-based
# distro (Bazzite, Kinoite, …) build inside a distrobox of the same Fedora release:
#   distrobox create --name cb-build --image registry.fedoraproject.org/fedora-toolbox:$(rpm -E %fedora)
#   distrobox enter cb-build -- sudo dnf install -y cmake gcc-c++ ninja-build \
#       qt6-qtbase-devel qt6-qtdeclarative-devel kf6-kwindowsystem-devel extra-cmake-modules
#   distrobox enter cb-build -- ./build.sh build
#   ./build.sh install            # on the host
#
# Usage: ./build.sh build | install | remove
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DEST="$HOME/.local/lib64/qt6/qml"
ENVFILE="$HOME/.config/environment.d/cb-island-qml.conf"

case "${1:-}" in
  build)
    cmake -S "$HERE" -B "$HERE/build" -G Ninja -DCMAKE_BUILD_TYPE=Release
    cmake --build "$HERE/build"
    echo "Built: $HERE/build/qml/org/cbmonitor/blur" ;;
  install)
    [ -f "$HERE/build/qml/org/cbmonitor/blur/qmldir" ] || { echo "Run '$0 build' first." >&2; exit 1; }
    mkdir -p "$DEST/org/cbmonitor"
    rm -rf "$DEST/org/cbmonitor/blur"
    cp -r "$HERE/build/qml/org/cbmonitor/blur" "$DEST/org/cbmonitor/blur"
    # Let Plasma find it: environment.d is read by the systemd user session at login;
    # set it for the running session too, then restart plasmashell.
    mkdir -p "$(dirname "$ENVFILE")"
    echo "QML_IMPORT_PATH=$DEST" > "$ENVFILE"
    systemctl --user set-environment QML_IMPORT_PATH="$DEST"
    systemctl --user restart plasma-plasmashell.service || true
    echo "Installed to $DEST/org/cbmonitor/blur; Plasma restarted." ;;
  remove)
    rm -rf "$DEST/org/cbmonitor/blur" "$ENVFILE"
    systemctl --user unset-environment QML_IMPORT_PATH || true
    systemctl --user restart plasma-plasmashell.service || true
    echo "Removed." ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
