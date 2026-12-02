# First Steps tired traveller · 3. Lookout discovery and journal stage

**Owner** Codex · **Checkpoint** 3 of 6 · **Status** Implemented and checked headlessly · **Approved checkpoints** 0 of 6

**Sequence approval.** The user approved the six-checkpoint sequence on 2026-12-02. Start after checkpoint 2 approval. Stop for a separate user review after this discovery stage is complete.

## Player intent

The player follows the existing Creek Lookout route, notices a tired traveller with a natural cue from Pip and the waymark, and can find an illustrated journal entry that says what help is needed. The traveller and journal retain the discovered stage after retry, chunk unload, leaving the level, and reopening the same save.

## Scope

Add only the first persistent visitor stage: undiscovered → discovered/needs rest. The tired traveller is physically present and visible at the Lookout on first arrival, before discovery changes the Journal stage; do not create the character only after the interaction or represent them only with a journal entry. Keep the existing Lookout route, bridge, oak, Trail Bench site, retry point, and return trail intact. Pip and the sign lead attention toward the traveller without a forced cutscene, intrusive waypoint, or blocking the route. The illustrated Journal entry reflects the saved stage and updates from world state; discovery itself gives no XP or materials. The later seated/resting stage belongs to checkpoint 4.

Treat discovery as a shared world fact for later co-op, stored by a stable traveller/world ID and committed once. Keep journal presentation local. Do not store stage only on a streamed scene node, a journal control, or a transient actor instance.

## Dependencies and starting files

- Approved visual language and layouts from [checkpoint 2](2026-12-02-tired-traveller-02-illustrated-journal.md); approved device/save conditions from [checkpoint 1](2026-12-02-tired-traveller-01-device-baseline.md).
- The Lookout chunk already owns the oak, fixed [Trail Bench](../features/colony/trail_bench/trail_bench.tscn), signposts, and Retry context in [creek_lookout.tscn](../levels/first_steps/chunks/creek_lookout.tscn). The normal route and reload regression is [test_first_steps_creek_lookout.gd](../tests/test_first_steps_creek_lookout.gd).
- The player-facing route is described in [First Steps colony demo](../docs/gameplay/first-steps-colony-demo.md). Pip uses [pip_follower.gd](../features/fairies/pip_follower.gd); shared fairy state/presentation lives in [FairyVisual](../features/fairies/fairy_visual.gd) and [fairy_visual.tscn](../features/fairies/fairy_visual.tscn).
- Persist stage through the existing [ColonyWorld](../features/colony/colony_world.gd) and [save store](../features/colony/colony_save_store.gd), respecting the [world architecture](../docs/references/world-architecture.md) and [stable world records](../docs/references/world-streaming-and-time.md#stable-world-records). Use the [actor state guidance](../docs/references/actor-state-machines.md) for named, guarded transitions.
- Existing Godot scene and journal code is sufficient; no dialogue or quest plugin is proposed. Keep the traveller scene reusable if the actor is a shared feature, and put this level’s placement in the Lookout chunk.

## Tasks

- [ ] Inspect the current sign/Pip approach and authored camera/collision lanes. Put the traveller visibly in the Lookout before the discovery trigger; record the placement and interaction affordance without narrowing the bridge or blocking Retry.
- [ ] Add a stable traveller identity and named discovery transition. Validate actor reach/context at commit and make duplicate discovery or request replay return the saved result without another transition or reward.
- [ ] Bind an illustrated Journal entry to the saved stage. Keep stage truth in ColonyWorld; rebuild the actor view and page from a snapshot after chunk activation.
- [ ] Extend the Lookout test route to discover the traveller, retire/reload the chunk, Retry, leave/re-enter, close/reopen the game save, and verify the same stage and journal illustration.
- [ ] Update the First Steps gameplay and relevant technical/state documentation. Run the existing Lookout, streamed-clearing, menu, and gameplay checks plus focused discovery checks.
- [ ] Compare the approved desktop and landscape-touch routes; attach captures and save/reload evidence. Review with the user and wait for checkpoint 3 approval.

## Player-visible acceptance

On first arrival, the tired traveller is already physically present at the Lookout. A new player can follow the sign/Pip cue, identify and discover them, and see the need in the illustrated Journal. Leaving, Retry, unloading the chunk, and reopening the save preserve both the actor and stage and do not grant XP or spawn duplicates.

## Evidence to record

Link before/after Lookout captures and an interaction clip; record route/input/device/render settings, persistent world record and migration behavior, replay/idempotency results, focused and regression test output, and any remaining issue. Record which copy of the save was used.

## Review and next action

Stop after the discovery stage works through normal entry and save reopen. Apply requested revisions and rerun affected checks. After explicit approval, review and push a dedicated commit containing the implementation and this checkpoint record before checkpoint 4.

## Dated record

**2026-12-02 · Planning.** Existing Lookout sign, oak, bench, and Retry are recorded as dependencies. No traveller stage implementation or native run is claimed here.

**2026-12-02 · Scope correction.** The traveller must be present and visible on initial Lookout arrival, before the discovery interaction. Discovery updates the persistent stage; it does not create the first visible traveller.

**2026-12-02 · Implementation started.** The baseline and UI checkpoints were pushed as `12756a3` and `fd74949`. Delegated implementation uses separate authority, encounter and journal owners. Headless tests are the current verification path under the user request to keep computer use off.

### 2026-12-02 · Implementation and headless verification

The lilac traveller is a visible reusable fairy instance beside the oak, in reach of the existing Retry waypoint. The sign points toward the oak and traveller. Pip gives an attention cue as Chibi approaches. The existing pickup binding and a mobile prompt meet the traveller and surface the Journal entry directing Chibi to Fern.

The colony save stores the shared traveller stage and discovery receipts. Older saves begin undiscovered. A new request needs the loaded Lookout and a registered actor in reach. An accepted replay preserves its result, each stage advances once, and no XP is awarded.

Headless Godot 4.7.2 followed the normal Title → Atlas route and passed 26 desktop and 27 simulated-touch checks. These cover the visible first arrival, the normal keyboard/touch discovery, Journal text, chunk retirement, Retry, traversal back to the clearing and save reopen. The focused authority test passed 21 checks. Colony world, two-client, source authority, progression authority and gather-jobs regression checks also passed. The route still reports the existing exit cleanup warning. [Route logs](<C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-3>) · [Authority fixture](../tests/test_colony_lookout_authority.gd)

The user delegated review and requested background work. Native visuals and interaction captures remain for device verification.
