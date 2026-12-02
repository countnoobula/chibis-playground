# First Steps tired traveller · 4. Fern’s wood, oak bench, and rest

**Owner** Codex · **Checkpoint** 4 of 6 · **Status** Planned · **Approved checkpoints** 0 of 6

**Sequence approval.** The user approved the six-checkpoint sequence on 2026-12-02. Start after checkpoint 3 approval; the user separately directed that the existing oak bench position become the transactional build site, with its authored visibility/collision gated by the completed project state. Keep Lookout Retry and all existing free placements.

## Player intent

At the Lookout oak, the player can use Fern’s delivered Branch Wood from a Supply Bin and their own River Pebbles to build the already-unlocked Trail Bench. The tired traveller sits there and stays seated when the chunk streams, the save closes, or a peer rejoins. Only the player whose accepted build completes receives the existing personal building XP.

## Approved rules and compatibility

- Keep the existing Colony Craft rule: 20 XP unlocks level 2 and the Trail Bench; its recipe stays **2 River Pebbles + 1 Branch Wood**; accepted building awards the existing **10 XP**. Do not add a separate discovery, seating, Fern-delivery, or co-op bonus.
- Source the single Branch Wood from Fern’s Supply Bin with an atomic withdrawal. The two pebbles remain the initiating player’s inventory. Commit wood debit, pebble debit, bench placement, traveller’s `resting/seated` world stage, accepted result, and that actor’s XP together or commit none.
- The world stores the bench/rest state; each player stores their own inventory and XP. Other peers see the seated traveller but receive no XP. This feature-scoped rule resolves no other activity’s co-op credit policy.
- The current [Lookout chunk](../levels/first_steps/chunks/creek_lookout.tscn) already instances `TrailBench` as `Bench`. Use that exact authored position as the designated transactional build site. Gate the authored bench’s visibility and collision on the saved build state. Do not place a second overlapping bench, remove the Lookout Retry, or change existing free placements.
- If all usable wood stock is exhausted and the player otherwise cannot complete the bench project, allow exactly one exceptional recovery delivery from Fern. Save an idempotent world-scoped marker so reloads/reconnects cannot grant a second recovery delivery; after this one delivery is spent, do not replenish through the recovery path again. Do not reset the world, remove edits, alter the bench recipe, or award extra XP. Normal Fern gathering remains governed by its existing source/job rules.

