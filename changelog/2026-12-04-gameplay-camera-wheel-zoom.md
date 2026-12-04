# Gameplay camera wheel zoom · 2026-12-04

## Player intent

Scroll up during keyboard and mouse play to bring the third-person camera closer to Chibi. Scroll down to move it farther away. The distance eases toward the new setting and stops at each limit. Start with the current framing and retain the selected zoom through pause, retry, and camera mode transitions within the same level.

## Starting point and dependencies

- [ChibiInput](../features/runner/movement/chibi_input.gd) gathers mouse input and tracks menu, touch, pointer release, and covered level transitions. [ParkourController](../features/runner/movement/parkour_controller.gd) passes the local look input to the shared camera controller.
- [ChibiCameraController](../features/runner/camera/chibi_camera_controller.gd) smooths the parkour camera distance, adds Flow and fall framing, sets the enclosed water tunnel camera distance, and corrects climb-camera collision. The [runner scene](../features/runner/chibi_runner.tscn) starts with a 2.30 m parkour arm and a 2.85 m climb arm.
- Reuse the project's vendored Phantom Camera 0.12 under its [MIT license](../addons/phantom_camera/LICENSE). The current rig already supports changing the third-person arm distance and reducing it near obstacles. It runs with the installed Godot 4.7.2 and the project's Forward Mobile renderer. Retain the existing integration and its maintenance scope. Godot's built-in wheel input supports both directions and an optional scroll amount. [Godot input examples](https://docs.godotengine.org/en/4.7/tutorials/inputs/input_examples.html)

## Plan and acceptance

- [x] Review the shared runner input, authored camera distances, existing collision handling, and normal Godot entry point.
- [x] Obtain player approval for the proposed gameplay behavior and initial range.
- [x] Route vertical wheel input through the local gameplay input path and smooth a bounded distance preference in the shared camera controller. Start tuning at roughly 1.8–3.5 m of requested arm length in open space. Preserve default framing on entry and respect the bounds during Flow and falling. Apply the zoom to the parkour and climbing views with their existing collision handling. Let walls and enclosed swim tunnels take priority over the requested distance, then return to the chosen framing when clear. Use the gameplay input gates while the game is paused, a modal is open, or the pointer is released. Record the approved control under `docs/gameplay/` and link it from the game direction index.
- [x] Run the gameplay suite and the normal title and level flow with desktop and simulated landscape touch. In Windows Forward Mobile, enter Rooftop Gym and First Steps Valley through the Atlas. Repeat wheel input at both limits, reverse direction from each end, and exercise running, a nearby wall, climbing, and the swim tunnel. Check that the closest open view keeps Chibi clear of the near plane, the camera avoids solid geometry along the tested routes, the selected distance returns after an obstruction, and pause, Atlas, and touch input still behave as expected. Record the engine, renderer, driver, resolution, repeatable route, arm distances, captures, and any remaining issues.
- [x] Present the result for review and obtain checkpoint approval. Publish the scoped implementation, verification, and approval record in a dedicated commit on the current tracking branch.

## 2026-12-04 · Planning

Owner Codex. Reviewed the shared camera rig, local gameplay input, vendored camera integration, and existing verification routes. The proposed range is a starting point for rendered play testing. Awaiting approval to implement.

## 2026-12-04 · Implementation approval

The player approved an initial range of 1.8–3.5 m and requested testing in Rooftop Gym and First Steps Valley, with a longer minimum if Chibi clips.

## 2026-12-04 · Implementation and tuning

- [ChibiInput](../features/runner/movement/chibi_input.gd) sends vertical wheel input only while the local gameplay input gates allow it. [ParkourController](../features/runner/movement/parkour_controller.gd) wires that request to [ChibiCameraController](../features/runner/camera/chibi_camera_controller.gd). The camera smooths the selected distance from each view's authored framing, keeps the preference through a camera reset, and gives collisions and the 1.5 m enclosed tunnel view priority. [Gameplay camera controls](../docs/gameplay/camera.md)
- The first Windows Forward Mobile pass measured both requested endpoints at 1.8 m and 3.5 m in both levels. At 1.8 m the camera cleared the character model, and the hotbar covered Chibi's boots at the spawn view. Moved the close limit to 2.0 m and added a check for the character's projected ground position relative to the hotbar in the same view.
- Added normal startup and level-flow checks for authored framing, saturated wheel input, single-step reversal, the pause journal, camera reset, motion, and simulated touch. Added targeted checks for the climbing camera and the enclosed swim tunnel. [Menu flow](../tests/test_menu_level_flow.gd) · [Tower orbit](../tests/tower_climb_checks.gd) · [Swim tunnel](../tests/test_tower_tunnel_camera.gd)

