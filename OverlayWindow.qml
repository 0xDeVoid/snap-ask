import QtQuick
import Quickshell
import qs.sdk

PluginWindow {
    id: root

    readonly property string snapAnswer: (plugin && plugin.main) ? String(plugin.main.overlayAnswer || "") : ""
    readonly property bool activeOverlay: root.snapAnswer !== ""

    layer: "overlay"
    exclusiveZone: -1
    color: "transparent"
    anchors {
        top: true
    }
    margins {
        top: plugin ? plugin.s(6) : 6
    }
    mask: Region {}
    visible: root.activeOverlay

    implicitWidth: pill.implicitWidth
    implicitHeight: pill.implicitHeight

    Rectangle {
        id: pill
        implicitWidth: label.implicitWidth + (plugin ? plugin.s(20) : 20)
        implicitHeight: label.implicitHeight + (plugin ? plugin.s(10) : 10)
        radius: plugin ? Math.max(plugin.s(8), plugin.theme.borderRadius) : 10
        color: plugin ? plugin.theme.base : "#111111"

        PluginText {
            id: label
            anchors.centerIn: parent
            text: root.snapAnswer
            font.pixelSize: plugin ? plugin.s(12) : 12
            font.bold: true
            color: root.snapAnswer.length === 1
                ? (plugin ? plugin.theme.peach : "#ff3b30")
                : (plugin ? plugin.theme.text : "#ffffff")
        }
    }
}
