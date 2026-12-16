<!-- Comment for https://github.com/flutter/flutter/issues/194880 (recommended instead of a new issue). -->

We see the latency side of this on a phone, with a single `saveLayer` per frame: **raster stalls of 30–60 ms inside `Canvas::saveLayer`** on Samsung Xclipse 920 (Galaxy S23 FE, SM-S711B, Exynos 2200), during plain list scrolling. `ReclaimResources` / `DestroyImage` (40–70 ms) on another thread overlap the stalls. The same app on Skia, or on Impeller with a Mali-G68 phone, is smooth.

Minimal repro (a `CustomScrollView` of cards plus one `Opacity(0.9)` overlay), plus a script that prints raster-thread and `saveLayer` times: https://github.com/Hiteshpatel10/impeller-xclipse-repro

Warm app, 3 down + 3 up swipes, profile mode, 120 Hz, Flutter 3.44.9 stable:

| Device / GPU | Renderer | Raster max | `saveLayer` max | Raster frames > 16.7 ms |
|---|---|---|---|---|
| S23 FE / Xclipse 920 | Impeller Vulkan | 35–60 ms | 33–57 ms | 2 of ~355 |
| S23 FE / Xclipse 920 | Skia | 8–13 ms | – | 0 of ~307 |
| M36 SM-M366B / Mali-G68 | Impeller Vulkan | 4 ms | 0.9 ms | 0 of 357 |

In our production app (a dashboard with a gradient header and cards), it's 1–4 hitches of 50–90 ms per scroll on the S23 FE. Impeller's OpenGL ES backend doesn't help, because on this phone it's ANGLE on Vulkan: the time moves to `RenderPassGLES::EncodeCommandsInReactor` (up to 75 ms).

Device: Android 16, build BP4A.251205.006.S711BXXSKGZK1, Xclipse driver 24.1.293.

So on Xclipse, the per-frame render-target re-allocation shows up as frame stalls even with one small `saveLayer`, not only as memory growth with many layers. Reusing `saveLayer` targets across frames would likely fix both.
