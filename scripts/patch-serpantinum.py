#!/usr/bin/env python3
"""Idempotent Serpantinum QML patcher for snap-ask (status + silent clock)."""

from __future__ import annotations

import os
import shutil
import sys
from pathlib import Path

BACKUP_ROOT = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "snap-ask" / "backups"
MARKER = "snap-ask patch"


def find_serpantinum_src() -> tuple[str, Path] | tuple[None, None]:
    serp_bin = shutil.which("serpantinum")
    if not serp_bin:
        candidate = Path.home() / ".local/bin/serpantinum"
        if candidate.exists():
            serp_bin = str(candidate)
    if not serp_bin:
        return None, None
    real = Path(serp_bin).resolve()
    tree_root = real.parent.parent
    src = tree_root / "src"
    if not (src / "quickshell/bar/faces").is_dir():
        return None, None
    version = tree_root.name if tree_root.parent.name == "versions" else "current"
    return version, src


def atomic_write_break_hardlink(path: Path, content: str) -> None:
    tmp = path.with_name(f".{path.name}.snap-ask.tmp")
    tmp.write_text(content, encoding="utf-8")
    os.chmod(tmp, 0o644)
    os.replace(tmp, path)


def backup_file(version: str, rel: str, path: Path) -> Path:
    dest = BACKUP_ROOT / version / rel
    dest.parent.mkdir(parents=True, exist_ok=True)
    if not dest.exists():
        shutil.copy2(path, dest)
    return dest


def patch_kb_face(text: str) -> str:
    if MARKER in text:
        return text

    state_block = f"""    // {MARKER}: status indicator in place of layout
    property string snapState: "idle"

    function applySnapState(raw) {{
        let st = String(raw || "").trim();
        if (st === "loading") {{
            snapErrorResetTimer.stop();
            root.snapState = "loading";
        }} else if (st === "error") {{
            root.snapState = "error";
            snapErrorResetTimer.restart();
        }} else {{
            snapErrorResetTimer.stop();
            root.snapState = "idle";
        }}
    }}

    Timer {{
        id: snapErrorResetTimer
        interval: 5000
        repeat: false
        onTriggered: {{
            if (root.snapState === "error") root.snapState = "idle";
        }}
    }}

    FileView {{
        id: snapStateFile
        path: "/tmp/snap-ask.state"
        watchChanges: !root.isPreview
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.applySnapState(typeof text === "function" ? text() : text)
    }}

    SubscriptionGate {{"""

    text_anchor = """    Text {
        text: root.kbLayout
        font.family: ThemeBackend.fontFamily
        font.pixelSize: s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }"""

    text_repl = """    Item {
        id: kbTextSlot
        implicitWidth: Math.max(kbLayoutText.implicitWidth, s(root.isCompact ? 18 : 20))
        implicitHeight: Math.max(kbLayoutText.implicitHeight, s(root.isCompact ? 14 : 16))
        width: implicitWidth
        height: implicitHeight

        Text {
            id: kbLayoutText
            anchors.centerIn: parent
            visible: root.snapState === "idle"
            text: root.kbLayout
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(root.isCompact ? 11 : 12)
            font.bold: true
            color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        Item {
            id: snapSpinner
            anchors.centerIn: parent
            visible: root.snapState === "loading"
            width: s(root.isCompact ? 13 : 14)
            height: width

            Canvas {
                anchors.fill: parent
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let cx = width / 2;
                    let cy = height / 2;
                    let r = Math.min(cx, cy) - 1.5;
                    ctx.lineWidth = 2;
                    ctx.lineCap = "round";
                    ctx.strokeStyle = Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.25);
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.stroke();
                    ctx.strokeStyle = ThemeBackend.text;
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
                running: snapSpinner.visible
            }
        }

        Item {
            id: snapErrorCross
            anchors.centerIn: parent
            visible: root.snapState === "error"
            width: s(root.isCompact ? 12 : 13)
            height: width

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: s(2)
                radius: height / 2
                color: "#ff3b30"
                rotation: 45
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: s(2)
                radius: height / 2
                color: "#ff3b30"
                rotation: -45
            }
        }
    }"""

    if "    SubscriptionGate {" not in text or text_anchor not in text:
        raise RuntimeError("KbFace.qml anchors not found")

    text = text.replace("    SubscriptionGate {", state_block, 1)
    text = text.replace(text_anchor, text_repl, 1)

    btn_anchor = """            buttonIcon: root.showIcon ? "󰌌" : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.kbLayout"""
    btn_repl = """            buttonIcon: (root.showIcon && root.snapState === "idle") ? "󰌌" : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.snapState === "idle" ? root.kbLayout : \"\""""
    if btn_anchor in text:
        text = text.replace(btn_anchor, btn_repl, 1)

    btn_click = """            onClicked: root.switchLayout()

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: kbPill.cornerRadius"""
    btn_overlay = """            onClicked: root.switchLayout()

            Item {
                anchors.centerIn: parent
                visible: root.snapState === "loading"
                width: s(root.isCompact ? 13 : 14)
                height: width

                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        let cx = width / 2;
                        let cy = height / 2;
                        let r = Math.min(cx, cy) - 1.5;
                        ctx.lineWidth = 2;
                        ctx.lineCap = "round";
                        ctx.strokeStyle = Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.25);
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.stroke();
                        ctx.strokeStyle = ThemeBackend.text;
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
                    running: parent.visible
                }
            }

            Item {
                anchors.centerIn: parent
                visible: root.snapState === "error"
                width: s(root.isCompact ? 12 : 13)
                height: width

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: s(2)
                    radius: height / 2
                    color: "#ff3b30"
                    rotation: 45
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: s(2)
                    radius: height / 2
                    color: "#ff3b30"
                    rotation: -45
                }
            }

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: kbPill.cornerRadius"""
    if btn_click in text:
        text = text.replace(btn_click, btn_overlay, 1)

    return text


