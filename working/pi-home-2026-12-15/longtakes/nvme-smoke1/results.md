# Long-take campaign results

Pi: Raspberry Pi Compute Module 5 Lite Rev 1.0 | Core e298d4a cdng: log a frame-index jump, and count them in the recording stats | drive: None | started 2026-11-10 03:22:02

Temperatures and loads are at the drop (or at the end of a clean take). Causes are estimates: probable / unconfirmed, never confirmed.
Target per take: 30 min, or as long as the drive allows at these settings (pass_drive_full = clean until <6 GiB free). Every take that fills the drive is logged (drive full at s). Lowest fps tried: 25.

| mode | comp | log | tdn | lock | trim | web | fps | outcome | s | dropped | first drop s | kinds | Pi C | NVMe C (peak) | cpu % | RAM avail MB | fill % | drive full at s | cause (estimate) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 4kHDR16 | unc | off | off | off | on | on | 28.0 | pass_capped_20s | 20.0 | 0 |  |  | 54.55 | 40.85 (40.85) | 41.3 | 2745 | 1.3 |  |  |

## Best clean fps per config (first pass while stepping down)

| config | fps | outcome | minutes |
|---|---|---|---|
| 4kHDR16_unc_log0_tdn0_lock0_trim1_web1_fpf200 | 28.0 | pass_capped_20s | 0.3 |
