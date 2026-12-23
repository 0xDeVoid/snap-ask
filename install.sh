#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="$HOME/.local/bin"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/snap-ask"
CONFIG_FILE="$CONFIG_DIR/config.env"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/snap-ask"

HYPR_LUA="$HOME/.config/hypr/config/keybinds.lua"
HYPR_CONF="$HOME/.config/hypr/hyprland.conf"

BEGIN_LUA="-- BEGIN snap-ask"
END_LUA="-- END snap-ask"
BEGIN_CONF="# BEGIN snap-ask"
END_CONF="# END snap-ask"

# Colors
if [[ -t 1 ]]; then
    C_BOLD=$'\033[1m'
    C_DIM=$'\033[2m'
    C_GREEN=$'\033[32m'
    C_RED=$'\033[31m'
    C_YELLOW=$'\033[33m'
    C_CYAN=$'\033[36m'
    C_RESET=$'\033[0m'
else
    C_BOLD="" C_DIM="" C_GREEN="" C_RED="" C_YELLOW="" C_CYAN="" C_RESET=""
fi

UI_LANG="en"
case "${LC_ALL:-${LANG:-en}}" in
    ru*) UI_LANG="ru" ;;
esac

tr_msg() {
    local en="$1"
    local ru="$2"
    if [[ "$UI_LANG" == "ru" ]]; then
        printf '%s' "$ru"
    else
        printf '%s' "$en"
    fi
}

