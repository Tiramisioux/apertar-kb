# Dynamic resolution: suggested ladder + manual steps (plan, 2026-11-28)

Patrik's ask (2026-11-28): Dynamic resolution suggests the best ladder from the measured limits for this hardware
(today's behaviour). The operator can also set, per step, the FPS threshold, which modes are used and in what order,
the compression and Log on/off, from menus on each step (drag to reorder). The table's FPS caps apply only while
Dynamic resolution is on.

Branch: Core `pinefeat` (Pi), base `7d2c591`. Later copied to `cinemate-port` (separate task).
Work: two Sonnet workers in Mac worktrees (`~/Library/Caches/apertar/worktrees/dynres-core`, `.../dynres-web`), disjoint
files; Claude merges, builds on the Pi, tests on the camera.

History: `04a6ca0` (2026-11-22) removed the old user ladder's threshold, compression and Log fields because the
table decided them. This brings them back as **overrides on top of the table**: an empty field means "suggested".

## Decisions (one line each, why)

| # | Decision | Why |
| --- | --- | --- |
| D1 | Step text `WIDTHxHEIGHT:BITS:hdr\|sdr[:UPTO[:COMPRESSION[:LOG]]]`; empty or `auto` = suggested. UPTO 1-280; COMPRESSION `none\|lossless_jpeg\|lossy_3to1\|lossy_5to1`; LOG `on\|off` (legacy `8\|10\|12` = on, `0` = off). `modesText` prints the short 3-field form when all three are auto | Same field order the old ladder used and `parseModes` already accepts; saved files stay byte-identical until a field is set |
| D2 | `parseFile` (old `mode_ladder.conf` take-over) still drops fields 4-6 | The Pi's old file has `3840x2160:12:sdr:50:none`; an old threshold must not resurface |
| D3 | Order: `Ladder::manualOrder`; saved `dynres_order=auto\|manual` next to the other `dynres_*` keys (per-format profiles too); `set_mode_ladder order=auto\|manual`. Auto = `tryOrder` (today); manual = saved rung order | Extends the existing keys and command, no new command |
| D4 | Chooser unchanged (`chooseMode`: first in try order whose cap reaches the fps, else the highest). A candidate's cap = its UPTO when set, else the table cap (`capFor`) for the step's own compression and Log | One rule for suggested and manual; all-auto = today's behaviour exactly |
| D5 | UPTO never exceeds the mode's sensor/sanitiser ceiling in its compression (`RungState::ceilingBy`); it may exceed the table (operator's call): such a step is usable even when the table says 0, and the reply flags `over_measured` | "The fps caps only apply when Dynamic resolution is on" and the operator overrides the suggestion; the sensor's own limit is physics, not a suggestion |
| D6 | COMPRESSION set: `applyRungFormat` uses it instead of the table cell (cDNG / Lossy DNG only, as today; MLV keeps the operator's) | Same place the table's compression is applied today |
| D7 | LOG set: when the ladder applies the step (`ladderRewriteLocked`, `applyFpsStepLocked` rung path) it sets `cdngLog` (only where `cdngLogAvailable`); auto leaves the camera's Log as it is. The limit context of each candidate uses that step's effective Log | Same as compression: the step's mode owns it; the camera-wide `set_cdng_log` stays the switch for auto steps |
| D8 | Table caps only through Dynamic resolution (already true: `candidatesLocked`/`fillLadderFieldsLocked`); with it off or overridden, `fps_max` = sanitiser ceiling (`ee92c71` keeps the ladder top while overridden). Keep; add a test | Patrik's rule |
| D9 | Revert `7d2c591` (phase lock kept 25 on CHDR16 + Log): it broke 3 `sustained_fps_test` checks; Patrik's 25 becomes UPTO=25 on that step | The table holds measured numbers only (`a972f8a`) |
| D10 | Touch UI: no change (it only switches Dynamic resolution on/off) | Smallest change |

## Contract between Core and WebUI

`get_mode_ladder` / `set_mode_ladder` reply (`mode_ladder` object), additions only:

- top level: `"order": "auto" | "manual"`; `resolutions_text` carries the long form when a field is set.
- `steps[]` are listed **in the order Dynamic resolution tries them** (manual: saved order). Each step gains:
  - `"mode"`: `"3840x2160:16:hdr"` (the step's key; also its index in `resolutions_text`)
  - `"up_to_set"`: number, 0 = auto; `"up_to_suggested"`: the table cap for this step as set (compression, Log)
  - `"cap"`: the effective threshold used (up_to_set when set, else up_to_suggested, bounded per D5)
  - `"compression_set"`: `""` = auto, else a value; `"compression_suggested"`: the table cell's; `"compression"`: effective
  - `"ceilings"`: the mode's sanitiser ceiling per compression (copy of the resolutions entry)
  - `"log_set"`: `"auto" | "on" | "off"`; `"log"`: effective bool; `"log_available"`: bool (format allows Log)
  - `"over_measured"`: true when up_to_set > up_to_suggested
  - existing `from`, `fps30`, `basis`, `why`, `never_used`, … stay.

`set_mode_ladder` fields: `modes` (full list in the long form, saved order = try order when `order=manual`),
`order`, plus everything existing (`enabled`, `enable_mode`, `disable_mode`, `aspects`, `tdn`, `dry_run`).
"Reset to suggested" = `modes=<the same modes, short form>` + `order=auto`. Errors: UPTO out of 1-280, unknown
compression/Log word, repeated mode. Warning: in manual order a step whose cap is at or below an earlier step's
("never used", existing text).

## WebUI (Settings > Modes > Dynamic resolution card, `WebControlPage.cpp` ~8677-9340)

Per step row: a drag handle (mouse drag + touch long-press, as the clip-name pills do; a drop sends the whole list
with `order=manual`), the label, **Up to** (select: `Auto (N fps)`, the operator's FPS list `fps_steps` up to the
mode's ceiling, `Other…` = number), **Compression** (select: `Auto (<suggested>)` + the compressions whose ceiling
> 0), **Log** (select: Auto / On / Off; hidden when not `log_available`), the existing why text, and a warning line
when `over_measured` ("Above the measured N fps: expect dropped frames"). Card buttons: `Order: Auto | Manual`
indicator and **Reset to suggested**. Every edit sends `set_mode_ladder` with the full `modes` text; disabled while
recording; the reply re-renders the card. Phone width: rows wrap, no horizontal scroll.

## Acceptance (Claude, on the Pi, after both merge)

1. All-auto ladder: `get_mode_ladder` steps and `set_fps 25/33/50` match before the change (Log off and on).
2. Patrik's ladder, Log on: CHDR16 UPTO 25, 4K SDR 12 UPTO 33 lossless Log on, 2K 12 UPTO 50 → set_fps 25 → 4K CHDR16,
   33 → 4K SDR 12 + Log (`over_measured`), 50 → 2K.
3. Drag reorder → `order: manual`, saved across a Core restart; Reset → auto, short text.
4. Dynamic resolution off: fps_max = sanitiser ceiling, no table cap.
5. Host tests green (`mode_ladder_test`, `sustained_fps_test`, plus new cases); Core builds without new warnings.
