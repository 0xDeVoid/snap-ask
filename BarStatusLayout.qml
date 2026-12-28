import QtQuick
import qs.sdk

BarFace {
    id: root

    padding: root.s(root.isCompact ? 6 : 8)
    tooltip: plugin ? plugin.t("tooltip_layout", "Left click: capture & ask. Right click: stop.") : ""

    readonly property string snapState: (plugin && plugin.main) ? plugin.main.state : "idle"
    readonly property string snapAnswer: (!root.isPreview && plugin && plugin.main) ? String(plugin.main.layoutAnswer || "") : ""
    readonly property string layoutText: (plugin && plugin.compositor && plugin.compositor.keyboardLayout)
        ? String(plugin.compositor.keyboardLayout).toUpperCase()
        : "EN"

    onClicked: {
        if (!root.isPreview && plugin && plugin.main) plugin.main.ask();
    }

    onRightClicked: {
        if (!root.isPreview && plugin && plugin.main) plugin.main.stop();
    }

    Item {
        implicitWidth: Math.max(layoutLabel.implicitWidth, root.s(root.isCompact ? 18 : 20))
        implicitHeight: Math.max(layoutLabel.implicitHeight, root.s(root.isCompact ? 14 : 16))
        width: implicitWidth
        height: implicitHeight

        PluginText {
            id: layoutLabel
            anchors.centerIn: parent
            visible: root.snapState === "idle"
            text: root.snapAnswer !== "" ? root.snapAnswer : root.layoutText
            font.pixelSize: root.s(root.isCompact ? 11 : 12)
            font.bold: true
            color: root.snapAnswer !== ""
                ? (root.snapAnswer.length === 1
                    ? (plugin ? plugin.theme.peach : "#ff3b30")
                    : (plugin ? plugin.theme.text : "#ffffff"))
                : (plugin ? plugin.theme.text : "#ffffff")
        }

        Item {
            id: spinner
            anchors.centerIn: parent
            visible: root.snapState === "loading" && !root.isPreview
            width: root.s(root.isCompact ? 13 : 14)
            height: width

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
            id: errorCross
            anchors.centerIn: parent
            visible: root.snapState === "error" && !root.isPreview
            width: root.s(root.isCompact ? 12 : 13)
            height: width

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: root.s(2)
                radius: height / 2
                color: plugin ? plugin.theme.red : "#ff3b30"
                rotation: 45
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: root.s(2)
                radius: height / 2
                color: plugin ? plugin.theme.red : "#ff3b30"
                rotation: -45
            }
        }
    }
}