info()  { printf '%s[i]%s %s\n' "$C_CYAN" "$C_RESET" "$*"; }
ok()    { printf '%s[+]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf '%s[!]%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
err()   { printf '%s[-]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }

detect_cli() {
    command -v "$1" 2>/dev/null || true
}

detect_hypr_config() {
    if [[ -f "$HYPR_LUA" ]]; then
        echo "lua:$HYPR_LUA"
    elif [[ -f "$HYPR_CONF" ]]; then
        echo "conf:$HYPR_CONF"
    else
        echo "none:"
    fi
}

reload_serpantinum() {
    if command -v serpantinum >/dev/null 2>&1; then
        serpantinum reload >/dev/null 2>&1 && ok "$(tr_msg "Serpantinum reloaded" "Serpantinum перезагружен")" || warn "$(tr_msg "serpantinum reload failed" "не удалось перезагрузить serpantinum")"
    fi
}

patch_serpantinum_bar() {
    local mode="${1:---apply}"
    local patcher="$SCRIPT_DIR/scripts/patch-serpantinum.py"
    if [[ -f "$patcher" ]] && command -v serpantinum >/dev/null 2>&1; then
        python3 "$patcher" "$mode"
    fi
}

reload_hyprland() {
    if command -v hyprctl >/dev/null 2>&1 && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
        if hyprctl reload >/dev/null 2>&1; then
            ok "Hyprland reloaded"
        else
            warn "hyprctl reload failed (reload manually)"
        fi
    fi
}

remove_marked_block() {
    local file="$1"
    local begin_marker="$2"
    local end_marker="$3"
    [[ -f "$file" ]] || return 0

    python3 - "$file" "$begin_marker" "$end_marker" <<'PY'
import sys, pathlib
path, begin, end = sys.argv[1], sys.argv[2], sys.argv[3]
p = pathlib.Path(path)
text = p.read_text(encoding="utf-8")
lines = text.splitlines(keepends=True)
out = []
skip = False
changed = False
for line in lines:
    stripped = line.strip()
    if stripped == begin:
        skip = True
        changed = True
        continue
    if stripped == end and skip:
        skip = False
        continue
    if not skip:
        out.append(line)
if changed:
    p.write_text("".join(out), encoding="utf-8")
PY
}

normalize_conf_bind() {
    # Convert "CTRL + slash" -> "CTRL, slash" for classic hyprland.conf
    local combo="$1"
    local mods key
    if [[ "$combo" == *"+"* ]]; then
        mods="${combo%+*}"
        key="${combo##*+}"
        mods="$(printf '%s' "$mods" | tr '+' ' ' | xargs)"
        key="$(printf '%s' "$key" | xargs)"
        printf '%s, %s' "$mods" "$key"
    else
        printf ', %s' "$(printf '%s' "$combo" | xargs)"
    fi
}

write_hypr_binds() {
    local ask_key="$1"
    local stop_key="$2"
    local target mode file

    target="$(detect_hypr_config)"
    mode="${target%%:*}"
    file="${target#*:}"

    if [[ "$mode" == "lua" ]]; then
        remove_marked_block "$file" "$BEGIN_LUA" "$END_LUA"
        cat >> "$file" <<EOF

$BEGIN_LUA
hl.bind("$ask_key", hl.dsp.exec_cmd("$BIN_DIR/snap-ask"), { locked = true })
hl.bind("$stop_key", hl.dsp.exec_cmd("$BIN_DIR/snap-stop"), { locked = true })
$END_LUA
EOF
        ok "Updated Hyprland Lua keybinds: $file"
    elif [[ "$mode" == "conf" ]]; then
        remove_marked_block "$file" "$BEGIN_CONF" "$END_CONF"
        local ask_conf stop_conf
        ask_conf="$(normalize_conf_bind "$ask_key")"
        stop_conf="$(normalize_conf_bind "$stop_key")"
        cat >> "$file" <<EOF

$BEGIN_CONF
bindl = $ask_conf, exec, $BIN_DIR/snap-ask
bindl = $stop_conf, exec, $BIN_DIR/snap-stop
$END_CONF
EOF
        ok "Updated Hyprland keybinds: $file"
    else
        warn "Hyprland config not found; add binds manually:"
        echo "  Ask : $BIN_DIR/snap-ask  ($ask_key)"
        echo "  Stop: $BIN_DIR/snap-stop ($stop_key)"
    fi
}

check_deps() {
    local missing=()
    for dep in grim notify-send python3; do
        command -v "$dep" >/dev/null 2>&1 || missing+=("$dep")
    done
    if [[ "${#missing[@]}" -gt 0 ]]; then
        warn "Missing recommended tools: ${missing[*]}"
    fi
    if ! command -v wl-copy >/dev/null 2>&1; then
        warn "wl-copy not found (optional clipboard copy will be skipped)"
    fi
}

load_existing_config() {
    ASK_KEY="CTRL + slash"
    STOP_KEY="CTRL + apostrophe"
    BACKEND="agy"
    MAX_LEN_NORMAL=44
    MAX_LEN_SILENT=30
    COPY_CLIPBOARD=1
    TIMEOUT_SECS=60
    if [[ -f "$CONFIG_FILE" ]]; then
        # shellcheck source=/dev/null
        source "$CONFIG_FILE"
    fi
}

show_status() {
    echo "${C_BOLD}$(tr_msg "snap-ask status" "Статус snap-ask")${C_RESET}"
    echo "  $(tr_msg "Script ask " "Скрипт ask "): $([[ -x "$BIN_DIR/snap-ask" ]] && echo "${C_GREEN}$(tr_msg installed установлен)${C_RESET}" || echo "${C_DIM}$(tr_msg "not installed" "не установлен")${C_RESET}") ($BIN_DIR/snap-ask)"
    echo "  $(tr_msg "Script stop" "Скрипт stop"): $([[ -x "$BIN_DIR/snap-stop" ]] && echo "${C_GREEN}$(tr_msg installed установлен)${C_RESET}" || echo "${C_DIM}$(tr_msg "not installed" "не установлен")${C_RESET}") ($BIN_DIR/snap-stop)"
    echo "  $(tr_msg "Config     " "Конфиг     "): $([[ -f "$CONFIG_FILE" ]] && echo "${C_GREEN}$(tr_msg present есть)${C_RESET}" || echo "${C_DIM}$(tr_msg none отсутствует)${C_RESET}") ($CONFIG_FILE)"
    if [[ -f "$CONFIG_FILE" ]]; then
        load_existing_config
        echo "  $(tr_msg "Backend    " "Бэкенд     "): $BACKEND"
        echo "  $(tr_msg "Ask hotkey " "Бинд ask   "): $ASK_KEY"
        echo "  $(tr_msg "Stop hotkey" "Бинд stop  "): $STOP_KEY"
        echo "  $(tr_msg "Max len    " "Лимит симв."): normal=$MAX_LEN_NORMAL, silent=$MAX_LEN_SILENT"
        echo "  $(tr_msg "Clipboard  " "Буфер      "): $([[ "$COPY_CLIPBOARD" == "1" ]] && tr_msg enabled вкл || tr_msg disabled выкл)"
    fi
    echo
    echo "${C_BOLD}$(tr_msg "Detected AI CLIs" "Найденные AI CLI")${C_RESET}"
    for cli in agy codex claude qwen kimi; do
        local p
        p="$(detect_cli "$cli")"
        if [[ -n "$p" ]]; then
            printf '  %-7s: %s%s%s (%s)\n' "$cli" "$C_GREEN" "$(tr_msg installed установлен)" "$C_RESET" "$p"
        else
            printf '  %-7s: %s%s%s\n' "$cli" "$C_DIM" "$(tr_msg missing "не найден")" "$C_RESET"
        fi
    done
    local target mode file
    target="$(detect_hypr_config)"
    mode="${target%%:*}"
    file="${target#*:}"
    echo
    echo "  Hyprland   : ${mode} ${file}"
    if [[ -f "$SCRIPT_DIR/scripts/patch-serpantinum.py" ]] && command -v serpantinum >/dev/null 2>&1; then
        echo
        python3 "$SCRIPT_DIR/scripts/patch-serpantinum.py" --status
    fi
}

prompt_default() {
    local label="$1"
    local default_val="$2"
    local out=""
    read -r -p "$label [$default_val]: " out || true
    printf '%s' "${out:-$default_val}"
}

install_flow() {
    local arg_backend="${1:-}"
    local arg_ask="${2:-}"
    local arg_stop="${3:-}"
    local interactive="${4:-1}"

    check_deps
    load_existing_config

    local agy_path codex_path claude_path qwen_path kimi_path
    agy_path="$(detect_cli agy)"
    codex_path="$(detect_cli codex)"
    claude_path="$(detect_cli claude)"
    qwen_path="$(detect_cli qwen)"
    kimi_path="$(detect_cli kimi)"

    if [[ -n "$arg_backend" ]]; then
        BACKEND="$arg_backend"
    elif [[ "$interactive" == "1" ]]; then
        echo
        echo "${C_BOLD}$(tr_msg "Select AI CLI backend:" "Выберите AI CLI бэкенд:")${C_RESET}"
        echo "  1) agy    (Antigravity CLI) $([[ -n "$agy_path" ]] && echo "${C_GREEN}[$(tr_msg installed установлен)]${C_RESET}" || echo "${C_DIM}[$(tr_msg missing "не найден")]${C_RESET}")"
        echo "  2) codex  (OpenAI Codex)    $([[ -n "$codex_path" ]] && echo "${C_GREEN}[$(tr_msg installed установлен)]${C_RESET}" || echo "${C_DIM}[$(tr_msg missing "не найден")]${C_RESET}")"
        echo "  3) claude (Claude Code)     $([[ -n "$claude_path" ]] && echo "${C_GREEN}[$(tr_msg installed установлен)]${C_RESET}" || echo "${C_DIM}[$(tr_msg missing "не найден")]${C_RESET}")"
        echo "  4) qwen   (Qwen Code CLI)   $([[ -n "$qwen_path" ]] && echo "${C_GREEN}[$(tr_msg installed установлен)]${C_RESET}" || echo "${C_DIM}[$(tr_msg missing "не найден")]${C_RESET}")"
        echo "  5) kimi   (Kimi Code CLI)   $([[ -n "$kimi_path" ]] && echo "${C_GREEN}[$(tr_msg installed установлен)]${C_RESET}" || echo "${C_DIM}[$(tr_msg missing "не найден")]${C_RESET}")"
        local choice=""
        read -r -p "$(tr_msg "Choice [1-5, default $BACKEND]: " "Выбор [1-5, по умолчанию $BACKEND]: ")" choice || true
        case "$choice" in
            1) BACKEND="agy" ;;
            2) BACKEND="codex" ;;
            3) BACKEND="claude" ;;
            4) BACKEND="qwen" ;;
            5) BACKEND="kimi" ;;
            "") ;;
            *) warn "$(tr_msg "Invalid choice, keeping $BACKEND" "Неверный выбор, оставляю $BACKEND")" ;;
        esac
    fi

    if [[ "$BACKEND" != "agy" && "$BACKEND" != "codex" && "$BACKEND" != "claude" && "$BACKEND" != "qwen" && "$BACKEND" != "kimi" ]]; then
        err "$(tr_msg "Unsupported backend: $BACKEND (use agy, codex, claude, qwen, or kimi)" "Неподдерживаемый бэкенд: $BACKEND (agy, codex, claude, qwen или kimi)")"
        exit 1
    fi

    if [[ -n "$arg_ask" ]]; then
        ASK_KEY="$arg_ask"
    elif [[ "$interactive" == "1" ]]; then
        echo
        info "$(tr_msg "Hyprland hotkey examples: CTRL + slash | SUPER + period | ALT + s | CTRL + SHIFT + a" "Примеры биндов Hyprland: CTRL + slash | SUPER + period | ALT + s | CTRL + SHIFT + a")"
        ASK_KEY="$(prompt_default "$(tr_msg "Ask hotkey" "Клавиша запроса")" "$ASK_KEY")"
    fi

    if [[ -n "$arg_stop" ]]; then
        STOP_KEY="$arg_stop"
    elif [[ "$interactive" == "1" ]]; then
        STOP_KEY="$(prompt_default "$(tr_msg "Stop hotkey" "Клавиша стопа")" "$STOP_KEY")"
    fi

    if [[ "$interactive" == "1" ]]; then
        MAX_LEN_NORMAL="$(prompt_default "$(tr_msg "Max chars (toast notification)" "Макс. символов (уведомление)")" "$MAX_LEN_NORMAL")"
        MAX_LEN_SILENT="$(prompt_default "$(tr_msg "Max chars (silent clock mode)" "Макс. символов (тихий режим)")" "$MAX_LEN_SILENT")"
        local clip_ans=""
        read -r -p "$(tr_msg "Copy screenshot to clipboard? [Y/n]: " "Копировать скрин в буфер обмена? [Y/n]: ")" clip_ans || true
        case "$clip_ans" in
            n|N|no|NO|н|Н|нет|НЕТ) COPY_CLIPBOARD=0 ;;
            *) COPY_CLIPBOARD=1 ;;
        esac
    fi

    mkdir -p "$BIN_DIR" "$CONFIG_DIR" "$STATE_DIR"
    cp "$SCRIPT_DIR/bin/snap-ask" "$BIN_DIR/snap-ask"
    cp "$SCRIPT_DIR/bin/snap-stop" "$BIN_DIR/snap-stop"
    chmod +x "$BIN_DIR/snap-ask" "$BIN_DIR/snap-stop"
    ok "Installed scripts into $BIN_DIR"

    cat > "$CONFIG_FILE" <<EOF