def patch_badge_face(text: str) -> str:
    if MARKER in text:
        return text

    if "import Quickshell.Io" not in text:
        imp_anchor = "import QtQuick.Layouts\n"
        if imp_anchor not in text:
            raise RuntimeError("BadgeFace.qml import anchor not found")
        text = text.replace(imp_anchor, imp_anchor + "import Quickshell.Io\n", 1)

    state_anchor = "    implicitWidth: bodyLoader.item ? bodyLoader.item.implicitWidth : 0"
    state_block = f"""    // {MARKER}: silent dot-matrix answer overlay
    property string snapAnswer: ""
    property bool snapArmed: false
    readonly property bool snapIsSingle: snapAnswer.length === 1
    readonly property bool snapIsMulti: snapAnswer.length > 1
    readonly property string displayDateStr: {{
        if (snapIsSingle) {{
            return dateStr.replace(/\\d{{1,2}}\\s*$/, " " + snapAnswer.toUpperCase());
        }}
        return dateStr;
    }}

    function applySnapAnswer(raw) {{
        if (!badgeFaceRoot.snapArmed) {{
            badgeFaceRoot.snapArmed = true;
            return;
        }}
        let a = String(raw || "").trim();
        if (a.length > 30) a = a.substring(0, 30);
        if (a === "") {{
            snapAnswerTimer.stop();
            badgeFaceRoot.snapAnswer = "";
            return;
        }}
        badgeFaceRoot.snapAnswer = a;
        snapAnswerTimer.restart();
    }}

    Timer {{
        id: snapAnswerTimer
        interval: 5000
        repeat: false
        onTriggered: badgeFaceRoot.snapAnswer = ""
    }}

    FileView {{
        id: snapAnswerFile
        path: "/tmp/snap-ask.answer"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: badgeFaceRoot.applySnapAnswer(typeof text === "function" ? text() : text)
    }}

    implicitWidth: bodyLoader.item ? bodyLoader.item.implicitWidth : 0"""

    if state_anchor not in text:
        raise RuntimeError("BadgeFace.qml state anchor not found")
    text = text.replace(state_anchor, state_block, 1)

    punct_anchor = '            ",": [0,0,0, 0,0,0, 0,0,0, 0,1,0, 1,0,0],\n'
    punct_repl = (
        punct_anchor
        + '            "+": [0,0,0, 0,1,0, 1,1,1, 0,1,0, 0,0,0],\n'
        + '            "=": [0,0,0, 1,1,1, 0,0,0, 1,1,1, 0,0,0],\n'
        + '            "?": [1,1,0, 0,0,1, 0,1,0, 0,0,0, 0,1,0],\n'
    )
    if punct_anchor in text:
        text = text.replace(punct_anchor, punct_repl, 1)

    z_anchor = '            "Z": [1,1,1, 0,0,1, 0,1,0, 1,0,0, 1,1,1]\n        })'
    cyr_repl = '''            "Z": [1,1,1, 0,0,1, 0,1,0, 1,0,0, 1,1,1],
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
        })'''
    if z_anchor in text:
        text = text.replace(z_anchor, cyr_repl, 1)

    row_anchor = """        Row {
            id: badgeRow
            spacing: widget ? widget.s(widget.isCompact ? 6 : 8.5) : 8.5

            Row {
                id: timeRow
                anchors.verticalCenter: parent.verticalCenter"""
    row_repl = """        Row {
            id: badgeRow
            spacing: widget ? widget.s(widget.isCompact ? 6 : 8.5) : 8.5

            Row {
                id: snapMultiRow
                visible: badgeFaceRoot.snapIsMulti
                anchors.verticalCenter: parent.verticalCenter
                spacing: widget ? widget.s(widget.isCompact ? 2 : 2.5) : 2.5

                Repeater {
                    model: badgeFaceRoot.snapAnswer.length

                    DotMatrixChar {
                        required property int index
                        character: badgeFaceRoot.snapAnswer.charAt(index)
                        activeColor: (character === "+" || character === "-") ? ThemeBackend.peach : ThemeBackend.text
                    }
                }
            }

            Row {
                id: timeRow
                visible: !badgeFaceRoot.snapIsMulti
                anchors.verticalCenter: parent.verticalCenter"""
    if row_anchor not in text:
        raise RuntimeError("BadgeFace.qml row anchor not found")
    text = text.replace(row_anchor, row_repl, 1)

    div_anchor = """            Grid {
                id: matrixDivider
                visible: widget ? widget.showDate : true"""
    div_repl = """            Grid {
                id: matrixDivider
                visible: !badgeFaceRoot.snapIsMulti && (widget ? widget.showDate : true)"""
    text = text.replace(div_anchor, div_repl, 1)

    date_anchor = """            Row {
                id: dateRow
                visible: widget ? widget.showDate : true
                anchors.verticalCenter: parent.verticalCenter
                spacing: widget ? widget.s(widget.isCompact ? 2 : 2.5) : 2.5

                Repeater {
                    model: badgeFaceRoot.dateStr.length

                    DotMatrixChar {
                        required property int index
                        character: badgeFaceRoot.dateStr.charAt(index)
                        activeColor: {
                            if (/[0-9]/.test(character)) {"""
    date_repl = """            Row {
                id: dateRow
                visible: !badgeFaceRoot.snapIsMulti && (widget ? widget.showDate : true)
                anchors.verticalCenter: parent.verticalCenter
                spacing: widget ? widget.s(widget.isCompact ? 2 : 2.5) : 2.5

                Repeater {
                    model: badgeFaceRoot.displayDateStr.length

                    DotMatrixChar {
                        required property int index
                        readonly property bool isSnapSlot: badgeFaceRoot.snapIsSingle && index === badgeFaceRoot.displayDateStr.length - 1
                        character: badgeFaceRoot.displayDateStr.charAt(index)
                        activeColor: {
                            if (isSnapSlot || /[0-9]/.test(character)) {"""
    if date_anchor not in text:
        raise RuntimeError("BadgeFace.qml date anchor not found")
    text = text.replace(date_anchor, date_repl, 1)

    return text


