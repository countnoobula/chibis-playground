# Shaun wardrobe UVs

**2026-11-28 · Planning.** Fix the tangent-generation warning observed during the [character editor approval import](wardrobe-03-editor.md). Shaun should look the same when selected in the Atlas and played in Rooftop Gym.

The missing UV coordinates affect 35 of 78 primitives in `assets/characters/wardrobe/shaun.glb`, across the skin, face details, native mouth, hair underlayer, and outfit. The bundle is built by `source_art/wardrobe/export_presets.py` from `source_art/ChibiRunner.blend` and the Shaun parts in `source_art/Shaun.blend`. The textured eyes already have UVs. The playable baseline was captured in Rooftop Gym at 1280 × 720 using Godot 4.7.2 Forward Mobile, with the temporary capture saved as `chibi_wardrobe/shaun-uv-before.png`.

1. Add UVs only to unwrapped Shaun meshes in the existing Blender export path. Keep the authored UV maps, mesh shapes, materials, skinning and expression and hair morphs. Rebuild only Shaun’s runtime bundle. The existing Blender exporter and Godot 4.7.2 Forward Mobile cover this work without additional tools or integrations.
2. Check the new GLB for valid UVs on each mesh primitive and compare its materials, skeleton bindings and morphs with the current export. Reimport in Godot and confirm Shaun’s tangent warning is gone. Run the wardrobe regression through the Atlas and Rooftop Gym.
3. Render playable Shaun from the same position and camera angle in Rooftop Gym at 1280 × 720 with Godot Forward Mobile. Compare with the baseline and present the updated capture for review.

### 2026-11-28 · Implementation and verification

The player approved the repair and requested before-and-after renders from the same angle. The [Blender exporter](../source_art/wardrobe/export_presets.py) now unwraps only Shaun meshes that lack UV maps. The procedural curl remesh changed during re-export, so the repaired runtime bundle uses the approved curl triangles unwrapped directly, including all four original wind morphs.

All 78 GLB primitives have UVs. The 35 new maps have finite coordinates and no zero-area UV triangles. The exported triangle data matches the baseline for positions, normals, skin weights, morphs, and authored UVs. The materials, node transforms, and inverse bind matrices also match. Godot reimported Shaun without the missing-UV tangent warning, and the desktop wardrobe regression passed with zero failures through the Atlas and Rooftop Gym.

The [matched comparison](<../source_art/wardrobe/Shaun UV repair in Rooftop Gym.png>) uses the same camera and crop for both 1280 × 720 Godot 4.7.2 Forward Mobile renders.

**Review decision, 2026-11-28.** The player confirmed that Shaun still looks right in the matched renders, approved the verified repair, and requested a dedicated commit and push to `origin/main`.
