# Atlas loading track smoothing

## 2026-11-28 · Plan

**Owner** Codex · **Status** user-approved and verified · **Checkpoint** 1 of 1 · **Approved** 1 of 1

The pale track and raspberry fill should read as a smooth, stitched cloth ribbon while the strawberry travels across it. The user identified the jaggedness along the track. The existing 960 × 540 capture shows stair-stepping along its curved edges. Both ribbon states use filled polygons without edge antialiasing. The stitches already use antialiased drawing primitives.

- [x] Read the existing transition and art, and inspect the previous [960 × 540 baseline](C:/Users/count/AppData/Local/Temp/chibi-trail-72-landscape.png) at 72% progress.
- [x] Render the pale track and raspberry fill with antialiased edges, including the rounded ends and moving fill tip. Keep the cloth texture, shared curve, stitch positions, and strawberry alignment. Use built-in Godot 2D rendering scoped to the ribbon, with a canvas shader that blends coverage at the edges as the track scales. Keep the current progress timing and loading flow.
- [x] Capture matched frames on the configured Mobile renderer at 1280 × 720 and 960 × 540. Check the empty, partially filled, and full track and watch the moving tip during a launch. Enter First Steps Valley and Rooftop Gym through the title and Atlas, run `tests/test_menu_level_flow.gd` on desktop and with `--mobile-menu`, and run `tests/run_tests.gd` headless. Record renderer, resolutions, captures, results and remaining issues here.

**Starting files.** `ui/menu/atlas/atlas_cloud_transition.gd` owns the drawing, `ui/menu/art/atlas/loading/fabric_card.png` supplies the fabric grain, and `ui/menu/scripts/main_menu.gd` drives progress. The project already uses a canvas shader in this transition and requires no additional plugin for ribbon antialiasing.

**Acceptance.** At both sizes, the pale and red ribbon edges and rounded caps appear smooth, the moving tip stays aligned with the strawberry, and the existing gold stitching remains clear. The Atlas launch flow reaches both levels.

**Review.** The user approved implementation and then approved the verified result on 2026-11-28. The user authorized the dedicated commit and push to `origin/main`.

## 2026-11-28 · Implementation

- `ui/menu/atlas/atlas_loading_ribbon.gdshader` blends coverage at the edges of the pale cloth and moving raspberry fill. `ui/menu/atlas/atlas_cloud_transition.gd` shares the curve height with the shader and continues to draw stitching, dust, and the strawberry over the ribbon.

## 2026-11-28 · Verification

- Godot 4.7.2, Vulkan Forward Mobile on Windows. Compared 72% captures at 1280 × 720 ([before](C:/Users/count/AppData/Local/Temp/chibi-trail-72-desktop.png), [after](C:/Users/count/AppData/Local/Temp/chibi-ribbon-desktop-72.png)) and 960 × 540 ([before](C:/Users/count/AppData/Local/Temp/chibi-trail-72-landscape.png), [after](C:/Users/count/AppData/Local/Temp/chibi-ribbon-landscape-72.png)). The curve and caps now have smooth edges at both sizes.
- Checked empty and full tracks, advancing frames, stalls, reveal reset and cached progress. The moving fill stayed under the strawberry during playable launches of [First Steps Valley](C:/Users/count/AppData/Local/Temp/chibi-ribbon-launch-first_steps_valley.png) and [Rooftop Gym](C:/Users/count/AppData/Local/Temp/chibi-ribbon-launch-rooftop_gym.png).
- The configured title scene booted. The menu flow passed on desktop and simulated landscape touch, including both level launches, retry, pause and resume. The existing focus warning and ObjectDB shutdown warnings still appeared.
- The shared-workspace headless gameplay suite exited successfully with 370 passing assertions and zero failures. It logged compile errors in the concurrently edited First Steps footstep and terrain shader code, including type inference for `sole` and an unresolved `FOOTPRINT_MOSS` identifier. The ribbon compiled and rendered in the Forward Mobile captures and launch tests.