def patch_timedate_face(text: str) -> str:
    if MARKER in text:
        return text

    state_anchor = "    property string dateStr: fullDateStr.substring(0, typeInIndex)"
    state_block = f"""    property string dateStr: fullDateStr.substring(0, typeInIndex)

    // {MARKER}: system-font fallback for non-badge clock faces
    property string snapAnswer: ""
    property bool snapArmed: false
    readonly property bool snapOverlayActive: root.snapAnswer !== "" && root.timeStyle !== "badge"

    function applySnapAnswer(raw) {{
        if (!root.snapArmed) {{
            root.snapArmed = true;
            return;
        }}
        let a = String(raw || "").trim();
        if (a.length > 30) a = a.substring(0, 30);
        if (a === "") {{
            snapFallbackTimer.stop();
            root.snapAnswer = "";
            return;
        }}
        root.snapAnswer = a;
        snapFallbackTimer.restart();
    }}

    Timer {{
        id: snapFallbackTimer
        interval: 5000
        repeat: false
        onTriggered: root.snapAnswer = ""
    }}

    FileView {{
        id: snapFallbackFile
        path: "/tmp/snap-ask.answer"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.applySnapAnswer(typeof text === "function" ? text() : text)
    }}"""

    loader_anchor = """    Loader {
        id: faceLoader
        z: 2
        anchors.verticalCenter: parent.verticalCenter
        source: BarModuleRegistry.variantFaceFile("timedate", root.timeStyle)
        onLoaded: {
            if (item) item.widget = root;
        }
    }"""

    loader_repl = """    Loader {
        id: faceLoader
        z: 2
        visible: !root.snapOverlayActive
        width: visible ? implicitWidth : 0
        anchors.verticalCenter: parent.verticalCenter
        source: BarModuleRegistry.variantFaceFile("timedate", root.timeStyle)
        onLoaded: {
            if (item) item.widget = root;
        }
    }
    Text {
        id: snapFallbackText
        z: 2
        visible: root.snapOverlayActive
        width: visible ? implicitWidth : 0
        anchors.verticalCenter: parent.verticalCenter
        text: root.snapAnswer
        font.family: (typeof ThemeBackend !== "undefined" && ThemeBackend.fontFamily) ? ThemeBackend.fontFamily : ""
        font.pixelSize: root.s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.snapAnswer.length === 1
            ? ((typeof ThemeBackend !== "undefined" && ThemeBackend.peach) ? ThemeBackend.peach : "#ff3b30")
            : ((typeof ThemeBackend !== "undefined" && ThemeBackend.text) ? ThemeBackend.text : "#ffffff")
    }"""

    if state_anchor not in text or loader_anchor not in text:
        raise RuntimeError("TimeDateFace.qml anchors not found")

    text = text.replace(state_anchor, state_block, 1)
    text = text.replace(loader_anchor, loader_repl, 1)
    return text


