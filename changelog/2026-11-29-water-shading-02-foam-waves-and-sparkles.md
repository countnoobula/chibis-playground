# First Steps water shading · Foam, vertex waves, and sun sparkles

**2026-11-29 · Owner** Codex · **Checkpoint** 2 of 2 · **Review** approved 2026-11-29.

Foam should make the water's edge readable from the bank. Chibi should pass through gentle wavelets and occasional small flashes of sunlight. The calm bend and flowing reach should still feel distinct.

- [x] Start from `water_surface.gdshader`, `river_obstacle_foam.gdshaderinc`, and the approved First Steps foam markers. Use a readable near-contact rim that breaks into irregular patches away from the edge. Keep the calm rock's rim and use the existing sampled current for the moving rock's wake. Match the foam brightness to the approved caustic pass.
- [x] Inspect vertex spacing on the flat surface and generated river strip. Add only the render subdivisions needed for shallow wavelets where the existing mesh is too sparse. Displace from a shared world-space phase, retain the slope in the normal calculation, and taper displacement at shores and rock contacts. Check continuity across the join and reuse the existing gameplay surface for physics and camera queries.
- [x] Add a sparse, softened sparkle lobe gated by directional sun and the ripple normals. Keep it readable during camera motion, fading it by distance or footprint if the smaller render shimmers. Add profile controls and tune First Steps before enabling it anywhere else.
- [x] Capture identical scripted above-water, bank, rock-wake, and underwater views and short motion clips at 1280 × 720 and 844 × 390 in Forward Mobile. Verify the moving wake follows the gameplay current, the visual crest stays near the queried waterline, the bank exit still works, and the Rooftop pool and enclosed water pass their existing checks. Compare off/on GPU timings and note the hardware. Stop for review.

**Acceptance check.** Broken foam hugs the shore and rocks, the moving wake points downhill, the surface shape moves smoothly across the join, and sun sparkles remain brief and sparse.

2026-11-29 · Planned against the checked-in shoreline effects and river runtime. Implementation is pending checkpoint 1 review.

2026-11-29 · User approved implementation with Luna Max subagents and command-line verification after publication of checkpoint 1. Stop for review after verification.

### 2026-11-29 · Implementation and verification

- Checkpoint 1 was published as `ea74c4b` and confirmed at the tip of `origin/main` before starting this pass. Three Luna Max subagents handled render geometry, foam, and sun glints.
- Added a thin contact rim and irregular outer foam in `river_obstacle_foam.gdshaderinc`. The calm bend marker keeps its rim and the flowing marker keeps its wake aligned with the same current Chibi samples. `First Steps River Profile` opts into the stronger rim and patchy tail at strength 0.90.
- The adaptive `water_surface_mesh_builder.gd` subdivides render triangles toward 0.85 m edges, capped at 15,000 refined triangles per mesh. First Steps uses 4,990 bend triangles and 1,116 reach triangles. Both render meshes use the same world-space wave phase with a 4.2 cm amplitude cap. Wave weights taper over 0.75 m at the banks and join and fade at the authored rock footprints. Forty-four sampled join vertices matched the nominal bend plane with zero wave weight. Compared queries at the bend, join, and reach with the render details off and on.
- `water_sun_sparkles.gdshaderinc` uses the valley's authored directional Sun and the ripple normals for sparse, soft highlights. A glint-only comparison peaked at 360 changed pixels above an eight-level RGB threshold near the reflection. The sampled off-angle and underwater views had zero changes at that threshold. The render options default off outside the First Steps profile.
- In Godot 4.7.2, all 387 gameplay checks passed, including swimming across the join, downstream drift, the dry bank exit, Rooftop Gym swimming, and the enclosed water ceiling. All 12 focused binding and mesh checks passed in the project and the Windows Desktop debug export. Title → Atlas → either level, pause/resume, and replay passed. The known headless journal scarf-preview camera diagnostic still appears in the menu check.
- Recorded matched stills and 30 FPS motion at 1280 × 720 and 844 × 390 on Windows Vulkan Forward Mobile with an RTX 4070 Ti SUPER. Fixed reflection view, 240 measured GPU frames per setting and resolution. Mean viewport GPU time was 0.4879 ms off and 0.5029 ms on at 1280 × 720, and 0.2999 ms off and 0.3028 ms on at 844 × 390. Physical mobile hardware remains untested.
- Review artifacts are under `C:/Users/count/AppData/Local/Temp/chibi-water-lighting-checkpoint2/`. `captures/` holds the matched comparison sheets, motion clips for the flowing rock, join, and reflection, and the frame-timing CSV. `sun-sparkle-close-up.png` isolates the glint contribution.
- User approved the foam, vertex waves, and sun sparkles on 2026-11-29. This checkpoint closes the water shading work. Publication branch is `origin/main`.
