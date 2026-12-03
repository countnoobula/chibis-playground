# Startup splash loader · 2026-12-01

**Closure · 2026-12-04.** The user accepted the existing startup and export checks.

## Player intent

On a fresh launch, the player sees a short Strawberry Hollow splash that leads directly into a responsive Title screen. When startup takes longer, the loader shows that work is continuing. Returning from a level goes straight to Title.

## Starting points

- [Project settings](../project.godot#L11) launch the full [Title scene](../ui/menu/main_menu.tscn) directly. The Title scene references the full background and its UI. The Android export uses the signed arm64 template. [Export presets](../export_presets.cfg)
- Use existing Strawberry Hollow art and palette, starting with the lightweight [strawberry mark](../ui/menu/art/shared/title_berry.png). Godot's built-in boot and export settings cover the first startup surface. The [Atlas loader](../ui/menu/scripts/main_menu.gd#L183) already uses threaded resource loading and owns the level transition. [Godot Android splash settings](https://docs.godotengine.org/en/4.7/classes/class_editorexportplatformandroid.html#class-editorexportplatformandroid-property-splash-screen-disable-godot-boot-splash) · [Godot background loading](https://docs.godotengine.org/en/4.7/tutorials/io/background_loading.html)
- [The pause journal](../ui/hud/touch_controls.gd#L326) and [menu flow test](../tests/test_menu_level_flow.gd#L26) currently use the configured main scene as Title. A startup-only entry needs an explicit return-to-Title route and a main-flow test that waits for Title to become ready.

## Planned change

1. Measure the current launch to the first app frame and to the point where Title accepts Play. Treat those as separate timings. On Android, carry the app's system splash into the Godot loader as one visual sequence. Match the app icon and splash background using the existing export setup where supported. On Windows, use the built-in Godot boot splash. [Android startup metrics](https://developer.android.com/topic/performance/issues/launch-time)
2. Use a lightweight startup scene that can draw with a small mark and the existing palette. Load the existing Title scene through `ResourceLoader` in the background. Show an activity cue while resources are pending and advance as soon as Title can accept input. Provide a retry path for a failed load. Keep the startup scene's asset references small so the scene can draw early.
3. Give return-to-Title callers a stable Title destination. Use the Atlas clouds for work that needs the destination scene and camera, including the planned jump-dust warmup and the proposed first-giggle render warmup below. Both levels load the shared face assets through the runner.

## Rooftop load boundary · 2026-12-01

The approved shared face fix reached `origin/main` as `f577f20`. Six saved S11 Ultra captures each have a 354–435 ms presentation gap 3.51–3.54 seconds after the Atlas clouds finished revealing Rooftop. Each one began 13–20 ms after the first gentle neutral → giggle face request was logged. The baked face request itself took 1.149 ms in the 383.325 ms capture. Its next Chibi app-buffer stage began 363.868 ms into the presentation gap. The trace has SurfaceFlinger events and app logs, with no CPU scheduling data or compilation events that identify the precise Android render wait. [Face checkpoint verification](2026-12-01-tab-s11-ultra-rooftop-running-hitches.md) · [S11 Ultra timing query](/C:/Users/count/Documents/chibi-tab-s11-ultra-evidence-20261201/pre-route-hitch/settle-timing.sql) · [383 ms capture analysis](/C:/Users/count/Documents/chibi-tab-s11-ultra-evidence-20261201/pre-route-hitch/android-finalized-post-fix.txt)

Windows tests used actual Vulkan Forward Mobile rendering on the RTX 4070 Ti SUPER at 1920 × 1200, 59.95 Hz, High graphics, 2× MSAA, and a fresh Godot user directory and cache for each process. They followed the same Title → Atlas → Rooftop entry in simulated touch layout. Windows frame timings use Godot post-draw intervals. The standard and face-only first giggle frames added two surface compilations and one on-demand draw compilation. Suppressing only the eye-material fade kept the baked giggle mesh transition and audio but prevented those compilations and the cue hitch. This isolates the first use of the giggle's transparent eye materials on Windows. The timing makes it the leading explanation for the S11 Ultra gap. [Godot pipeline counters](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html) · [Normal Windows run](/C:/Users/count/Documents/chibi-tab-s11-ultra-evidence-20261201/pre-route-hitch/fresh-normal.txt) · [Eye fade isolation](/C:/Users/count/Documents/chibi-tab-s11-ultra-evidence-20261201/pre-route-hitch/fresh-no-eye-fade.txt)

| Windows diagnostic | Interval at the first giggle |
| --- | ---: |
| Normal, face and sound | 75.90–77.65 ms |
| Face with giggle sound suppressed | 71.79 ms |
| Sound with the giggle face held | 15.68 ms |
| Baked giggle face and audio with eye fade suppressed | 16.25–17.71 ms |
| Normal giggle after a render under the Atlas clouds | 16.29–16.98 ms |

The startup splash finishes at interactive Title. The Atlas cloud cover can hide the work by drawing the active eye-fade blend once in Rooftop's actual gameplay viewport, with the saved graphics options applied, then restoring the face before uncovering the scene. The Windows diagnostic held the existing cover for two rendered frames and logged 122–126 ms in the timed preparation block. The first visible giggle kept its face and sound and caused no new pipeline compilations. For a production implementation, keep the preparation bounded and validate Atlas Play-to-control time and the first visible giggle on the S11 Ultra with a signed build and a matched fresh-launch control. Require no 50 ms gap at the first giggle and confirm the expression and audio still play. [Atlas reveal owner](../ui/menu/scripts/main_menu.gd#L12) · [Covered Windows trial](/C:/Users/count/Documents/chibi-tab-s11-ultra-evidence-20261201/pre-route-hitch/fresh-covered-face.txt) · [Repeat](/C:/Users/count/Documents/chibi-tab-s11-ultra-evidence-20261201/pre-route-hitch/fresh-covered-face-repeat.txt)

## Verification and acceptance

- Compare launch-to-first-frame and launch-to-interactive-Title on matched runs of the signed Android build on the S11 Ultra and on Windows. Record cold process launch and ordinary resume separately. Capture the Android system splash, loader, and first interactive Title in a separate visual pass. Review continuity, brand artwork, aspect ratio and splash duration.
- Run the existing desktop and simulated-touch menu flow from the configured entry. Check Play focus and touch, Atlas Back, both level launches, pause and resume, return to Title and replay. Exercise slow Title loading and a simulated resource-load failure. The startup splash should appear on app boot and hand over promptly once Title is ready. A normal resume or return from gameplay should reach the existing screen directly.
- Record APK or export identity, renderer, screen size, actual timings, any startup gaps, screenshots, regressions, and user review.

## Review state

The user asked for a splash loader plan and approved the face mesh fix. The startup scope is app launch through interactive Title. The user approved the [Rooftop Atlas warmup](2026-12-01-rooftop-giggle-eye-fade-warmup.md) as a separate desktop checkpoint. Startup loader implementation awaits review.

## 2026-12-04 · User-accepted closure

The startup loader shipped in `564858c`. First Light at the Creek shipped in `a2287ee`. The Fold5 benchmark measured the Android activity launch. The user waived the additional native Fold5 timing and visual check through interactive Title. [Integrated startup record](2026-12-02-tired-traveller-05-startup-performance-exports.md) · [First Light at the Creek](2026-12-03-first-light-startup-screen.md)