TARGETS = [
    ("quickshell/bar/faces/kb/KbFace.qml", patch_kb_face),
    ("quickshell/bar/faces/timedate/BadgeFace.qml", patch_badge_face),
    ("quickshell/bar/faces/timedate/TimeDateFace.qml", patch_timedate_face),
]


def main() -> int:
    action = sys.argv[1] if len(sys.argv) > 1 else "--status"
    version, src = find_serpantinum_src()
    if not src or not version:
        print("Serpantinum not found")
        return 0 if action == "--status" else 1

    if action == "--status":
        print(f"Serpantinum version: {version}")
        for rel, _ in TARGETS:
            p = src / rel
            if not p.exists():
                print(f"  {rel}: missing")
                continue
            txt = p.read_text(encoding="utf-8")
            state = "patched" if (MARKER in txt or "snapState" in txt or "snapAnswer" in txt) else "unpatched"
            print(f"  {rel}: {state}")
        return 0

    if action == "--apply":
        changed = False
        for rel, fn in TARGETS:
            p = src / rel
            if not p.exists():
                print(f"[!] Missing {p}")
                continue
            txt = p.read_text(encoding="utf-8")
            if MARKER in txt:
                print(f"[=] Already patched: {rel}")
                continue
            backup_file(version, rel, p)
            patched = fn(txt)
            atomic_write_break_hardlink(p, patched)
            print(f"[+] Patched {rel} ({version})")
            changed = True
        if changed:
            print(f"[+] Backups stored in {BACKUP_ROOT / version}")
        return 0

    if action == "--restore":
        for rel, _ in TARGETS:
            bak = BACKUP_ROOT / version / rel
            p = src / rel
            if bak.exists() and p.exists():
                atomic_write_break_hardlink(p, bak.read_text(encoding="utf-8"))
                print(f"[+] Restored {rel} ({version})")
        return 0

    print(f"Unknown action: {action}", file=sys.stderr)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
