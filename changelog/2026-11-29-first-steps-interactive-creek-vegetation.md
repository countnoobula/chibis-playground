# First Steps Valley · Interactive creek vegetation

**Owner** Codex · **Checkpoint** 1 of 1 · **Status** user-approved for publication · **Approved checkpoints** 1 of 1

## Player intent

The approved grass, bellflower, leafy shrub and moss respond together on the dry west creek approach in the main First Steps Valley. The grass parts and recovers, the plants sway and bend aside from rooted stems, and the moss yields under both feet and springs back. Keep the cushion visible among the tinted grass, with Terrain3D providing ground support.

## Starting files and dependencies

- Start from the working [main valley](../levels/first_steps/first_steps_valley.tscn), preserving in-flight water, trees and dressing. Carry over the approved [grass test](2026-11-29-first-steps-interactive-grass-test.md), [tint](2026-11-29-first-steps-creek-grass-tint.md) and [creek-bank vegetation prototype](2026-11-29-first-steps-creek-vegetation-prototype.md).
- Vendor the tested SimpleGrassTextured v2.1.1 with its MIT notice, retain the author's mesh and grass texture, and reuse the original tint shader. Use the existing First Steps runner, Terrain3D editor collision and woodland foliage shader. Godot 4.7.2 Forward Mobile compatibility was verified in the prototypes.

## Checkpoint tasks

- [x] Add the runtime grass system and the approved west-bank patch, with a terrain-fit clearing for the cushion. Scope the foot proxy and the interactive viewport passes to the valley and the nearby grass. Add the approved bellflower, shrub and Trail Cushion responses to the main scene. Capture the authored set used for the comparison.
- [x] Enter through Title → Play → Atlas → First Steps Valley. Traverse the grass uphill and downhill, brush both plants, pause on the cushion and step away. Verify no change to the route or water entry. Check valley exit and reentry, run the gameplay suite and verify the integrated assets and behavior from a Windows export.
- [x] Compare two modes on the identical route with the same fixed camera and scenery. Keep wind active in both modes and toggle the combined player response. Run three 30-second samples each in paired alternating order at 844 × 390 desktop Forward Mobile/Vulkan. Record median, P95, run ranges and all raw samples. Capture a matched clip and stop for checkpoint review.

## 2026-11-29 · Approval

The user approved the creek-bank prototype and requested integration of the approved interactive grass, flowers, plants and moss into the main First Steps Valley scene, with a combined clip and frame times. Keep scope to the authored creek-bank set for this checkpoint.

## 2026-11-29 · Main valley integration

- The [main scene](../levels/first_steps/first_steps_valley.tscn) now owns CreekVegetation, the bellflower, the Trail Cushion and the tinted grass around the existing CreekShrubWest. The [bake tool](../tools/build_creek_grass.gd) generated 425 tufts over the approved 4 × 3 m patch, with protected clearings around the cushion and flower. The baked terrain roots span Y 2.400 to 3.162 m. The authored grass, bellflower and mound are children of the creek-bank group.
- The [valley controller](../levels/first_steps/environment/scripts/creek_vegetation.gd) uses the approved plant and moss springs, hides the grass foot proxy from the runner camera, and starts the seven contact viewports as Chibi approaches within 9 m. They stop beyond 11 m and when the valley exits. Wind stays active for the grass in the valley. The vendor [license and provenance](../addons/simplegrasstextured/UPSTREAM.md) are included in the Windows and Android export presets.
- Godot 4.7.2 imported the integrated project and exported a Windows debug build. The desktop capture and benchmarks use its frozen `Chibi.pck` with a Godot console runner beside the shipped Terrain3D DLL. This makes the controls independent of continuing workspace edits. The exported smoke test entered the atlas and valley, confirmed the license and tinted shader, reached all four effects, returned to the title, and reentered. The grass passes started idle at the trailhead, resumed near the patch, and stopped on return to the trailhead.

## 2026-11-29 · Verification

- Captured 173 matched frames at 15 FPS from the exported scene. The runner coordinates match frame by frame. The combined view shows the grass parting, the bellflower and shrub bending, and the moss yielding beneath the feet and rebounding after release. Chibi stayed in dry locomotion on the test route. The current main working scene separately passed the combined smoke run and the reentry and range checks. [Combined clip](../../chibi-integrated-vegetation-evidence/creek-bank-response.mp4) · [Moss and grass still](../../chibi-integrated-vegetation-evidence/creek-bank-response.png)
- The headless gameplay suite passed all 387 checks, including First Steps creek traversal and the river regressions. The rendered title and atlas flow passed at 1280 × 720 with desktop input and 844 × 390 with simulated landscape touch. An initial headless fixed-frame menu run timed out during its asynchronous valley launch check. The rendered runs used real time. [Desktop menu log](../../chibi-integrated-vegetation-evidence/menu-flow.log) · [Touch menu log](../../chibi-integrated-vegetation-evidence/menu-flow-touch.log)
- The six timed runs on Godot 4.7.2 Forward Mobile/Vulkan 1.4.357 used Windows 11, RTX 4070 Ti SUPER, 844 × 390 at 100% render scale, and VSync and the FPS cap off. Both modes used the same scenery, 425 grass tufts, camera and wind. Paired order was off/on, on/off, off/on. Each run has 30 seconds of samples after seven seconds of warmup. All six reached 20 dry waypoints and released the vegetation group and interactive passes on exit. The Windows pack SHA-256 was `F225FA8F05273135FC00A5BCB3F364B08E2870BEF8F5A5E1A5CB06F21232832C`.

| Mode | Median frame time | P95 frame time | Range of run medians | Range of run P95s |
| --- | ---: | ---: | ---: | ---: |
| Wind only | 0.789 ms | 1.083 ms | 0.789–0.790 ms | 1.071–1.154 ms |
| All player responses | 0.870 ms | 1.251 ms | 0.870–0.872 ms | 1.242–1.300 ms |

The table reports the medians of the three per-run statistics. Combined player response added 0.081 ms at the median and 0.168 ms at P95 in this comparison. No physical phone was connected. The timing harness logged the same ObjectDB shutdown warning in both modes after collecting samples. [Per-run table](../../chibi-integrated-vegetation-evidence/frame-times.csv) · [Raw timings and logs](../../chibi-integrated-vegetation-evidence/creek-bank-test-data.zip)

## 2026-11-29 · Checkpoint approval and publication

The user approved the integrated creek vegetation and requested a dedicated commit and push to `origin/main`. The publication commit is titled `Integrate interactive creek vegetation`. It carries the main scene integration and the three prototype verification records. Its scene and project settings include the vegetation changes scoped to this approval.

Reimported the staged changes in a clean checkout of the current main baseline. The Forward Mobile vegetation traversal, reentry and range checks passed again, along with all 387 gameplay checks. The published source uses the existing main-branch scene and contains only the four vegetation nodes and their two resource declarations in the scene diff.
