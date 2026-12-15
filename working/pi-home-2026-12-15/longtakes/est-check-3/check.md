# Estimator settings check, 2026-11-22 12:32:11

Core: sensor IMX585 on cam0; found fps=25.0, raw_bit_depth=16, cdng_compression=none, cdng_log=auto, preview_tdn=False, fps_phase_lock=False, fps_speed_ramp=False, clear_hdr=True, resolution=3840x2160, recording_format=cdng, ladder_enabled=False, frames_per_folder=5000, split_mode=on, clip_merge_enabled=True, tuning_file=; dual_sensor_enabled False

- OK   fixed dual sensor off: reply ok; ui.dual_sensor_enabled=False
- OK   fixed fps_speed_ramp=False
- OK   fixed clip_merge_enabled=False
- FAIL fixed ladder_enabled=False: reply 1920x1080 Clear HDR 12-bit is not a mode of this sensor.; read back False
- OK   fixed frames_per_folder=5000
- OK   LEV 4kHDR16:cdng:unc @ 30 [aids=False audio=False lock=True tdn=True]: top 30; cdng 3840x2160 16-bit
- OK   LEV 4kSDR12:cdng:lj @ 60 [aids=False audio=False lock=True tdn=True]: top 60; cdng 3840x2160 12-bit
- OK   LEV 4kHDR16:cdng:unc:log @ 30 [aids=False audio=False lock=True tdn=True]: top 30; cdng 3840x2160 16-bit
- OK   LEV 4kSDR12:lossydng:3to1 @ 60 [aids=False audio=False lock=True tdn=True]: top 60; lossydng 3840x2160 12-bit
- OK   LEV 4kSDR12:mlv @ 60 [aids=False audio=False lock=True tdn=True]: top 60; mlv 3840x2160 12-bit
- OK   LEV 4kP:prores:hq @ 60 [aids=False audio=False lock=True tdn=True]: top 60; prores 3840x2160 10-bit
- OK   LEV 4kP:h264:1920x1080 @ 60 [aids=False audio=False lock=True tdn=True]: top 60; h264 3840x2160 10-bit
- OK   P4 Dynamic resolution modes accepted (dry_run) 3840x2160:16:hdr,3840x2160:12:sdr,1920x1080:12:sdr
- OK   P4 Dynamic resolution on, TDN keep: tdn=keep
- OK   P4 at 25 fps Dynamic resolution picks 4kSDR12:cdng:lj (Core ceiling 0): 3840x2160 12-bit clear_hdr=False lossless_jpeg
- OK   P4 at 35 fps Dynamic resolution picks 2kSDR12:cdng:lj (Core ceiling 60): 1920x1080 12-bit clear_hdr=False lossless_jpeg
- OK   P4 at 50 fps Dynamic resolution picks 2kSDR12:cdng:lj (Core ceiling 60): 1920x1080 12-bit clear_hdr=False lossless_jpeg

## Result: 17 checked, 1 failed; restore: RESTORE INCOMPLETE: Dynamic resolution not restored: 1920x1080 Clear HDR 12-bit is not a mode of this sensor.; dual_sensor_enabled back to False: yes; 5 min
