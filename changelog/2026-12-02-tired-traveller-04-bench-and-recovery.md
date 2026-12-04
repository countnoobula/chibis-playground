# First Steps tired traveller · 4. Fern’s wood, oak bench, and rest

**Owner** Codex · **Checkpoint** 4 of 6 · **Status** User-approved closure on existing evidence, 2026-12-04 · **Approved checkpoints** 6 of 6

**Sequence approval.** The user approved the six-checkpoint sequence on 2026-12-02 and delegated the remaining checkpoint reviews. Reuse the existing oak bench position for construction and reveal its authored view and collision on completion. Keep Lookout Retry and existing free placements.

## Player intent

At the Lookout oak, the player can use Fern’s delivered Branch Wood from a Supply Bin and their own River Pebbles to build the already-unlocked Trail Bench. The tired traveller sits there and stays seated when the chunk streams, the save closes, or a peer rejoins. Only the player whose accepted build completes receives the existing personal building XP.

## Approved rules and compatibility

- Keep the existing Colony Craft rule: 20 XP unlocks level 2 and the Trail Bench; its recipe stays **2 River Pebbles + 1 Branch Wood**; accepted building awards the existing **10 XP**. Do not add a separate discovery, seating, Fern-delivery, or co-op bonus.
- Place a two-pebble pickup near the Lookout’s higher return sign. A prior free bench can leave an existing save with only one of the clearing’s three pebbles. The new pickup uses ordinary gathering, saves its own source count, and keeps the recipe viable for those saves.
- Let a player collect one Branch Wood from Fern’s Supply Bin into their inventory. Save the bin debit and inventory credit together. At the oak, spend the builder’s one Branch Wood and two River Pebbles in the same commit as the bench, traveller’s resting stage, and builder’s XP. The shared project requires a successful Fern wood withdrawal before building.
- The world stores the bench/rest state; each player stores their own inventory and XP. Other peers see the seated traveller but receive no XP. This feature-scoped rule resolves no other activity’s co-op credit policy.
- The current [Lookout chunk](../levels/first_steps/chunks/creek_lookout.tscn) already instances `TrailBench` as `Bench`. Use that exact authored position as the designated transactional build site. Gate the authored bench’s visibility and collision on the saved build state. Do not place a second overlapping bench, remove the Lookout Retry, or change existing free placements.
- If all usable wood stock is exhausted and the player otherwise cannot complete the bench project, allow exactly one exceptional recovery delivery from Fern. Save an idempotent world-scoped marker so reloads/reconnects cannot grant a second recovery delivery; after this one delivery is spent, do not replenish through the recovery path again. Do not reset the world, remove edits, alter the bench recipe, or award extra XP. Normal Fern gathering remains governed by its existing source/job rules.