**Documented connections.** [Colony Craft](../docs/player-skils/colony-demo.md) is compatible: the existing threshold, unlock, cost, per-player record, and completion ID are reused. [Colony commits](../docs/references/colony-building.md#commit-player-edits) is a dependency: the bin withdrawal, held pebbles, placement, stage, and XP must be one retry-safe accepted operation. [Activity progression](../docs/references/activity-progression.md#open-co-op-credit-decision) currently leaves co-op attribution open; the user’s approved actor-only award settles this feature at medium player-facing scope while leaving unrelated skills open. [World records](../docs/references/world-streaming-and-time.md#stable-world-records) and [actor persistence](../docs/references/actor-state-machines.md#world-ownership-and-persistence) are dependencies for restoring the same resting traveller from a stable shared record. The UI/gear change is low presentation risk; no conflict with the saved progression format is acceptable without migration.

## Dependencies and starting files

- [Checkpoint 3](2026-12-02-tired-traveller-03-lookout-discovery.md) supplies the stable traveller ID and discovery stage.
- Inspect [bench definition](../features/colony/placeables/trail_bench.tres), [bench scene](../features/colony/trail_bench/trail_bench.tscn), [Supply Bin definition and counter](../features/colony/placeables/supply_bin.tres), and [Colony Craft data](../features/colony/progression/colony_craft.tres) before changing balance or visuals.
- The commit owner is [ColonyWorld](../features/colony/colony_world.gd); the local First Steps binding is [first_steps_colony_session.gd](../levels/first_steps/scripts/first_steps_colony_session.gd), the host path is [colony_command_host.gd](../features/colony/session/colony_command_host.gd), and Fern’s current work is [colony_gather_jobs.gd](../features/colony/colony_gather_jobs.gd) plus [fairy_gather_worker_view.gd](../features/fairies/fairy_gather_worker_view.gd).
- Existing verification includes [source authority](../tests/test_colony_source_authority.gd), [progression authority](../tests/test_colony_progression_authority.gd), [gather jobs](../tests/test_colony_gather_jobs.gd), [First Steps colony jobs](../tests/test_first_steps_colony_jobs.gd), [Lookout route](../tests/test_first_steps_creek_lookout.gd), and [two-client harness](../tests/test_colony_two_client.gd).
- Do not add a plugin. Existing Godot resources, transaction authority, save store, and UI feedback cover this interaction.

## Tasks

- [ ] Reconcile the authored bench at the exact oak site with the player-built definition. Verify pre-build visibility/collision, preview/confirmation, and post-build saved view without changing any other free placements.
- [ ] Implement atomic bin withdrawal and bench commit with a stable idempotency key. Reject missing wood, pebbles, unlock, reach, occupied site, stale revision, or failed save with no debit, placement, traveller transition, XP, or success feedback.
- [ ] Implement the saved seated/resting stage and reconstruct the same traveller/bench pair after chunk unload, Retry, game restart, and co-op snapshot/reconnect.
- [ ] Implement and document the one-delivery recovery gate. Prove it stays unavailable while any valid stock/source can progress the project; with an otherwise-blocked save, deliver one normal Fern batch through the saved job pipeline, then confirm the recovery marker prevents another exceptional delivery after reload/reconnect and after that batch is spent.
- [ ] Show Fern moving to the patch, visibly gathering, carrying the wood, and visibly depositing it into the bin. Update the saved bin count only on accepted delivery commit; replay/reload must not show a second deposit or add wood twice.
- [ ] Verify exactly one 10 XP building award to the acting player; a second player observes the shared build/rest state but their XP and inventory stay unchanged. Update `docs/gameplay/first-steps-colony-demo.md`, `docs/player-skils/colony-demo.md`, and affected `docs/references/` pages before calling the mechanic complete.
- [ ] Run focused save-write-failure, contention/replay, migration, unload/reopen, and normal desktop/touch routes. Attach Oak-site captures and state snapshots; review with the user.

## Player-visible acceptance

The approved Trail Bench appears at the existing oak site only after its accepted construction. One unit of Fern’s stored Branch Wood and two of the builder’s River Pebbles are spent once; the traveller sits and remains seated after every reload path. The builder sees one existing 10 XP award and other players see the shared result without receiving that XP. If all usable stock is gone and the project is otherwise blocked, Fern visibly gathers and deposits exactly one recovery delivery; its saved one-use marker prevents another recovery delivery and prevents duplication.

## Evidence to record

Record recipe/unlock data, transaction operation and stable IDs, before/after bin and inventory counts, XP for both player records, saved bench and traveller records, save migration, failed-write and replay tests, the one-use recovery marker, Fern’s gather/carry/deposit motion and capture, Lookout captures, device/input/render settings, and normal test outputs.

## Review and next action

Stop after the full resource-to-rest flow and recovery case pass. Record requested adjustments, repeat affected checks, and wait for checkpoint 4 approval. After approval, review and push a dedicated commit and report its remote presence before checkpoint 5.

## Dated record

**2026-12-02 · Planning.** Root task clarification: reuse the existing oak bench position as the transactional build site, gate the authored bench view/collision by saved build state, and preserve Lookout Retry and existing free placements.

**2026-12-02 · Scope correction.** Recovery is one exceptional delivery only, and only when all usable stock is exhausted and the bench project is otherwise blocked. Fern must visibly gather, carry, and deposit the batch; the saved delivery updates bin stock once. No second recovery delivery is available after spending it.
