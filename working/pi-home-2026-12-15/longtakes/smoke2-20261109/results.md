# Long-take campaign results

Pi: Raspberry Pi Compute Module 5 Lite Rev 1.0 | Core c9e7707 media: a Standard clip-name preset with the take's timecode | drive: None | started 2026-11-09 01:28:18

Temperatures and loads are at the drop (or at the end of a clean take). Causes are estimates: probable / unconfirmed, never confirmed.
Target per take: 30 min, or as long as the drive allows at these settings (pass_drive_full = clean until <6 GiB free). Every take that fills the drive is logged (drive full at s). Lowest fps tried: 25.

| mode | comp | log | tdn | lock | trim | web | fps | outcome | s | dropped | first drop s | kinds | Pi C | NVMe C (peak) | cpu % | RAM avail MB | fill % | drive full at s | cause (estimate) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 2kSDR12 | unc | off | off | off | on | off | 60.0 | buffer_full | 36.5 | 0 |  | buffer_full:1 | 49.05 |  () | 15.1 | 1625 | 0.4 |  | buffer_full:   | probable: the drive fell behind - the write queue filled the RAM buffer to Core's 90 % safety stop (peak queue 547/12 frames, stopped after 36 s) |
| 2kSDR12 | lossless | off | off | off | on | off | 60.0 | ab_clean | 90.1 | 0 |  |  | 55.1 |  () | 39.5 | 2196 | 1.6 |  |  |
| 2kHDR16 | unc | off | off | off | on | off | 30.0 | buffer_full | 49.5 | 0 |  | buffer_full:1 | 51.8 |  () | 14.9 | 2064 | 0.8 |  | buffer_full:   | probable: the drive fell behind - the write queue filled the RAM buffer to Core's 90 % safety stop (peak queue 240/12 frames, stopped after 50 s) |
| 2kHDR16 | lossless | off | off | off | on | off | 30.0 | ab_clean | 90.1 | 0 |  |  | 54.0 |  () | 43.7 | 2158 | 1.3 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 38.0 | ab_clean | 60.0 | 0 |  |  | 52.9 |  () | 21.9 | 1669 | 1.3 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 38.0 | ab_clean | 20.0 | 0 |  |  | 54.0 |  () | 16.4 | 2261 | 0.4 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 38.0 | ab_clean | 20.0 | 0 |  |  | 50.15 |  () | 12.2 | 2254 | 0.4 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 38.0 | ab_clean | 20.0 | 0 |  |  | 52.9 |  () | 19.2 | 2027 | 0.4 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 36.0 | ab_clean | 60.0 | 0 |  |  | 52.35 |  () | 19.0 | 1969 | 1.2 |  |  |
| 2kSDR12 | unc | off | off | off | on | off | 38.0 | setup_mismatch |  |  |  |  |  |  () |  |  |  |  |  |

## Best clean fps per config (first pass while stepping down)

| config | fps | outcome | minutes |
|---|---|---|---|
