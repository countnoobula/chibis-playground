# First Steps Valley · Creek grass color variation

**Owner** Codex · **Checkpoint** 1 of 1 · **Status** approved and carried into the main valley · **Approved checkpoints** 1 of 1

## Player intent

The creek-bank grass should read as a mixture of closely related green and olive tones. The color stays with each clump as it moves in wind and bends around Chibi.

## Starting files and dependencies

- Continue in the dedicated grass test snapshot, with the saved 475-clump patch and movement harness from the [interactive grass test](2026-11-29-first-steps-interactive-grass-test.md). The earlier version is the visual and performance control.
- Use the same SimpleGrassTextured 2.1.1 material, mesh and texture, Terrain3D 1.1.0 and Godot 4.7.2 Forward Mobile. The tint uses original shader code. The EmacEArt archive serves as a feature reference.

## Checkpoint tasks

- [x] Add a patch-local shader variant with a broad world-space tint and a smaller per-clump adjustment. Compute both from the rooted instance position. Apply color in the existing material pass, preserving texture, cutout, wind and bending. Provide a runtime switch that selects the original shader for the comparison.
- [x] Enter the valley via the title and atlas. Capture matching frames across the same uphill and downhill route, with the original material and the tinted material both set to interactive. Confirm Chibi stays in dry locomotion and the grass parts and recovers across the two crossings. Record shader load, gameplay checks and scene reentry.
- [x] Measure three 30-second runs for each version in alternating pairs at 844 × 390 on desktop Forward Mobile/Vulkan, with the same route, camera, settings and interaction enabled. Record median and 95th-percentile frame times, run-to-run ranges and deltas. Save the matched comparison and raw samples, then stop for checkpoint review.

## Acceptance and evidence

The tint reads from the matched low side camera and retains the original blade silhouette and motion. Color sticks to clumps throughout the movement. Both modes use the same test patch, camera and interaction setup. Evidence includes the still, comparison clip, six timing runs and the verification log.

## 2026-11-29 · Approval

The user approved this follow-up and asked for an original tint implementation that retains the SimpleGrassTextured look and bending, with a before-and-after and Mobile frame times.

## 2026-11-29 · Implementation

- The [original tint helper](../../chibi-grass-test-20261129/levels/first_steps/terrain/creek_grass_tint.gdshaderinc) interpolates stable world-space samples for broad green and olive areas and adds slight brightness variation per clump. A flat varying carries the result into the existing albedo pass. The tint adds no texture lookups or render passes.
- The [patch shader variant](../../chibi-grass-test-20261129/levels/first_steps/terrain/creek_grass_tinted.gdshader) opts into two hooks in the SimpleGrassTextured include. The [valley bridge](../../chibi-grass-test-20261129/levels/first_steps/terrain/creek_grass_test.gd) copies the existing material's parameters into the variant. The saved patch, grass texture, mesh, cutout, wind and foot interaction remain those of the original implementation. The snapshot uses the tint by default. Pass `--grass-tint=off` as a user argument to select the original shader.
- The two captures entered through the title and atlas. Their route CSV files matched byte for byte at 136 frames each. Both runs had 475 interactive tufts, Chibi stayed in dry locomotion and interaction shut down on exit. The tinted clumps part and recover through both directions of travel. The benchmark uses the capture setup with readback disabled.

## 2026-11-29 · Verification

Godot 4.7.2 Forward Mobile on Windows 11, Vulkan 1.4.357, Intel Core i9-14900K and RTX 4070 Ti SUPER. Both modes used a 100% render scale at 844 × 390, no VSync or FPS cap, the same 475 tufts and all interaction passes. Each run measured 30 seconds after seven seconds of warmup. Run order was before/after, after/before, before/after. Every run completed 15 dry turns and shut down interaction on exit. No physical phone was connected.

| Mode | Median frame time | P95 frame time | Range of run medians | Range of run P95s |
| --- | ---: | ---: | ---: | ---: |
| Original interactive grass | 0.947 ms | 1.519 ms | 0.850–0.948 ms | 1.443–1.567 ms |
| Tinted interactive grass | 0.847 ms | 1.440 ms | 0.845–0.932 ms | 1.395–1.527 ms |

The table reports the median of the three per-run statistics. After minus before was −0.100 ms median and −0.079 ms P95. Both ranges overlap across versions. The runs showed no measurable frame-time penalty for tint at this patch size, and the observed lower times are inconclusive as a speedup.

The headless gameplay suite passed 387 checks with the tint enabled. Two title-to-atlas visits loaded the same tinted material and interactive height map, then released the height map and stopped interaction on exit. The timing processes logged the same ObjectDB shutdown warning in both versions after collection. The tinted shader loaded and rendered in both the capture and timing runs.

[Matched before-and-after video](../../chibi-grass-tint-evidence/creek-grass-tint-comparison.mp4) · [Matched still](../../chibi-grass-tint-evidence/creek-grass-tint-comparison.png) · [Per-run table](../../chibi-grass-tint-evidence/frame-times.csv) · [Raw timings and logs](../../chibi-grass-tint-evidence/creek-grass-tint-frame-data.zip)

The user approved the tint. The [main integration record](2026-11-29-first-steps-interactive-creek-vegetation.md) covers combined verification and publication.

## Requested follow-up

The user asked to extend wind and player response to flowers and plants after the tint test, and to give moss cushions a soft response that visually takes in Chibi as the player moves.

- **Flowers and plants.** Start with creek-bank bellflowers and one leafy plant. Extend the [woodland foliage shader](../assets/environment/woodland/foliage.gdshader) and [First Steps ambient breeze](../levels/first_steps/environment/scripts/ambient_breeze.gd). Keep the anchored roots and existing wind sway. Add a locally weighted bend away from the runner with a short recovery as Chibi clears the stems. Verify a slow brush, a sprint past, and an idle wind control from matched views.
- **Moss cushions.** Start with a creek-side Trail Cushion and use relevant contact data from [the existing boulder moss response](../levels/first_steps/environment/scripts/boulder_moss_response.gd). The prototype should let Chibi's feet visually settle into the crown, lean the upper surface with movement, and rebound with a small damped wobble. Anchor the rim and retain the valley's terrain support and movement. Compare stepping on, standing, changing direction, walking off, and jumping over the same cushion.
- Start on named placements, verify on Forward Mobile with one change at a time, and measure the combined cost before widening coverage. Start from the current main valley for the follow-up review, where these props and the latest foliage work live.
