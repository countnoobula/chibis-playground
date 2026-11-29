# Scene, script, and asset migration · 3 of 4

**Owner** Codex · **Status** Implemented, verified, and user-approved

## Intent

Keep valley-specific course sections, terrain, and weather-independent scenery with First Steps. Make the shared water entry scene easy to place in any level and test independently.

## Tasks

- [x] Keep `levels/first_steps/first_steps_valley.tscn` as the level entry. Put Canopy Gap, Dry Crossing, Root Ledges, Valley Finish, and Wind Overlook scenes in `course/` and their support scripts in `course/scripts/`. Group the breeze scene, creek vegetation, and boulder moss response under `environment/`, with their scripts in `environment/scripts/`. Put the two loose environment shaders in `shaders/` and the valley controller in `scripts/`. Keep the existing terrain data and materials under `terrain/` and the private balance-log art under `art/`.
- [x] Keep `features/water/water_body_3d.tscn` at the root. Move the water body, profile, and surface mesh builder scripts into `scripts/` and the default profile resource into `profiles/`. Preserve the existing `river/`, `shaders/`, and `examples/` subtrees and cross-level ownership. Update the valley scene, rocky basin example, rooftop pool and drop-well callers, the river placement tooling, and all affected tests and includes.
- [x] Clean-import the moved resources, then run the gameplay suite, First Steps full journey, river and creek, Meadow paint, and Scene Builder placement checks. Instantiate the standalone rocky basin. Launch First Steps from the Atlas, inspect the route and pickup progress, and compare matched river and meadow views. Reopen a terrain paint and undo test and verify the same resources in a fresh export.

## Acceptance and evidence

The valley route, water collision and current, and editor meadow preview match the baseline. Both levels and the standalone basin resolve the shared water feature. Record scene and generator paths, Godot version, backend, resolutions, before and after views, export results, and review decision.

2026-11-29. Drafted. Depends on the approved and published [runner and rooftop checkpoint](2026-11-29-structure-02-runner-and-rooftop.md).

2026-11-29. The user approved checkpoint 2 and requested checkpoint 3 with Luna Max delegation. Verified checkpoint 2 on `origin/main` at `b07c255`. Checkpoint 3 stops for review after Godot verification.

## Implementation and verification · 2026-11-29

- Three Luna Max agents moved 39 files, including 16 UID companions. The valley owns its course scenes, environment, controller, and local shaders. Shared water keeps its body scene at the feature root with scripts and the default profile in their own folders. Updated references in 15 runtime files and eight documentation files. The moved resources match the published baseline after path substitution, and the runtime scan found no stale paths. The valley, shared water, and standalone basin entry scene paths remain stable. The parkour generator continues to reference the shared water entry scene.
- Clean imports passed on baseline and candidate in Godot 4.7.2 on Apple M1 macOS. The candidate gameplay suite passed 387 checks, including creek wading, swimming, diving, resurfacing, and bank exit. The river test passed 17 checks. The standalone Wind Overlook test passed 54 checks on both builds.
- The continuous Title → First Steps → Wind Overlook finish → Atlas → Rooftop Gym journey passed 70 checks on both builds in Forward Mobile on Metal at 1280 × 720 with a 60 FPS cap. Initial headless runs stopped at the candidate Atlas launch deadline and the baseline trampoline approach. The rendered reruns completed. The menu flow also passed on the candidate at 1280 × 720 desktop and 844 × 390 simulated touch, including pause, Resume, quit, and replay.
- Matched 800 × 450 captures at fixed 60 FPS show the same river and meadow layout. The mean absolute RGB difference in each channel was below 0.6 on the 0–255 scale. The playable checks loaded still water in Rocky Basin, flowing water in the creek, and the First Steps journal with its existing 0/0 pickup progress and decorative trail strawberry. Paired images and test logs are in the local `chibi-valley-water.K9AjvzVfP1` test directory.
- Scene Builder terrain placement passed 18 checks and its collection test passed 227. The Terrain3D meadow checks passed erase, repaint, undo, redo, and reopening with the same 466 grass instances and nine flowers saved. A fresh 257 MiB Windows Desktop preset PCK passed the basin, creek, meadow, and journal smoke checks and the meadow brush round trip from an otherwise empty macOS test directory with the Terrain3D framework. The existing Callable serialization warning occurred during export, and the meadow test emitted the same shutdown allocator diagnostic on baseline, candidate, and pack runs. Native Windows and Android export checks belong to checkpoint 4.

**Review.** On 2026-11-29 the user approved checkpoint 3 and requested publication to `origin/main`. The dedicated commit is titled `Organize First Steps Valley and shared water`.
