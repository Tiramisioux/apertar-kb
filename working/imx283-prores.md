# IMX283 in ProRes and H.264: the 2.7K 2x2 readout, sensor vs file bit depth

2026-12-14, apertar-dev session on the Mac (Patrik: "please fix this"). Core, UI and driver on branch `cinemate-port`.
Labels: CONFIRMED (seen on the Pi) / PROBABLE / UNCONFIRMED.

## 1. Symptom (Core `5f70acd`, UI `c1c91c5`)

ProRes on the IMX283 ran a cropped 4K: `get_state` gave `resolution=3840x2160`, `raw_bit_depth=10`,
`sensor_crop=(816, 812)/3840x2160`, `sensor_binning=1` (CONFIRMED). That is MODE_1C, a 1:1 window in the middle of the
5472x3648 sensor (70 % of the width). The mode ladder was off (`ladder_text` "… (ladder off)"), so the ladder played no part.

## 2. Cause (CONFIRMED by reading the code)

| Where | What |
| --- | --- |
| `CC:3781-3793@5f70acd` `sanitizeSettingsForSensor` | "ProRes and H.264 read the sensor at 10 bits" (upstream 1.6.0 rule, Clear HDR 16 since `12e1d1e`) |
| `Imx283Modes.hpp:36-57@5f70acd` | the IMX283's binned modes (2x2 2736x1824, 3x3 1824x1216) exist only at 12-bit; at 10-bit there are 1x1 modes only |
| `CC:3806-3812@5f70acd` (from `c48e693`, desk-tested only) | ProRes capped to ≤ 3840x2160 at that 10-bit depth: the only mode left is the 3840x2160 window |
| `CC:2463@5f70acd` | H.264's capture size for the IMX283 was the same window |
| `App:1507@5f70acd`, WebUI `imx283BasesForSnapshot` / `imx283NormalizedResolution` | the same "ProRes = 3840x2160" rule copied twice more |

## 3. Side findings in the 4K window mode (CONFIRMED in the preview, cause PROBABLE)

- Picture grey: ProRes colour was DaVinci Intermediate, which Core applies to the preview too (log + DaVinci Wide Gamut on a Rec.709
  screen). Standard colour shows the Rec.709 picture.
