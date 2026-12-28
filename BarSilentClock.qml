import QtQuick
import qs.sdk

BarFace {
    id: root

    padding: root.s(root.isCompact ? 10 : 12)
    tooltip: plugin ? plugin.t("tooltip_clock", "Snap Ask dot-matrix clock (shows answer for 5s in Silent mode).") : ""

    property date now: new Date()

    readonly property string timeStr: Qt.formatTime(root.now, "HH:mm:ss")
    readonly property string dateStr: Qt.formatDate(root.now, "dddd, MMMM d").toUpperCase()
    readonly property string snapAnswer: (!root.isPreview && plugin && plugin.main) ? String(plugin.main.answer || "") : ""
    readonly property bool isSingle: root.snapAnswer.length === 1
    readonly property bool isMulti: root.snapAnswer.length > 1
    readonly property string displayDateStr: root.isSingle
        ? root.dateStr.replace(/\d{1,2}\s*$/, " " + root.snapAnswer.toUpperCase())
        : root.dateStr

    readonly property real dotSize: root.s(root.isCompact ? 1.8 : 2.1)
    readonly property real dotSpacing: root.s(root.isCompact ? 0.9 : 1.0)

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && !root.isPreview
        onTriggered: root.now = new Date()
    }

    QtObject {
        id: matrixFont
        readonly property var chars: ({
            "0": [1,1,1, 1,0,1, 1,0,1, 1,0,1, 1,1,1],
            "1": [0,1,0, 1,1,0, 0,1,0, 0,1,0, 1,1,1],
            "2": [1,1,1, 0,0,1, 1,1,1, 1,0,0, 1,1,1],
            "3": [1,1,1, 0,0,1, 1,1,1, 0,0,1, 1,1,1],
            "4": [1,0,1, 1,0,1, 1,1,1, 0,0,1, 0,0,1],
            "5": [1,1,1, 1,0,0, 1,1,1, 0,0,1, 1,1,1],
            "6": [1,1,1, 1,0,0, 1,1,1, 1,0,1, 1,1,1],
            "7": [1,1,1, 0,0,1, 0,0,1, 0,0,1, 0,0,1],
            "8": [1,1,1, 1,0,1, 1,1,1, 1,0,1, 1,1,1],
            "9": [1,1,1, 1,0,1, 1,1,1, 0,0,1, 1,1,1],
            ":": [0,0,0, 0,1,0, 0,0,0, 0,1,0, 0,0,0],
            ".": [0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,1,0],
            "-": [0,0,0, 0,0,0, 1,1,1, 0,0,0, 0,0,0],
            "+": [0,0,0, 0,1,0, 1,1,1, 0,1,0, 0,0,0],
            "/": [0,0,1, 0,0,1, 0,1,0, 1,0,0, 1,0,0],
            ",": [0,0,0, 0,0,0, 0,0,0, 0,1,0, 1,0,0],
            "=": [0,0,0, 1,1,1, 0,0,0, 1,1,1, 0,0,0],
            "?": [1,1,0, 0,0,1, 0,1,0, 0,0,0, 0,1,0],
            " ": [0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0],
            "A": [0,1,0, 1,0,1, 1,1,1, 1,0,1, 1,0,1],
            "B": [1,1,0, 1,0,1, 1,1,0, 1,0,1, 1,1,0],
            "C": [0,1,1, 1,0,0, 1,0,0, 1,0,0, 0,1,1],
            "D": [1,1,0, 1,0,1, 1,0,1, 1,0,1, 1,1,0],
            "E": [1,1,1, 1,0,0, 1,1,0, 1,0,0, 1,1,1],
            "F": [1,1,1, 1,0,0, 1,1,0, 1,0,0, 1,0,0],
            "G": [0,1,1, 1,0,0, 1,0,1, 1,0,1, 0,1,1],
            "H": [1,0,1, 1,0,1, 1,1,1, 1,0,1, 1,0,1],
            "I": [1,1,1, 0,1,0, 0,1,0, 0,1,0, 1,1,1],
            "J": [0,0,1, 0,0,1, 0,0,1, 1,0,1, 0,1,0],
            "K": [1,0,1, 1,1,0, 1,0,0, 1,1,0, 1,0,1],
            "L": [1,0,0, 1,0,0, 1,0,0, 1,0,0, 1,1,1],
            "M": [1,0,1, 1,1,1, 1,0,1, 1,0,1, 1,0,1],
            "N": [1,1,0, 1,0,1, 1,0,1, 1,0,1, 1,0,1],
            "O": [0,1,0, 1,0,1, 1,0,1, 1,0,1, 0,1,0],
            "P": [1,1,0, 1,0,1, 1,1,0, 1,0,0, 1,0,0],
            "Q": [0,1,0, 1,0,1, 1,0,1, 0,1,1, 0,0,1],
            "R": [1,1,0, 1,0,1, 1,1,0, 1,0,1, 1,0,1],
            "S": [0,1,1, 1,0,0, 0,1,0, 0,0,1, 1,1,0],
            "T": [1,1,1, 0,1,0, 0,1,0, 0,1,0, 0,1,0],
            "U": [1,0,1, 1,0,1, 1,0,1, 1,0,1, 0,1,0],
            "V": [1,0,1, 1,0,1, 1,0,1, 1,0,1, 0,1,0],
            "W": [1,0,1, 1,0,1, 1,0,1, 1,1,1, 1,0,1],
            "X": [1,0,1, 1,0,1, 0,1,0, 1,0,1, 1,0,1],
            "Y": [1,0,1, 1,0,1, 0,1,0, 0,1,0, 0,1,0],
            "Z": [1,1,1, 0,0,1, 0,1,0, 1,0,0, 1,1,1],
            "А": [0,1,0, 1,0,1, 1,1,1, 1,0,1, 1,0,1],
            "Б": [1,1,1, 1,0,0, 1,1,0, 1,0,1, 1,1,0],
            "В": [1,1,0, 1,0,1, 1,1,0, 1,0,1, 1,1,0],
            "Г": [1,1,1, 1,0,0, 1,0,0, 1,0,0, 1,0,0],
            "Д": [0,1,0, 1,0,1, 1,0,1, 1,1,1, 1,0,1],
            "Е": [1,1,1, 1,0,0, 1,1,0, 1,0,0, 1,1,1],
            "Ё": [1,1,1, 1,0,0, 1,1,0, 1,0,0, 1,1,1],
            "Ж": [1,0,1, 1,1,1, 0,1,0, 1,1,1, 1,0,1],
            "З": [1,1,0, 0,0,1, 0,1,0, 0,0,1, 1,1,0],
            "И": [1,0,1, 1,0,1, 1,1,1, 1,0,1, 1,0,1],
            "Й": [1,0,1, 1,0,1, 1,1,1, 1,0,1, 1,0,1],
            "К": [1,0,1, 1,1,0, 1,0,0, 1,1,0, 1,0,1],
            "Л": [0,1,1, 1,0,1, 1,0,1, 1,0,1, 1,0,1],
            "М": [1,0,1, 1,1,1, 1,0,1, 1,0,1, 1,0,1],
            "Н": [1,0,1, 1,0,1, 1,1,1, 1,0,1, 1,0,1],
            "О": [0,1,0, 1,0,1, 1,0,1, 1,0,1, 0,1,0],
            "П": [1,1,1, 1,0,1, 1,0,1, 1,0,1, 1,0,1],
            "Р": [1,1,0, 1,0,1, 1,1,0, 1,0,0, 1,0,0],
            "С": [0,1,1, 1,0,0, 1,0,0, 1,0,0, 0,1,1],
            "Т": [1,1,1, 0,1,0, 0,1,0, 0,1,0, 0,1,0],
            "У": [1,0,1, 1,0,1, 0,1,1, 0,0,1, 1,1,0],
            "Ф": [0,1,0, 1,1,1, 1,1,1, 0,1,0, 0,1,0],
            "Х": [1,0,1, 1,0,1, 0,1,0, 1,0,1, 1,0,1],
            "Ц": [1,0,1, 1,0,1, 1,0,1, 1,1,1, 0,0,1],
            "Ч": [1,0,1, 1,0,1, 1,1,1, 0,0,1, 0,0,1],
            "Ш": [1,0,1, 1,0,1, 1,0,1, 1,1,1, 1,1,1],
            "Щ": [1,0,1, 1,0,1, 1,0,1, 1,1,1, 0,0,1],
            "Э": [1,1,0, 0,0,1, 1,1,1, 0,0,1, 1,1,0],
            "Ю": [1,0,1, 1,1,1, 1,0,1, 1,1,1, 1,0,1],
            "Я": [0,1,1, 1,0,1, 0,1,1, 1,0,1, 1,0,1]
        })

        function pattern(ch) {
            return chars[ch] || chars[ch.toUpperCase()] || [0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0,0];
        }
    }

    component DotChar: Grid {
        id: dm
        property string ch: ""
        property color fg: plugin ? plugin.theme.text : "#ffffff"
        readonly property var pat: matrixFont.pattern(ch)

        columns: 3
        rows: 5
        spacing: root.dotSpacing

        Repeater {
            model: 15
            Rectangle {
                required property int index
                width: root.dotSize
                height: root.dotSize
                radius: root.dotSize / 2
                color: (dm.pat && dm.pat[index] === 1) ? dm.fg : Qt.alpha(dm.fg, 0.1)
            }
        }
    }

    Row {
        spacing: root.s(root.isCompact ? 6 : 8)

        Row {
            visible: root.isMulti
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.s(root.isCompact ? 2 : 2.5)

            Repeater {
                model: root.snapAnswer.length
                DotChar {
                    required property int index
                    ch: root.snapAnswer.charAt(index)
                    fg: (ch === "+" || ch === "-")
                        ? (plugin ? plugin.theme.peach : "#ff3b30")
                        : (plugin ? plugin.theme.text : "#ffffff")
                }
            }
        }

        Row {
            visible: !root.isMulti
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.s(root.isCompact ? 2 : 2.5)

            Repeater {
                model: root.timeStr.length
                DotChar {
                    required property int index
                    readonly property int colonIdx: root.timeStr.indexOf(":")
                    ch: root.timeStr.charAt(index)
                    fg: ch === ":"
                        ? (plugin ? plugin.theme.subtext0 : "#888888")
                        : (colonIdx === -1 || index < colonIdx
                            ? (plugin ? plugin.theme.blue : "#ffffff")
                            : (plugin ? plugin.theme.text : "#ffffff"))
                }
            }
        }

        Grid {
            visible: !root.isMulti
            columns: 1
            rows: 5
            spacing: root.dotSpacing
            anchors.verticalCenter: parent.verticalCenter

            Repeater {
                model: 5
                Rectangle {
                    width: root.dotSize
                    height: root.dotSize
                    radius: root.dotSize / 2
                    color: (index === 1 || index === 3)
                        ? Qt.alpha(plugin ? plugin.theme.surface2 : "#666666", 0.8)
                        : Qt.alpha(plugin ? plugin.theme.surface2 : "#666666", 0.15)
                }
            }
        }

        Row {
            visible: !root.isMulti
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.s(root.isCompact ? 2 : 2.5)

            Repeater {
                model: root.displayDateStr.length
                DotChar {
                    required property int index
                    readonly property bool isSnapSlot: root.isSingle && index === root.displayDateStr.length - 1
                    ch: root.displayDateStr.charAt(index)
                    fg: {
                        if (isSnapSlot || /[0-9]/.test(ch)) {
                            return plugin ? plugin.theme.peach : "#ff3b30";
                        }
                        if (/[\.\-\/\,]/.test(ch)) {
                            return plugin ? plugin.theme.surface2 : "#666666";
                        }
                        return plugin ? plugin.theme.subtext0 : "#888888";
                    }
                }
            }
        }
    }
}