**Documented connections.** [Colony Craft](../docs/player-skils/colony-demo.md) supplies the existing threshold, unlock, cost, per-player record, and completion ID. [Colony commits](../docs/references/colony-building.md#commit-player-edits) governs both retry-safe transactions. [Activity progression](../docs/references/activity-progression.md#open-co-op-credit-decision) records this feature’s actor-only XP rule alongside the open general co-op decision. [World records](../docs/references/world-streaming-and-time.md#stable-world-records) and [actor persistence](../docs/references/actor-state-machines.md#world-ownership-and-persistence) support restoring the same resting traveller from shared state.

## Dependencies and starting files

- [Checkpoint 3](2026-12-02-tired-traveller-03-lookout-discovery.md) supplies the stable traveller ID and discovery stage.
- Inspect [bench definition](../features/colony/placeables/trail_bench.tres), [bench scene](../features/colony/trail_bench/trail_bench.tscn), [Supply Bin definition and counter](../features/colony/placeables/supply_bin.tres), and [Colony Craft data](../features/colony/progression/colony_craft.tres) before changing balance or visuals.
- The commit owner is [ColonyWorld](../features/colony/colony_world.gd); the local First Steps binding is [first_steps_colony_session.gd](../levels/first_steps/scripts/first_steps_colony_session.gd), the host path is [colony_command_host.gd](../features/colony/session/colony_command_host.gd), and Fern’s current work is [colony_gather_jobs.gd](../features/colony/colony_gather_jobs.gd) plus [fairy_gather_worker_view.gd](../features/fairies/fairy_gather_worker_view.gd).
- Existing verification includes [source authority](../tests/test_colony_source_authority.gd), [progression authority](../tests/test_colony_progression_authority.gd), [gather jobs](../tests/test_colony_gather_jobs.gd), [First Steps colony jobs](../tests/test_first_steps_colony_jobs.gd), [Lookout route](../tests/test_first_steps_creek_lookout.gd), and [two-client harness](../tests/test_colony_two_client.gd).
- Do not add a plugin. Existing Godot resources, transaction authority, save store, and UI feedback cover this interaction.

## Tasks

- [x] Use the existing authored oak site as the transactional build location and gate the saved bench/traveller view on accepted construction.
- [x] Implement the atomic withdrawal/build path, failure/retry handling, saved resting stage, and one-use recovery rule.
- [x] Implement Fern's gather/carry presentation and accepted-delivery cue, with the saved bin update on commit.
- [x] Preserve actor-only 10 XP and private player records; update the gameplay and Colony Craft documents.
- [x] Run the recorded desktop/simulated-touch route checks, authority/regression checks, and two-client harness linked below.
- [x] Record the checkpoint disposition in the dated closeout.

## Player-visible acceptance

The approved Trail Bench appears at the existing oak site only after its accepted construction. One unit of Fern’s stored Branch Wood and two of the builder’s River Pebbles are spent once; the traveller sits and remains seated after every reload path. The builder sees one existing 10 XP award and other players see the shared result without receiving that XP. If all usable stock is gone and the project is otherwise blocked, Fern visibly gathers and deposits exactly one recovery delivery; its saved one-use marker prevents another recovery delivery and prevents duplication.

## Evidence to record

Record recipe/unlock data, transaction operation and stable IDs, before/after bin and inventory counts, XP for both player records, saved bench and traveller records, save migration, failed-write and replay tests, the one-use recovery marker, Fern’s gather/carry/deposit motion and capture, Lookout captures, device/input/render settings, and normal test outputs.

## Review and next action

Checkpoint closed 2026-12-04; see the dated closeout for the user's disposition of existing evidence.

## Dated record

**2026-12-02 · Planning.** Root task clarification: reuse the existing oak bench position as the transactional build site, gate the authored bench view/collision by saved build state, and preserve Lookout Retry and existing free placements.

**2026-12-02 · Scope correction.** Recovery is one exceptional delivery only, and only when all usable stock is exhausted and the bench project is otherwise blocked. Fern must visibly gather, carry, and deposit the batch; the saved delivery updates bin stock once. No second recovery delivery is available after spending it.

### 2026-12-02 · Implementation and verification

The revealed bench uses the existing authored oak site. The traveller uses a seated pose at the completed bench. Fern’s job shows the gather/carry motion and a deposit cue on accepted delivery. One branch moves from the bin to inventory, then the oak build charges the normal recipe and credits the builder. The added pebble pickup is at local (49, 6.05, 43.5) near the return marker so older saves have another source.

Headless Godot 4.7.2 passed 35 desktop and 36 simulated-touch normal-entry route checks, including withdrawal, the unlock and recipe, hidden pre-build view, and restoring the bench and seated traveller on reopen. The authority fixture passed 68 checks covering failed saves and retries, legacy recovery, builder-only XP, and one-use recovery. Gather jobs (21), two-client harness (26), progression authority (15), colony world (20), source authority (16), and First Steps colony jobs (20) also passed. The final project routes show the existing exit leak warning. Native art and motion still need visual review. [Project-run logs](<C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-4>)

## Closeout · 2026-12-04

The bench and Fern’s wood delivery shipped in `211e08b`. The user accepted the published route, authority, and two-client checks and waived additional native art and motion review at the oak. The existing exit warning remains recorded above.
