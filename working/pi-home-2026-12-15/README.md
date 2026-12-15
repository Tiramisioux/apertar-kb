# Pi home folder leftovers, 2026-12-15

Recorded data and scripts from `apertar.local:/home/pi` that were not yet in the KB, copied before the Pi was
cleaned for a cinemate-port image. Paths mirror the Pi (`/home/pi/<path>`). Only files missing from the KB
(by content hash) and not empty are here; the rest of each campaign folder is already in `working/drop-frames/`.

Left out (in git or rebuilt): `dynres-check/src` and `build` (a Core tree), `ds-tools/t58-src` / `t58-base`
(imx585 driver copies), `__pycache__`, kernel build files. Everything, those included, is in the Mac archive
`~/Documents/Apertar/pi-archive-20261215/home-pi/` (not in git), with `imx294-uncommitted.diff`
(the Pi's only uncommitted driver change).

| Folder | Files | What |
| --- | --- | --- |
| `ab-results` | 129 | A/B matrix runs 2026-10-30 (`ab_matrix.sh`): per-run takes and stats |
| `ab-tests` | 4 | trim and hold tests 2026-10-29 |
| `ds-before` | 27 | config snapshots before the dual-sensor tests |
| `ds-tools` | 103 | dual-sensor work: patches, T56-T60 run logs and CSVs, helper scripts |
| `dynres-check` | 3 | dynamic-resolution check script and build logs |
| `longtakes` | 178 | long-take campaign: estimator runs, ladder night 2026-11-09, night 2 SQLite databases |
| `nvme-campaign` | 3 | night start, drive clear, campaign env |
| `patches-fix` | 2 | two fix patches, 2026-11-10 |
| `ssd-campaign` | 9 | exFAT write probes S2/S3 (flat vs subdir) |
| `verify-clip-split` | 4 | clip-split verify scripts and counts |
| top-level scripts | 9 | `README.md ab_matrix.sh build-core.sh dl-test.sh hold-test.sh stall_hunt.sh stall_observer.py start-apertar-core-ds.sh start-apertar-core.sh ` |