# snap-ask configuration
BACKEND="$BACKEND"
ASK_KEY="$ASK_KEY"
STOP_KEY="$STOP_KEY"
MAX_LEN_NORMAL=$MAX_LEN_NORMAL
MAX_LEN_SILENT=$MAX_LEN_SILENT
COPY_CLIPBOARD=$COPY_CLIPBOARD
TIMEOUT_SECS=$TIMEOUT_SECS
AGY_BIN="$agy_path"
CODEX_BIN="$codex_path"
CLAUDE_BIN="$claude_path"
QWEN_BIN="$qwen_path"
KIMI_BIN="$kimi_path"
CODEX_MODEL=""
CLAUDE_MODEL=""
QWEN_MODEL=""
KIMI_MODEL=""
EOF
    ok "Saved config to $CONFIG_FILE"

    printf 'idle\n' > /tmp/snap-ask.state
    printf '\n' > /tmp/snap-ask.answer

    write_hypr_binds "$ASK_KEY" "$STOP_KEY"
    reload_hyprland

    if command -v serpantinum >/dev/null 2>&1 && [[ -f "$SCRIPT_DIR/scripts/patch-serpantinum.py" ]]; then
        local patch_ans="y"
        if [[ "$interactive" == "1" ]]; then
            read -r -p "$(tr_msg "Patch Serpantinum bar (layout status + silent clock)? [Y/n]: " "Пропатчить бар Serpantinum (статус вместо языка + тихий вывод в часы)? [Y/n]: ")" patch_ans || true
        fi
        case "$patch_ans" in
            n|N|no|NO|н|Н|нет|НЕТ) ;;
            *)
                patch_serpantinum_bar --apply
                reload_serpantinum
                ;;
        esac
    fi

    echo
    ok "Done! Backend=$BACKEND | Ask='$ASK_KEY' | Stop='$STOP_KEY'"
    if [[ -z "$(detect_cli "$BACKEND")" ]]; then
        warn "Selected CLI '$BACKEND' is not currently on PATH — install/login before using the hotkey."
    fi
}

