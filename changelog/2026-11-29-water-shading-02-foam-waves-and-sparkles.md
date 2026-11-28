# First Steps water shading · Foam, vertex waves, and sun sparkles

**2026-11-29 · Owner** Codex · **Checkpoint** 2 of 2 · **Review** approved for implementation.

Foam should make the water's edge readable from the bank. Chibi should pass through gentle wavelets and occasional small flashes of sunlight. The calm bend and flowing reach should still feel distinct.

- [ ] Start from `water_surface.gdshader`, `river_obstacle_foam.gdshaderinc`, and the approved First Steps foam markers. Use a readable near-contact rim that breaks into irregular patches away from the edge. Keep the calm rock's rim and use the existing sampled current for the moving rock's wake. Match the foam brightness to the approved caustic pass.
- [ ] Inspect vertex spacing on the flat surface and generated river strip. Add only the render subdivisions needed for shallow wavelets where the existing mesh is too sparse. Displace from a shared world-space phase, retain the slope in the normal calculation, and taper displacement at shores and rock contacts. Check continuity across the join and reuse the existing gameplay surface for physics and camera queries.
- [ ] Add a sparse, softened sparkle lobe gated by directional sun and the ripple normals. Keep it readable during camera motion, fading it by distance or footprint if the smaller render shimmers. Add profile controls and tune First Steps before enabling it anywhere else.
- [ ] Capture identical scripted above-water, bank, rock-wake, and underwater views and short motion clips at 1280 × 720 and 844 × 390 in Forward Mobile. Verify the moving wake follows the gameplay current, the visual crest stays near the queried waterline, the bank exit still works, and the Rooftop pool and enclosed water pass their existing checks. Compare off/on GPU timings and note the hardware. Stop for review.

**Acceptance check.** Broken foam hugs the shore and rocks, the moving wake points downhill, the surface shape moves smoothly across the join, and sun sparkles remain brief and sparse.

2026-11-29 · Planned against the checked-in shoreline effects and river runtime. Implementation is pending checkpoint 1 review.

2026-11-29 · User approved implementation with Luna Max subagents and command-line verification after publication of checkpoint 1. Stop for review after verification.
