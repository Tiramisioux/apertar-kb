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

**Built and run 2026-12-14** (Core `a32727e`, UI `cc9f6ef` on Pi `cinemate-port`; apertar-remote firmware 2, PlatformIO build, `a5c491c` and later). With `apertar-remote0`: naming, buttons (front = `a`, side = `b`, confirmed through `controls_last_input`), test pills, the System tile with time left on battery, Monitoring's Remote battery choice. Not yet seen: the HDMI overlay on a monitor, tally from a take, Identify, two sticks in tandem, Grove devices.

**Measured (confirmed 2026-12-14):** light sleep with Wi-Fi kept (ESP-IDF power management, PlatformIO build; it hung when started before Wi-Fi joined, so it starts after). A press with the screen dark got Core's answer in 51 ms, lit 40-63 ms: on a press the stick turns Wi-Fi power saving off for 3 s, so the hotspot (beacon 102 ms, DTIM 2) passes packets at once. One press in about ten took 1.05 s: a lost packet and TCP's 1 s retry (a kept-open connection is the follow-up). On battery right after USB: 88 %, `minutes_left` 246 (draw still settling).

**Dropped:** naps (manual light sleep with Wi-Fi off): a press after one waited about 2 s for Wi-Fi, too slow for REC.

## Core side (built)

Follows Apertar's existing patterns: the action vocabulary (`ActionCatalog.hpp`), the gesture suffixes of
`[gpio_buttons]`, the hardware file through `hardware::configStore()`, `test_input`, `controls_last_input`.
Code: `src/hardware/RemoteKeys.hpp` (keys), `src/hardware/RemoteSticks.hpp` (setup per name, the seen table),
`ApertarCoreApp.cpp` `remoteHelloReply` / `remoteInputReply` / `remotesJson` / `setRemoteReply` / `setHotspotReply`.
A Core without the commands answers `Unknown command`: the stick then uses built-in buttons and asks again at each
report (every minute).

### Protocol (stick → Core, `POST /api/command`)

| Command | Fields (all strings) | Core does | Reply |
| --- | --- | --- | --- |
| `remote_hello` | `id` (12 hex, Wi-Fi MAC), `name` (suggested), `board`, `firmware`, `inputs` (`a,b[,g32,g33][,pot0[,pot1]][,enc0..enc3]`), `grove`, `ip`, `rssi`, `battery_mv`, `battery_percent`, `minutes_left`, `usb`, `charging`, `stay_awake` | keeps a runtime table of seen sticks by `id`; no file write | `name`, `used`, `tally`, `grove`, `stay_awake`, `recording`, `standby`, `focus_peaking_enabled`, `local` (a queued `identify`/`battery`) |
| `remote_input` | `id` or `name`, `input`, then `gesture` (`press`/`single`/`double`/`triple`/`hold`, or `cw`/`ccw` with `steps`) or `value` (0..4095) | looks the key up, runs it through `handleHardwareInputAction` (as `test_input`); pots through `canonicalAnalogTarget`; sets `controls_last_input` | `action`, `section`, `key`, `text`, `local` (`battery` for `remote_battery`) |

Both run before `commandMutex_` (as `test_input`). The stick reports every minute (sooner while its screen is on, and after each input); it counts as connected for 200 s.

### Hardware file: `[m5_remote]` in `apertar-hardware.conf`

```ini
[m5_remote]
stick_94b97e8d8c60=apertar-remote0      # id → name; a stick is in use once it has a name
apertar_remote0_tally=true              # keys spell the name as Core reads it: - as _
apertar_remote0_stay_awake=false        # Wi-Fi power saving off all the time (USB power)
apertar_remote0_hdmi_battery=off        # off | percent | time
apertar_remote0_grove=auto              # auto|none|buttons|pot|pots|encoder|neorotary4
apertar_remote0_neorotary4=camera       # camera: knobs follow [neorotary4]; own: the keys below
apertar_remote0_a=record_toggle         # press
apertar_remote0_b_single=focus_peaking
apertar_remote0_b_hold=remote_battery   # stick-local action: the battery screen
apertar_remote0_enc0_cw=…
apertar_remote0_pot0=wb                 # + _min _max _step _mode as [grove_analog] a0
```

- Names: `[a-z0-9-]`, 1-20 characters. **Same name = one setup; every stick with it acts and shows the tally** (top and side handle).

### API (read and control)

| Command | Does |
| --- | --- |
| `list_remotes` (also `get_state` → `remotes`) | per stick: `id`, `name`, `suggested`, `used`, `connected`, `last_seen_s`, `ip`, `firmware`, `inputs`, `grove_found`, `rssi`, `battery_mv`, `battery_percent`, `minutes_left`, `usb`, `charging`, and the name's `tally`, `stay_awake`, `hdmi_battery`, `grove`, `neorotary4` |
| `set_remote` `id=… name=…` | names a stick (`name=none`: not in use) |
| `set_remote` `name=… tally= stay_awake= hdmi_battery= grove= neorotary4=` | the per-name settings |
| `set_remote` `name=… field=<input><suffix> value=<actions>` | one input (`none` removes it) |
| `set_remote` `name=… action=identify\|battery` | queued for the stick's next hello (at once with its screen on, else within a minute) |
| `remote_input` `name=… input= gesture=` | the WebUI's Test buttons and pills |
| `set_hotspot` `ssid= password=` | hotspot name and password (UI.conf); restarts a running hotspot |

### WebUI

- **First page:** Remote controls card split into Hardware and Remotes (each stick: battery, time left, test pills). System card: one tile per remote, last (time left on battery, else percent).
- **Settings → Hardware → M5Stick remotes:** detected sticks with Name, Use / Rename / Stop using, Identify; per name Tally, Stay awake, Grove, NeoRotary 4 (Like the camera's knobs / Own settings), gesture rows with Test, pot target and range; R0, R1 labels with several remotes.
- **Settings → Monitoring → External monitor → Remote battery:** Off / Percent / Time left per name.
- **Settings → System → Camera Wi-Fi:** hotspot name and password, the WebUI port.

### HDMI

Each connected remote with `hdmi_battery` set: a column left of REMAINING, labelled REMOTE (one remote in use) or R0, R1 (several), with `78%` or `42 MIN` (`USB` on USB power). Apertar-UI `ApertarControlBridge::applyRemoteState` → `remoteHdmiItems`, `ExternalMonitorWindow.qml`.

### Pi hotspot finding (probable, 2026-12-14)

Three `brcmf_fw_crashed` (BCM43455 7.45.265, AP mode) between 02:40 and 02:52, each with the stick joined in
`WIFI_PS_MAX_MODEM` and silent between 2-minute reports; none in the 7 days before (firmware 1, polling every
second). The hotspot came back after the helper's 60 s delay. Firmware now uses `WIFI_PS_MIN_MODEM`; a 15-minute
watch is the check (`journalctl -k | grep brcmf_fw_crashed`).
