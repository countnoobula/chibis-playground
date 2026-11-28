# Jade and Chibi wardrobe UVs

**2026-11-28 · Planning.** The player asked to check Jade and Chibi for the same missing UVs as [Shaun](2026-11-28-shaun-wardrobe-uvs.md) and requested matched in-game renders for each repaired character.

The current GLB data has no primary UV channel on 35 of Jade’s 112 wardrobe primitives, all 26 modular Chibi primitives, and all 14 primitives in Chibi’s original playable runner. Jade and modular Chibi also appeared in the approval checkout’s Godot tangent-generation warnings. Baselines for playable Jade and stock Chibi were captured in Rooftop Gym at 1280 × 720 using Godot 4.7.2 Forward Mobile. The temporary captures are `chibi_wardrobe/jade-uv-before.png` and `chibi_wardrobe/chibi-uv-before.png`.

1. Add UVs to affected surfaces using the existing Blender export paths in `source_art/wardrobe/export_presets.py` and `tools/export_parkour_assets.py`. Start with `assets/characters/wardrobe/jade.glb`, `assets/characters/wardrobe/chibi.glb`, and `assets/characters/chibi_runner.glb` as the approved baselines. Retain any existing maps, especially Jade’s textured eyes. Preserve expanded triangle data, materials, bind poses, expression and wind morphs, and the stock runner’s animation data. Carry the approved geometry into the repaired GLB if the Blender rebuild changes it.
2. Validate UV data on all three repaired assets, reimport them in Godot, and verify that the affected tangent warnings are gone. Exercise Jade, stock Chibi, and modular Chibi through the wardrobe and gameplay checks.
3. Capture the repaired Jade and Chibi in Rooftop Gym from the same angle and size as their baselines. Present both comparisons for visual review.

### 2026-11-28 · Implementation and verification

The player approved the plan. Added UVs to the approved triangles in all three runtime GLBs and reused the [Blender unwrap helper](../tools/unwrap_missing_uvs.py) in both export workflows. Fresh Blender 5.3 exports of Jade, modular Chibi, and the stock runner also contained UVs on every primitive.

Validated all 152 primitives, including the 75 new maps. The new maps have finite coordinates and no zero-area UV triangles. The exported triangle data preserves positions, normals, skin weights, morphs, and existing UVs. Materials, textures, node transforms, bind poses, and all 36 stock runner animation clips match the originals.

All three assets reimported without missing-UV tangent warnings in Godot 4.7.2. The Forward Mobile wardrobe regression passed through the Atlas and Rooftop Gym with zero failures, including stock and modular Chibi expression and gameplay checks. The headless gameplay suite passed 370/370.

The [Jade comparison](<../source_art/wardrobe/Jade UV repair in Rooftop Gym.png>) and [stock Chibi comparison](<../source_art/wardrobe/Chibi UV repair in Rooftop Gym.png>) use the same camera and crop for both 1280 × 720 captures. Stock Chibi’s scarf renders a little darker around the folds after reimport even though the GLB material and geometry match. This was also visible in a separate checkout using the same level and camera.

**Review decision, 2026-11-28.** The player confirmed Jade and Chibi still look good in the matched renders, approved the repairs for all three models, and requested a dedicated commit and push to `origin/main`.