uninstall_flow() {
    local purge="${1:-0}"
    local interactive="${2:-1}"

    if [[ -x "$BIN_DIR/snap-stop" ]]; then
        "$BIN_DIR/snap-stop" >/dev/null 2>&1 || true
    fi

    rm -f "$BIN_DIR/snap-ask" "$BIN_DIR/snap-stop"
    ok "Removed scripts from $BIN_DIR"

    remove_marked_block "$HYPR_LUA" "$BEGIN_LUA" "$END_LUA"
    remove_marked_block "$HYPR_CONF" "$BEGIN_CONF" "$END_CONF"
    ok "Removed managed keybind blocks from Hyprland config (if present)"

    rm -f /tmp/snap-ask.png /tmp/snap-ask.log /tmp/snap-ask.lock /tmp/snap-ask.state /tmp/snap-ask.answer

    if [[ "$purge" == "1" ]]; then
        rm -rf "$CONFIG_DIR"
        ok "Removed $CONFIG_DIR"
    elif [[ "$interactive" == "1" && -d "$CONFIG_DIR" ]]; then
        local rm_cfg=""
        read -r -p "Remove config directory $CONFIG_DIR? [y/N]: " rm_cfg || true
        if [[ "$rm_cfg" =~ ^[yY] ]]; then
            rm -rf "$CONFIG_DIR"
            ok "Removed $CONFIG_DIR"
        fi
    fi

    if command -v serpantinum >/dev/null 2>&1 && [[ -f "$SCRIPT_DIR/scripts/patch-serpantinum.py" ]]; then
        patch_serpantinum_bar --restore || true
        reload_serpantinum
    fi

    if [[ -d "$STATE_DIR" ]]; then
        local has_bak=0
        [[ -f "$STATE_DIR/KbFace.qml.bak" || -f "$STATE_DIR/BadgeFace.qml.bak" ]] && has_bak=1
        if [[ "$has_bak" == "1" && "$interactive" == "1" ]]; then
            info "Serpantinum QML backups found in $STATE_DIR (not modified automatically)."
        fi
    fi

    reload_hyprland
    ok "snap-ask uninstalled."
}

