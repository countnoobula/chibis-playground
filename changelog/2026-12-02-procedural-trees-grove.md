# Colony demo · 10. Full woodland roster and integrated run

**Owner** Codex · **Status** Verified · authorized in the upfront plan · **Checkpoint** 10 of 11

The prototype generator serves Chibi's full woodland roster, and the player meets a small mixed grove on the streamed trail.

- [x] Add or validate native bakes for all eight approved references through the same preset pipeline. Audit Forked Birch, Hollow Oak, Woodland Fir, Berry Rowan, Broad Elder, Leaning Creek Tree, Tiered Hazel and Weeping Willow. Use per-species silhouette constraints and material choices so species stay distinct. Preserve current authored placements and compare the new variants at comparable scale. [Approved tree library](../assets/environment/woodland/valley_trees/approved/) · [Tree pipeline](2026-12-01-procedural-trees.md)
- [x] Paint, erase, save and reopen a small terrain-copy comparison. For the production grove, keep repeated visuals and reachable trunk collision in the streamed chunk's lifecycle. Compare separate tree nodes and chunk-owned batches at the same transforms, density and camera. Check root contact, cone and canopy completeness, wind, culling and restored placement. Choose the measured option and preserve the authored terrain. [Terrain3D instancing](https://terrain3d.readthedocs.io/en/1.1/docs/instancer.html)
- [x] Run the full First Steps demo from Title via Atlas. Gather, carry, plant, build, assign the villager, unlock and place the new object, cross out with Pip and return, then relaunch the saved world. Repeat the route with desktop and landscape touch, test a resource pack and platform exports, and run applicable existing regressions. Use physical Android when accessible and report any gaps alongside desktop evidence. [Execution plan](2026-12-02-chibi-expansion-execution.md)

**Acceptance.** The roster is reproducible, the small grove releases with its chunk, Chibi can navigate near trunks, and the existing course and creek remain playable. Report captured species views, matched grove measures, save/return evidence, exports, and unresolved wider-world choices.


## Dated record

**2026-12-02 · Implementation.** Started from `15dbb8f`. Luna High authored five presets and native seed 11 bakes, the grounded grove generator, and the Terrain3D experiment. The first three species' existing bakes carry forward. Each new preset takes dimensions and a recognizable silhouette from its approved Gallery mesh. The canopies and bark are procedural demo art. Refine fine leaf gaps, roots, and bark detail against the approved meshes before using the generator to replace existing authored scenery.

| New preset | Silhouette |
| --- | --- |
| Berry Rowan | Open clustered crown and warm fruit |
| Broad Elder | Spreading umbrella and low boughs |
| Leaning Creek Tree | Swept trunk and offset crown |
| Tiered Hazel | Three stacked canopy tiers |
| Weeping Willow | Tall drooping lobes at the crown edge |

The generator saves two material surfaces with normals, UVs, per-vertex foliage tint and wind, and stable species, stage, seed, and palette metadata. Rebuilding all five at their canonical paths repeated the exact hashes. The [pipeline fixture](../tests/test_procedural_tree_pipeline.gd) passed 51 checks, including native reload, all eight crown geometries, Rooftop trunk contact, and the established age and season checks. Five-species reference and generated captures are in `/tmp/chibi-cp10-approved-gallery.png` and `/tmp/chibi-cp10-tree-gallery.png`.


**2026-12-02 · Verification.** The [generated grove](../levels/first_steps/chunks/colony_clearing/first_steps_mixed_grove.tscn) contains 12 fixed, grounded trees. Four of the eight species repeat. The grove lives inside the clearing's existing gameplay chunk. One static body holds 12 metadata-sized trunk shapes, with visuals in eight species batches. Run the [offline grove generator](../tools/trees/build_first_steps_grove.gd) after editing the X/Z positions, yaw, scale, or baking a revised mesh. It samples current Terrain3D height, writes the scene, and keeps bounds around the individual species. The production build calls no runtime generator.

- [Native terrain paint fixture](../tests/test_procedural_tree_terrain_paint.gd) painted and erased a baked birch, painted again, then saved and reopened the instances from disposable copies of the four designer-starter regions. Terrain3D 1.1 uses `mesh_asset_ids` for this brush path. The headless check reads the resolved mesh and saved instances. The matched grove comparison supplies the rendered evidence. [Terrain3D instancer documentation](https://terrain3d.readthedocs.io/en/1.1/api/class_terrain3dinstancer.html)
- [Matched grove test](../tests/test_procedural_grove.gd) verified all 12 roots and trunk rays. Godot 4.7.2 Forward Mobile with Metal 4 on Apple M1, 1280×720. At the same camera and transforms, the eight batches drew the Valley view in 392 visible draws against 396 for 12 individual meshes, with 690,251 primitives in both. `/tmp/chibi-c10-grove/grove-batched.png` and `grove-individual.png` show the paired views. Keep this batch scale local to the clearing. Wider culling and physical-device performance remain unmeasured.
- [Integrated demo](../tests/test_first_steps_progression.gd) passed 39 checks at 1280×720 desktop and 43 at 844×390 simulated landscape touch with `-- --full-colony-loop`. It enters from Title and Atlas, gathers and carries, plants, builds the bin, sends Fern, opens Skills, builds the bench, walks beyond the clearing with Pip, advances growth and delivery with the chunk absent, retries into the restored grove, and reopens the save. Captures are in `/tmp/chibi-c10-desktop/` and `/tmp/chibi-c10-touch/`. The 395-check gameplay regression passed.
- The Windows project pack reopened on the host with 12 trees, all eight species, and Pip. Android resource pack inspection found the grove and all eight bakes. Windows native and Android device verification remain open. Upfront authorization covers this checkpoint and push. Continue with the two-client authority checkpoint.
