# First Steps Valley · Creek-bank plant and moss response

**Owner** Codex · **Checkpoint** 1 of 1 · **Status** approved and carried into the main valley · **Approved checkpoints** 1 of 1

## Player intent

Bellflower stems and a leafy plant sway in the valley breeze and bend aside as Chibi brushes them. A moss cushion depresses around their feet, leans with their travel and makes a small springy wobble on release. The roots and moss rim stay on the ground. The terrain supports Chibi during the entire traversal.

## Starting files and dependencies

- Use a current First Steps Valley snapshot with its existing Terrain3D, woodland materials and ambient breeze. Place three test props in a short dry stretch of the west bank and load them through the normal title and atlas.
- Reuse [the woodland foliage material](../assets/environment/woodland/foliage.gdshader) and [First Steps wind setup](../levels/first_steps/environment/scripts/ambient_breeze.gd). Reuse the runner's grounded and visible sole contacts used by the [boulder moss implementation](../levels/first_steps/environment/scripts/boulder_moss_response.gd). Use the existing bellflower, shrub and Trail Cushion assets.
- Verify in Godot 4.7.2 Forward Mobile/Vulkan. The prototype uses the existing assets and Godot shaders.

## Checkpoint tasks

- [x] Fit the three props to terrain along a repeatable dry route and frame them from the side.
- [x] Combine the plants' local contact bend with their wind motion. Use planted or low visible sole contacts for moss pressure and runner velocity for lean. Tune spring recovery with an anchored ramp for plants and an anchored rim for moss.
- [x] Run a matched out-and-back with contact response off and on, with wind active in both versions. Include a short stop on the moss, clearance and reversal. Verify foot pressure, lean, recovery, breeze retention and normal ground travel. Run the gameplay regression suite.
- [x] Measure three 30-second runs per setting on desktop Forward Mobile at 844 × 390. Hold the camera, movement, props and graphics settings fixed. Report median and 95th-percentile frame times, ranges and difference. Save the matched clip, timings and notes for checkpoint review.

## 2026-11-29 · Approval

The user approved the creek-bank prototype and requested a clip and Mobile frame times. This checkpoint covers the three named prototype props. Present it for review before expanding placement coverage.

## 2026-11-29 · Implementation

- Created the isolated `chibi-creek-vegetation-test-20261129` project from the working valley at `aca509f1499931078274b9209364f5664bbc6f13`, including the relevant local scene and asset changes. Clean Godot import completed. Used a new bellflower at X −19.55, Z −8.30, the existing CreekShrubWest at X −22, Z −8, and a Trail Cushion at X −20.72, Z −8.03. The cushion face follows the local terrain normal.
- The [prototype controller](../../chibi-creek-vegetation-test-20261129/levels/first_steps/creek_vegetation_prototype.gd) uses a damped spring to send an instance-local bend to the two plants. The [foliage shader](../../chibi-creek-vegetation-test-20261129/assets/environment/woodland/foliage.gdshader) uses the same root anchoring for the existing wind and the contact displacement. The [cushion shader](../../chibi-creek-vegetation-test-20261129/levels/first_steps/creek_cushion_response.gdshader) uses grounded sole pressures, movement-driven lean, a damped crown deflection and a fixed rim. Ground travel continues to use the Terrain3D collider.
- The [verification driver](../../chibi-creek-vegetation-test-20261129/tests/run_creek_vegetation_prototype.gd) entered through title and atlas, set a repeatable creek approach position, and used virtual-stick travel with short pauses on the cushion and at each end. The initial capture confirmed nonzero flower and shrub bend, full foot contact, lateral lean, and one rebound past the moss's rest shape after release. Wind stayed active during both captures.

## 2026-11-29 · Verification

- The paired captures contain 173 frames at 15 FPS with identical runner coordinates frame by frame. Chibi stayed in dry locomotion. The bellflower bent away and recovered, the shrub bent as Chibi passed it, and the Trail Cushion deformed on approach, softened around the feet during the stop, then rebounded after clearance. The control recorded zero contact offsets with wind active. [Side-by-side clip](../../chibi-creek-vegetation-evidence/creek-bank-response.mp4) · [Moss contact still](../../chibi-creek-vegetation-evidence/creek-bank-response.png)
- All six timed runs reached 20 waypoints in dry locomotion and released the prototype when the valley closed. Godot 4.7.2 Forward Mobile on Windows 11 used Vulkan 1.4.357 and an RTX 4070 Ti SUPER at 844 × 390, 100% render scale, with VSync and FPS cap off. The modes ran in pairs off/on, on/off, off/on. Each run collected 30 seconds after seven seconds of warmup. No physical phone was connected.

| Mode | Median frame time | P95 frame time | Range of run medians | Range of run P95s |
| --- | ---: | ---: | ---: | ---: |
| Wind only | 0.709 ms | 1.090 ms | 0.708–0.714 ms | 0.824–1.112 ms |
| Wind and player response | 0.711 ms | 1.117 ms | 0.707–0.714 ms | 0.951–1.201 ms |

The table reports the median of the three per-run statistics. The differences were +0.002 ms median and +0.027 ms P95. Both ranges overlap across conditions, so the three-prop setup's incremental cost is below what these runs resolve. The headless gameplay suite passed 387 checks. The timings logged the same ObjectDB shutdown warning after collection in both modes. [Per-run timings](../../chibi-creek-vegetation-evidence/frame-times.csv) · [Raw timing, route and regression evidence](../../chibi-creek-vegetation-evidence/creek-bank-test-data.zip)

The user reviewed the prototype and approved bringing it into the main valley. The [main integration record](2026-11-29-first-steps-interactive-creek-vegetation.md) covers the combined verification and publication.
