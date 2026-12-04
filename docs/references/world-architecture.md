# World and scene architecture

This reference records current ownership boundaries for Chibi's world, colony, and actor systems, then gives defaults for systems that are not implemented yet. First Steps already has a saved colony authority, a solo-first LAN host and guest path, persistent planting, and Fern's gather job. The [reopened checkpoint record](../../changelog/2026-12-02-godot-master-chibi-architecture.md#reopened-checkpoint--2026-12-03) tracks the current typed-result work.

## Ownership map

| Owner | Owns | Contract |
| --- | --- | --- |
| Input and presentation | Input interpretation, placement preview, focus, HUD, sound, and pending feedback | Convert desktop and touch input into the same typed intent. Presentation may preview and request work, but does not authorize or commit it. |
| Actor controller | One actor's motion, current activity, expression arbitration, and locally accepted job state | Expose typed commands such as `request_move_to()` or `request_expression()`. Report outcomes such as arrival, blockage, and interruption. A job asks the movement owner to act; it does not mutate movement internals. |
| Loaded world session | Shared world clock, world edits, occupancy, persistent worker jobs, and operations spanning world and player records | `ColonyWorld` is the First Steps authority in solo play and on the LAN host. A guest has a read-only replica and submits intent through the host adapter. The host resolves the actor from its peer binding and invokes the same world command methods. |
| Player record | Inventory and progression for one stable player ID | The world operation applies material debit and eligible credit together with its world edit. Other players cannot write this record by editing a view or sending a client-provided identity. |
| Chunk view | Live nodes and local presentation for one loaded area | Rebuild from authored placements plus current world records. It may unload and reload without changing durable state. |
| Authored definitions | Shared feature scenes and designer-authored parameters | Supply reusable, versioned definitions. Chunks own placements and local tuning. Runtime edits are saved as records or deltas, not mutations to shared definitions. |
| App-lifetime services | Application concerns such as user preferences | Use an Autoload only when the lifetime and responsibility are truly application-wide. `GameSettings` is an existing example; it is not a substitute for a loaded-world authority. |

The loaded world, not the current chunk node tree, owns shared truth. A node represents a live view or behavior. Persist stable IDs and plain data; rebuild scene instances from that data. The shared world clock is the source for time-based growth and schedules, including while chunks are unloaded. An editor preview evaluates a chosen time without advancing the live clock. See [world streaming and time](world-streaming-and-time.md) and [world authoring](world-authoring-and-editor.md).

## Local scene communication

Use **Signal Up, Call Down** as a local scene convention, with ownership more important than node-tree shape:

- A scene owner or coordinator injects the references a reusable child needs, then calls typed methods to request work. The child does not find its world with `get_parent()` or a hard-coded ancestor path.
- A child emits a typed signal for an outcome it owns. A common owner wires sibling observers when they need that fact.
- A reusable scene does not discover its environment through hard-coded ancestor paths. Pass the needed reference, data, callable, or NodePath from its owner.
- A signal is an in-process notification. It does not validate input, commit a transaction, guarantee delivery to a future subscriber, or cross a network boundary.
- Keep required writes on an explicit command API. Use signals to let HUD, audio, and other observers react after the owner has resolved the command.

This describes responsibility, not a ban on every child-to-owner method call. “Signal Up” and “Call Down” describe who owns the relationship, not a requirement that a signal literally travel one node level. Prefer a signal for an outcome that observers may independently present. Prefer an explicit call to an injected service for a command, query, or operation that returns a result. Avoid circular signal graphs; introduce a coordinator that owns the interaction.

Use scene-scoped signal connections for scene-scoped facts. A global bus is appropriate only for facts whose observers and lifetime genuinely span scenes. For a loaded-world event, the world session can publish a typed, scoped fact; chunks and HUDs subscribe while their views exist. Do not use a global signal bus as the storage layer or as a replacement for a queryable snapshot.

Godot signal delivery is local and synchronous by default. `CONNECT_DEFERRED` schedules the callback for idle time; it does not make a command transactional or persistent. Choose deferred delivery for a concrete tree or physics timing need, not to hide an ownership or initialization bug. See the Godot 4.7 [scene organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/scene_organization.html), [Signal](https://docs.godotengine.org/en/4.7/classes/class_signal.html), and [Object connection flags](https://docs.godotengine.org/en/4.7/classes/class_object.html#enumerations) references.

## State snapshots and notifications

A notification says that an owned state changed. It is not the state itself. Keep the current owner queryable through a snapshot or read API, then use a signal to prompt views to refresh. A late subscriber must be able to recover by reading current state; it cannot depend on an earlier signal being replayed.

When binding or reconnecting a view:

1. Resolve the current owner and read its snapshot, including a stable revision or sequence when the data can change concurrently.
2. Subscribe to scoped changes and apply only changes newer than the snapshot. If the contract cannot close the read/subscribe race atomically, subscribe first, buffer changes, read the snapshot, then apply newer revisions.
3. On a revision gap, invalid owner, or stale view, request a fresh snapshot instead of guessing missing state.
4. Disconnect from a previous emitter when retargeting, and release view-owned observers when the view unloads. A late subscriber must never need an old signal to reconstruct the world.

Godot drops a connection when the connected Callable's object is freed. Rebinding to a different still-live emitter is a separate lifecycle event: explicitly disconnect the old connection, guarding with `is_connected()`. Capturing lambdas have their own captured references and are harder to inspect and clean up; prefer named methods for persistent scene wiring, or retain and disconnect the exact Callable when its owner changes. `CONNECT_REFERENCE_COUNTED` permits repeated identical connections and decrements on disconnect; it is not a general leak fix. Avoid duplicate connections and use `CONNECT_ONE_SHOT` only for genuinely one-time listeners. These are local signal rules, not network reliability guarantees.

## Authority and multiplayer contract

Keep the operation API independent of scene nodes and transport. First Steps uses one world operation path for the solo player and LAN guests. In solo play, the local process hosts `ColonyWorld`. On LAN, `ColonyCommandHost` maps an admitted peer to its registered actor and invokes that same world authority; a guest's claimed player ID is not authoritative. The guest replica is read-only. LAN packets and command intents are serialized data and are validated separately from local scene signals.

For a durable operation, define:

- Stable world, player, actor, target-object, and request/edit identities. Scope a request ID to the world and acting player.
- The inputs and validation context: current reach, terrain, permissions, unlocks, inventory, occupancy, and expected object revision where relevant.
- A typed result for accepted or rejected work. The reopened checkpoint gives placement the `ColonyPlacementResult` type and Fern gather-order and cancellation commands the `ColonyGatherJobResult` type. Their `to_dictionary()` form is used at save-receipt and LAN boundaries. Other command APIs still return `Dictionary`; do not assume they have been migrated. A rejection includes a reason and makes no partial durable writes.
- An idempotency rule: retrying an accepted request returns its recorded result and cannot repeat the debit, placement, delivery, or credit.
- A commit boundary for every record that must change together. If storage spans files, specify crash recovery or a journal before relying on atomicity.
- A versioned snapshot and ordered accepted change records for client views. Private inventory and progression stay scoped to their player. Shared placements, occupancy, clock, and villager state are published as shared world state.

The LAN command adapter is a transport boundary. Validate every request on the host and publish accepted state after commit. A guest may show a local preview or pending indicator, but it does not announce durable success before the host result. Serialize typed placement and job results to dictionaries at that boundary. Scene-tree signals can refresh local views after the local owner commits; they do not replace host validation, serialization, revision handling, or persistence.

## Worked example: planting

1. Desktop or touch input confirms the same placement preview. `FirstStepsColonySession` injects `ColonyWorld` into the preview. The preview calls `request_placement()` with the local actor ID, stable request ID, selected item, target, and expected inventory revision. A LAN guest sends a serialized intent; the host resolves the actor from its admitted peer.
2. `ColonyWorld` validates actor reach, the current terrain and occupancy, the selected definition's unlock, available materials, and inventory revision. It stages the placement record with the current world tick, material debit, receipt, and any eligible activity credit in the same saved snapshot. General edit permissions remain a design requirement for systems that add them; they are not a current placement check.
3. On successful write and inventory installation, the world emits `placement_committed` for local views and returns a `ColonyPlacementResult`. A rejection such as stale inventory, occupied target, or save failure returns a reason without exposing a committed placement. Retrying the same actor/request/payload returns the saved result as replayed; it does not write or signal a second placement.
4. A current chunk observer can update its placement view and the HUD can refresh player state after the owner resolves the command. Those callbacks present the result; they do not authorize it or perform required writes.
5. A chunk that loads later reads `placements_for_cell()` and builds the view from the saved record. Its growth derives from `planted_tick` and the current shared tick. A LAN guest rebuilds from a fresh host snapshot and ordered revisioned patches; it does not need the original planting signal.

The local `placement_committed` event carries the committed record with stable IDs and its planted tick; it does not carry a revision. The LAN packet has its own base and current revisions for snapshot/patch ordering. Do not put transaction-critical logic only in a signal callback: callback order and view lifetime must not decide whether the edit, inventory cost, or reward is saved. See the [runnable Godot signal example](../../.agents/skills/godot-master/scripts/signal_architecture_signal_up_call_down_pattern.gd), which exercises intent → command → state → outcome and a late snapshot read.

## Existing Chibi seams

- `FirstStepsValleyController` passes a level-owned area heading through `TouchControlsHUD.bind_journal_level_progress()`. The loaded `ColonyWorld` records each authored source's remaining quantity alongside player inventory. `FirstStepsColonySession` rebuilds pickup and placement views when a chunk returns.
- `ParkourController` owns a per-actor inventory and six shortcuts. Gear, the gameplay hotbar, and carry visuals read those records. A world pickup offers its items to the actor inventory, subtracts the accepted count, and reports the accepted pickup. The First Steps save boundary includes the inventory revision, quantities and shortcut IDs.
- `ParkourController` owns motion and exposes typed request methods such as `request_jump()`. Keep movement state transitions and physics inside that controller.
- `ExpressionDirector` owns request handles, priority arbitration, and timed release for runner expressions. The shared local-player HUD exposes [Expressions](../gameplay/expressions.md) and sends choices to that player's director. Playable maps receive the picker through that HUD.
- `GameSettings` is an app-lifetime Autoload for preferences and wardrobe records. Do not put per-world mutable state there just because it is globally reachable.

The First Steps colony world owns placement commands and receipts, the saved clock, Fern's persistent job phases and receipts, source stock, and bin delivery. `FairyGatherWorkerView` is a streamed presentation: it reads the saved job and world tick when the clearing loads, then displays movement and semantic animation cues. Local durable job notifications are flushed after a successful save. Accepted durable LAN command replies follow the host save; ordinary scoped patches carry host-owned live state and revisions, and are not acknowledgments that each tick was separately written to disk. A local `clock_advanced` signal is not a guarantee of remote delivery. See [actor state machines](actor-state-machines.md), [colony edits](colony-building.md#commit-player-edits), [world streaming and time](world-streaming-and-time.md), [activity progression](activity-progression.md), and [multiplayer acceptance](../../changelog/2026-12-02-colony-demo-11-multiplayer.md).

## Related design references

- [World streaming and time](world-streaming-and-time.md) owns clock, chunk, and measurement rules.
- [Colony building](colony-building.md) owns placement eligibility, edit records, transaction requirements, and open terrain-edit decisions.
- [Activity progression](activity-progression.md) owns completion credit and per-player XP records, including the open co-op credit rule.
- [Actor state machines](actor-state-machines.md) describes current runner motion, expression ownership, and Fern's saved worker order, plus defaults for future actor systems.
- [Godot signal architecture](../../.agents/skills/godot-master/references/signal-architecture.md) covers signal syntax, lifetimes, and connection details.
