# First Steps · Boulder Shelves and VaultFooting

**2026-11-28 · Owner** Codex · **Review** user-approved for publication on `main`.

The creek shelves should look like broad, rounded outcrops in the approved boulder style. The landing under the vault root should read as a solid cluster of creek stone with a continuous, readable top for Chibi’s landing and next takeoff.

- [x] In `levels/first_steps/first_steps_valley.tscn`, replace `BoulderShelfWest` and `BoulderShelfEast`, which instance the old cliff shelf and promontory. Fit approved boulder variants into broad, low shelf silhouettes. Keep the dressing grounded and the creek approach and crossing clear.
- [x] In `levels/first_steps/dry_crossing.tscn`, replace the visible bark-textured `PlinthMesh` and both old low-wedge rocks under `VaultFooting` with a low, continuous rounded stone landing supported by smaller approved boulders. Align the visible crown with the authored landing surface. Preserve the tested landing height and width, root clearance, and run-up to BoulderHopA. Remove stale inherited visual overrides in the valley scene.
- [x] Reuse the approved boulder GLBs and native Godot scene and collision resources. Keep the shelves as dressing and retain the route-critical footing collision. Audit the changed scene references and preserve shared legacy assets. No new plugin is needed for Godot 4.7 Mobile with Jolt.
- [x] Capture matched before and after views of each shelf and the underroot landing through Title → Play → Atlas on Windows Forward Mobile. Verify vault landing and takeoff into BoulderHopA in Dry Crossing and the full First Steps journey. Check creek entry, dive, and exit through the gameplay suite. Stop for in-game review.

2026-11-28 · The user flagged the old Boulder Shelf and VaultFooting models. The scene contains two old shelf placements, one on each bank. The footing uses two copies of the old low wedge plus a bark-textured capsule over its gameplay collider. The boulder checkpoint is on `main` at `793de38`. The shared valley has concurrent edits and a pre-existing log-exit test failure, so scope edits to the named placements and use an isolated checkpoint diff for regression verification.

2026-11-28 · The user approved the plan and requested Luna Max subagents and matched before-and-after in-game captures. The two subagents own the shelf dressing and the footing assembly respectively. Capture the original scene before changing either placement.

2026-11-28 · Each shelf is now a broad Bank Boulder with a nestled Olive Cushion and low Creek Skimmer. The main body replaced an initial line of small stones after in-game review. The east shelf moved 0.8 m away from the nearby post. Both shelves keep their existing role as dressing. VaultFooting now uses a Bank Boulder landing crown over two smaller approved boulder supports. The original collider is retained, and the inherited valley overrides for `PlinthMesh`, `UnderrootWest`, and `UnderrootEast` are gone. Rays on the central landing and takeoff line from x = −0.30 m to +0.95 m put the fitted crown within 5 cm of the collider.

2026-11-28 · Captured fixed camera views at 1280 × 720 in Godot 4.7.2 Forward Mobile on Windows Vulkan. [Boulder Shelves](../source_art/FirstStepsMossReview/FirstSteps-BoulderShelves-BeforeAfter.png) shows the placements in the current shared scene with its tree dressing. [VaultFooting](../source_art/FirstStepsMossReview/FirstSteps-VaultFooting-BeforeAfter.png) uses the isolated baseline and checkpoint scenes. The isolated checkpoint passed Dry Crossing (29 of 29), the full journey (70 of 70), and the gameplay suite (370 of 370), including a 0.71 m creek dive and both bank exits. The previous shared baseline still failed at the log exit. Concurrent runner and water script edits later caused parse errors on shared startup, so final gameplay checks used only this checkpoint on `793de38`.

2026-11-28 · The user approved the before-and-after captures and requested a dedicated commit and push to `main`.

2026-11-28 · Reapplied the approved shelf and footing changes on `0b5712e`, which includes the published Terrain3D river placement checkpoint. Verified a fresh Godot import, Dry Crossing (29 of 29), and the full First Steps journey (70 of 70) on that base before publication.
