# [Impeller] [Android] Raster thread stalls 30–60 ms in `Canvas::saveLayer` on Samsung Xclipse 920 (Exynos 2200) while scrolling

> Draft for flutter/flutter. Template sections: steps, expected, actual, code
> sample, performance profiling, flutter doctor.

## Steps to reproduce

1. Use a Samsung Galaxy S23 FE, model **SM-S711B** (Exynos 2200, **Xclipse 920** GPU).
2. Run the code sample below with `flutter run --profile`.
3. Scroll the list down and back up a few times.
4. Record the timeline (DevTools, or `tool/raster.sh` in the repro repo) and look at the raster thread.
5. Compare with `flutter run --profile --no-enable-impeller`, and with Impeller on a Mali device.

## Expected results

Raster frames stay well under the 8.3 ms budget at 120 Hz, as they do with
Skia on the same phone and with Impeller on a Mali-G68 phone. The median
raster frame is ~2 ms.

## Actual results

On the Xclipse 920 with Impeller (Vulkan), a few frames per scroll stall the
raster thread for **30–60 ms**, which shows as visible hitches. The time is
inside `Canvas::saveLayer` (normally ~0.02 ms). While it stalls, another
engine thread shows long `ReclaimResources` / `DestroyImage` spans (40–70 ms).
The UI thread is idle (max ~3 ms).

The stalls happen mostly in the first frames of a scroll gesture.

Forcing Impeller's OpenGL ES backend (`io.flutter.embedding.android.ImpellerBackend` =
`opengles`) does not fix it: on this phone GLES is ANGLE on Vulkan. The time
moves to `ReactorGLES::React` → `RenderPassGLES::EncodeCommandsInReactor`
(up to 75 ms).

### Measurements (code sample below, warm app, 3 down + 3 up swipes, profile mode)

Raster thread = `GPURasterizer::Draw`, 120 Hz (8.3 ms budget).

| Device / GPU | Renderer | Raster frames | > 16.7 ms | > 33 ms | Median | Max | `saveLayer` max |
|---|---|---|---|---|---|---|---|
| S23 FE SM-S711B / Xclipse 920 | Impeller (Vulkan) | 356 | 2 | 2 | 1.8 ms | **59.8 ms** | **57.4 ms** |
| S23 FE SM-S711B / Xclipse 920 | Impeller (Vulkan), 2nd run | 354 | 2 | 1 | 1.9 ms | **35.3 ms** | **33.2 ms** |
| S23 FE SM-S711B / Xclipse 920 | Skia | 307 | 0 | 0 | 1.8 ms | 8.0 ms | – |
| S23 FE SM-S711B / Xclipse 920 | Skia, 2nd run | 308 | 0 | 0 | 1.9 ms | 13.0 ms | – |
| Galaxy M36 SM-M366B / Mali-G68 | Impeller (Vulkan) | 357 | 0 | 0 | 2.5 ms | 4.3 ms | 0.8 ms |
| Galaxy M36 SM-M366B / Mali-G68 | Impeller (Vulkan), 2nd run | 357 | 0 | 0 | 2.4 ms | 3.8 ms | 0.9 ms |

### In a production app (same phone)

A dashboard screen (gradient header, pinned tab bar, cards) in our app:

- Impeller (Vulkan): 1–4 frames of 50–90 ms per scroll gesture; in the slow
  frames `Canvas::saveLayer` averaged 24–31 ms (vs 0.02 ms normally).
- Impeller (OpenGL ES): 0–3 frames of 25–50 ms per gesture.
- Skia: 0 janky frames.

## Code sample

<details open><summary>Code sample</summary>

```dart
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: ReproPage()));

class ReproPage extends StatelessWidget {
  const ReproPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                pinned: true,
                expandedHeight: 220,
                backgroundColor: const Color(0xFF1A237E),
                flexibleSpace: const FlexibleSpaceBar(
                  title: Text('Dashboard'),
                  background: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF1A237E), Color(0xFF1A237E), Color(0xFFF5F5F5)],
                      ),
                    ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: 60,
                itemBuilder: (context, i) => Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        CircleAvatar(child: Text('${i % 100}')),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Item $i', style: Theme.of(context).textTheme.titleMedium),
                              const Text('Some secondary text for this row'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          // One translucent overlay = one saveLayer per frame.
          const Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.9,
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Translucent overlay (Opacity → saveLayer)'),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

</details>

## Performance profiling on master channel

- [ ] Not yet checked on master. Measured on stable 3.44.9 (see below).

Timeline excerpt from a slow frame (Impeller Vulkan, S23 FE):

```
raster thread  GPURasterizer::Draw          62.1 ms
               └ SurfaceFrame::Encode        61.5 ms
                 └ Canvas::saveLayer         ~30 ms (normally 0.02 ms)
other thread   ReclaimResources             40–70 ms (overlapping)
               DestroyImage                 > 5 ms, 37 times in 6 gestures
```

## Devices

| | Affected | Control |
|---|---|---|
| Model | Samsung Galaxy S23 FE, SM-S711B | Samsung Galaxy M36, SM-M366B |
| SoC / GPU | Exynos 2200 (s5e9925) / Xclipse 920 | Exynos 1380 (s5e8835) / Mali-G68 |
| Android | 16, build BP4A.251205.006.S711BXXSKGZK1 | 17 |
| GPU driver | Xclipse driver 24.1.293 (from the ANGLE GLES string) | Mali r38p1 |
| Display | 120 Hz | 120 Hz |

## Flutter doctor

```
[✓] Flutter (Channel stable, 3.44.9, on macOS 26.5.2 25F84 darwin-arm64, locale en-US)
    • Framework revision 6b182d2c75 (2026-08-05), Engine hash b9499e4c25212536ba3a4eec4f5c1905fb3214fe
    • Dart 3.12.2, DevTools 2.57.0
[✓] Android toolchain (Android SDK version 37.0.0)
    • Java version OpenJDK Runtime Environment (build 21.0.10)
[✓] Connected device
    • SM S711B (mobile) • android-arm64 • Android 16 (API 36)
    • SM M366B (mobile) • android-arm64 • Android 17 (API 37)
```
