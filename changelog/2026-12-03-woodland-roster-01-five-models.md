# First Steps woodland replacement · 1. Five-model art review

**Owner** Codex · **Status** User-approved and verified with the production bakes · **Checkpoint** 1 of 3

Chibi should recognize the five remaining trees by their branch form and foliage from the same ground-level camera used for the approved reference trees. Berry Rowan has a light crown, compound leaflets and visible warm fruit. Broad Elder has wide low boughs and pointed compound foliage. Leaning Creek Tree has a substantial sweeping trunk, opposing roots and rounded alder leaves. Tiered Hazel shows staggered boughs and heart-shaped leaves. Weeping Willow hangs in leafy curtains with gaps between them.

## Starting points

- The user approved and published the first three-tree polish in `e9809bc` on `origin/main`. [First three trees and verification](2026-12-01-procedural-trees.md#2026-12-03--checkpoint-4-art-and-authoring-revision)
- The remaining five have older native seed-11 mature bakes and are already present in the streamed mixed grove. Their original art and the approved models are the comparison baseline. [Original grove record](2026-12-02-procedural-trees-grove.md) · [Approved Blender art](2026-11-28-first-steps-tree-collection.md)
- The full replacement covers 18 authored imported placements. The user asked to review these five first. Use scratch output until that review. Scene Builder authoring and live placement are later checkpoints. Authoring controls are planned for the editor, and the existing planted-birch save and runtime bake contract carry through the rollout.

## Work and acceptance

- [x] Extend the existing versioned native baker with seeded roots, wood and species-specific foliage. Each candidate has a grounded origin, its expected species, seed and stage, independent season and wind data, and two native surfaces. Legacy presets and the three published detailed species retain their geometry and metadata.
- [x] Render shared-scale procedural and approved galleries in Godot Forward Mobile. Add front and player-eye views that show bark, roots, leaf shapes, fruit and crown structure. Compare the matched background and check that the foliage joins the branch network. Record renderer, resolution, screenshots and remaining art differences.
- [x] Repeat the five candidate bakes and compare geometry, normals, UVs, wind and metadata. Record triangle counts and inspect player-eye scale and root contact while the normal Rooftop fixture loads from Title and Atlas. Keep the existing user-approved save and authored level paths available for the next checkpoint.
- [x] Record the user's art review before accepting production bakes.

## Dated record

**2026-12-03 · Approval and baseline.** The user accepted the three-tree result, authorized its commit and push, and approved the full roster replacement plan. Remote `origin/main` resolved to `e9809bc1b39b47a01776eb36f7dac253d05549ba` after push. The user asked to review the five models when ready. GPT-6 Luna Max agents own wood and baker integration, foliage, and the art fixture. The lead owns the comparison, deterministic verification and user handoff.

**2026-12-03 · Candidate implementation.** The [baker](../tools/trees/bake_trees.gd) uses the version-2 path for the five new [presets](../tools/trees/presets/) and keeps the legacy path available for version 1. [Wood geometry](../tools/trees/tree_wood_geometry.gd) adds species-specific curved branches and grounded root flares. [Foliage geometry](../tools/trees/tree_canopy_geometry.gd) adds compound leaflets on Rowan and Elder, rounded alder leaves, layered Hazel leaves, drooping Willow sprays, and visible red fruit on Rowan. The project’s existing woodland shader supplies per-tip movement and seasonal previews. The candidate bakes live in `/tmp/chibi-roster-review.qilxZH/art-review-bakes/`. The existing published meshes, level placements and palette remain the production baseline during review.

**Verification.** On Apple M1 with Godot 4.7.2 and Metal Forward Mobile at 1280 × 720, the [review fixture](../tests/test_procedural_roster_review.gd) passed 152 rendered checks and 143 headless checks with the repeat directory. It enters Rooftop from Title and Atlas and checks trunk contact, clearance, ground seating, independent seasonal previews and visible tip motion. Two independent seed-11 bakes matched geometry, normals, UVs, wind, metadata and materials for all five. Seed 29 changed all five wood meshes. The seven published three-tree bakes and the five archived version-1 presets reproduced their prior geometry and materials. The rendered fixture logged one existing Godot exit cleanup warning.

| Mature seed 11 | Wood triangles | Foliage triangles |
| --- | ---: | ---: |
| Berry Rowan | 2,004 | 18,840 |
| Broad Elder | 2,880 | 20,448 |
| Leaning Creek Tree | 2,008 | 11,120 |
| Tiered Hazel | 2,328 | 6,400 |
| Weeping Willow | 3,348 | 14,144 |

**Art review.** Captures are in `/tmp/chibi-roster-review.qilxZH/art-review/`. The two overview files are `five-candidates-front-calm.png` and `five-approved-front.png`. Each species has a matched front and a player-eye comparison. The Rowan clusters now read as red fruit. Rowan, Elder and Willow still show more gaps in their crowns, and the procedural bark and roots are more angular than the approved models. The user approved the five models and asked to continue with the roster plan.

**2026-12-03 · Production bakes.** The five canonical seed-11 mature resources match the reviewed scratch geometry, metadata and materials. The canonical review fixture passed 143 checks. The regenerated [mixed grove](../levels/first_steps/chunks/colony_clearing/first_steps_mixed_grove.tscn) updates the five culling bounds with its placements, collision shapes, and scene node IDs preserved. The same 1280 × 720 Apple M1 Metal Forward Mobile view drew 396 calls before and after, with 821,315 visible primitives after the five-tree update versus 723,863 before (+13.5%). All 12 grove roots and trunk rays passed. The existing authored GLB placements and Scene Builder entries carry forward to their respective checkpoints.
