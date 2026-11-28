# First Steps · Replace the legacy Moss Mound

**2026-11-28 · Owner** Codex · **Review** verified and user-approved.

Use the three approved Moss Mounds as the existing ground cover in First Steps. The new cushions should sit naturally against terrain and rocks and leave the walk and glide routes clear.

- [x] Replace the seven instances in `levels/first_steps/first_steps_valley.tscn` and the two in `levels/first_steps/wind_overlook.tscn` with the approved GLBs under `assets/environment/woodland/mound_variants/`. Use Trail Cushion where space is tight, Olive Cushion for broad clusters, and Creek Bank Mat along longer banks and ledges. Start from the current footprint, yaw and node names, then adjust height and scale as needed for ground contact and clearance.
- [x] Replace `Dressing/Trailhead/MossAtTrailhead` and `Dressing/Trailhead/ApproachCoverWest/PlushMoss`, the two Trailhead placements that use `birch_trail_plush_moss.glb`. Use scaled-down Trail Cushions as low moss accents. Keep the scene node names, fit the accents to the ground, and verify they leave the nearby footpath readable. This part of the request replaces the placements.
- [x] Retire `forest/moss_mound.glb`, its import sidecar, and the dedicated `source_art/FBX/Forest/SM_Forest_MossMound.fbx` input after all nine references have moved. Remove the old manifest recipe and exclude its source stem in `tools/export_woodland_assets.py` so older source archives cannot regenerate it. Keep the shared Forest Kit and Moss Carpet maps, which still serve other assets. Verify with an isolated export. The three approved Scene Builder entries already exist and serve as the placement source.
- [x] Verify a clean import in Godot 4.7.2 and check the new silhouettes, contacts and route clearance through Title → Play → Atlas → First Steps in Forward Mobile. Run the First Steps wind, full journey and Scene Builder collection checks. Compare matched views of the Trailhead, back bank and Wind Overlook. Record results and present them for review.

2026-11-28 · Audited the current working project. The old `forest/moss_mound.glb` has nine placements across the valley and its Wind Overlook subscene. All three approved alternatives are already imported and registered. The original moss carpet albedo and normal maps have several other entries in the woodland manifest. Await plan approval before changing either scene or retiring the legacy files.

2026-11-28 · The user added the MossAtTrailhead objects. Found one node with that exact name and a second placement of the same model under `ApproachCoverWest`. The proposed scope uses little moss cushions for both.

2026-11-28 · User approved the placement and retirement plan, requested Luna Max subagents, and asked to see matched in-game views. Recorded six baseline views through the normal title and atlas flow before any scene edits. Saved the fixed camera targets for the post-placement captures.

2026-11-28 · Replaced the nine old mound placements and both named trailhead accents. The seven general valley mounds retain their original uniform scales and yaw; both Trailhead accents use uniform 0.32 scale and stand 0.227 m tall. West Wind Overlook uses a 0.56-scale Creek Bank Mat with its crest below deck height. At East Wind Overlook, the Olive Cushion is inset 0.130 m at the deck edge so its lower rim sits against the surface. Checked all eleven instances against Terrain3D and confirmed none introduces a collider.

2026-11-28 · Removed the legacy mound recipe from the woodland manifest and excluded `SM_Forest_MossMound` from the shared exporter, preserving the ElderTree exclusion. Moved the three dedicated legacy files out of the project into a reversible local backup. Blender 5.3 exported 67 models and 63 maps in a disposable output, including the other assets that use the shared Moss Carpet textures. The retired mound did not regenerate.

2026-11-28 · Compared six fixed camera views from the working valley after launching through Title → Play → Atlas in Godot 4.7.2 Forward Mobile on Windows Vulkan, 1280 × 720 per source view. [Trailhead and creek bend comparison](../source_art/FirstStepsMossReview/FirstSteps-MossMounds-BeforeAfter-1.png) · [Back bank and Wind Overlook comparison](../source_art/FirstStepsMossReview/FirstSteps-MossMounds-BeforeAfter-2.png). Scene Builder passed 49 checks and First Steps Wind passed 54. The working checkout repeated the same Dry Crossing exit failure as its pre-placement baseline.

2026-11-28 · Applied only the mound changes to an isolated `9483e66` checkout. Godot clean import succeeded with the retired runtime model removed, and its full First Steps journey passed all 70 checks. The two comparison sheets are ready for user review before the dedicated commit and push.

2026-11-28 · The user approved the in-game Moss Mound replacements. Close the checkpoint in a dedicated commit on `main`. The requested boulder and whole-rock collision work has its own review plan.
