# Remote control (apertar-remote)

Repo: `Tiramisioux/apertar-remote` (public, `main`), Mac clone `~/Documents/Apertar/apertar-remote`. Started 2026-12-14.
Not a fork of Apertar-Studio: a client of Core's HTTP API, so Core and UI are unchanged.

## What it does (v1, M5StickC)

| Event | Action |
| --- | --- |
| A click | `record_start` / `record_stop`, picked from a fresh `/api/state` read (`recording`, as Core's `record_toggle`); in standby `user_activity` only |
| B click | `set_focus_peaking_enabled enabled="true"/"false"` (+ `set_focus_peaking_color value=Green` when turning on; colour from `config.h`) |
| B hold | battery screen on the stick (AXP192: voltage, discharge current, estimate) |
| tally | red LED (GPIO 10) while `recording` is true |

## Core facts it relies on (pinefeat `9a4e566`, confirmed by code reading)

- `GET /api/buffer` → `{… "recording":true|false …}`, cheap (`App:9177`); missing on older builds → the remote uses `/api/state`.
- `GET /api/state`: top-level `"recording"` (= camera || sound recorder || cam1-only take, `App:10081`) and `"standby"` come first; `"ui":{"focus_peaking_enabled":…}` later (`App:10514`).
- `POST /api/command` takes the socket JSON (`"cmd"`), replies `{"ok":true…}` / `{"ok":false,"error":"…"}` (`App:163-182`). No auth (design R8).
- The web server sends `Connection: close` and `Content-Length` and writes with `MSG_NOSIGNAL` (`WebServer.cpp:48,135`), so the remote may close early after the keys it needs.
- Peaking colours: Red (default), Green, Blue, Yellow, Pink (`normalizeFocusPeakingColorValue`, `App:850`).

## Future hooks

- **Assignments from the WebUI:** the remote keys `remote0..remote15` (`_single/_double/_triple/_hold`) in `[gpio_buttons]` exist on `pinefeat` (`HardwareConfigText.hpp:460`, `ControlsModel.hpp:143-206`) and fire through `test_input section=gpio_buttons key=remoteN` (`App:14078-14101`), the same path as a physical button. The remote would then send events, and the actions live in `apertar-hardware.conf`.
- **Remote battery on the touch UI / HDMI:** needs a Core command (e.g. extend an existing one, per the least-intrusive rule) that stores the level and puts it in `get_state`; not designed yet.

## Status

Compiled and flashed to Patrik's M5StickC 2026-12-14. **Not yet tested against the camera** (Pi offline). Unconfirmed: hotspot gateway = camera, auto light sleep support in the M5Stack 2.1.4 core, battery times.
