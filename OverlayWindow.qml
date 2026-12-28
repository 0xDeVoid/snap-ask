import QtQuick
import Quickshell
import qs.sdk

PluginWindow {
    id: root

    readonly property string snapState: (plugin && plugin.main) ? String(plugin.main.state || "idle") : "idle"
    readonly property string snapAnswer: (plugin && plugin.main) ? String(plugin.main.overlayAnswer || "") : ""
    readonly property string silentTarget: (plugin && plugin.main) ? String(plugin.main.silentTarget || "overlay") : "overlay"
    readonly property bool showStatus: root.silentTarget === "overlay" && (root.snapState === "loading" || root.snapState === "error")
    readonly property bool activeOverlay: root.snapAnswer !== "" || root.showStatus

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
        implicitWidth: (root.snapAnswer !== "" ? label.implicitWidth : statusSlot.width) + (plugin ? plugin.s(20) : 20)
        implicitHeight: (root.snapAnswer !== "" ? label.implicitHeight : statusSlot.height) + (plugin ? plugin.s(10) : 10)
        radius: plugin ? Math.max(plugin.s(8), plugin.theme.borderRadius) : 10
        color: plugin ? plugin.theme.base : "#111111"

        PluginText {
            id: label
            anchors.centerIn: parent
            visible: root.snapAnswer !== ""
            text: root.snapAnswer
            font.pixelSize: plugin ? plugin.s(12) : 12
            font.bold: true
            color: root.snapAnswer.length === 1
                ? (plugin ? plugin.theme.peach : "#ff3b30")
                : (plugin ? plugin.theme.text : "#ffffff")
        }

        Item {
            id: statusSlot
            anchors.centerIn: parent
            visible: root.snapAnswer === "" && root.showStatus
            width: plugin ? plugin.s(14) : 14
            height: width

            Item {
                id: spinner
                anchors.fill: parent
                visible: root.snapState === "loading"

                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const cx = width / 2;
                        const cy = height / 2;
                        const r = Math.min(cx, cy) - 1.5;
                        const fg = plugin ? plugin.theme.text : Qt.rgba(1, 1, 1, 1);
                        ctx.lineWidth = 2;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = Qt.rgba(fg.r, fg.g, fg.b, 0.25);
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.stroke();
                        ctx.strokeStyle = fg;
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, -Math.PI / 2, Math.PI * 0.45);
                        ctx.stroke();
                    }
                }

                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 850
                    loops: Animation.Infinite
                    running: spinner.visible && root.visible
                }
            }

            Item {
                anchors.fill: parent
                visible: root.snapState === "error"

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: plugin ? plugin.s(2) : 2
                    radius: height / 2
                    color: plugin ? plugin.theme.red : "#ff3b30"
                    rotation: 45
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: plugin ? plugin.s(2) : 2
                    radius: height / 2
                    color: plugin ? plugin.theme.red : "#ff3b30"
                    rotation: -45
                }
            }
        }
    }
}
