# Colony demo · 6. Planting and world saves

**Owner** Codex · **Status** Queued after hotbar and inventory · **Checkpoint** 6 of 11

Select a Forked Birch sapling and place it in the new clearing. It grows while the world runs and returns at the correct stage after leaving and reopening the world.

- [ ] Reuse the shared tree definition and native bakes from [tree authoring](2026-12-01-procedural-trees.md). Provide a small starter supply once per new demo save. Use the same selection → placement preview → confirm or cancel flow for mouse, controller, and touch. Reserve confirm for a deliberate action. Explain invalid ground, slope, occupied space, water, path clearance and unavailable inventory in the preview. [Placement rules](../docs/references/colony-building.md#preview-and-confirmed-validation)
- [ ] Make the loaded world the authority. Commit a validated placement and sapling debit together using a stable request ID. Save the object ID, versioned definition, seed, transform, chunk, and planted tick. Keep versioned world, player and inventory records through the same save boundary, separate from preference and wardrobe data. Invalid, repeated or stale requests must leave a consistent result. [World edits](../docs/references/colony-building.md#commit-player-edits) · [Current settings owner](../settings/game_settings.gd)
- [ ] Use one saved world clock that advances during active play, pauses with the game and stays put while it is closed. Flag the growth thresholds as demo tuning in data. Build the current age from saved timestamps when a chunk activates. Keep trees rooted, let future species opt in through item data, and keep the live tree independent of the inventory slot. [World clock](../docs/references/world-streaming-and-time.md#authoritative-world-clock)

**Acceptance.** Test a valid and invalid placement, cancel, stale confirmation, duplicated confirm, and return across the chunk boundary. Restart from the Atlas and verify the same tree, seed and inventory count. Use an isolated save and controlled ticks to prove stage changes. Record a rendered planting sequence and save/reopen regression.
