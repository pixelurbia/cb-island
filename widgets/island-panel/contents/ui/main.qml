import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.ksvg as KSvg

// CB Island Panel: a panel layout that draws no background of its own, so the island's
// glass pill floats on the wallpaper. Widgets sit in a row (or column on a side panel).
ContainmentItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Panel "fit content" length follows these.
    Layout.minimumWidth: vertical ? 0 : row.implicitWidth
    Layout.preferredWidth: vertical ? 0 : row.implicitWidth
    Layout.maximumWidth: vertical ? -1 : row.implicitWidth
    Layout.minimumHeight: vertical ? row.implicitHeight : 0
    Layout.preferredHeight: vertical ? row.implicitHeight : 0
    Layout.maximumHeight: vertical ? row.implicitHeight : -1

    // Plasma takes the panel's clickable area from the shape of its background. With no
    // background that shape is empty/odd and left the middle of the panel click-through.
    // Hand the panel a full-size shape instead (drawn nowhere; only its outline is used).
    property Item panelRoot: null
    function findPanelRoot() {
        // Up through our ancestors first, then the window's top-level items.
        for (var p = root.parent; p; p = p.parent)
            if (p.panelMask !== undefined) return p
        var w = root.Window.window
        if (w && w.contentItem) {
            var kids = w.contentItem.children
            for (var i = 0; i < kids.length; i++)
                if (kids[i].panelMask !== undefined) return kids[i]
        }
        return null
    }
    KSvg.FrameSvgItem {
        id: clickShape
        parent: root.panelRoot ? root.panelRoot : root
        anchors.fill: parent
        imagePath: "widgets/panel-background"
        visible: false
    }
    Timer {
        id: claim
        interval: 250; repeat: true; running: true
        property int tries: 0
        onTriggered: {
            var r = root.findPanelRoot()
            if (r) {
                root.panelRoot = r
                r.panelMask = Qt.binding(function () { return clickShape.mask })
                console.warn("CB Island panel: clickable area set", clickShape.width + "x" + clickShape.height)
                stop()
            } else if (++tries > 40) {
                console.warn("CB Island panel: couldn't find the panel to set its clickable area")
                stop()
            }
        }
    }

    GridLayout {
        id: row
        anchors.fill: parent
        flow: root.vertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
        rowSpacing: 0
        columnSpacing: 0

        Repeater {
            model: root.Plasmoid.applets
            delegate: Item {
                id: slot
                required property var modelData
                readonly property Item applet: root.itemFor(modelData)
                // Size hints live on the widget's compact item (what panels show).
                readonly property Item rep: applet ? (applet.compactRepresentationItem || applet) : null

                Layout.fillHeight: !root.vertical
                Layout.fillWidth: root.vertical
                implicitWidth: rep ? Math.max(rep.Layout.minimumWidth, rep.Layout.preferredWidth, rep.implicitWidth, 0) : 0
                implicitHeight: rep ? Math.max(rep.Layout.minimumHeight, rep.Layout.preferredHeight, rep.implicitHeight, 0) : 0
                Layout.preferredWidth: implicitWidth
                Layout.preferredHeight: implicitHeight

                function adopt() {
                    if (!applet) return
                    applet.parent = slot
                    applet.anchors.fill = slot
                    applet.visible = true
                }
                onAppletChanged: adopt()
                Component.onCompleted: adopt()
            }
        }
    }
}
