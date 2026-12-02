# Colony demo · 11. Multiplayer readiness

**Owner** Codex · **Status** Verified · authorized in the upfront plan · **Checkpoint** 11 of 11

Design the demo so players can eventually share a world and each keep their own inventory and skills. One authority decides accepted actions and distributes current state. The checkpoint provides an in-process authority and state synchronization contract.

## Requirements from the first checkpoint

- [x] The solo adapter and a future network adapter enter the same world command path. A trusted session resolves the acting player independently of request data. The host validates identity, current reach and context, permissions, inventory, occupancy, and expected revisions as appropriate. Request IDs are scoped to the player and world. Record accepted outcomes alongside the affected records so retries after a host restart are safe.
- [x] Use serializable versioned snapshots and accepted change records with stable IDs, world tick and revisions. Keep private player data scoped to its owner and distinguish shared placement, occupied space, clock and villager state from personal inventory and XP. Define how stale changes are dropped and a missing revision prompts a fresh snapshot. The host owns authoritative simulation, even when clients load different views. Tree bakes, presentation, camera, hotbar and Pip rebuild locally from their inputs.
- [x] Keep responsibilities out of UI signal handlers. A bind or reconnect provides the current snapshot followed by ordered results. A client can show a preview or pending state immediately. Shared writes, material cost, job progress and XP occur on accepted operations. Store contribution identity so future co-op credit policies can be implemented without sharing awards by accident. [Colony authority](../docs/references/colony-building.md#commit-player-edits) · [Godot multiplayer](https://docs.godotengine.org/en/4.7/tutorials/networking/high_level_multiplayer.html)

## Integrated check

- [x] Build a headless harness with two independent client adapters and one real demo authority behind an in-process message boundary. Submit simultaneous attempts to take the same resource and occupy the same footprint. Check that one wins, the losing client's inventory and XP are unchanged, and one accepted retry is safe across host reload. Test an unauthorized request, duplicated or stale deliveries, and old snapshots in reordered arrival.
- [x] Give clients different active chunk sets. Confirm shared committed edits appear when they subscribe and private inventory and XP remain isolated. Late-join or reconnect one client, resend a pending action, and confirm snapshot state, tree growth and villager delivery after reopening the host world.
- [x] Run the normal solo flow again through the same authority and preserve its save and input behavior. Record harness inputs and outcomes, host state version and covered operations. Advance under the [execution plan](2026-12-02-chibi-expansion-execution.md) and report readiness evidence with the final commit.

**Acceptance.** The two clients agree on shared results, keep separate private records, and recover without duplicate world edits, costs, delivery or credit. This checkpoint exercises authority and state synchronization contracts in a harness. A lobby, actual network sessions, and remote traversal synchronization remain future scope.


## Dated record

**2026-12-02 · Implementation.** Started from `9ceb9d1` on `main`. Luna High added the atomic pickup operation and exercised the command boundary with two logical clients. First Steps registers the pebbles and wood bundle with stable source IDs and validated reach from the host's runner body. Pickup persistence commits source stock, that player's inventory, XP, and the accepted result together. The source view and carry feedback react after the save succeeds. Cached receipts replay without applying changes again. The save schema remains version 1 and accepts older source ledgers without a receipt or source-record map.

The [host adapter](../features/colony/session/colony_command_host.gd) binds peer IDs to registered actors and routes pickup, placement, Fern orders, and cancellation to [ColonyWorld](../features/colony/colony_world.gd). The transport supplies authenticated peer identity and interest. A claimed actor field in the intent has no effect. The [client cache](../features/colony/session/colony_client_state.gd) consumes version 1 packets, with a connection epoch and monotonic revision per peer. A fresh snapshot includes the host tick, subscribed cells, and only the owner’s inventory and progression. Subscribed cells expose placements, source counts, and relevant villager work and bin stock. Each subsequent patch names its base revision and replaces changed sections. An old packet drops, and a missing revision requires a fresh snapshot. Save data and replay receipts stay on the host.

Godot Variant byte encoding with objects disabled covers stable IDs and positions. A future network implementation needs transport authentication, dispatch on the host simulation thread, per-peer reach context, and a shared streamer interest set. The production solo game and headless harness share the world commands. The harness uses deterministic placement and reach fixtures, while the solo Atlas route checks actual Terrain3D, collision and input.


**2026-12-02 · Verification.**

- [Two-client harness](../tests/test_colony_two_client.gd), 26 checks passed. Both clients serialize and apply scoped packets, compete for the last item and the same footprint, survive stale and missed packets, change cell interest and reconnect. Same-turn losers keep their own inventory and XP. A host restart replays the accepted pickup, planting, bin and order IDs. Growth and the in-flight job resume from the saved tick. A second reopen retains one delivery and both private records.
- [Atomic source authority](../tests/test_colony_source_authority.gd), 16 checks passed. Includes failed-write isolation, actor reach, revision checks, post-save feedback, replay after removing a source view, and migration from a pre-checkpoint save. Existing progression authority passed 15 checks.
- The normal Title → Atlas solo loop passed 29 headless checks and 33 at 844×390 simulated landscape touch on Godot 4.7.2 Forward Mobile/Metal 4, Apple M1. The streamed clearing passed 34 checks, the gameplay suite passed 395, and the default-clock desktop and simulated-touch menu flows passed. The matched desktop and touch captures are in the [preceding checkpoint](2026-12-02-procedural-trees-grove.md).
- The Windows project pack reopened on the Mac and passed the same 26 two-client checks and 29 solo checks using external harness scripts. The Android project pack contains the new adapter and pickup scripts. Matching native export templates and an Android device were unavailable. Windows native and Android device play remain open.

Upfront authorization covers this checkpoint and push. This closes the 11 core checkpoints. The [map expansion](2026-12-02-first-steps-map-expansion.md) is deferred while the physical-device terrain budget is open.