- Garbage stripes on the right ~13 % and a band at the bottom of the preview (`/preview.mjpeg` frame, 2026-12-14 00:55).
  `preview crop: native_max=(816, 812)/3840x2160 applied=(910, 812)/3746x2145`: in the window mode `ScalerCropMaximum` is the
  active window already, and `activeAreaScalerCrop` trims the optical black a second time (94 columns, 15 rows). That explains a
  smaller picture, not the stripes; the stripes' stage is UNCONFIRMED. The 2x2 mode crops cleanly: `native_max=(0, 0)/5472x3648
  applied=(95, 0)/5377x3641`. The fix below leaves the window mode out of ProRes/H.264; cDNG 10-bit 4K still uses it.

## 4. Fix (Patrik asked for it)

| Change | Where |
| --- | --- |
| IMX283 ProRes/H.264: sensor at 12-bit, size in the 2x2 family (2736x1824 and its crops; 4K/UHD alias → 2736x1540; anything else → 2736x1824) | `sanitizeSettingsForSensor` |
| H.264 capture size 2736x1540 | `h264CaptureResolutionForSensor` |
| PCF/button sizes: ProRes 2736x1824, 2736x1540; H.264 2736x1540 | `availablePcfResolutionOptions` |
| WebUI: ProRes base "2.7K 2×2" with its ratio crops; same normalise rule | `imx283BitDepth`, `imx283BasesForSnapshot`, `imx283NormalizedResolution` |
| Sensor vs file bit depth: `raw_bit_depth` is always the sensor's readout. The resolution line shows the sensor depth (Patrik, 2026-12-14: "resolution indicator should show sensor bit depth"); H.264 shows its output size without a depth. The file depth sits on the touch screen's FORMAT sub-line ("ProRes 422 HQ · 10-bit", "H.264 · 8-bit"); the HDMI FORMAT line names the format only (Patrik: "we dont have to show the bit depth on the FORMAT section in the hdmi"), and for H.264 the output size moved from it to the resolution line. All four ProRes profiles are 10-bit 4:2:2 (`ProresEncoder.cpp:949` `yuv422p10le`). `ladder_text` in ProRes/H.264: "2736×1540 · Sensor 12-bit · ProRes 422 HQ 10-bit". WebUI card "Sensor Bit Depth" with "Sensor readout. ProRes HQ files are 10-bit 4:2:2." | Core `fillLadderFieldsLocked`; WebUI `sensorBitDepthForResolutionLine`, `recordedFileBitDepth`, resolution badge, `ladderSnapshotLine`, `panePillTexts`; touch UI `CameraPage.qml` `sensorBitDepthLineValue` + `formatDisplaySubtext`, `ExternalMonitorWindow.qml` `resolutionLineValue` + `formatInfoValue` (cam1 overlay the same) |
| Full-sensor base named "5.4K" (5472 wide), was "5.5K" | WebUI `imx283Bases`, `imx283LadderGroups` |

Commits and test results: `fork-log.md`.

## 5. Open: sensor-aware options and sensor swaps

| Finding | Label |
| --- | --- |
| The touch UI knows no IMX283: no hits for `imx283`/`2736` in `~/ApertarUI/qml` or `src`; its resolution lists fall back to the IMX585's (`CameraPage.qml` `resolutionOptions`), `parseResolutionValue` has no IMX283 sizes | CONFIRMED (grep) |
| Settings profiles are per format, not per sensor: `profile.cdng.resolution` holds the IMX283's 2736x1824; with the IMX585 back, Core normalises it to an IMX585 row and the IMX585's own last choice is gone | PROBABLE (file read; no swap made) |
| `dynres_modes` / `mode_ladder.conf` hold sizes of three sensors mixed (`4056x3040` IMX477, `3840x2160:16:hdr` IMX585, `2736x1540` IMX283) | CONFIRMED (file read) |
| Size lists live in 4+ copies per sensor (Core sanitiser, `availablePcfResolutionOptions`, WebUI JS, touch UI); this bug was one rule copied into three of them | CONFIRMED |
| The WebUI's resolution pills are per-sensor tables (IMX283 bases 5.4K / 2.7K 2×2 / 1.8K 3×3) and ignore which modes are activated; `get_mode_ladder` already has `activated` (`["1824x1216:12:sdr","2736x1540:12:sdr"]` on 2026-12-14) | CONFIRMED |

Wanted (Patrik, 2026-12-14): "selection of resolutions should be sensor aware, so for imx283 it should say 1.8K, 2.7K and 5K
(in the case all these modes are activated)"; then "you can call it 5.4 K".

## 6. Built: choices from Core (Core `85124d0`, UI `72d1960`)

| What | Where |
| --- | --- |
| `resolution_options` in get_state and the settings event: `[{label, value, sizes: [{value, ratio}]}]` for the running sensor, format, depth. IMX283 bases from `imx283::kBases` (12-bit 5.4K 1x1, 2.7K 2x2, 1.8K 3x3; 10-bit 5.4K, 4K window; ProRes/H.264 2x2 only). Activated modes at that depth + the running size; none activated there: every mode. Other sensors: `[]`, UIs keep their tables | `CameraController::fillResolutionOptionsLocked`, `Types.hpp` `ResolutionChoice` / `resolutionOptionsJson` |
| `raw_bit_depth_options`: depths with activated modes (raw formats), `[]` when none; Sensor Bit Depth pills follow it | same; WebUI and touch Settings `rawBitDepthOptionEnabled` |
| A depth change keeps the frame: nearest ratio, then nearest size; the 10-bit 3840x2160 window only on request (2736x1540 → 5472x3076, was the window) | `imx283::normalise(size, bits, binning)`; WebUI `imx283NormalizedResolution` mirrors it |
| Activated sensor modes: bit depth filter row; saved in the same `set_mode_ladder aspects` list (`parseAspects` takes `8-bit`…`16-bit`) | WebUI `renderSensorModes`, `ModeLadder.hpp` |
| Resolution knob (PCF) runs the activated sizes when activation applies | `availablePcfResolutionOptions` |

CONFIRMED 2026-12-14 on the Pi (cDNG 12-bit, activated 2736x1540 + 1824x1216): `resolution_options` 2.7K [16:9], 1.8K [3:2];
`raw_bit_depth_options` [12]; WebUI picker, pills and filter row as above. Not yet seen: the touch screen's picker; a 12→10 switch on the camera
(host tests only). Open: non-activated sizes are left out, not greyed (Patrik to say); the 4K window's stripes; the other sensors still
use the UIs' tables. Direction: step C of `sensor-capabilities.md`: Core publishes the activated modes
of the running sensor and format, grouped by base with their labels, and both UIs build the resolution picker from that list;
plus profiles kept per sensor.
