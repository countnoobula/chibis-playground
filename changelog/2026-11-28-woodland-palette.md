# First Steps woodland placement palette

**2026-11-29 · Owner** Codex · **Review** user-approved for publication on `main`.

The user asked to resume palette registration with flowers, plants, leaves, trees, and strawberries. Use the eight [updated tree models from the valley review](2026-11-28-first-steps-tree-placement.md). Their runtime assets and import files are now on `main` as of `ecf5a7f`.

Designers should be able to select woodland scenery by name and place it on First Steps terrain. Players should see the placed models when they enter the valley. The four strawberry models are scenery.

## Work and acceptance

- [x] Populate Flowers, Plants & Leaves, and Strawberries in `Data/scene_builder/scene_builder_database.tres` using the relevant woodland imports. Include the four decorative strawberries. Use display names that distinguish related models and use their authored scale and sensible terrain placement defaults.
- [x] Register the eight current trees under Trees using their imported UIDs. Make the tree entries scenery and leave the existing valley placements for the separate tree-placement checkpoint. Keep the retired ElderTree and the two retired moss models out of the palette. Include the local runtime tree assets and import companions when publishing.
- [x] Organize the First Steps categories in `Data/scene_builder/collection_names.tres`, grouping the six existing variants under Stones & Moss and retaining Gameplay Balance Beam. Update `Data/scene_builder/README.md` with the categories and placement instructions. The existing Scene Builder plugin supports the grouping on Godot 4.7.
- [x] Check exact coverage for the requested catalog, UID resolution, and the existing moss and beam settings. Load the checked-in editor palette resource and place all new entries on Terrain3D with the Scene Builder placement action in a disposable valley copy. Save and reopen it, launch through Title → Play → Atlas, and verify the placed assets and materials from an exported pack. Record the captures, tests, renderer, and any issue for review.

## Dated record

2026-11-28 · Inspected the manifest, editor database, palette names and First Steps scene. The manifest lists 69 models. The palette currently offers Moss Boulder and Balance Beam. The working tree includes concurrent edits to First Steps Valley. Next action is user approval before implementation. Verification, user review and approval commit/push are pending.

2026-11-28 · All three woodland prop art checkpoints are approved and published. The user asked to resume the palette and called out flowers, plants, leaves and strawberries. Audited the current database and confirmed it offers three Moss Boulders, three Moss Mounds and Balance Beam. All 69 manifest scenes have distinct Godot import UIDs. The proposed expanded palette keeps the six approved variants and provides four decorative strawberry models. Awaiting approval of the updated palette plan before editing the database.

2026-11-29 · The user asked to finish adding flowers, plants, leaves, trees, and strawberries. The current working manifest has 66 entries. The checked-in palette still has the six approved moss variants and Balance Beam. All eight updated tree GLBs are present in the workspace and used by the valley tree-placement work. The plan now targets the requested groups and includes those eight models without changing their valley placements. Awaiting approval before editing the palette.

2026-11-29 · The user approved the expanded palette and requested Luna Max subagents and in-game captures. One subagent owns the catalog resources and another is auditing the eight tree assets. Use a disposable valley copy for the review placements.

2026-11-29 · Added 14 flowers, 9 plants and leaf props, 4 decorative strawberry models, and 8 updated trees. Preserved the six moss entry settings and the Gameplay Balance Beam. The tree dependency audit identified eight GLBs, eight `.glb.import` sidecars, and `import_approved_tree.gd` with its `.uid` to carry at publication. The shader and bark texture are already tracked. The production valley scene is outside this change.

2026-11-29 · Verified the six collections and 42 unique UIDs in `tests/test_scene_builder_collection.gd` (227 checks). Terrain placement passed 18 checks. The gameplay suite passed 387 checks against isolated `07b0a92`. In that checkout, placed all 35 new entries against Terrain3D collision through the plugin's placement action, saved the disposable valley, and reopened it through Title → Play → Atlas. Captured each selected asset with the other review samples hidden to keep it readable, using Godot 4.7.2 Forward Mobile on Windows Vulkan at 1280 × 720. Review sheets: [Flowers](../source_art/FirstStepsMossReview/FirstSteps-Palette-Flowers.png), [Plants & Leaves](../source_art/FirstStepsMossReview/FirstSteps-Palette-PlantsLeaves.png), [Strawberries](../source_art/FirstStepsMossReview/FirstSteps-Palette-Strawberries.png), [Trees](../source_art/FirstStepsMossReview/FirstSteps-Palette-Trees.png).

2026-11-29 · Exported the disposable Windows Desktop build and replayed Title → Play → Atlas from its `.pck`. The test build reopened all 35 placements with mesh bounds in both headless and Forward Mobile launches and generated 35 rendered frames. The capture and export harnesses are confined to the disposable checkout. Palette files, test, and captures are ready for review before publication.

2026-11-29 · The user requested a dedicated commit and push of the reviewed palette. Its eight tree dependencies and the later leaf and strawberry art updates are already on `main`. Publish the palette resources, documentation, tests, and review captures.

2026-11-29 · Rechecked the scoped palette against `ecf5a7f`, including the published tree runtime assets and revised bridge and strawberry models. All 227 collection checks and 18 terrain placement checks passed.