usage() {
    cat <<EOF
$(tr_msg "Usage: ./install.sh [OPTIONS]" "Использование: ./install.sh [ОПЦИИ]")

$(tr_msg "Without options, launches the interactive CLI menu." "Без опций запускает интерактивное меню.")

$(tr_msg "Options:" "Опции:")
  --lang <en|ru>         $(tr_msg "UI language (auto-detected from LANG)" "Язык интерфейса (автоопределение из LANG)")
  --install              $(tr_msg "Run non-interactive install" "Установка без меню")
  --uninstall            $(tr_msg "Uninstall snap-ask" "Удалить snap-ask")
  --patch-bar            $(tr_msg "Re-apply Serpantinum QML patches after update" "Перенакатить патчи Serpantinum после обновления")
  --purge                $(tr_msg "With --uninstall, also remove config dir" "С --uninstall также удалить конфиг")
  --status               $(tr_msg "Show installation and detected CLI status" "Показать статус установки и CLI")
  --backend <name>       $(tr_msg "Backend: agy | codex | claude | qwen | kimi" "Бэкенд: agy | codex | claude | qwen | kimi")
  --ask-key <combo>      $(tr_msg "Hyprland ask hotkey (e.g. \"CTRL + slash\")" "Бинд запроса (напр. \"CTRL + slash\")")
  --stop-key <combo>     $(tr_msg "Hyprland stop hotkey (e.g. \"CTRL + apostrophe\")" "Бинд стопа (напр. \"CTRL + apostrophe\")")
  -h, --help             $(tr_msg "Show this help" "Показать справку")
EOF
}

