# Hold Shift to sprint · 2026-12-04

**Owner** Codex chat · **Status** Implemented, verified, and user-approved.

## Player experience

Hold Shift and a movement key on the ground to reach Chibi’s normal top running speed on the next physics tick. Shift works when starting from rest and when already running. Releasing Shift returns control to the normal Flow-based speed and braking. Shift by itself produces no movement. A jump can carry the speed earned on the ground, and Shift pressed in the air cannot add a sprint boost. Wading, wind, and collisions still affect movement. Touch and gamepad retain the existing Flow-based controls.

## Baseline and starting files

- The [runner configuration](../features/runner/movement/parkour_config.gd) sets the base run speed to 4.80 m/s and the full-Flow speed to 7.80 m/s. The [movement controller](../features/runner/movement/parkour_controller.gd) interpolates between them continuously and builds Flow from actual movement. [Gait animation](../features/runner/animation/chibi_anim_controller.gd) blends Run and Sprint from resolved speed.
- [Project input actions](../project.godot) and [ChibiInput](../features/runner/movement/chibi_input.gd) own input. Numeric Shift shortcuts start developer sections. The shared [Expressions picker](../ui/emoji_picker.gd) also accepts Shift+F during placement. [Desktop and mobile verification](../docs/references/desktop-mobile-verification.md) covers the input paths.
- [First Steps Valley](../levels/first_steps/first_steps_valley.tscn) and [Rooftop Gym](../levels/rooftop_gym/rooftop_parkour_gym.tscn) use the [shared runner](../features/runner/chibi_runner.tscn). Godot 4.7 Mobile’s existing input and movement code supports the change without an additional plugin or scene edit.

## Work and acceptance

- [x] Approve grounded hold-to-sprint and normal Flow-based braking on release.
- [x] Add a held sprint action for either Shift key and read it through the runner’s existing input guards. Apply an immediate grounded speed increase with movement input, using the configured cap and existing steering, wind, and collision handling. Keep Flow based on actual movement. Confirm that sprint respects overlays and preserves Shift+number and Shift+F.
- [x] Add a targeted movement regression for real Shift key events, first-tick speed from rest and mid-run, release, no-input and airborne guards, and the external speed cap. Run `tests/run_tests.gd` and the desktop and simulated landscape-touch menu flows. Use Title → Atlas in the normal Windows Forward Mobile build to exercise Rooftop Gym and First Steps Valley. Record the Godot version, graphics driver, viewport, route, speed samples, and any remaining issue.
- [x] Document the approved control in gameplay docs.
- [x] Record the user’s play review and publish the approved checkpoint in a dedicated commit on `origin/main`.

**Player-visible check.** At low Flow on flat, dry ground, Chibi reaches 7.80 m/s on the first grounded tick with Shift and full movement input. Releasing Shift while moving lets her settle toward the speed her current Flow supports.

## 2026-12-04 · Plan review

Confirmed the two configured speed endpoints and the continuous ramp in the shared runner. The player approved the desktop control, grounded sprint from rest or mid-run, and Flow-based braking on release.

## 2026-12-04 · Implementation and test evidence

- The sprint action accepts either physical Shift key. A grounded boost applies from rest or when Chibi is already moving in the requested direction. Sharp turns keep normal traction, and Flow still builds from actual motion. [Project input](../project.godot) · [Runner input](../features/runner/movement/chibi_input.gd) · [Movement controller](../features/runner/movement/parkour_controller.gd) · [Gameplay controls](../docs/gameplay/running.md)
- Windows Godot 4.7.2, Forward Mobile/Vulkan 1.4.357, RTX 4070 Ti SUPER, 1280 × 720, and 60 Hz physics. Launched both levels through Title and Roaming Atlas. At low Flow, Shift alone gave 0.000 m/s. Shift plus forward gave 7.800 m/s on the first grounded tick in both levels from rest and during a run. Releasing Shift dropped speed to 7.400 m/s on the first tick and 5.094 m/s after ten more ticks. Shift+F opened Expressions during an active Valley placement preview. The sprint boost stayed blocked while Expressions was open and on closing it with Shift still held. [Run log](C:/Users/count/AppData/Local/Temp/chibi-shift-sprint-qa/rendered-sprint-overlay-final.log) · [First Steps capture](C:/Users/count/AppData/Local/Temp/chibi-shift-sprint-qa/first_steps-sprinting.png) · [Rooftop capture](C:/Users/count/AppData/Local/Temp/chibi-shift-sprint-qa/rooftop_gym-sprinting.png)
- All eight focused sprint checks passed with real key events, including both key orders, no airborne boost, braking on release, and the live Rooftop shelf slowdown at 3.864 m/s. Holding both Shift keys kept sprint active when either was released. All 23 First Steps developer-start checks passed, including Shift+1 through Shift+4 and their separation from hotbar selection. [Gameplay regression](../tests/run_tests.gd) · [Developer starts](../tests/test_first_steps_station_starts.gd)
- The desktop and simulated landscape-touch menu flows passed in the shared checkout and in a sprint-only checkout. The separate First Steps wind route passed all 54 checks, including the launch, glide and landing, replay, and return to the Atlas. [Menu regression](../tests/test_menu_level_flow.gd) · [Wind regression](../tests/test_first_steps_wind.gd)
- The final full gameplay suite passed all 420 checks. The rendered route and menu tests still emit the ObjectDB exit warning also seen in the baseline. [Full gameplay log](C:/Users/count/AppData/Local/Temp/chibi-shift-sprint-qa/gameplay-sprint-final-with-overlay.log)

## 2026-12-04 · Player approval

The player accepted the verified behavior and authorized committing and pushing it. The dedicated `Add hold Shift to sprint` commit on `origin/main` contains the approved change and this record.
