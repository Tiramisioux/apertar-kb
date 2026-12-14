# Remote control (apertar-remote)

Repo: `Tiramisioux/apertar-remote` (public, `main`), Mac clone `~/Documents/codex/governed-systems/implementation-repos/hardware/apertar-remote` (linked from `~/Documents/Apertar/apertar-remote`; Hybrid Skill Ledger record `apertar-remote`). Screen design: m5stack-development skill `references/m5stickc-remote-screen-design.md`. Started 2026-12-14.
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

**Confirmed 2026-12-14 on the camera** (Pi `cinemate-port` `095b0f7`, hotspot `Apertar` 10.42.0.1): the stick joined the hotspot (DHCP 10.42.0.98, `esp32-8D8C60`), found the camera as the gateway, polled `:8000` about every 0.3 s, and B toggled `focus_peaking_enabled` off/on, A started and stopped a take (state log 02:10:36-02:10:45, Pi clock). The Pi went off the network right after (cause not known, not looked into). Unconfirmed: auto light sleep in the M5Stack 2.1.4 core, battery times, tally LED and screens as seen by the operator.

## Design: remote support in Core (2026-12-14, not built)

The stick side is built (apertar-remote `5d9e5f0`, firmware "2"). Core does not know these commands yet; the stick
then falls back to built-in buttons (confirmed on the camera 2026-12-14: `Unknown command: remote_hello`).
Follows Apertar's existing patterns: the action vocabulary (`ActionCatalog.hpp`), the gesture suffixes of
`[gpio_buttons]`, the hardware file through `hardware::configStore()`, `test_input`, `controls_last_input`.

### Protocol (stick → Core, `POST /api/command`)

| Command | Fields (all strings) | Core does | Reply |
| --- | --- | --- | --- |
| `remote_hello` | `id` (12 hex, Wi-Fi MAC), `name` (suggested), `board`, `firmware`, `inputs` (`a,b[,g32,g33][,pot0[,pot1]][,enc0..enc3]`), `grove`, `ip`, `rssi`, `battery_mv`, `battery_percent`, `minutes_left` (-1 on USB), `usb`, `charging`, `stay_awake` | keeps a runtime table of seen sticks by `id` (last seen, ip, battery, inputs); no file write | `name`, `used` (the file names this id), `tally`, `grove`, `stay_awake`, `nap`, `recording`, `standby`, `focus_peaking_enabled` |
| `remote_input` | `id`, `input`, then `gesture` (`press`/`single`/`double`/`triple`/`hold`, or `cw`/`ccw` with `steps`) or `value` (0..4095) | looks the stick's name up, then the key, runs it through `handleHardwareInputAction` (as `test_input`); pots through the Grove analog normalizer (`canonicalAnalogTarget`, min/max/step/mode as `[grove_analog]`); sets `controls_last_input` | `text` (short, for the stick's screen), `local` (`battery` for `remote_battery`) |

Must run before `commandMutex_` (as `test_input`): a hello is cheap and must not wait behind a take's flush.

### Hardware file: `[m5_remote]` in `apertar-hardware.conf`

```ini
[m5_remote]
enabled=true
stick_94b97e8d8c60=apertar-remote0      # id → name; a stick is in use once it has a name
apertar-remote0_tally=true
apertar-remote0_stay_awake=false
apertar-remote0_nap=false               # light-sleep naps: REC waits ~2 s for Wi-Fi after one
apertar-remote0_hdmi_battery=true       # time left on the HDMI output, left of the drive's minutes left
apertar-remote0_grove=auto              # auto|none|buttons|pot|pots|encoder|neorotary4
apertar-remote0_neorotary4=camera       # camera: knobs follow [neorotary4]; own: the keys below
apertar-remote0_a=record_toggle         # press
apertar-remote0_b_single=focus_peaking
apertar-remote0_b_hold=remote_battery   # stick-local action: the battery screen
apertar-remote0_enc0_cw=iso_up
apertar-remote0_enc0_double=…
apertar-remote0_pot0=wb                 # + _min _max _step _mode as [grove_analog] a0
```

- Names: `[a-z0-9-]`, 1-20 characters. **Same name = one setup; every stick with it acts and shows the tally** (top and side handle).
- Keys per input: `<name>_<input>` (press) + `_single _double _triple _hold`; encoders also `_cw _ccw`; pots `<name>_potN` + `_min _max _step _mode`.
- `knownKey()` in `HardwareConfigText.hpp` learns the section (pattern: `indexedKey`, line ~464 on `cinemate-port`).
- `remote_battery` is a new action that only the remote section accepts.

### API (read and control)

| Command | Does |
| --- | --- |
| `list_remotes` (also `get_state` → `remotes`) | per seen stick: `id`, `name`, `used`, `ip`, `last_seen_s`, `battery_percent`, `minutes_left`, `usb`, `charging`, `rssi`, `inputs`, `grove`, `firmware`, `awake` |
| `set_remote` `id=… name=…` | names a stick (writes `stick_<id>`; empty name = not in use) |
| `set_remote` `name=… tally= stay_awake= nap= hdmi_battery= grove= neorotary4=` | the per-name switches |
| `set_controls` | the input assignments, as for every other control (same store, revision, history) |
| `remote_input` | also callable by the WebUI/API: the pane's Test buttons (as `test_input` for GPIO) |
| `remote_action` `name=… action=identify\|battery_screen` | queued for the stick, delivered in its next hello reply (at once while its screen is on, else within 2 min) |

### WebUI

- **Hardware → M5Stick remotes** (a card like the GPIO buttons card): detected sticks (id, suggested name, battery, time left, last seen) with a Name field and **Use**; per name: Tally, Stay awake, Nap, Show on HDMI, Grove; one row per input of the stick (`inputs` from its hello) with the gesture dropdowns (Press, Single, Double, Triple, Hold; Turn left/right; Pot target + range), **Test** per row (`remote_input`), a live "last input" line (`controls_last_input`). With **Nap** on, pot and rotary rows show greyed (a NeoRotary 4 with INT wired stays active). NeoRotary 4: **Like the camera's knobs** / **Own settings**.
- **First page**: each connected stick in the Remote controls card: name, battery %, time left, last seen.
- **System**: hotspot name and password (`hotspotSsid` / `hotspotPassword` in UI.conf via `updateSharedUiGeneralSettings`, the keys the touch UI already writes; the network helper re-reads them every 10 s); several cameras on one set need different hotspot names. The web port is `--web-port` (default 8000); `start-apertar-core.sh` passes none.

### HDMI

Per name, `hdmi_battery`: the stick's time left (`R 42MIN`) left of the drive's minutes left on the HDMI overlay (Apertar-UI QML, the info overlay); from `remotes` in Core's state.

### Pi hotspot finding (probable, 2026-12-14)

Three `brcmf_fw_crashed` (BCM43455 7.45.265, AP mode) between 02:40 and 02:52, each with the stick joined in
`WIFI_PS_MAX_MODEM` and silent between 2-minute reports; none in the 7 days before (firmware 1, polling every
second). The hotspot came back after the helper's 60 s delay. Firmware now uses `WIFI_PS_MIN_MODEM`; a 15-minute
watch is the check (`journalctl -k | grep brcmf_fw_crashed`).