ACTION=""
ARG_BACKEND=""
ARG_ASK=""
ARG_STOP=""
PURGE=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --lang)
            case "${2:-}" in
                ru|en) UI_LANG="$2" ;;
                *) err "Unsupported --lang value: ${2:-} (use en or ru)"; exit 1 ;;
            esac
            shift 2
            ;;
        --install) ACTION="install"; shift ;;
        --uninstall) ACTION="uninstall"; shift ;;
        --patch-bar) ACTION="patch-bar"; shift ;;
        --status) ACTION="status"; shift ;;
        --purge) PURGE=1; shift ;;
        --backend) ARG_BACKEND="${2:-}"; shift 2 ;;
        --ask-key) ARG_ASK="${2:-}"; shift 2 ;;
        --stop-key) ARG_STOP="${2:-}"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) err "Unknown option: $1"; usage; exit 1 ;;
    esac
done

case "$ACTION" in
    install)
        install_flow "$ARG_BACKEND" "$ARG_ASK" "$ARG_STOP" 0
        ;;
    uninstall)
        uninstall_flow "$PURGE" 0
        ;;
    patch-bar)
        patch_serpantinum_bar --apply
        reload_serpantinum
        ;;
    status)
        show_status
        ;;
    "")
        echo "${C_BOLD}$(tr_msg "=== snap-ask installer ===" "=== Установщик snap-ask ===")${C_RESET}"
        echo "  1) $(tr_msg "Install / Reconfigure" "Установить / Перенастроить")"
        echo "  2) $(tr_msg "Uninstall" "Удалить")"
        echo "  3) $(tr_msg "Status" "Статус")"
        echo "  4) $(tr_msg "Exit" "Выход")"
        read -r -p "$(tr_msg "Select [1-4]: " "Выберите [1-4]: ")" menu_choice || true
        case "$menu_choice" in
            1) install_flow "" "" "" 1 ;;
            2) uninstall_flow 0 1 ;;
            3) show_status ;;
            4|"") exit 0 ;;
            *) err "$(tr_msg "Invalid selection" "Неверный выбор")"; exit 1 ;;
        esac
        ;;
esac
