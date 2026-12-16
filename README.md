# impeller-xclipse-repro

Minimal app for a Flutter issue: on Samsung Xclipse 920 GPUs (Exynos 2200,
Galaxy S23 FE SM-S711B), Impeller (Vulkan) stalls the raster thread for
30–60 ms inside `Canvas::saveLayer` while scrolling. Skia on the same phone and
Impeller on a Mali GPU are smooth.

See [ISSUE.md](ISSUE.md) for the write-up and numbers.

## Reproduce

1. Connect the phone (USB debugging on), keep the screen on.
2. `flutter run --profile -d <serial>` and note the VM service URL it prints
   (`http://127.0.0.1:PORT/TOKEN=/`).
3. `tool/raster.sh <serial> <vm-service-url>`: swipes down and up 3 times and
   prints raster-thread frame times and `saveLayer` times. Run it twice; use
   the second (warm) run.
4. Repeat with `flutter run --profile --no-enable-impeller` (Skia) to compare.

The swipe coordinates assume a 1080×2340 screen.
