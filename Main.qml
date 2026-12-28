import QtQuick
import qs.sdk

PluginMain {
    id: root

    property string state: "idle"   // "idle" | "loading" | "error"
    property string answer: ""      // shown in BarSilentClock for 5s
    property string lastAnswer: ""
    property int runToken: 0

    readonly property bool isSilent: !!(plugin && plugin.notifications && plugin.notifications.dnd)

    function showError() {
        root.state = "error";
        errorResetTimer.restart();
    }

    function showAnswer(text, silentMode) {
        const clean = String(text || "").trim();
        if (clean === "") {
            showError();
            return;
        }
        root.lastAnswer = clean;
        root.state = "idle";
        errorResetTimer.stop();

        if (silentMode) {
            root.answer = clean;
            answerResetTimer.restart();
        } else if (plugin) {
            plugin.notify(plugin.t("notif_answer", "Answer"), clean);
        }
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
        answerResetTimer.stop();
        root.answer = "";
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
        answerResetTimer.stop();
        root.state = "idle";
        root.answer = "";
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
        onTriggered: root.answer = ""
    }

    Ipc {
        function ask(): string {
            return root.ask();
        }

        function stop(): string {
            return root.stop();
        }

        function demo(text: string): string {
            root.showAnswer(String(text || "a"), true);
            return "ok";
        }

        function status(): string {
            return JSON.stringify({
                state: root.state,
                silent: root.isSilent,
                backend: plugin ? String(plugin.setting("backend", "agy")) : "agy",
                lastAnswer: root.lastAnswer
            });
        }
    }

    onUnloading: stop()
}
