# Long-take campaign results

Pi: Raspberry Pi Compute Module 5 Lite Rev 1.0 | Core f4a1393 camera: phase lock pins {d, d+1} so the line length stays fixed | drive: None | started 2026-11-07 03:12:39

Temperatures and loads are at the drop (or at the end of a clean take). Causes are estimates: probable / unconfirmed, never confirmed.
Target per take: 30 min, or as long as the drive allows at these settings (pass_drive_full = clean until <6 GiB free). Every take that fills the drive is logged (drive full at s). Lowest fps tried: 25.

| mode | comp | log | tdn | lock | trim | web | fps | outcome | s | dropped | first drop s | kinds | Pi C | NVMe C (peak) | cpu % | RAM avail MB | fill % | drive full at s | cause (estimate) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 4kSDR12 | unc | off | off | off | on | off | 27.0 | stopped_externally | 16.5 | 0 |  |  | 51.8 |  () | 16.8 | 1351 | 0.2 |  | stopped_externally:   | unconfirmed: no counter or context pointed to a cause |
| 4kSDR12 | unc | off | off | off | on | off | 27.0 | stopped_externally | 12.5 | 0 |  |  | 51.8 |  () | 9.9 | 1283 | 0.2 |  | stopped_externally:   | unconfirmed: no counter or context pointed to a cause |
| 4kSDR12 | unc | off | off | off | on | off | 27.0 | stopped_externally | 13.0 | 0 |  |  | 51.25 |  () | 12.3 | 1346 | 0.1 |  | stopped_externally:   | unconfirmed: no counter or context pointed to a cause |

## Best clean fps per config (first pass while stepping down)

| config | fps | outcome | minutes |
|---|---|---|---|
