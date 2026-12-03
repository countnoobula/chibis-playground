# Galaxy Z Fold5 Android verification and benchmark · 2026-12-01

**Closure · 2026-12-04.** The user accepted this historical Fold5 baseline.

## Player experience

On the unfolded inner display, the player can launch Chibi, choose either playable Atlas destination, move and look with the touch HUD, use gameplay actions, and pause and resume. The benchmark establishes a repeatable baseline for startup and gameplay on this device.

## Checkpoint plan

1. Confirm the device and tools. ADB recognizes the authorized Samsung `SM-F946B` on Android 17. The inner display reports 1812 × 2176 in portrait and 60 Hz before launch. Godot 4.7.2, matching export templates, and Android SDK tools are present. Record the display mode and game surface dimensions again during play.
2. Run `tests/run_tests.gd` and both desktop and `--mobile-menu` variants of `tests/test_menu_level_flow.gd` on the host. Export and check the signature of the arm64 debug APK from the checked-in [Android preset](../export_presets.cfg). Record the Git revision, build hash, Godot version, and test results. The preset excludes repository test scripts, so the APK uses the playable entry point for device checks.
3. Install the APK and start from [Title](../ui/menu/main_menu.tscn). Check Atlas Back and reentry, both destination launches, HUD fit around system insets, touch steering and camera, jump, and pause and resume. Check simultaneous touch and focus recovery where device input permits. Use captures and time-bounded app logs for evidence. Record any interaction that needs a physical gesture or remains unverified.
4. Use repeatable fixed gameplay views in First Steps Valley and Rooftop Gym. Run each twice after warmup at the existing device and game settings and measure cold process start separately. Record presented frame rate, median and tail frame intervals, long frames, memory, and thermal state. Report CPU or GPU timing where the device exposes it. Preserve collection windows, camera positions, actual refresh rate, and rendering conditions with the results. Follow the [desktop and mobile verification reference](../docs/references/desktop-mobile-verification.md) and use Android SDK tools plus device tracing. No Godot extension is needed for the benchmark.
5. Run the host checks and export on a Luna Max subagent separate from the Luna Max device owner. Only the device owner drives the Fold5 after receiving the verified APK. Review their reports and the evidence before requesting checkpoint approval. Stage only this benchmark record and its tracker entry when closing the checkpoint.

## Acceptance and evidence

- The signed APK installs and both playable destinations load through Title and Atlas on the unfolded Fold5.
- Core touch actions and pause and resume work, the game renders legibly within the inner display, and any crash, runtime error, or incomplete interaction is documented.
- Host regression logs and device captures identify the build, renderer, viewport or surface size, and test conditions. Device metrics identify their sample counts and limitations. This is the first Fold5 baseline, so no pass threshold is assumed for frame rate.

## Review state

Baseline at planning was `34338c5`. A separate procedural tree proposal was already in progress. The user approved the plan on 2026-12-01. Luna Max agents completed the host regressions, Android export, and Fold5 benchmark. The verification record is awaiting user review. First Steps Valley still has a render defect. No source changes were made for the benchmark.

## Host verification · 2026-12-01

- Tested revision `34338c5c3e31fe96c7671dabb5b207be20fa4a8a` with Godot `4.7.2.stable.official.ed1daf0bf`. The headless gameplay suite passed 397 checks with zero failures. Desktop and simulated-touch menu flows both passed Title, Atlas, both destination launches, pause and resume, return to Title, and replay. The logs show wading IK warnings, menu focus and scarf preview errors, and ObjectDB cleanup warnings. [Gameplay log](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/host/gameplay-suite.log>)
- Exported the checked-in Android debug preset as `com.strawberryhollow.chibi`, arm64-v8a. The APK is 298,705,450 bytes and passed v2 and v3 signature verification with the Godot debug signer. SHA-256 is `49A9DD97E8B1D46A29BD1B691EE6CCE945E684453F498FC52E2024B29C9E690D`. All four Valley terrain region files and the ARM64 Terrain3D library match their workspace copies byte for byte. [Export log](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/host/android-export.log>) · [APK content audit](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/host/terrain-apk-content-audit.txt>)

## Device benchmark · 2026-12-01

The Samsung Galaxy Z Fold5 (SM-F946B) ran Android 17 on its unfolded 2176 × 1812 landscape surface at 60 Hz. The game reported Godot Forward Mobile, Vulkan 1.3.128, and an Adreno 740 GPU. Tests ran at the device and game defaults while the phone was connected by USB. Android reported 432 ms from cold process launch to activity display. The first post-install activity display was 701 ms. These timestamps describe Android activity display. [Cold-start timing](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/cold-start.txt>) · [Activity log](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/cold-start-activity-log.txt>)

