# Eight-species tree growth garden

**Owner** Codex · **Status** User-approved and verified.

The player can review all eight trees in one test garden. Every tree extends its trunk and branches and develops its own canopy continuously. The young landmark is 45 active seconds and maturity is 120. When a tree reaches maturity live, its own canopy releases a single gold shower that falls to the ground. The user chose a test garden ahead of introducing new seeds into the Valley and asked that the existing woodland start mature.

## Starting points

- [Forked Birch continuous growth and maturity cue](2026-12-04-forked-birch-growth.md) and [native tree roster](2026-12-02-procedural-trees-grove.md)
- [Native tree baker](../tools/trees/bake_trees.gd), [species presets](../tools/trees/presets/), and [procedural tree feature scene](../features/trees/procedural/procedural_tree.tscn)
- [Colony placement view](../features/colony/colony_placement_view.gd), [authoritative world clock](../docs/references/world-streaming-and-time.md#authoritative-world-clock), and [Scene Builder catalog](../Data/scene_builder/README.md)

## Garden checklist

- [x] Record the user’s scope and timing decisions. Extend native Godot bakes and reuse the existing placement view and falling glints.
- [x] Bake and reload the seven remaining trees. Check seeded vertex and canopy correspondence across ages, preserve the published mature shape, and sample each species’ sparkle origins offline. Record commands, results, and limits.
- [x] Assemble a playable garden for Forked Birch, Hollow Oak, Woodland Fir, Berry Rowan, Broad Elder, Leaning Creek Tree, Tiered Hazel, and Weeping Willow. Use one isolated clock. Allow a reviewer to replay growth and watch a live maturity cue without changing the Valley save.
- [x] Verify the native bakes, fixture entry, ages and cues for the full roster, quiet already-mature reconstruction, and normal Title-to-game entry. Check that the existing woodland loads its mature assets and the existing birch save and planting route still work. Capture comparable views in Godot 4.7.2 Forward Mobile and record any platform gaps.
- [x] Present the garden and capture for review. The user accepted the garden and requested a separate Valley planting milestone.

## Dated record

**2026-12-04 · Approval.** The user confirmed the eight-species test garden, the existing mature woodland, the 45- and 120-second landmarks, and a one-off shower from each canopy to the ground. `5568e8b` on `main` is the Git baseline. The working tree already contains the verified Birch growth and falling-glint prototype, which supplies the starting implementation for this garden.

**2026-12-04 · Implementation.** The [garden scene](../levels/rooftop_gym/fixtures/tree_growth_garden/tree_growth_garden.tscn) uses the [ordered roster](../features/trees/procedural/growth/tree_growth_garden_roster.tres), the shared placement view, one in-memory colony clock, and a floor collider for the glints’ landing rays. Run the current scene in Godot to view the plots, focus a species, sample an age, or replay that tree’s live maturity. Scene Builder lists it under Gameplay. The seven new seed-11 growth bakes preserve mature triangle correspondence, vary the branch and canopy proportions by age, and open permanent foliage groups on their original paths. The shared sparkle scene reads 14 offline mature foliage vertices for each new species. Birch uses its existing baked growth and scene-authored cue.

From the Godot project root, substitute any of the seven new species’ preset names for `hollow_oak` to rebake its resource:

```sh
godot --headless --path . --script res://tools/trees/bake_trees.gd -- --growth-morph true --preset res://tools/trees/presets/hollow_oak.json --seed 11 --output res://features/trees/procedural/baked/hollow_oak_11_growth.res
```

**2026-12-04 · Verification.** All seven regenerated growth bakes reproduced their previous hashes, and the Birch bake matched its earlier hash. The native roster audit loaded all eight meshes. Mature vertex positions, indices, UVs, and vertex colors match the published mature bakes. The maximum normal delta after Godot repacking is below 0.00013. The [roster regression](../tests/test_tree_growth_garden_roster.gd) passed 122 checks, including reconstruction from a standard planting record and quiet mature reopen. Independent garden checks confirmed all three ages, eight simultaneous live cues at age 120, no repeats or cues when loading the mature sample, and a focused replay for the selected species. The Windows Desktop and Android data packs both passed those checks on macOS. The existing mature grove scene and mature mesh files have no diff. The normal Valley route loaded all 12 mature trees with grounded roots and reachable trunk collision. Normal Title and Atlas navigation launched both existing levels. The Birch growth, planting, and tree pipeline regressions passed 49, 22, and 83 checks. Native Windows and physical Android rendering remain unverified.

**2026-12-04 · Captures.** Godot 4.7.2, Apple M1, Metal Forward Mobile, 1280 × 720, using the silent audio driver. The overview recorded each of the eight showers starting once at 120 and finishing. The close replay recorded the same event for Weeping Willow. `tree-growth-garden.mp4` is 18.92 seconds at 24 fps. `eight-species-growth-comparison.png` contains the matched stage views at 0, 45, and 120 seconds. Capture and test logs are in `/tmp/chibi-tree-growth-garden/`.

The full gameplay suite passed 405 checks and reported its existing exit-time ObjectDB and resource-use warnings. The final fixture passed a repeat of the focused garden checks after removing unused UI state.

**2026-12-04 · Review.** The user accepted the rendered garden and asked to make the eight species plantable in the Valley. Valley seed access and ground reservation are a separate milestone.