## 2026-12-04 · Verification

- Used a clean worktree at `bdc5886` with the gameplay camera changes and regressions applied. The shared checkout included in-flight bug reporter UI edits that prevented the initial smoke run from parsing. The test source files in the clean worktree matched the workspace files byte for byte. Godot ran the rendered tests in an isolated process and saved the viewport images directly.
- Ran the normal Title → Play → Atlas → level route with Godot 4.7.2, Windows Forward Mobile, Vulkan 1.4.357, and an RTX 4070 Ti SUPER at 1280 × 720. At the settled spawn in both levels, the camera arm and lens distance from the pivot measured 2.00 m and 3.50 m at the limits. Chibi's boots remained above the hotbar in both closest views. One reverse scroll step moved away from each limit, the journal blocked wheel zoom, camera reset retained the selected zoom, and forward running stayed within the zoom-out cap. [Rooftop close](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/final-desktop-captures/reference-rooftop_gym-gameplay-zoom-near.png) · [Rooftop wide](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/final-desktop-captures/reference-rooftop_gym-gameplay-zoom-far.png) · [Valley close](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/final-desktop-captures/reference-first_steps_valley-gameplay-zoom-near.png) · [Valley wide](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/final-desktop-captures/reference-first_steps_valley-gameplay-zoom-far.png)
- The 844 × 390 simulated landscape touch flow and both headless menu flows passed. Touch kept its normal gameplay camera distance. The targeted rooftop tower test reached both zoom limits while mounted and reported zero lens overlaps with masonry during the wide orbit. The targeted rooftop swim test passed all 31 checks headless and in Forward Mobile at 1280 × 720, including holding the safe tunnel framing during zoom input and restoring 3.50 m on dry ground.
- The gameplay suite passed 420 checks. The headless menu and tower runs reported the cleanup diagnostics previously observed on their exit paths. [Gameplay log](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/final-gameplay.log) · [Desktop flow log](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/verified-desktop.log) · [Earlier menu diagnostics](2026-11-28-fading-footprints.md) · [Earlier tower diagnostics](2026-11-26-verification.md)

The first implementation passed verification and was launched for player review.

## 2026-12-04 · Player review adjustment

The player tried the 2.0–3.5 m range and asked for a little more zoom at both ends. Start the revision at 1.9–3.7 m with a small downward camera pivot adjustment as the parkour camera zooms in, so the closest view keeps Chibi's boots above the hotbar. Repeat the desktop and simulated touch routes, the tower orbit and tunnel checks, and the gameplay suite. Present the revised result for review before commit and push.

- [ChibiCameraController](../features/runner/camera/chibi_camera_controller.gd) now uses 1.9–3.7 m and lowers the parkour follow point by up to 0.07 m as the player zooms in. The close framing follows the same smoothing and reset path as the usual camera offsets. The authored entry view, climb follow point, and enclosed tunnel override continue to apply.
- Repeated the normal Windows Forward Mobile startup route at 1280 × 720 on Godot 4.7.2, Vulkan 1.4.357, and the RTX 4070 Ti SUPER. At both level spawns, the measured camera distances reached 1.90 m and 3.70 m. The closest views kept Chibi's boots above the hotbar. The 844 × 390 simulated touch flow and all 31 rendered swim-tunnel checks passed, including return to the selected 3.70 m after leaving the tunnel. [Rooftop close](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/revised-desktop-captures/reference-rooftop_gym-gameplay-zoom-near.png) · [Rooftop wide](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/revised-desktop-captures/reference-rooftop_gym-gameplay-zoom-far.png) · [Valley close](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/revised-desktop-captures/reference-first_steps_valley-gameplay-zoom-near.png) · [Valley wide](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/revised-desktop-captures/reference-first_steps_valley-gameplay-zoom-far.png)
- Launched the revised project at its title screen for the player's follow-up review.
- All 420 headless gameplay checks passed with an isolated colony save and LAN port. The headless tower suite reached both revised zoom limits and measured zero lens overlaps during the 3.70 m orbit around the masonry. [Gameplay log](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/revised-gameplay-isolated.log) · [Tower log](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/revised-climb.log)

## 2026-12-04 · Player approval

The player approved the revised 1.9–3.7 m range and authorized a dedicated commit and push to `origin/main` after verification. Repeated the 1280 × 720 Windows Forward Mobile desktop flow in a clean publication worktree based on `a70ea30`, which includes the latest First Steps grove changes. Both Atlas destinations launched and reached 1.90 m and 3.70 m. The publication commit is `Add bounded gameplay camera wheel zoom` on `origin/main`. [Publication verification log](/C:/Users/count/AppData/Local/Temp/chibi-gameplay-zoom-c1d020d2/publish-desktop.log)
