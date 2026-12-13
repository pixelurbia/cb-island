import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils
import "js/tabs.js" as Tabs

// Settings → Tabs: which tabs show, their order, and each tab's height.
KCMUtils.SimpleKCM {
    id: page
    signal configurationChanged()
    // Changes show on the island as you make them; Apply/OK keeps them, Cancel undoes them.
    LivePreview { id: preview; form: page; keys: ["tabOrder", "hiddenTabs", "tabHeights"] }
    function saveConfig() { preview.commit() }
    Component.onDestruction: preview.revert()
    property string cfg_tabOrder
    property string cfg_hiddenTabs
    property string cfg_tabHeights

    // Every tab, in the current order.
    readonly property var rows: Tabs.sorted(Tabs.ALL, cfg_tabOrder)
    readonly property var hidden: Tabs.ids(cfg_hiddenTabs)
    readonly property var heights: Tabs.parseHeights(cfg_tabHeights)

    function move(i, delta) {
        var ids = rows.map(function (t) { return t.id })
        var j = i + delta
        if (j < 0 || j >= ids.length) return
        var tmp = ids[i]; ids[i] = ids[j]; ids[j] = tmp
        cfg_tabOrder = ids.join(",")
    }
    function setShown(id, shown) {
        var h = hidden.filter(function (x) { return x !== id })
        if (!shown) h.push(id)
        cfg_hiddenTabs = h.join(",")
    }
    function resetHeight(id) {
        var m = Tabs.parseHeights(cfg_tabHeights)
        delete m[id]
        cfg_tabHeights = JSON.stringify(m)
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: i18n("Untick a tab to hide it; use the arrows to change the order. Drag the handle at the bottom of the island to change a tab's height; it is remembered per tab (double-click the handle to reset).")
        }

        Repeater {
            model: page.rows
            delegate: RowLayout {
                id: row
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                QQC2.CheckBox {
                    checked: page.hidden.indexOf(row.modelData.id) < 0
                    onToggled: page.setShown(row.modelData.id, checked)
                    QQC2.ToolTip.text: checked ? i18n("Shown") : i18n("Hidden")
                    QQC2.ToolTip.visible: hovered
                }
                Kirigami.Icon {
                    source: row.modelData.icon
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: row.modelData.label + (row.modelData.note ? "  (" + row.modelData.note + ")" : "")
                    opacity: page.hidden.indexOf(row.modelData.id) < 0 ? 1 : 0.5
                    elide: Text.ElideRight
                }
                QQC2.Label {
                    readonly property var h: page.heights[row.modelData.id]
                    text: h ? i18n("%1 px", h) : i18n("default")
                    opacity: 0.6
                }
                QQC2.ToolButton {
                    icon.name: "edit-undo"
                    enabled: page.heights[row.modelData.id] !== undefined
                    onClicked: page.resetHeight(row.modelData.id)
                    QQC2.ToolTip.text: i18n("Reset height")
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.ToolButton {
                    icon.name: "arrow-up"
                    enabled: row.index > 0
                    onClicked: page.move(row.index, -1)
                    QQC2.ToolTip.text: i18n("Move up")
                    QQC2.ToolTip.visible: hovered
                }
                QQC2.ToolButton {
                    icon.name: "arrow-down"
                    enabled: row.index < page.rows.length - 1
                    onClicked: page.move(row.index, 1)
                    QQC2.ToolTip.text: i18n("Move down")
                    QQC2.ToolTip.visible: hovered
                }
            }
        }

        QQC2.Button {
            text: i18n("Default order, all tabs, default heights")
            icon.name: "edit-reset"
            onClicked: { page.cfg_tabOrder = ""; page.cfg_hiddenTabs = ""; page.cfg_tabHeights = "" }
        }
    }
}
