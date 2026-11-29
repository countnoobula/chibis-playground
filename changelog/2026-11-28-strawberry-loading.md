# Strawberry loading trail

## 2026-11-28 · Plan

**Owner** Codex · **Status** user approved implementation on 2026-11-28

The destination name leads the loading card, with “On our way” during loading and “Almost there” near completion. The embroidered strawberry travels along a cloth ribbon. Pink and gold fairy dust trails just behind it, changing the pale fabric to raspberry red with gold stitching. The bright dust fades to a few glints on the completed ribbon.

- [x] Create separate reusable art for the fabric card, strawberry and matching pale and red ribbon states based on the [selected mockup](C:/Users/count/.codex/generated_images/01a222cf-7c2f-7ec3-8e3b-83b425552bca/exec-a7f58744-2b99-49e5-8b1c-cab63df4e3d0.png). Keep the destination and percentage as live text. Size the card for desktop and landscape touch.
- [x] Replace the loading card drawing in `ui/menu/atlas/atlas_cloud_transition.gd`. Use the threaded progress already supplied by `ui/menu/scripts/main_menu.gd` for the strawberry position, ribbon fill and percentage. Ease abrupt updates without moving ahead of reported progress. Emit dust behind the strawberry during movement and let it fade while progress stalls. For cached loads, finish the short sweep during the existing cloud cover and reveal. Reset visual state for new attempts and preserve the existing recovery flow.
- [x] Verify the animation at start, partial progress, stalls and completion. Launch Rooftop Gym and First Steps Valley from the normal title entry point on desktop and simulated landscape touch. Run `tests/test_menu_level_flow.gd` in both layouts and the headless gameplay suite. Check failure recovery and capture representative frames or motion on the configured Forward Mobile renderer with resolution recorded.
- [x] Record implementation paths, results and captures here. Submit the checkpoint for review before the dedicated commit and push.

**Acceptance.** The strawberry advances with loading, the ribbon switches color and stitching at its position, and sparkles stay behind the berry. The title, status and percentage are legible. Fast and slow loads reveal the destination, and a failed load returns to the Atlas.

**Dependencies.** The selected mockup, the Atlas cloud transition and threaded level loader, and the existing Atlas flow test. Godot's built-in 2D drawing and masking can render the effect with the project's Mobile renderer. No additional plugin is required.

**Next action.** The approved checkpoint closes with the dedicated strawberry loading screen commit on main.

## 2026-11-28 · Implementation and verification

- Added transparent fabric card and embroidered strawberry textures in `ui/menu/art/atlas/loading/`. Both ribbon states share a drawn curve and use the card texture for their fabric grain. The matching edges and stitch positions let the red fabric and gold thread appear at the strawberry's position.
- `ui/menu/atlas/atlas_cloud_transition.gd` advances the strawberry and percentage together, toward the latest monotonic loader report. It emits a short-lived dust wake only as the marker moves. A few glints stay on the completed ribbon while the card is visible. `ui/menu/scripts/main_menu.gd` lets the sweep reach 100% once a valid level resource is ready, before swapping scenes.
- Deterministic progress checks passed for zero, partial progress, dust direction, stalling and fading, completion, reveal reset and cached loads. Reviewed 72% captures at [1280 × 720](C:/Users/count/AppData/Local/Temp/chibi-trail-72-desktop.png) and [960 × 540](C:/Users/count/AppData/Local/Temp/chibi-trail-72-landscape.png), with Godot 4.7.2, Vulkan Forward Mobile, on Windows.
- The real title scene booted. Both desktop and simulated landscape-touch Atlas flows passed in an isolated checkout of 13cc2d3 plus this change, including First Steps Valley, Rooftop Gym and failed-load recovery. This isolated the tests from a concurrent character picker edit that interrupted the first workspace touch run before the loading screen. The menu flow still reports the previously recorded ObjectDB shutdown warning. The isolated headless gameplay suite passed 370 checks with zero failures. The shared workspace also reported 370 passing checks, with script errors from the concurrent character editor changes.

**Review.** The user approved the implemented checkpoint on 2026-11-28 and authorized its dedicated commit and push to origin/main.