Each warmed sample held the default entry camera stationary without touch for about 20 seconds. Before and after SurfaceFlinger TimeStats dumps isolated newly presented frames on the single advancing Chibi BLAST SurfaceView layer. FPS is the frame count divided by window duration. The reported percentiles and maxima are Android's histogram bins. The diagnostic Perfetto trace contained display frames and no Chibi surface frames, so CPU and GPU frame times are unavailable. [Frame timing data](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/analysis/frame-pacing.json>) · [Analysis script](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/analysis/read-fold5-surface-stats.ps1>) · [Perfetto FrameTimeline reference](https://perfetto.dev/docs/data-sources/frametimeline)

| Scene | Run | Window (s) | Frames | FPS | P50 (ms) | P95 (ms) | P99 (ms) | 50 ms or longer | Largest bin (ms) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| First Steps Valley, degraded rendering | 1 | 20.009 | 826 | 41.28 | 16 | 33 | 33 | 0 | 33 |
| First Steps Valley, degraded rendering | 2 | 20.010 | 809 | 40.43 | 16 | 33 | 33 | 0 | 33 |
| Rooftop Gym | 1 | 20.008 | 1,077 | 53.83 | 16 | 16 | 33 | 7 | 400 |
| Rooftop Gym | 2 | 20.012 | 1,096 | 54.77 | 16 | 16 | 33 | 7 | 400 |

Rooftop had seven intervals at 350–400 ms in the first window. The second window had six at 300–400 ms and one in the 50 ms bin. Post-window app memory was 1,925,781–1,929,082 kB PSS in Valley and 1,891,292–1,894,156 kB PSS in Rooftop. The device reported thermal status 0 before play and 2 by the timed gameplay windows, with skin temperature 42.4–43.1 °C. The levels were sampled in the same session, Valley first. [Valley thermal snapshot](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/valley-sf-run2-after-thermal-full.txt>) · [Rooftop thermal snapshot](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/rooftop-run2-after-thermal.txt>)

First Steps Valley's main terrain remained visually absent at spawn and after warmup while props, vegetation, and the creek were visible. On the initial run, the Adreno driver logged four shader-link failures followed by Godot Vulkan pipeline errors (VkResult -13). Rooftop's course geometry and HUD were visible, and its load added two pipeline errors to the second process log. The exact shader or driver interaction remains unisolated. The Valley results apply to this degraded render. [Valley capture](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/06-first-steps-stabilized.png>) · [Valley app log](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/first-steps-app-log.txt>) · [Rooftop capture](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/24-rooftop-initial.png>) · [Rooftop app log](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/rooftop-app-log.txt>)

## Device gameplay verification · 2026-12-01

- Installed and launched the signed APK on the Fold5 through the normal Android activity and Title screen. Verified Title → Atlas, Atlas Back → Title and reentry, both postcard launches, and return to Title from the pause Options page. The Title and Atlas used a centered 16:9 area with roughly 294 px of letterbox above and below. Gameplay and the touch HUD filled the 2176 × 1812 surface. [Title](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/01-title.png>) · [Atlas Back return](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/22-atlas-back-verified-title.png>)
- Single-pointer ADB touch swipes moved Chibi and rotated the camera. A jump tap in Rooftop lifted Chibi and returned to the ground. First Steps paused and resumed, and the journal accepted Resume after backgrounding and relaunching the activity. No crash was observed during these checks. [Valley camera look](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/07-first-steps-camera-look.png>) · [Valley pause after refocus](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/13-first-steps-focus-restored-pause.png>) · [Rooftop jump](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/26-rooftop-jump-120ms.png>)

- Chibi stayed installed and was left open at the Rooftop Gym spawn. The user confirmed on 2026-12-01 that Chibi moved and jumped together when they used two fingers on the unfolded display. [Final Fold5 view](<C:/Users/count/Documents/chibi-fold5-benchmark-evidence-20261201/device/33-rooftop-spawn-final.png>)

## 2026-12-04 · User-accepted closure

The accepted measurements apply to the 2026-12-01 build on the Fold5 inner display at 2176 × 1812. The user waived the remaining cover-display and orientation checks, sustained comparisons, and the fixed-build first-jump test for this review.
