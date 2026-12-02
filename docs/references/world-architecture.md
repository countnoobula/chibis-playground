# World and scene architecture

This reference defines ownership boundaries for future Chibi world, colony, activity, and villager systems. It complements the current runner implementation; it does not claim that the proposed world command service or multiplayer transport already exists.

## Ownership map

| Owner | Owns | Contract |
| --- | --- | --- |
| Input and presentation | Input interpretation, placement preview, focus, HUD, sound, and pending feedback | Convert desktop and touch input into the same typed intent. Presentation may preview and request work, but does not authorize or commit it. |
| Actor controller | One actor's motion, current activity, expression arbitration, and locally accepted job state | Expose typed commands such as `request_move_to()` or `request_expression()`. Report outcomes such as arrival, blockage, and interruption. A job asks the movement owner to act; it does not mutate movement internals. |
| Loaded world session | Shared world clock, world edit records, shared occupancy, villager/world state, and operations spanning the world and player records | Validate and commit world commands. Solo play uses the local session as authority. A future co-op host invokes the same command path after resolving the authenticated player. |
| Player record | Inventory and progression for one stable player ID | The world operation applies material debit and eligible credit together with its world edit. Other players cannot write this record by editing a view or sending a client-provided identity. |
| Chunk view | Live nodes and local presentation for one loaded area | Rebuild from authored placements plus current world records. It may unload and reload without changing durable state. |
| Authored definitions | Shared feature scenes and designer-authored parameters | Supply reusable, versioned definitions. Chunks own placements and local tuning. Runtime edits are saved as records or deltas, not mutations to shared definitions. |
| App-lifetime services | Application concerns such as user preferences | Use an Autoload only when the lifetime and responsibility are truly application-wide. `GameSettings` is an existing example; it is not a substitute for a loaded-world authority. |

The loaded world, not the current chunk node tree, owns shared truth. A node represents a live view or behavior. Persist stable IDs and plain data; rebuild scene instances from that data. The shared world clock is the source for time-based growth and schedules, including while chunks are unloaded. An editor preview evaluates a chosen time without advancing the live clock. See [world streaming and time](world-streaming-and-time.md) and [world authoring](world-authoring-and-editor.md).

## Local scene communication

Use **Signal Up, Call Down** as a local scene convention, with ownership more important than node-tree shape:

- A coordinator injects dependencies into reusable children and calls their typed methods to request work.
- A child emits a typed signal after it has observed an outcome it owns. Parent or sibling coordination is wired by their common owner.
- A reusable scene does not discover its environment through hard-coded ancestor paths. Pass the needed reference, data, callable, or NodePath from its owner.
- A signal is an in-process notification. It does not validate input, commit a transaction, guarantee delivery to a future subscriber, or cross a network boundary.
- Keep required writes on an explicit command API. Use signals to let HUD, audio, and other observers react after the owner has resolved the command.

This describes responsibility, not a ban on every child-to-owner method call. Prefer a signal for an outcome that observers may independently present. Prefer an explicit method call when an owner commands a child, requests work from an injected service, or needs a typed result immediately. Avoid circular signal graphs; introduce a coordinator that owns the interaction.

Use scene-scoped signal connections for scene-scoped facts. A global bus is appropriate only for facts whose observers and lifetime genuinely span scenes. For a loaded-world event, the world session can publish a typed, scoped fact; chunks and HUDs subscribe while their views exist. Do not use a global signal bus as the storage layer or as a replacement for a queryable snapshot.

