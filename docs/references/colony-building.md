# Colony building

First Steps accepts planting, supply-bin and Trail Bench construction through its hotbar and preview. The world saves each placement and its material debit together and restores placements by chunk. [Scene Builder](../../Data/scene_builder/README.md) remains the editor placement catalog and [Terrain3D region data](../../levels/first_steps/terrain/README.md) holds designer-authored terrain. The [loaded colony world](../../features/colony/colony_world.gd) owns the durable game edits. [Planting verification](../../changelog/2026-12-02-colony-demo-06-planting.md)

## Shared definitions and eligibility

Give each reusable placeable or plant a stable definition ID and a shared feature scene. Keep the Scene Builder catalog for editor placements. Build player-facing options from the same reusable definitions plus the current player's unlocks, available materials, and colony permissions. A palette entry by itself does not grant a player permission or unlock.

Definitions should include the feature scene, footprint and clearance data, allowed terrain surfaces, material costs, upgrade paths, and planting or growth parameters where needed. Keep definitions editable and versioned so designers can review changes without changing player records.

## Preview and confirmed validation

The preview should use cached definitions, terrain samples, and nearby occupancy to draw a light ghost. It should explain a known restriction when possible. Previewing consumes no materials, changes no world state, and grants no activity XP.

On confirmation, validate the current terrain surface and slope, world bounds, object footprint and clearance, required unlocks, material quantities, and current permissions. Recheck all values at commit time because the preview can become stale while another action changes the world or inventory.

## Stable world edit records

Store player edits as durable data keyed by stable chunk and object IDs. Keep each accepted operation under its own stable edit ID. A record can identify the definition, world transform, actor, expected object revision, upgrade state, and world timestamp. Persist plain data rather than a scene instance or node reference.

Layer these records over the level's authored chunk data. Placement and planting create an object ID. Upgrade and move operations update that same object ID. Removal records a tombstone so the authored object stays removed when the chunk returns. A move across a chunk boundary preserves the object ID and updates its chunk membership in the same commit.

## Commit player edits

Confirmation runs through one logical transaction. Material debit, the durable world edit, and any activity completion credit succeed together or leave the saved state unchanged. The local world service owns this transaction. First Steps pickup uses the same authority for source stock, inventory, and activity credit. The tested peer adapter resolves the acting player from the bound connection and sends the same commands to the host. Scope replicated views to the current owner and subscribed cells. [Multiplayer authority record](../../changelog/2026-12-02-colony-demo-11-multiplayer.md)

Use the edit ID as an idempotency key. A repeated accepted request returns its recorded result and cannot place a second object, spend materials twice, or grant XP twice. Check an expected object revision before applying an upgrade, move, or removal. A stale revision, newly occupied footprint, missing material, changed unlock, or revoked permission returns a rejection reason and leaves the world, materials, and XP unchanged. Competing requests for one object resolve through the authoritative revision check.

If the save spans separate world, inventory, and player records, include a recovery strategy for interrupted writes. A transaction journal is one option. Give the builder and each edit author stable player IDs for attribution. Track those IDs separately from colony permissions so builder credit does not grant edit permission.

When a committed edit awards an activity, use its stable completion identity and follow [activity progression](activity-progression.md#stable-completion-credit). The co-op rule for assigning completion credit remains open there.

## Shared world time and chunk return

Store a plant's start time using the [authoritative world clock](world-streaming-and-time.md#authoritative-world-clock). Derive growth from that timestamp and the shared clock when a chunk loads or receives its scheduled simulation work. Unloaded chunks do not keep private clocks. Saving and returning to the same chunk yields the same object ID and the same growth stage for the same world time.

For example, place a planter and plant a seed. Leave the chunk, advance world time, and return. Check that the planter retains its ID and the crop derives its new growth stage from the planting timestamp. Retrying the planting edit returns the original result with one seed spent and one award. After a move succeeds, a second move based on the planter’s old revision must be rejected.

## Open decisions

The rule for shared work credit in co-op still needs a decision. Preserve the actor and completion IDs in each accepted edit so the rule can be applied consistently after it is set.

Player terrain deformation is also open. Decide how sculpting and texture-paint edits compose with the authored Terrain3D region files, save as chunk deltas, and interact with undo and conflicting edits before exposing those tools to players.

## Inspirations

These pinned upstream references inform the future defaults. Chibi keeps its own IDs, rules, and acceptance checks.

- [Sandbox patterns at the pinned upstream revision](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-genre-sandbox/SKILL.md) inform dirty-chunk updates, saved world deltas, and host-side placement validation.
- [Survival patterns at the pinned upstream revision](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-genre-survival/SKILL.md) inform data-driven recipes, resource definitions, and chunk-aware world work.
- [Save and load systems at the pinned upstream revision](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-save-load-systems/SKILL.md) inform versioned data, validation, and recovery after interrupted writes.
- [Resource data patterns at the pinned upstream revision](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-resource-data-patterns/SKILL.md) inform reusable feature definitions and per-object state.
- [Godot runtime file loading and saving](https://docs.godotengine.org/en/stable/tutorials/io/runtime_file_loading_and_saving.html) documents runtime persistence considerations.
