# snap-ask

[English](README.md) | **Русский**

Скриншот-ассистент по горячей клавише для **Hyprland (Wayland)**. Нажимаешь комбинацию — делается скриншот всего экрана, улетает в локальный AI CLI (`agy`, `codex` или `claude`), а обратно прилетает короткий ответ в одну строку прямо в системное уведомление — без сохранения мусорных чатов в истории.

## Возможности

- **Поддержка пяти CLI-бэкендов**:
  - **Antigravity (`agy`)** — автоматически удаляет временный чат после каждого запроса (`conversations list --limit 0` + `conversations clean --yes`).
  - **OpenAI Codex (`codex`)** — использует `codex exec --ephemeral --image` в режиме `read-only` (без сохранения сессий на диск).
  - **Claude Code (`claude`)** — использует `claude -p --no-session-persistence --allowedTools Read`.
  - **Qwen Code (`qwen`)** — использует `qwen -p` (передаёт `@/tmp/snap-ask.png`; в headless-режиме нужна vision-модель/провайдер).
  - **Kimi Code (`kimi`)** — использует `kimi -p` (передаёт `/tmp/snap-ask.png` в неинтерактивный режим).
- **Свои горячие клавиши**: в установщике можно задать любую комбинацию для запроса и экстренной остановки.
- **Максимально короткий формат**:
  - один вариант (radio) -> только буква (`a`);
  - несколько вариантов (чекбоксы) -> `b+d`, `a+d+e`;
  - верно/неверно -> `1+ 2- 3- 4+ 5- 6+ 7-`;
  - сопоставление с категориями -> короткие однозначные коды (`1ц 2псу 3псу 4ф`).
- **Экстренная остановка (`snap-stop`)**: мгновенно завершает активный запрос и сбрасывает файлы состояния.
- **Без зависаний `flock`**: перед вызовом `wl-copy` закрывается унаследованный дескриптор лок-файла (`9>&-`), поэтому повторные нажатия всегда работают.
- **Чистая установка и удаление**: управляет только своим размеченным блоком в `~/.config/hypr/config/keybinds.lua` или `~/.config/hypr/hyprland.conf`.
- **Опциональные фичи только для Serpantinum**:
  - Базовый сценарий (хоткей -> скрин -> AI CLI -> `notify-send`) работает на **любом** Hyprland (Wayland).
  - Индикатор статуса вместо раскладки `RU`/`EN` (кружок загрузки / красный крестик на 5 сек) и **тихий режим в часах** (чтение `notifications.dnd` из `~/.config/serpantinum/settings.json`, вывод ответа в матричные часы `BadgeFace.qml` или системным шрифтом на любом другом циферблате `TimeDateFace.qml` на 5 сек) работают **только на Serpantinum (Quickshell)** при наличии соответствующих QML-патчей. Другие статус-бары могут просто читать `/tmp/snap-ask.state` и `/tmp/snap-ask.answer`.

## Требования

- Linux + Wayland + **Hyprland**
- `grim`
- `notify-send` (`libnotify`)
- `python3`
- `wl-copy` (`wl-clipboard`, опционально)
- Хотя бы один установленный и авторизованный AI CLI: `agy`, `codex`, `claude`, `qwen` или `kimi`

## Нативный плагин для Serpantinum 2.8.0+ (рекомендуется)

Этот же репозиторий является валидным **плагином Serpantinum** (`devoid.snap-ask`) — больше никаких патчей QML и поломок при обновлениях бара.

```bash
# Установка напрямую с GitHub (Unchecked: нужно дважды ввести yes)
serpantinum plugin install 0xDeVoid/snap-ask

# Или подключить локальную папку для разработки
serpantinum plugin link .
```

Дальше:
1. В **Settings → Plugins → Snap Ask** выбери бэкенд (`agy`, `codex`, `claude`, `qwen`, `kimi`), **режим вывода в Silent** (`overlay`, `clock`, `layout` или `toast`), лимиты символов, таймаут и копирование в буфер.
   - **`overlay`** (по умолчанию) — компактная клик-сквозная плашка сверху поверх бара; работает при включённом DND и **не требует менять твои часы**.
   - **`clock`** — выводит ответ в **Snap Ask часы** (матричный шрифт, 1 буква вместо числа дня).
   - **`layout`** — выводит ответ в **Snap Ask раскладка** (вместо `RU`/`EN` на 5 сек, часы остаются твои).
   - **`toast`** — всегда обычное уведомление.
2. При желании добавь **Snap Ask раскладка** и/или **Snap Ask часы** в **Settings → Bar → General**.
3. Бинды Hyprland **управляются автоматически** прямо из **Settings → Plugins → Snap Ask** (`manageBinds`, `askKey`, `stopKey`) через отдельный размеченный блок (`-- BEGIN snap-ask-plugin ... -- END snap-ask-plugin`). Если хочешь биндить вручную — просто выключи `manageBinds`:

```lua
hl.bind("CTRL + slash", hl.dsp.exec_cmd("serpantinum plugin ipc devoid.snap-ask ask"), { locked = true })
hl.bind("CTRL + apostrophe", hl.dsp.exec_cmd("serpantinum plugin ipc devoid.snap-ask stop"), { locked = true })
```

Полезные команды IPC:
```bash
serpantinum plugin ipc devoid.snap-ask status
serpantinum plugin ipc devoid.snap-ask mode overlay   # overlay | clock | layout | toast
serpantinum plugin ipc devoid.snap-ask demo "a"
serpantinum plugin ipc devoid.snap-ask demo "1+ 2- 3- 4+"
```

## Быстрый старт (отдельный Hyprland / старый патчер)

```bash
git clone https://github.com/0xDeVoid/snap-ask.git snap-ask
cd snap-ask
chmod +x install.sh bin/snap-ask bin/snap-stop
./install.sh
```

Интерактивное меню позволяет:
1. **Установить / перенастроить** — автоопределение CLI, выбор бэкенда, горячих клавиш, лимита символов и копирования в буфер.
2. **Удалить** — остановить активные процессы, удалить скрипты, убрать только размеченный блок биндов из Hyprland, очистить `/tmp/snap-ask.*` и по желанию удалить `~/.config/snap-ask`.
3. **Статус** — проверить установленные файлы, активный конфиг и найденные CLI.

## Запуск без меню (флаги)

```bash
./install.sh --lang ru --install --backend codex --ask-key "CTRL + slash" --stop-key "CTRL + apostrophe"
./install.sh --lang ru --patch-bar   # перенакатить патчи Serpantinum после обновления бара
./install.sh --lang ru --status
./install.sh --lang ru --uninstall --purge
```

## Конфигурация

Хранится в `~/.config/snap-ask/config.env`:

```bash
BACKEND="agy"              # agy | codex | claude | qwen | kimi
ASK_KEY="CTRL + slash"
STOP_KEY="CTRL + apostrophe"
MAX_LEN_NORMAL=44
MAX_LEN_SILENT=30
COPY_CLIPBOARD=1
TIMEOUT_SECS=60
```

## Файлы состояния

- `/tmp/snap-ask.state` — `idle` | `loading` | `error` (удобно для индикатора в статус-баре)
- `/tmp/snap-ask.answer` — последний ответ в тихом режиме
- `/tmp/snap-ask.log` — stderr последнего запуска для отладки
