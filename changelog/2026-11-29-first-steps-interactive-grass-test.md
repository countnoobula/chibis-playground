# First Steps Valley · Interactive grass test

**Owner** Codex · **Checkpoint** 1 of 1 · **Status** approved and carried into the main valley · **Approved checkpoints** 1 of 1

## Player intent

Grass parts around Chibi's feet when crossing a dry creek-bank slope, then settles back. From a low side view, the blades stay rooted from the base to the crest of the patch.

## Starting files and dependencies

- The [playable valley](../levels/first_steps/first_steps_valley.tscn) uses [CreekTerrain](../levels/first_steps/terrain/creek_terrain.tscn), Terrain3D 1.1.0 with Full / Editor collision on physics layer 1. Start near the dry creek approach at X −18, Z −8, from the [creek traversal check](../tests/test_first_steps_creek.gd). Confirm exact placement against the current terrain, water and dressing. Reuse the traversal check's virtual-stick approach for repeatable movement.
- Use [SimpleGrassTextured v2.1.1](https://github.com/IcterusGames/SimpleGrassTextured/releases/tag/v2.1.1), commit `7f67f61`. It is MIT-licensed and this release includes an interaction jitter fix. Keep the license and version with the addon in an isolated test checkout. The addon supplies brush placement, height map baking and the shader response.
- [Project settings](../project.godot) specify Godot 4.7 and the Mobile renderer. Godot Mobile supports the [depth texture used by the shader](https://docs.godotengine.org/en/stable/tutorials/shaders/advanced_postprocessing.html). Verify the exact build combination at runtime. Record the source revision and any local changes included in the test, and hold the valley snapshot fixed across runs.

## Checkpoint tasks

- [x] **Set up one patch.** Paint roughly 4 × 3 m of one grass type on a clear, walkable slope above the waterline. Save and reopen the patch, bake its height map, and record the actual footprint and instance count. Keep the setup local to the valley test. Put a small foot-height sphere on render layer 17 only with shadows disabled, and exclude that layer from the gameplay camera. Enable per-patch and global interaction, feed Chibi's position every frame while active, and disable global interaction on level exit.
- [x] **Verify in play.** Open the valley through Title → Play → Atlas → First Steps Valley. Walk uphill through the patch, pause at the edge, step clear and return downhill. Check that the tips bend near the feet in both directions, recover after exit and stay rooted. Check that Chibi stays in dry locomotion and the sphere stays hidden. Capture matched low side-view clips with interaction off and on. Run `godot --headless --path . --script res://tests/run_tests.gd` and record the creek traversal result. Check that reopening the valley starts the test correctly and leaving it stops the interaction passes.
- [x] **Measure frame cost.** Use one standalone build with three modes. A omits the patch and disables global interaction. B loads the patch with wind active and interaction passes off. C uses the identical patch and enables bending. Use the same out-and-back input, camera, render resolution, quality, wind, water and lighting. Start on desktop with Godot Mobile at 844 × 390 render pixels. Disable VSync and the FPS cap where possible and record any cap that remains. Warm up the route and shaders. Measure at least three 30-second runs per mode in rotated order. Record the Godot version, renderer, graphics API, device, GPU, resolution, run order, median and 95th-percentile frame times. Report B minus A for grass rendering, C minus B for interaction, and C minus A for the total. Compare the deltas with run-to-run variation and headroom at the 60 FPS reference of 16.67 ms. Use Godot's visual profiler separately to inspect CPU and GPU cost where available. Collect clips separately from timed runs. Repeat on a physical phone if available and record its resolution, refresh cap and thermal conditions. Report desktop and phone results separately.

## Acceptance and evidence

The patch follows the slope after save and reopen. In play, the grass near Chibi's feet bends and recovers on both traversals. Mode B provides a wind-only visual control. The timing comparison includes all three modes, deltas and run-to-run variation. A delta within that variation is unresolved at this sample size. Keep the route coordinates, settings, clips, timing table and raw samples with the checkpoint record. Present the result for review before closing the checkpoint.

## 2026-11-29 · Planning

Reviewed the current valley scene, terrain settings and dry approach route. Selected the approach near X −18, Z −8 as the candidate site. Exact placement and physical phone availability are open. Implementation, verification and checkpoint approval are pending.

## 2026-11-29 · Implementation approval

The user approved the test and requested a bend capture and Mobile frame times for all three modes. The test runs in the sibling project snapshot `chibi-grass-test-20261129`, based on `07b0a928a26216471b3625f6ec01918ac4c2a0f1` with the valley's current local edits.

## 2026-11-29 · Implementation and measurements

- Shifted the patch center to X −21, Z −8 to use the sloping west edge of the trail. [The generator](../../chibi-grass-test-20261129/tools/build_creek_grass_test.gd) used Terrain3D collision rays and the plugin's grass transforms to place 475 instances across 4 × 3 m, from Y 2.400 to 3.162 m. It saved the patch and baked height map in `levels/first_steps/terrain/creek_grass_test_patch.scn` in the snapshot. The [valley bridge](../../chibi-grass-test-20261129/levels/first_steps/terrain/creek_grass_test.gd) feeds the plugin Chibi's position and adds the render-layer-17 foot proxy. The snapshot retains the plugin's MIT license and applies an explicit array return type for Godot 4.7.2's property-list check.
- Used the normal title and atlas scene transitions, then positioned Chibi at the repeatable test start. The [runner](../../chibi-grass-test-20261129/tests/run_creek_grass_test.gd) walked between X −18.45 and X −23.48 at Z −8 using virtual-stick input. All nine measured runs reached 15 turns in dry locomotion and disabled interaction on exit. A separate check reentered and exited the valley twice in one process and confirmed the patch height-map plane was restored and freed on each visit.
- The clips used the same camera and matching runner positions frame by frame. The interactive blades part at Chibi's feet uphill and downhill, then recover. The wind-only control stays upright around the same steps. The patch stays rooted over the slope. [Matched comparison MP4](../../chibi-grass-evidence/creek-grass-comparison.mp4) · [Matched still](../../chibi-grass-evidence/creek-grass-comparison.png)
- The benchmark used Godot 4.7.2, Forward Mobile, Vulkan 1.4.357, Windows 11, Intel Core i9-14900K and NVIDIA RTX 4070 Ti SUPER. Resolution was 844 × 390 at 100% render scale. VSync and the FPS cap were off. Three 30-second samples for each mode ran in the order ABC / BCA / CAB after seven seconds of route warmup per run. No physical phone was connected.

| Mode | Median frame time | P95 frame time | Range of run medians | Range of run P95s |
| --- | ---: | ---: | ---: | ---: |
| A · No patch | 0.735 ms | 1.244 ms | 0.732–0.737 ms | 1.240–1.388 ms |
| B · Wind-only patch | 0.767 ms | 1.346 ms | 0.766–0.854 ms | 1.312–1.414 ms |
| C · Interactive patch | 0.845 ms | 1.464 ms | 0.844–0.934 ms | 1.424–1.502 ms |

The table uses the median of three per-run statistics for each mode. B minus A was +0.032 ms median and +0.102 ms P95. C minus B was +0.078 ms median and +0.118 ms P95. The complete patch cost C minus A was +0.110 ms median and +0.220 ms P95. The B and C run medians overlap and their P95 ranges are separated by 0.010 ms. Treat the exact deltas as approximate. Mode C used about 1.46 ms at P95 against a 16.67 ms 60 FPS reference on this desktop.

[Per-run table](../../chibi-grass-evidence/frame-times.csv) · [Raw samples, run logs and capture routes](../../chibi-grass-evidence/creek-grass-frame-data.zip)

Separate RenderingServer viewport profiling measured a median of 0.077 ms CPU render work and 0.081 ms GPU render time across the seven interaction subviewports per frame in C. The root viewport median GPU times were 0.461 ms in A, 0.493 ms in B and 0.495 ms in C. These diagnostic runs used a separate instrumented pass. Their CSV files are in the raw data archive.

The headless gameplay suite passed 387 checks, including the creek and river traversals. The addon logged shader UID path fallbacks at load. The timing harness logged the same ObjectDB shutdown warning in all three modes after the samples were collected. [Gameplay log](../../chibi-grass-evidence/gameplay-regressions.log) · [Two-visit reentry check](../../chibi-grass-evidence/reentry.log)

The test results were captured in the isolated snapshot. The user approved the effect for the main valley. The [main integration record](2026-11-29-first-steps-interactive-creek-vegetation.md) covers the combined verification and publication.

## Follow-up candidate

The user prefers the SimpleGrassTextured look and used the EmacEArt archive as a feature reference. The separately approved [tint follow-up](2026-11-29-first-steps-creek-grass-tint.md) added subtle green-to-olive variation at clump and patch scales.
