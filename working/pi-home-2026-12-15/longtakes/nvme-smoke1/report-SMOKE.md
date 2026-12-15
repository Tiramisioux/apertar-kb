# NVMe campaign report: SMOKE (2026-11-10 03:23:18)

Labels: every number here is measured by the runner on this night unless it says derived. Card A936B442006AC2.

## Takes

| take | stage | arm | fps | tier s | outcome | s | dropped | first drop s | numbering gap | boundary drops | Core CPU avg | buffer peak % | nvme max C | GB | merge s | verdict |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 00_fps28_20261110-032202 | SMOKE | 4kHDR16_unc_log0_tdn0_lock0_trim1_web1_fpf200 | 28.0 | 900 | pass_capped_20s | 20.0 | 0 |  | 0 | 0 | 124.0 | 2.4 | 40.85 | 9.3 | 0.1 | clean |

## Fix checks (whole campaign so far)

- **8ec2f1a, part folder made on the writer**: 2 part boundaries crossed in 1 split takes (559 frames); 0 drops within 64 frames after a boundary; 0 copy-slot drops in all. The buffer around a boundary (1 s before to 3 s after) rose at most 1.2 points above its take median (mean 0.6, 2 boundaries). Expectation if the fix holds: 0 boundary drops, 0 copy-slot drops (night 2 on the old binary: 3 copy-slot drops at 1 of ~40 boundaries).
- **e298d4a, frame index jump logged and counted**: 0 index jumps in Core's stats over the campaign; 0 takes had a numbering gap explained by them (0 frames, no picture lost); 0 takes had missing frames NOT explained by index jumps (each is a drop).

## Merges after the long takes (User, 2026-11-10)

| take | clip | frames | parts | merge s | ms per frame | first ETA error % | intact |
|---|---|---|---|---|---|---|---|
| 00_fps28_20261110-032202 | cDNG_26-11-10_03222607-C0001 | 559 | 3 | 0.1 | 0.179 | None | 1 |

Model (T7 night 2, derived): 0.1 ms + 0.32 us x files already in the main folder per frame; 45,001 frames in 342 s.

## When does 4K need the split (flat vs split, same mode and fps)

Directory walk share of the frame period, derived: s(t) = 5 x c x fps^2 x t (c in s per entry; flat folder); a split at N caps it at 5 x c x N x fps. The flat control runs past its first drop (to Core's safety stop or the tier length).

| mode | fps | variant | take | outcome | s | first drop s | c ns/entry (CPU slope) | Core CPU min 1 -> last | buffer % last 5 min |
|---|---|---|---|---|---|---|---|---|---|
| 4kHDR16 | 28.0 | split 200 | 00_fps28_20261110-032202 | pass_capped_20s | 20.0 |  |  | None -> 136.3 | 0.3 |

## Deletes (media route)

- cDNG_26-11-10_03222607-C0001: 559 frames, 0 parts, warm, budget 0 s, took 0.1 s

## Decisions

    2026-11-10 03:22:02 [SMOKE] night SMOKE start: card Corsair MP600 MINI A936B442006AC2 fw ERFM11.1, free 996 GB; Core pid 817; drop-in checked; timers-mask rc=127; smart helper not installed (/usr/local/libexec/apertar-campaign-helper)
    2026-11-10 03:22:02 [SMOKE] fixed state: ladder False, merge False, frames_per_folder 5000, speed ramp False, pre-roll True (ok: 2.0 s at 30 fps (measured 30.0), 59 frames, 1.0 GB written and deleted)
    2026-11-10 03:22:58 [SMOKE] merge of cDNG_26-11-10_03222607-C0001: 559 frames, 3 parts, 0 s (0.18 ms per frame), first ETA error None %, intact; merge off again: True
    2026-11-10 03:22:58 [SMOKE] SMOKE smoke 4kHDR16_unc_log0_tdn0_lock0_trim1_web1_fpf200 at 28 fps, 20 s: pass_capped_20s (20.0 s, dropped 0, first drop , gap 0, boundary 0)
    2026-11-10 03:22:58 [SMOKE] SMOKE: pass_capped_20s, 559 frames, buffer peak 2.4 %, index_jumps 0, boundaries 2, merge 0.1 s ok=1
    2026-11-10 03:22:58 [SMOKE] deleted cDNG_26-11-10_03222607-C0001: 559 frames in 0.1 s (warm, budget 0 s)
    2026-11-10 03:22:58 [SMOKE] SMOKE: delete of its clip: ok
    2026-11-10 03:22:58 [SMOKE] stage SMOKE done
    2026-11-10 03:23:18 [SMOKE] RESTORE OK