Godot signal delivery is local and synchronous by default. `CONNECT_DEFERRED` schedules the callback for idle time; it does not make a command transactional or persistent. Choose deferred delivery for a concrete tree or physics timing need, not to hide an ownership or initialization bug. See the Godot 4.7 [scene organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/scene_organization.html), [Signal](https://docs.godotengine.org/en/4.7/classes/class_signal.html), and [Object connection flags](https://docs.godotengine.org/en/4.7/classes/class_object.html#enumerations) references.

## State snapshots and notifications

A notification says that an owned state changed. It is not the state itself. Keep the current owner queryable through a typed snapshot or read API, then use a signal to prompt views to refresh.

When binding or reconnecting a view:

1. Resolve the current owner and read its snapshot, including a stable revision or sequence when the data can change concurrently.
2. Subscribe to scoped changes and apply only changes newer than the snapshot. If the contract cannot close the read/subscribe race atomically, subscribe first, buffer changes, read the snapshot, then apply newer revisions.
3. On a revision gap, invalid owner, or stale view, request a fresh snapshot instead of guessing missing state.
4. Disconnect from a previous emitter when retargeting, and release view-owned observers when the view unloads. A late subscriber must never need an old signal to reconstruct the world.

Godot drops a connection when the connected Callable's object is freed. Rebinding to a different still-live emitter is a separate lifecycle event: explicitly disconnect the old connection, guarding with `is_connected()`. Capturing lambdas have their own captured references and are harder to inspect and clean up; prefer named methods for persistent scene wiring, or retain and disconnect the exact Callable when its owner changes. `CONNECT_REFERENCE_COUNTED` permits repeated identical connections and decrements on disconnect; it is not a general leak fix. Avoid duplicate connections and use `CONNECT_ONE_SHOT` only for genuinely one-time listeners. These are local signal rules, not network reliability guarantees.

## Authority and multiplayer contract

Keep the operation API independent of scene nodes and transport. A local solo adapter and a future network adapter should submit the same intent to the world operation. The host is authoritative in co-op; it resolves the acting player from the trusted session or peer mapping rather than trusting a client-supplied player ID.

For a durable operation, define:

- Stable world, player, actor, target-object, and request/edit identities. Scope a request ID to the world and acting player.
- The inputs and validation context: current reach, terrain, permissions, unlocks, inventory, occupancy, and expected object revision where relevant.
- A typed result for accepted or rejected work. A rejection includes a reason and makes no partial durable writes.
- An idempotency rule: retrying an accepted request returns its recorded result and cannot repeat the debit, placement, delivery, or credit.
- A commit boundary for every record that must change together. If storage spans files, specify crash recovery or a journal before relying on atomicity.
- A versioned snapshot and ordered accepted change records for client views. Private inventory and progression stay scoped to their player. Shared placements, occupancy, clock, and villager state are published as shared world state.

Network RPCs are an adapter at the boundary. Validate every request on the host and publish the accepted state after commit. A client may show a local preview or pending indicator, but does not announce a durable success. Scene-tree signals can refresh local views after the host result; they do not replace RPC validation, serialization, revision handling, or persistence.

## Worked example: planting

1. Desktop or touch input confirms a preview. The coordinator submits one typed planting request to the loaded world's command API. The request carries a stable request/edit ID and target context; player identity is resolved from the solo session or trusted host session.
2. The world validates the current surface, footprint, occupancy, permission, unlock, inventory, and expected revision. At commit it records the seed debit, planted object record, world timestamp, and any eligible completion credit together.
3. An accepted operation returns its durable result. A retry with the same idempotency key returns that result instead of planting or charging again. A rejected operation returns a reason and leaves the records unchanged.
4. After commit, the owner may emit a scoped `planting_committed` fact. The HUD refreshes from a player snapshot; the loaded chunk rebuilds or updates its live instance. Neither observer performs the commit.
5. A chunk loaded later reads the saved object and derives its growth from the authoritative world clock. A client that reconnects reads a current snapshot and then applies ordered changes; it does not depend on having received the earlier planting signal.

The event may carry stable IDs and a revision to help observers identify the update. Do not put transaction-critical logic only in a signal callback: callback order and view lifetime must not decide whether the edit, inventory cost, or reward is saved.

## Existing Chibi seams

- `FirstStepsValleyController` passes a level-owned area heading through `TouchControlsHUD.bind_journal_level_progress()`. The loaded `ColonyWorld` records each authored source's remaining quantity alongside the player inventory. The Valley reconstructs pickup and placement views when a chunk returns.
- `ParkourController` owns a per-actor inventory and three shortcuts. Gear, the gameplay hotbar, and carry visuals read those records. A world pickup offers its items to the actor inventory, subtracts the accepted count, and reports the accepted pickup. The First Steps save boundary includes the inventory revision, quantities and shortcut IDs.
- `ParkourController` owns motion and exposes typed request methods such as `request_jump()`. Keep movement state transitions and physics inside that controller.
- `ExpressionDirector` owns request handles, priority arbitration, and timed release for runner expressions. Level presentation can request an expression without taking over the director's state.
- `GameSettings` is an app-lifetime Autoload for preferences and wardrobe records. Do not put per-world mutable state there just because it is globally reachable.

The First Steps colony world owns the placement command, receipt, and saved clock. The same world also owns Fern’s job phase, patch stock and bin delivery. The streamed fairy visual reads the accepted record and plays semantic animation cues. See [actor state machines](actor-state-machines.md), [colony edits](colony-building.md#commit-player-edits), [activity progression](activity-progression.md), and [multiplayer acceptance](../../changelog/2026-12-02-colony-demo-11-multiplayer.md).

## Related design references

- [World streaming and time](world-streaming-and-time.md) owns clock, chunk, and measurement rules.
- [Colony building](colony-building.md) owns placement eligibility, edit records, transaction requirements, and open terrain-edit decisions.
- [Activity progression](activity-progression.md) owns completion credit and per-player XP records, including the open co-op credit rule.
- [Actor state machines](actor-state-machines.md) describes current runner motion and expression ownership, plus defaults for future villager orders.
- [Godot signal architecture](../../.agents/skills/godot-master/references/signal-architecture.md) covers signal syntax, lifetimes, and connection details.
