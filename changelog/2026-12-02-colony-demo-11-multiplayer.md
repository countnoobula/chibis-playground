# Colony demo · 11. Multiplayer readiness

**Owner** Codex · **Status** Queued as an integrated check · **Checkpoint** 11 of 11

Design the demo so players can eventually share a world and each keep their own inventory and skills. One authority decides accepted actions and distributes current state. No gameplay networking path is present in the starting project.

## Requirements from the first checkpoint

- [ ] The solo adapter and a future network adapter enter the same world command path. A trusted session resolves the acting player independently of request data. The host validates identity, current reach and context, permissions, inventory, occupancy, and expected revisions as appropriate. Request IDs are scoped to the player and world. Record accepted outcomes alongside the affected records so retries after a host restart are safe.
- [ ] Use serializable versioned snapshots and accepted change records with stable IDs, world tick and revisions. Keep private player data scoped to its owner and distinguish shared placement, occupied space, clock and villager state from personal inventory and XP. Define how stale changes are dropped and a missing revision prompts a fresh snapshot. The host owns authoritative simulation, even when clients load different views. Tree bakes, presentation, camera, hotbar and Pip rebuild locally from their inputs.
- [ ] Keep responsibilities out of UI signal handlers. A bind or reconnect provides the current snapshot followed by ordered results. A client can show a preview or pending state immediately. Shared writes, material cost, job progress and XP occur on accepted operations. Store contribution identity so future co-op credit policies can be implemented without sharing awards by accident. [Colony authority](../docs/references/colony-building.md#commit-player-edits) · [Godot multiplayer](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html)

## Integrated check

- [ ] Build a headless harness with two independent client adapters and one real demo authority behind an in-process message boundary. Submit simultaneous attempts to take the same resource and occupy the same footprint. Check that one wins, the losing client's inventory and XP are unchanged, and one accepted retry is safe across host reload. Test an unauthorized request, duplicated or stale deliveries, and old snapshots in reordered arrival.
- [ ] Give clients different active chunk sets. Confirm shared committed edits appear when they subscribe and private inventory and XP remain isolated. Late-join or reconnect one client, resend a pending action, and confirm snapshot state, tree growth and villager delivery after reopening the host world.
- [ ] Run the normal solo flow again through the same authority and preserve its save and input behavior. Record harness inputs and outcomes, host state version and covered operations. Advance under the [execution plan](2026-12-02-chibi-expansion-execution.md) and report readiness evidence with the final commit.

**Acceptance.** The two clients agree on shared results, keep separate private records, and recover without duplicate world edits, costs, delivery or credit. This checkpoint exercises authority and state synchronization contracts in a harness. A lobby, actual network sessions, and remote traversal synchronization remain future scope.
