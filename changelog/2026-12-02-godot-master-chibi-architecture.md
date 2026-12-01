# Godot Master for Chibi · 2026-12-02

## Intent and review state

Give future contributors a consistent way to extend Chibi into an open-world RPG and colony manager. A player should see a construction or villager order resolve once, see accurate feedback, and find the same result after leaving the area or reopening the world.

**Owner** Codex · **Status** Implemented and verified · **Checkpoint** 1 of 11

This checkpoint prepares skill and architecture guidance. It starts from `a8e95d2`, the approved ten-skill consolidation. Gameplay implementation follows in feature checkpoints. [Consolidation record](2026-12-02-godot-skills-consolidation.md) · [Game direction](../docs/README.md)

## Proposed architecture

Adopt **Signal Up, Call Down** as the local scene convention. A parent or scene coordinator wires reusable children to the dependencies they need. It calls typed methods to request work and listens for typed signals that describe outcomes. For interactions spanning scene trees, follow ownership and lifetime. A loaded world coordinates gameplay across its scenes. App-lifetime services such as `GameSettings` handle app-lifetime concerns. [Godot scene organization](https://docs.godotengine.org/en/4.7/tutorials/best_practices/scene_organization.html) · [Existing actor guidance](../docs/references/actor-state-machines.md)

| Scope | Owns | How other code interacts |
| --- | --- | --- |
| UI and input | Input interpretation, preview, focus and feedback | Submit intent through the same operation for desktop and touch. Read an initial snapshot and refresh when the owner publishes a change. |
| Player and villager actors | Motion, an active activity or accepted job, and expression arbitration in their respective controllers | A typed order path validates both player and autonomous intent. A job asks movement to act and observes arrival, blockage, or failure. |
| Loaded world | The shared clock, durable world edits, and transactions across world and player records | Use explicit commands with stable IDs and a typed outcome. The local world is the authority in solo play. A future co-op host can receive the same intent at the transport boundary. |
| Player records | Inventory and progression per stable player ID | Resolve costs and credit inside the world operation when they accompany a world edit. Views read snapshots of the resulting player records. |
| Chunk views and authored definitions | Chunk scenes own live instances and local tuning. Shared definitions describe reusable features. | Rebuild live views from authored placements and current records on load. Connect and release observers with their view lifecycle. Keep authored definitions read-only during play. |

### Planting as the first worked example

1. Desktop or touch input confirms a planting preview. A coordinator submits the typed request with player, edit, and target IDs through the loaded world's command API.
2. The world checks current placement, materials, permissions, and applicable unlocks. It commits the seed debit, object record stamped with world time, and any eligible activity credit together. A rejection returns a reason. A retry of an accepted edit returns its original result.
3. Once the commit succeeds, the owner can publish a scoped fact such as `planting_committed`. The HUD and loaded chunk may refresh their views. A chunk loaded later reads the current record and derives growth from the shared clock. Consumers can come and go without affecting the commit.

Keep required writes on the explicit command path. Use signals for UI, audio, and other observers of the resulting facts. Pay particular attention to successful retries, rejected commands, and late subscribers. The same ownership rules apply to an accepted villager order and its completion. Offline time advancement, co-op credit attribution, and player terrain deformation remain product decisions in their owning references. [Colony commits](../docs/references/colony-building.md#commit-player-edits) · [World streaming and time](../docs/references/world-streaming-and-time.md) · [Progression](../docs/references/activity-progression.md) · [Actor state machines](../docs/references/actor-state-machines.md)

Use stable actor, object and request identities at the authority boundary. Treat the solo session as a local host, keep snapshot and notification contracts independent of the scene tree, and define the readiness checks before adding the first mutable world state. [Multiplayer acceptance](2026-12-02-colony-demo-11-multiplayer.md)

Chibi already has a small example of this wiring. The level binds a `JournalLevelProgressProvider` to the HUD. The provider updates its counts and then emits `progress_changed`, and the HUD can query a snapshot. The runner's motion and expression controllers are separate owners. Use those seams to explain the proposal in terms of current code. [Journal provider](../ui/hud/journal_level_progress_provider.gd) · [Valley controller](../levels/first_steps/scripts/first_steps_valley_controller.gd) · [Runner motion](../features/runner/movement/parkour_controller.gd)

## Checkpoint tasks and file ownership

- [x] Audit the installed Godot Master and Version Migration packages, Chibi's existing architecture guidance, and examples reached from the relevant modules. Record reproducible defects and platform baselines below.
- [x] **Architecture — Luna High.** Own the proposed `docs/references/world-architecture.md` and its entry in `docs/README.md`, plus the bundled `references/signal-architecture*.md` and directly linked signal examples. Document the ownership rules and planting example, use current journal and actor code as examples, and cross-link the existing world, colony, progression and actor references. Verify the signal lifecycle and API claims against Godot 4.7. Keep detailed game rules in their existing owning docs.
- [x] **Rendering and platform guidance — Luna High.** Own the bundled performance, profiling, shader, lighting, and desktop/mobile guidance and their directly affected warmup or safe-area examples, plus `docs/references/desktop-mobile-verification.md`. Replace the GDScript GC diagnosis and the blanket hidden-instancing advice with measured CPU versus draw-pipeline diagnostics. Carry forward the Fold5 terrain isolation, shared expression bake, and Rooftop cold-cache comparison. Record the active renderer and driver instead of promising Vulkan on Windows. Review touch coordinate handling against Chibi's existing stretched layout and label measured results by platform.
- [x] **Examples and migration — Luna High.** Own the bundled physics/raycast, worker-thread, and resource-loading examples and directly affected references, plus the `godot-version-migration` package. Fix the reproduced raycast error, verify physics callback and collision RID ownership, audit worker-task completion and cleanup, and route already-current projects back to the local Godot Master. Check other examples reached directly by the Chibi workflows for actual 4.7.2 blockers and record any outside this checkpoint. The rendering owner handles both warmup examples.
- [x] **Integration — lead.** Own `AGENTS.md`, Godot Master's `SKILL.md` and `UPSTREAM.md`, and this record. Make the hub a shorter router that foregrounds state ownership and local signal direction. Link to Chibi's maintained architecture and platform guidance and open upstream modules on demand. Keep the ten-skill discovery set and pinned upstream attribution and license. Record the local patch surface for a future upstream refresh.
- [x] **Verification — lead and independent reviewer.** Validate both manifests and affected local links and anchors. Force a Codex skills rescan and confirm all ten skills are enabled. Parse changed examples in isolated Godot 4.7.2 projects and capture engine error output alongside exit status. Exercise changed behavior in small scenes where parse checks alone miss it. Give a fresh reviewer realistic requests for planting across a chunk reload, diagnosing a Rooftop hitch, and routing a genuine engine upgrade. Verify each response uses the relevant local references and respects the scope of the request.
- [x] **Player-visible acceptance and review — lead.** Launch the configured title with Godot 4.7.2 Forward Mobile, then run the normal desktop and simulated-touch Title → Atlas → both levels → pause/resume checks. Compare against the baseline and record the engine, driver, resolution, commands, logs, and any pre-existing warnings. Report the verified result and advance under the [upfront approval and commit protocol](2026-12-02-chibi-expansion-execution.md#one-approval-and-autonomous-checkpoints).

Run the [existing menu regression](../tests/test_menu_level_flow.gd) in both modes. The second command simulates touch on the host. Use the existing device records for the driver-specific findings.

```sh
godot --headless --path . --script res://tests/test_menu_level_flow.gd
godot --headless --path . --script res://tests/test_menu_level_flow.gd -- --mobile-menu
```

The architecture review should be able to trace one accepted planting, a retry, a rejected request, and a chunk reload. One success produces one saved object and one debit, with at most one eligible credit. Rejection leaves the records as they were. Late subscribers see the current state by reading a snapshot.

## Planning evidence · 2026-12-02

- Both manifests passed `skill-creator` validation. An isolated `--check-only` run against five bundled scripts found a real parse error in `raycasting_queries_direct_space_state_raycast.gd`. Its `Node3D` calls `self.get_rid()`. Godot printed the parse error and returned 0. The two warmup examples, worker-pool example, and safe-area example parsed. Their runtime behavior still needs focused checks. [Raycast example](../.agents/skills/godot-master/scripts/raycasting_queries_direct_space_state_raycast.gd) · [Godot ray casting](https://docs.godotengine.org/en/4.7/tutorials/physics/ray-casting.html)
- Godot Master refers to a GDScript GC pass as a likely hitch cause in two places while its Unity comparison describes GDScript's reference counting. Its hidden-instancing advice also misses draw-time variants. Chibi measured repeated CPU mesh rebuild stalls on the Fold5 and a separate first-draw eye-material stall on Windows. The scoped stock Terrain3D surface path addressed a separate Adreno 740 link failure. [GDScript memory management](https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html#memory-management) · [Pipeline monitors](https://docs.godotengine.org/en/4.7/tutorials/performance/pipeline_compilations.html) · [Fold5 terrain](2026-12-01-fold5-fixes-01-valley.md) · [Fold5 CPU stalls](2026-12-01-fold5-fixes-02-rooftop.md) · [Windows first draw](2026-12-01-rooftop-giggle-eye-fade-warmup.md)
- The normal graphical startup ran 240 frames at requested 1280 × 720 on Apple M1 with Godot 4.7.2 and Forward Mobile/Metal 4.0. The renderer logged at startup and the process exited successfully. The earlier consolidation record provides the prior discovery baseline. [Consolidation verification](2026-12-02-godot-skills-consolidation.md#implementation-and-verification--2026-12-02)

## Antigravity handoff

Open this file and `AGENTS.md` from the project root. Use the checked-in skills via their file paths if they are absent from the agent's skill list. This plan can be picked up from the working copy with all baseline findings and source links present.

The First Steps expansion applies the same ownership rules to chunk loading. The prototype defines what the world session owns and what the chunk can rebuild, and the Valley integration follows after prototype review. [Streaming prototype and terrain budget](2026-12-02-first-steps-streaming-01-prototype.md) · [Valley expansion slice](2026-12-02-first-steps-streaming-02-valley.md)

Follow the [execution plan](2026-12-02-chibi-expansion-execution.md) for upfront approval, Luna effort, and checkpoint publication. Keep adoption of the proposed architecture and verification results in this record for the next session.

## Implementation · 2026-12-02

The user approved all eleven core checkpoints, Luna delegation and the documented effort fallback, continued implementation without checkpoint review pauses, and commit and push after verification. This checkpoint started on `main` at `a8e95d2`. Three GPT-6 Luna High agents own architecture, rendering guidance, and bundled example fixes. The lead owns `AGENTS.md`, the Godot Master hub and module index, and the handoff.

- Codex CLI `skills/list` with a forced reload found all eight Chibi skills plus Godot Master and Godot Version Migration at their repository paths. Both Godot manifests passed the skill-creator validator.
- The configured title ran for 240 frames at requested 1280 × 720 on Apple M1, Godot 4.7.2, Forward Mobile and Metal 4.0. The desktop and simulated-touch menu regression each exited successfully through both levels, pause, resume, and replay. The existing headless focus warning, intentional launch-failure diagnostic, scarf preview camera warning, and 13 ObjectDB teardown instances were present in both runs. No runtime files were edited by this checkpoint.

- The architecture lane added the [world architecture reference](../docs/references/world-architecture.md) and corrected the bundled signal guides and examples for scoped ownership, deferred notifications, retargeting, and connection cleanup. The [hub](../.agents/skills/godot-master/SKILL.md) now routes project-specific work before loading bundled modules.
- The rendering lane updated [desktop and mobile verification](../docs/references/desktop-mobile-verification.md) and bundled profiling, shader, and touch guidance. It distinguishes CPU mesh reconstruction from first-draw pipeline work, documents the Fold5 and Windows cases, and converts safe areas into stretched viewport coordinates. Device measurements for this checkpoint use the linked historical runs.
- The examples lane corrected the raycast caster's collision RID, worker-task result ownership and cleanup, terminal and retry handling of threaded loads, and the [migration guide](../.agents/skills/godot-version-migration/SKILL.md) link back to the local hub. The isolated 4.7.2 runtime probe completed with `API_CHECK_OK` and exit 0. It exercised a ray result, chunk worker output, a duplicate chunk request and retry, and a completed threaded scene transition.
- The lead ran an isolated editor import and parsed all eight changed Godot examples while checking log output for engine errors. All eight passed. Local links and anchors passed in 34 changed Markdown files. An independent Luna High reviewer followed the saved planting, Rooftop first-use hitch, and engine upgrade paths without a dead reference. The reviewer used project settings for engine routing. The lead verified the actual 4.7.2 executable in the installed macOS app.
- Checkpoint commit title is `Prepare Chibi world architecture and Godot skills`. The next record is the [two-chunk prototype](2026-12-02-first-steps-streaming-01-prototype.md). Begin with the reusable loader and isolated two-region fixture, then measure terrain capacity and the streamed versus eager route.
