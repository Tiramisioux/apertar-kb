# Long-take campaign results

Pi: Raspberry Pi Compute Module 5 Lite Rev 1.0 | Core c9e7707 media: a Standard clip-name preset with the take's timecode | drive: None | started 2026-11-09 01:42:29

Temperatures and loads are at the drop (or at the end of a clean take). Causes are estimates: probable / unconfirmed, never confirmed.
Target per take: 30 min, or as long as the drive allows at these settings (pass_drive_full = clean until <6 GiB free). Every take that fills the drive is logged (drive full at s). Lowest fps tried: 25.

| mode | comp | log | tdn | lock | trim | web | fps | outcome | s | dropped | first drop s | kinds | Pi C | NVMe C (peak) | cpu % | RAM avail MB | fill % | drive full at s | cause (estimate) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2kSDR12 | unc | off | off | off | on | off | 35.0 | ab_clean | 60.0 | 0 |  |  | 50.15 |  () | 17.8 | 2691 | 1.3 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 35.0 | ab_clean | 60.0 | 0 |  |  | 51.25 |  () | 19.0 | 2557 | 1.3 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 35.0 | ab_clean | 60.0 | 0 |  |  | 50.7 |  () | 15.0 | 2505 | 1.3 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 35.0 | ab_clean | 60.0 | 0 |  |  | 51.8 |  () | 31.7 | 2503 | 1.3 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 35.0 | ab_clean | 60.0 | 0 |  |  | 51.25 |  () | 17.5 | 2405 | 1.3 |  |  |

## Best clean fps per config (first pass while stepping down)

| config | fps | outcome | minutes |
|---|---|---|---|
