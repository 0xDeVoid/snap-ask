# snap-ask

**English** | [Русский](README.ru.md)

Hotkey-triggered full-screen screenshot assistant for **Hyprland (Wayland)**. Press a keybind, capture the screen, query your local AI CLI (`agy`, `codex`, or `claude`), and receive a single-line answer as a desktop notification — without saving throwaway chat history.

## Features

- **Multi-backend CLI support**: choose between:
  - **Antigravity (`agy`)** — automatically deletes the temporary conversation created by each call (`conversations list --limit 0` diff + `conversations clean --yes`).
  - **OpenAI Codex (`codex`)** — uses `codex exec --ephemeral --image` in read-only sandbox (no session files saved).
  - **Claude Code (`claude`)** — uses `claude -p --no-session-persistence --allowedTools Read`.
  - **Qwen Code (`qwen`)** — uses `qwen -p` (passes `@/tmp/snap-ask.png`; requires a vision-capable model/provider in headless mode).
  - **Kimi Code (`kimi`)** — uses `kimi -p` (passes `/tmp/snap-ask.png` to the non-interactive runner).
- **Custom hotkeys**: pick your own ask and emergency-stop bindings during installation.
- **Ultra-short formatting**: single-choice answers return just the letter (`a`), multi-choice returns `a+d+e`, true/false returns `1+ 2- 3- 4+`, matching returns short unambiguous codes.
- **Emergency stop (`snap-stop`)**: kills the running request cleanly and resets state files.
- **Lock-safe clipboard copy**: closes inherited `flock` fd before invoking `wl-copy` so repeated triggers never stall.
- **Clean install & uninstall**: manages a single marked block in `~/.config/hypr/config/keybinds.lua` or `~/.config/hypr/hyprland.conf`.
- **Optional Serpantinum-only features**:
  - The core flow (hotkey -> screenshot -> AI CLI -> `notify-send`) works on **any** Hyprland (Wayland) setup.
  - Status bar indicator (spinner / red cross in place of keyboard layout) and **Silent mode** clock output (reading `~/.config/serpantinum/settings.json` `notifications.dnd` and rendering answers in `BadgeFace.qml` dot-matrix or `TimeDateFace.qml` system font fallback for 5s) work **only on Serpantinum (Quickshell)** with the optional QML patches. Other bars/notification daemons can still read `/tmp/snap-ask.state` and `/tmp/snap-ask.answer` directly.

## Requirements

- Linux + Wayland + **Hyprland**
- `grim`
- `notify-send` (`libnotify`)
- `python3`
- `wl-copy` (`wl-clipboard`, optional)
- At least one authenticated AI CLI: `agy`, `codex`, `claude`, `qwen`, or `kimi`

## Serpantinum 2.8.0+ Native Plugin (Recommended)

This repository is also a valid **Serpantinum plugin** (`devoid.snap-ask`) — no QML patching needed, updates will never wipe it out.

```bash
# Install directly from GitHub (Unchecked plugin: type yes twice)
serpantinum plugin install 0xDeVoid/snap-ask

# Or link a local clone for development
serpantinum plugin link .
```

Then:
1. Open **Settings → Plugins → Snap Ask** to pick your backend (`agy`, `codex`, `claude`, `qwen`, `kimi`), **Silent mode output** (`overlay`, `clock`, `layout`, or `toast`), character limits, timeout, and clipboard copy.
   - **`overlay`** (default) — compact click-through top pill that works even when DND is on, **without replacing your clock**.
   - **`clock`** — shows the answer in **Snap Ask clock** (dot-matrix, 1 letter replaces day digit).
   - **`layout`** — shows the answer in **Snap Ask layout** (replaces `RU`/`EN` for 5s, keeps your clock).
   - **`toast`** — always sends a normal notification.
2. Optionally add **Snap Ask layout** and/or **Snap Ask clock** in **Settings → Bar → General**.
3. Hyprland keybinds are **auto-managed** right from **Settings → Plugins → Snap Ask** (`manageBinds`, `askKey`, `stopKey`) using a dedicated marked block (`-- BEGIN snap-ask-plugin ... -- END snap-ask-plugin`). Turn off `manageBinds` if you prefer binding IPC manually:

```lua
hl.bind("CTRL + slash", hl.dsp.exec_cmd("serpantinum plugin ipc devoid.snap-ask ask"), { locked = true })
hl.bind("CTRL + apostrophe", hl.dsp.exec_cmd("serpantinum plugin ipc devoid.snap-ask stop"), { locked = true })
```

Useful IPC commands:
```bash
serpantinum plugin ipc devoid.snap-ask status
serpantinum plugin ipc devoid.snap-ask mode overlay   # overlay | clock | layout | toast
serpantinum plugin ipc devoid.snap-ask demo "a"
serpantinum plugin ipc devoid.snap-ask demo "1+ 2- 3- 4+"
```

## Quick Start (Standalone Hyprland / Legacy Patcher)

```bash
git clone https://github.com/0xDeVoid/snap-ask.git snap-ask
cd snap-ask
chmod +x install.sh bin/snap-ask bin/snap-stop
./install.sh
```

The interactive CLI menu lets you:
1. **Install / Reconfigure** — detect installed CLIs, choose backend, set custom hotkeys, configure max length and clipboard copy.
2. **Uninstall** — stop active runs, remove scripts, strip only the managed Hyprland keybind block, clean `/tmp/snap-ask.*`, and optionally remove `~/.config/snap-ask`.
3. **Status** — inspect installed files, active config, and detected CLIs.

## Non-interactive Usage

```bash
./install.sh --install --backend codex --ask-key "CTRL + slash" --stop-key "CTRL + apostrophe"
./install.sh --patch-bar   # re-apply Serpantinum QML patches after a Serpantinum update
./install.sh --status
./install.sh --uninstall --purge
```

## Configuration

Saved at `~/.config/snap-ask/config.env`:

```bash
BACKEND="agy"              # agy | codex | claude | qwen | kimi
ASK_KEY="CTRL + slash"
STOP_KEY="CTRL + apostrophe"
MAX_LEN_NORMAL=44
MAX_LEN_SILENT=30
COPY_CLIPBOARD=1
TIMEOUT_SECS=60
```

## Runtime Files

- `/tmp/snap-ask.state` — `idle` | `loading` | `error` (useful for status bar widgets)
- `/tmp/snap-ask.answer` — latest answer when Silent mode is enabled
- `/tmp/snap-ask.log` — last backend stderr output for troubleshooting

