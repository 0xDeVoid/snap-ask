import QtQuick
import qs.sdk

PluginMain {
    id: root

    property string state: "idle"        // "idle" | "loading" | "error"
    property string answer: ""           // shown in BarSilentClock for 5s
    property string layoutAnswer: ""     // shown in BarStatusLayout for 5s
    property string overlayAnswer: ""    // shown in OverlayWindow for 5s
    property string lastAnswer: ""
    property int runToken: 0

    readonly property bool isSilent: !!(plugin && plugin.notifications && plugin.notifications.dnd)
    readonly property string silentTarget: plugin ? String(plugin.setting("silentTarget", "overlay")) : "overlay"
    readonly property bool manageBinds: plugin ? Boolean(plugin.setting("manageBinds", true)) : false
    readonly property string askKey: plugin ? String(plugin.setting("askKey", "CTRL + slash")) : "CTRL + slash"
    readonly property string stopKey: plugin ? String(plugin.setting("stopKey", "CTRL + apostrophe")) : "CTRL + apostrophe"
    property string lastSyncedBinds: ""

    function syncBinds(force) {
        if (!plugin || !plugin.permissions.has("exec")) return "error: missing exec permission";
        const keySig = (root.manageBinds ? "1" : "0") + "|" + root.askKey + "|" + root.stopKey;
        if (!force && keySig === root.lastSyncedBinds) return "unchanged";
        root.lastSyncedBinds = keySig;

        const scriptPath = plugin.path + "/bin/snap-bind";
        const argv = root.manageBinds
            ? ["python3", scriptPath, "apply", root.askKey, root.stopKey]
            : ["python3", scriptPath, "remove"];

        plugin.exec(argv, function(code, out, err) {
            if (code !== 0 && plugin) {
                plugin.log.warn("snap-bind failed (" + code + "): " + String(err || out || "").trim());
            } else if (plugin) {
                plugin.log.info("snap-bind: " + String(out || "").trim());
            }
        });
        return "synced";
    }

    onManageBindsChanged: bindDebounceTimer.restart()
    onAskKeyChanged: bindDebounceTimer.restart()
    onStopKeyChanged: bindDebounceTimer.restart()

    Timer {
        id: bindDebounceTimer
        interval: 400
        repeat: false
        onTriggered: root.syncBinds(false)
    }

    function clearAnswers() {
        answerResetTimer.stop();
        root.answer = "";
        root.layoutAnswer = "";
        root.overlayAnswer = "";
    }

    function showError() {
        root.state = "error";
        errorResetTimer.restart();
    }

    function showAnswer(text, silentMode, forcedTarget) {
        const clean = String(text || "").trim();
        if (clean === "") {
            showError();
            return;
        }
        root.lastAnswer = clean;
        root.state = "idle";
        errorResetTimer.stop();
        clearAnswers();

        const target = forcedTarget ? String(forcedTarget) : root.silentTarget;
        if (!silentMode || target === "toast") {
            if (plugin) plugin.notify(plugin.t("notif_answer", "Answer"), clean);
            return;
        }

        if (target === "clock") {
            root.answer = clean;
        } else if (target === "layout") {
            root.layoutAnswer = clean;
        } else {
            root.overlayAnswer = clean;
        }
        answerResetTimer.restart();
    }

    function ask() {
        if (!plugin) return "error: plugin not ready";
        if (root.state === "loading") return "loading";
        if (!plugin.permissions.has("exec")) {
            plugin.notify("Snap Ask", plugin.t("notif_no_exec", "Enable the exec permission for Snap Ask."));
            showError();
            return "error: missing exec permission";
        }

        const backend = String(plugin.setting("backend", "agy"));
        const maxNormal = Number(plugin.setting("maxLenNormal", 44));
        const maxSilent = Number(plugin.setting("maxLenSilent", 30));
        const copyClip = plugin.setting("copyClipboard", false) ? "1" : "0";
        const timeoutSecs = Number(plugin.setting("timeoutSecs", 60));
        const silentNow = root.isSilent;

        errorResetTimer.stop();
        clearAnswers();
        root.state = "loading";
        root.runToken += 1;
        const myToken = root.runToken;

        const scriptPath = plugin.path + "/bin/snap-ask";
        const argv = [
            "env",
            "SNAP_PLUGIN_MODE=1",
            "SNAP_BACKEND=" + backend,
            "SNAP_MAX_LEN_NORMAL=" + Math.round(maxNormal),
            "SNAP_MAX_LEN_SILENT=" + Math.round(maxSilent),
            "SNAP_COPY_CLIPBOARD=" + copyClip,
            "SNAP_TIMEOUT_SECS=" + Math.round(timeoutSecs),
            "SNAP_SILENT=" + (silentNow ? "1" : "0"),
            "bash",
            scriptPath
        ];

        const started = plugin.exec(argv, function(code, stdout, stderr) {
            if (myToken !== root.runToken) return;
            const out = String(stdout || "").trim();
            if (code !== 0 || out === "") {
                if (plugin) plugin.log.warn("snap-ask failed (" + code + "): " + String(stderr || "").trim());
                root.showError();
                return;
            }
            root.showAnswer(out, silentNow);
        });

        if (!started) {
            showError();
            return "error: failed to start exec";
        }
        return "started";
    }

    function stop() {
        root.runToken += 1;
        errorResetTimer.stop();
        clearAnswers();
        root.state = "idle";
        if (plugin && plugin.permissions.has("exec")) {
            plugin.exec(["bash", plugin.path + "/bin/snap-stop"], function() {});
        }
        return "stopped";
    }

    Timer {
        id: errorResetTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (root.state === "error") root.state = "idle";
        }
    }

    Timer {
        id: answerResetTimer
        interval: 5000
        repeat: false
        onTriggered: root.clearAnswers()
    }

    Ipc {
        function ask(): string {
            return root.ask();
        }

        function stop(): string {
            return root.stop();
        }

        function mode(target: string): string {
            const valid = ["overlay", "clock", "layout", "toast"];
            const t = String(target || "").trim();
            if (valid.indexOf(t) < 0) return "error: use overlay, clock, layout, or toast";
            if (plugin) plugin.setSetting("silentTarget", t);
            return "mode: " + t;
        }

        function demo(text: string): string {
            root.showAnswer(String(text || "a"), true, "");
            return "ok";
        }

        function status(): string {
            return JSON.stringify({
                state: root.state,
                silent: root.isSilent,
                silentTarget: root.silentTarget,
                backend: plugin ? String(plugin.setting("backend", "agy")) : "agy",
                manageBinds: root.manageBinds,
                askKey: root.askKey,
                stopKey: root.stopKey,
                lastAnswer: root.lastAnswer
            });
        }

        function syncBinds(): string {
            return root.syncBinds(true);
        }
    }

    onLoaded: bindDebounceTimer.restart()
    onUnloading: stop()
}
