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

# Round 2 (2026-11-28 evening): 25-minute target, limits as information, levers

Patrik: redo the limits for a **25-minute** target from the take records; where a mode has no 25-min take, use its
15-min number and **flag** it. The limits are **information, not caps**. The ladder shows the **levers** and lets the
operator flip them to get higher fps; the **optimal lever positions are the defaults** of the suggested ladder.
Evidence: `working/drop-frames/estimator-campaign/findings.md` (P6, P6b, P7, P8) and `measured-limits.md`; every take of
10 min or more re-listed from `nvme-campaign/run-20261110/results.csv` on 2026-11-28.

## R2 decisions

| # | Decision | Why |
| --- | --- | --- |
| E1 | Target 25 min (`sustained::kTargetMinutes = 25`). A cell's number is the highest fps clean for >= 25 min where a take shows it, else the 15-min (or shorter) number with its `minutes`; the reply and the why text flag `minutes < 25` ("15-minute takes (measured); 25 minutes not run") | Patrik's rule |
| E2 | NVMe Pi5 cells (reference levers): 4K CHDR16 unc + Log **25** (30 min); 4K CHDR16 lossless + Log **14** (30 min, new); 4K SDR12 unc **33** (29 min: buffer full at 1791 s of 1800, new); 4K SDR12 lossy 3:1 **37** (30 min, new); 4K CHDR16 unc 23 (15); 4K CHDR12 unc 24 (15); 4K SDR12 lossless 40 (**15**, was 5: held 15 min twice from a cool drive, filled the buffer at 300 s after a 560 GB take); 4K SDR10 lossless 44 (2, as now); 4K SDR12/10 + Log 0 (as now); 2K and crop rows as now. Sources say what ran | The take records |
| E3 | `limitFor` matches the step's compression: the exact cell of that compression when there is one; else today's rule (same size, any compression) labelled derived | Steps now choose their compression (D6) |
| E4 | `flatFolderMaxFps()` default take length 1500 s (25 min) | Same target |
| E5 | **Not caps.** A step's threshold (UPTO or suggested) only chooses the mode. No clamp of the fps to it: `ladderRewriteLocked` keeps the asked fps (the sanitiser bounds it to the sensor); above every threshold the highest-threshold usable step runs. `fps_max` with Dynamic resolution on = the highest sensor ceiling among usable steps; `fps_take_max` = the running mode's sensor ceiling. A step with threshold 0 and no UPTO (table: drops at every fps) is still skipped | "Limits are info" |
| E6 | `over_measured` on a step also when it runs above its suggested threshold; `limit_why` says the running fps is above the measured one | Info, not refusal |
| E7 | Levers in the reply: top-level `levers[]` = `{name, label, on, optimal, set_on, set_off, effect, basis}` for `tdn_off_in_4k` (the ladder's own TDN option: `set_mode_ladder tdn=off_in_4k|keep`, optimal on), `phase_lock` (`set_fps_phase_lock`, optimal off), `aids` (preview aids = peaking or zebra; on = `set_focus_peaking_enabled` true, off = both off; optimal on; basis derived, cause unconfirmed), `split` (`set_frames_per_folder mode=auto|off`, optimal on, only shown on exFAT/FAT). `set_on`/`set_off` are complete command objects the WebUI sends as they are | Existing commands only |
| E8 | Per step `lever_caps`: `{lever name: the step's suggested threshold if only that lever were flipped}`, only for levers that change it | The card shows what a flip gains |
| E9 | Defaults = optimal: a settings file without `dynres_tdn` reads `off_in_4k`. "Reset to suggested" (WebUI) sets the step fields to auto AND sends each non-optimal lever's optimal command. Existing saved lever values are not changed silently | Patrik: optimal switches as defaults |

## R2 WebUI

Levers bar in the Dynamic resolution card: per lever a switch (existing pill style), "Best: on/off", the effect and
basis, and the gains it would bring (from `lever_caps`: "4K Clear HDR 16-bit + Log 24 → 25"). Per step: the measured
line from the reply (`minutes`, basis), a "15 min only" chip when `minutes < target_minutes`, the over-measured note.
Reset to suggested also sends the optimal lever commands (one after another, then re-fetch). FPS pills: offer every
fps up to `fps_max` (now the sensor ceiling); a pill above the top threshold names the top step.

## R2 acceptance

1. get_mode_ladder: thresholds per E2 at Patrik's levers (phase lock on: 4K CHDR16 + Log 24, `lever_caps.phase_lock` 25).
2. set_fps 50 with a ladder topping out at 33: runs at 50 on the top step, not clamped.
3. Flipping phase lock in the card changes the thresholds; Reset sets the optimal levers.
4. Host tests: sustained_fps_test updated to the new cells and target; mode_ladder_test for no-clamp choice.

# Round 3 (2026-11-28 night): a format per step, steps you add

Patrik: add the recording format (cDNG, ProRes, …) to the ladder options; add more steps with a plus button. His answers:
a step is **mode + format** (the same mode may appear twice with different formats); **Auto format = the Record format**
(the one chosen in Record settings; cDNG/Lossy DNG then use the table's compression), so Dynamic resolution also runs
while Record is set to ProRes or H.264. Base: `pinefeat` `4548ddd`.

## R3 decisions

| # | Decision | Why |
| --- | --- | --- |
| F1 | Field 5 of the step text is the **format**: `none\|lossless_jpeg\|lossy_3to1\|lossy_5to1\|mlv\|prores_hq\|prores\|prores_lt\|prores_proxy\|h264`; empty/`auto` = Record format. The four old words keep their meaning (cDNG uncompressed / lossless, Lossy DNG 3:1 / 5:1), so saved texts read the same | One field, back-compatible |
| F2 | A step's identity is mode + format_set. "Listed twice" only for the same mode with the same format_set (auto is one value). `enable_mode` adds an auto step when that mode has none; `disable_mode` removes every step of that mode | Patrik: mode + format |
| F3 | The Record format (operator's, saved, per-format profile) survives ladder switches and restarts. A step's format changes only the running format: no profile load or save of the other format, and after a restart the camera is in the Record format. Auto steps use the Record format | Patrik: Auto = Record format |
| F4 | Fix: `applyRungFormat` no longer returns early when the running format is not cDNG (a Lossy step stuck to later auto steps) | Found 2026-11-28 |
| F5 | Dynamic resolution runs in every video format (the `isProcessedVideoFormat` gate goes); a step whose mode cannot run in its effective format (ProRes/H.264 = 10-bit sensor modes) is unusable and skipped | Follows from F3 |
| F6 | Per step `ceilings` gains `mlv`, `prores_hq`, `prores`, `prores_lt`, `prores_proxy`, `h264` (0 = cannot); the table has no rows for MLV/ProRes/H.264: the suggested threshold is the sensor ceiling in that format, basis `sensor` (not measured) | Only measured numbers in the table |
| F7 | A format change counts as a mode change: between takes only; an in-take ramp never steps to another format | Format needs a pipeline restart |
| F8 | Log: `log_available` false for ProRes/H.264 steps | ProRes has its own colour profile |
| F10 | WebUI: the separate "Preview temporal denoise: Keep / Off in 4K" selector goes; the `tdn_off_in_4k` lever is the one switch. Core's lever effect text adds: "Off: Dynamic resolution never touches denoise; while it is on, 4K is not used." | Patrik: "this should be among the levers" |
| F9 | WebUI: the step's Compression menu becomes **Format**: `Auto (<Record format>)` + every format with a ceiling > 0 ("cDNG Uncompressed", "cDNG Lossless", "Lossy DNG 3:1", "Lossy DNG 5:1", "MLV", "ProRes 422 HQ", "ProRes 422", "ProRes 422 LT", "ProRes 422 Proxy", "H.264"). A **+ Add step** button under the steps (pick a mode of the running frame shape, then a format) and a remove (×) per step; both send the full `modes` list | Patrik |

## R3 contract additions

- Reply top level: `"record_format"`: the Record format word (`cdng`, `lossy_dng`, `mlv`, `prores`, `h264`) and
  `"record_format_label"` ("cDNG", "ProRes 422 HQ", …).
- Each step: `"key"` (mode + `:` + format_set when set: unique per step), `"format_set"` (`""` = auto), `"format"` (effective
  word, F1 list), `"format_label"`, `ceilings` with the F6 keys. `compression_set` / `compression` stay for one release as
  copies for raw formats.
- `set_mode_ladder modes=` takes the F1 words in field 5; errors: unknown format word; the same mode twice with the same format.

## R3 acceptance

1. Old saved text reads the same (all four compression words); host tests green.
2. `3840x2160:12:sdr:33,1920x1080:10:sdr:50:prores` with Record = cDNG: 25/33 → 4K cDNG, 50 → 2K ProRes; back to 25 → cDNG;
   Core restart → Record format still cDNG, ProRes profile unchanged.
3. Same mode twice: `3840x2160:10:sdr:30:lossless_jpeg,3840x2160:10:sdr:50:prores` accepted; the same format twice refused.
4. Record = ProRes: Dynamic resolution runs; 16-bit / 12-bit auto steps are skipped (unusable).
5. WebUI: + Add step and × work at phone width; the Format menu only lists formats the mode can record.
