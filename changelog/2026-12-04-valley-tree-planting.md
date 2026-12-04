# Eight plantable Valley trees

**Owner** Codex · **Status** Verified and user-approved.

First Steps players can choose any of the eight trees from Gear and plant one of each together in the Valley. Each player receives one seed of each of the seven newly plantable species once, including players with existing Valley saves. The existing starter Birch supply is three in a new save. One accepted planting spends one seed and awards the acting player 6 Colony Craft XP. Growth uses the existing 45- and 120-second landmarks and one live falling gold shower per tree. The authored woodland starts mature.

## Starting points

- [Approved growth garden](2026-12-04-tree-growth-garden.md) and [Birch planting prototype](2026-12-04-forked-birch-growth.md)
- [Item catalog and Gear inventory](../features/items/inventory/), [placement authority](../features/colony/colony_world.gd), and [Valley placement validation](../levels/first_steps/scripts/first_steps_placement_rules.gd)
- [Planting gameplay](../docs/gameplay/first-steps-colony-demo.md#planting-and-growth), [Colony Craft rules](../docs/player-skils/colony-demo.md) and [world time and LAN authority](../docs/references/world-streaming-and-time.md#authoritative-world-clock)

## Milestone checklist

- [x] Record the approved access, space, and experience-credit choices. The same 6 XP applies to every species and four accepted plantings can unlock the Trail Bench.
- [x] Add the seven stable seed IDs and player-facing Gear resources. Reuse the garden’s meshes and maturity cues with shared species definitions. Show the actual sapling in the placement preview, with the species’ reservation and plain rejection feedback.
- [x] Register the same seed definitions for host and LAN replicas. Record the grant with each player’s inventory so an old save receives the new seeds without overwriting stock, shortcuts, progress, or colony edits. Verify duplicate entry, spending and reopen, interrupted writes, and separate LAN inventories.
- [x] Verify placement through the normal First Steps Valley entry and Gear on desktop and simulated landscape touch. Establish eight simultaneously valid sites with reachable confirming positions, including the largest species. Protect the trail and water and keep authored mature trees and the existing colony route usable.
- [x] Advance and reopen a planted collection through the saved world clock. Verify a one-time gold shower per loaded tree at 120, and quiet mature reconstruction after unload/reopen. Check applicable regressions and pack dependencies. Capture the planted Valley collection for review.

## Dated record

**2026-12-04 · Approval and baseline.** The player approved the one-time starter grant for existing and new players, space for all eight together, and 6 XP per planted tree. The previously accepted Birch prototype and growth garden were synced with remote work and pushed to `main` as `88bed9a` and `9baa6da`. The new planting work starts at `9baa6da`.

**2026-12-04 · Implementation.** The [bonus seed catalog](../features/items/inventory/valley_tree_seeds.gd) connects seven distinct icons and carry models to the shared procedural growth definitions. The [placement preview](../features/colony/colony_placement_preview.gd) uses the sapling pose from each growth bake and the existing clearance rules. [ColonyWorld](../features/colony/colony_world.gd) writes each player’s grant marker alongside their inventory. If the inventory is full, successful planting or a later Valley entry can deliver the remaining seeds as slots open. The first-time grant adds no XP.

**2026-12-04 · Valley verification.** The [Valley roster play-through](../tests/test_first_steps_tree_roster.gd) entered through Title and Atlas, assigned each seed in Gear, and planted all eight in two rows with the existing trail open. Four plantings unlocked the Trail Bench at 24 XP, and the complete collection earned 48 XP. All trees reached the 45- and 120-second landmarks, each emitted one live shower, and the same placements reopened mature and quiet with the same XP and spent seed counts. The [authored grove check](../tests/test_procedural_grove.gd) confirmed its 12 mature trees, eight species, and 12 aligned trunk colliders. The Valley scene, clearing rules, and published mature meshes have no diff.

The roster play-through passed 64 keyboard, 64 controller, and 72 simulated landscape touch checks. The shared garden passed 137 checks, Birch growth passed 49, inventory core passed 26, world core passed 22, and the original Valley planting checks passed 22 keyboard, 22 controller, and 25 simulated landscape touch. The title, Atlas, and Gear regression passed. The full gameplay suite passed 412 checks. The Valley headless runs reported the same ObjectDB warnings at exit as the original planting checks. Each Windows Desktop and Android data pack loaded eight seed icons, carry scenes, growth meshes, and maturity effect dependencies in a macOS pack probe. Native Windows and physical Android play remain unverified.

**2026-12-04 · Save and LAN verification.** A copy of the pre-expansion `5568e8b` save passed 15 normal-entry checks over two launches. It retained the rooted young Birch, existing item quantities, Gear shortcuts, and skill progress and received one of each new seed on the upgrade. The [seed grant regression](../tests/test_valley_tree_seed_grants.gd) passed 23 checks, including failed write recovery, a full inventory receiving the remainder as space opens, replay protection, and a late LAN replica reading the host’s inventory and records. The two-client authority regression passed 26 checks.

**2026-12-04 · Review capture.** `eight-trees-in-the-valley.png` shows the new planting on both sides of the trail during its live gold shower. Captured at 1280 × 720 on Godot 4.7.2 with Metal Forward Mobile on Apple M1. The rendered Valley walkthrough passed 68 checks. Raw logs and captures are in `/tmp/chibi-valley-roster/`.

**2026-12-04 · Approval.** The player accepted the checkpoint and approved committing and pushing it to `main`.
