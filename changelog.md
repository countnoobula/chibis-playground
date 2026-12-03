# Chibi changelog

## In progress

### Picnic button outlines

**Owner** Codex · **Current checkpoint** Game integration · **Status** Outline artwork approved. Artwork checkpoint recorded. Integration authorized · **Approved checkpoints** 1 of 2

#### Checkpoint 1 · Outline preview

- [x] Trace the current checkered art and state colors and record the [preview plan](changelog/2026-12-03-picnic-button-outlines.md).
- [x] Generate three text-free sizes with default and hover/focus artwork and assemble the gallery comparison.
- [x] Check the preview in Forward Mobile and capture the [comparison and live focus](changelog/2026-12-03-picnic-button-outlines.md#2026-12-03--preview-and-verification).
- [x] Widen the checks at the player's request and repeat the matched Forward Mobile captures. [Check size revision](changelog/2026-12-03-picnic-button-outlines.md#2026-12-03--wider-checks)
- [x] Double the check width again and capture the revised preview. [Second width revision](changelog/2026-12-03-picnic-button-outlines.md#2026-12-03--double-the-check-width-again)
- [x] Review the captures with the user and apply the requested revisions. The player approved the 16-pixel checks.

**Player-visible check.** The six samples show evenly sized checks, clean corners, and a visible plum stitch on hover/focus across all three sizes.

#### Checkpoint 2 · Game integration

- [ ] Fit the approved frames to the checkered controls and size the dynamic labels using the existing font and controls. [Integration plan](changelog/2026-12-03-picnic-button-integration.md)
- [ ] Verify the normal menus and input paths, capture the result, and confirm that the art loads from an export. After review and approval, commit and push the checkpoint.

**Player-visible check.** The approved frames and game-drawn labels fit the desktop and landscape-touch menus. Hover, focus, and activation are clear in the normal controls.

### First Steps fresh-save polish

**Owner** Codex · **Status** Verified headlessly and approved for commit and push. Physical UI and animation review pending · [Plan and evidence](changelog/2026-12-02-first-steps-route-polish.md)

- [x] Run the fresh-save First Steps route and identify where players lose the next step.
- [x] Patch route UI and staging with Luna Max. Make Fern's deposit and the traveller's rest clear in play.
- [x] Verify the integrated build through the normal entry, on both input layouts, across Retry and save reopen.
- [ ] Review the rendered UI and ending on the physical device.

**Player-visible check.** A new player can help the traveller without a walkthrough and recognizes the finished bench as the end of the story.

### First Steps tired traveller and local LAN

**Owner** Codex · **Current checkpoint** 6 of 6 · **Status** Six checkpoints implemented under delegated review. Windows and S11 LAN verified in both host roles. Fold5 coverage and live network restoration remain open.

The player meets a tired traveller at Creek Lookout, discovers the need through Pip and the sign, and sees a persistent illustrated Journal stage. Fern supplies the Branch Wood used at the existing oak bench site. Building uses the existing unlock, recipe, and XP rules; the traveller remains seated, and only the building player receives personal XP. The existing button stays labelled **Play** and automatically starts a real thin server, even offline; LAN becomes joinable when a network becomes available, with **Join by IP** as the optional action for the joining player.

**2026-12-02 · Scope corrections.** Keep one independent baseline profile per platform across both levels, with no routine save hashes. Add a baseline contact sheet and ranked findings review gate. Cover Title, Atlas, character selection/editor, all journal pages, gameplay contexts, and accessibility. The traveller is present at the Lookout before discovery. Fern’s exhausted-save recovery is exactly one visible gathering/deposit delivery only when the project is otherwise blocked. Preserve the **Play** label; start the real server automatically and make it LAN reachable without a host activation step.

- [x] Record the approved scope and six linked checkpoint plans below.
- [x] Record the user request to advance autonomously without computer use. The user supplied the hands-on baseline findings. Carry remaining physical verification to checkpoint 5 and track each check by its actual result.
- [ ] [1. Capture the Windows and actual Fold5 baseline](changelog/2026-12-02-tired-traveller-01-device-baseline.md): both Fold5 panels and landscape directions, live panel switching, thumb footage, and cool/sustained runs of both levels using one independent profile per platform; include the contact sheet and ranked findings gate.
- [ ] [2. Apply the illustrated UI pass](changelog/2026-12-02-tired-traveller-02-illustrated-journal.md) across Title, Atlas, character selection/editor, loading, every journal page, and gameplay contexts; include accessibility, contact sheet, ranked findings, and the initial Gear/HUD review.
- [x] [3. Add persistent Lookout discovery](changelog/2026-12-02-tired-traveller-03-lookout-discovery.md) through Pip/sign cues, with the traveller already present on first arrival and an illustrated, saved Journal stage.
- [x] [4. Complete the oak rest flow](changelog/2026-12-02-tired-traveller-04-bench-and-recovery.md) with Fern’s atomic bin withdrawal, exactly one visible recovery delivery only when stock is exhausted and the project is otherwise blocked, existing 20 XP unlock and 2 pebbles + 1 wood recipe, persistent seated traveller, and actor-only XP. Use the current oak bench position, gate its authored visibility/collision on completed project state, and preserve Lookout Retry and free placements.
- [ ] [5. Verify startup and performance](changelog/2026-12-02-tired-traveller-05-startup-performance-exports.md): dust warmup, hitches, warnings, Windows/Android exports, and both levels.
- [x] [6. Add solo-first local LAN](changelog/2026-12-02-tired-traveller-06-local-lan.md): **Play** automatically starts the real thin server even offline; the server becomes LAN reachable when network is available without host activation; optional Join by IP connects to an already-running save; verify disconnect/reconnect and Windows/Android hosting.

#### Checkpoint 1 tasks · Windows and Fold5 baseline

- [x] Capture rendered Windows flows and physical Fold5 inner-panel Title, Atlas, Gear and both level spawns. Record preliminary frame pacing and ranked UI findings in the [baseline record](changelog/2026-12-02-tired-traveller-01-device-baseline.md).

- [x] Record the hands-on player check for fold/unfold and movement, and the unfolded Gear placement issue.
- [x] Read the on-disk project settings, existing Fold5 records, First Steps and colony docs, and relevant UI/world/save owners.
- [x] Record the platform, panel, orientation, level, live-switch, footage, and one-profile-per-platform matrix in the linked plan.
- [ ] Run native Windows and Fold5 routes, checking both panels/orientations and live switching; capture cool and sustained samples for both levels without repeating stress runs for every display combination.
- [ ] Make a compact baseline contact sheet and ranked findings list; review the findings with the user, decide fix/defer/decline, and repeat affected runs.
- [ ] After explicit checkpoint approval, commit and push the scoped checkpoint and verification record; confirm the remote result before checkpoint 2.

**Checkpoint 1 player-visible check.** Chibi remains controllable on Windows and both Fold5 panels in both landscape directions; a live screen switch preserves controls, level, HUD, and the platform’s baseline save. The contact sheet and ranked findings are reviewed before checkpoint 2.

#### Checkpoint 2 tasks · Illustrated journal

- [x] Create the checkpoint plan and record the current journal/art owners.
- [x] Anchor Gear to the top right, clear the inventory heading and Retry/XP overlaps, and apply the illustrated UI and accessibility pass. Menu, touch geometry, progression, Retry and wardrobe passed headlessly.
- [ ] Review Title, Atlas, character selection/editor, launch/loading, every journal page, pause/resume, and HUD/Gear contexts on desktop and Fold5; apply the illustrated presentation while retaining the **Play** label.
- [ ] Check contrast, readable text/labels, safe areas, keyboard/controller focus, touch size/reach, live inventory and shortcuts, Skills values, Options persistence, page navigation, Resume, and touch operation.
- [ ] Present a complete screen contact sheet and ranked accessibility/usability findings with the Gear/HUD review; resolve each item with the user and repeat affected checks.
- [ ] After approval, commit and push the checkpoint before checkpoint 3.

**Checkpoint 2 player-visible check.** Title, Atlas, character selection/editor, launch states, all journal pages, and gameplay contexts are illustrated, accessible, legible, navigable, and correctly bound to play on desktop and Fold5; the button remains **Play**.

#### Checkpoint 3 tasks · Lookout discovery

- [x] Create the checkpoint plan and record the existing Lookout/Pip/save dependencies.
- [x] Verify first arrival, keyboard and touch discovery, the Journal entry, Retry, and save reopen through the normal route.
- [ ] Ensure the tired traveller is present and visible on the first Lookout arrival; use the existing sign and Pip to guide discovery, persist the first stage in world state, and display it in the illustrated Journal.
- [ ] Verify duplicate interaction, Retry, chunk unload/return, game save reopen, desktop, and landscape-touch behavior.
- [ ] Update gameplay/state documentation and attach route, journal, and save evidence.
- [ ] Stop for user review; after approval, commit and push before checkpoint 4.

**Checkpoint 3 player-visible check.** The tired traveller is already present when the player reaches the Lookout; discovery through the sign/Pip cue updates the Journal stage, which survives return/reopen without duplicate actors or rewards.

#### Checkpoint 4 tasks · Fern wood and oak rest

- [x] Verify the playable project, one-use recovery, ordinary pebbles and recipe, builder XP, and the reconstructed seated traveller across a save reopen.

- [x] Create the checkpoint plan and record the user-approved oak-site treatment: transactional build at the existing bench position; saved completion gates authored visibility/collision; Retry and free placements stay intact.
- [ ] Build the approved Trail Bench by atomically withdrawing Fern’s Branch Wood, spending the builder’s two River Pebbles, saving the bench and seated traveller, and crediting only the initiating player’s existing building XP.
- [ ] Allow exactly one exceptional Fern recovery delivery only when all usable stock is exhausted and the bench project is otherwise blocked; verify no second recovery after reload, reconnect, or spending the delivery.
- [ ] Show Fern gathering, carrying, and visibly depositing Branch Wood; persist the bin count only after accepted delivery commit and prove replay cannot duplicate it.
- [ ] Verify failed saves, stale/replayed requests, shared world state, private player XP/inventory, unload/reopen, and update the affected gameplay/skill/technical docs.
- [ ] Review the live Oak site and evidence with the user; after approval, commit and push before checkpoint 5.

**Checkpoint 4 player-visible check.** The approved bench appears at the Lookout oak after one accepted build; Fern’s visible deposit supplies its wood, the traveller remains seated across reloads, only the builder gains personal XP, and a blocked exhausted save receives one recovery delivery only.

#### Checkpoint 5 tasks · Startup, warmup, and exports

- [x] Create the checkpoint plan and link the existing startup, dust, Fold5 rebenchmark, and warning records for integration.
- [ ] Verify cold/warm startup from the **Play** button, both level launches, first/repeat dust, hitch attribution, and warnings on the reviewed Windows and Fold5 baseline.
- [ ] Build Windows and signed Android exports from one commit; test dynamic resources, traveller save/reopen, and both levels from the packages.
- [ ] Compare cool and sustained results to checkpoint 1’s approved conditions, attach logs/captures/package hashes, and review with the user.
- [ ] After approval, commit and push before checkpoint 6.

- [x] Verify the first Rooftop jump on the physical S11 Ultra with three warmup-on and three warmup-skipped processes. Median worst frame interval fell from about 160 ms to 17 ms, with a 0.26 s median load cost.

**Checkpoint 5 player-visible check.** Title and both levels open and return reliably, the first Rooftop dust looks and sounds normal without the recorded hitch, and exported builds retain the traveller, journal, and save content.

#### Checkpoint 6 tasks · Solo-first LAN

- [x] Create the checkpoint plan with explicit-IP LAN boundaries and the built-in Godot ENet decision.
- [x] Keep the existing **Play** button label. The Valley starts a real ENet server automatically and supports solo play without a guest.
- [x] Add Join by IP to the First Steps postcard and bind the host socket to all interfaces.
- [ ] Verify a live host becomes reachable after restoring a disabled network interface.
- [x] Verify reconnect, snapshot recovery, request replay, private inventory and XP, the shared traveller and bench, and host-save reopen.
- [x] Check both Windows/S11 Ultra host directions with a signed isolated Android probe. Build the production Windows and Android packages and verify the Android Internet permission.
- [ ] Repeat both host directions on the Fold5 and check both platforms with no active LAN interface.
- [x] Update gameplay documentation and record evidence in the checkpoint 6 plan.

**Checkpoint 6 player-visible check.** Pressing **Play** starts the solo world and real server even offline; when LAN becomes available it is reachable without an extra activation. Another player can Join by IP and reconnect safely; either Windows or Fold5 can host shared world state while each player keeps private XP and inventory.

### Fold5 Android rendering and performance fixes

**Owner** Codex · **Current checkpoint** 2. Resolve Rooftop stalls · **Status** Verified and user-approved, sustained rebenchmarking queued · **Approved checkpoints** 2 of 4

- [x] [Restore Valley terrain](changelog/2026-12-01-fold5-fixes-01-valley.md). Isolate the failing renderer path, implement the smallest fix, and verify visible ground, creek banks, and crossings in the signed APK.
- [x] [Resolve Rooftop stalls](changelog/2026-12-01-fold5-fixes-02-rooftop.md). Correlate the stalls with a capture and verify the resulting gameplay on the Fold5.
- [ ] Rebenchmark the fixed build. Repeat both fixed views and movement routes while cool and after sustained play.
- [ ] Address host warnings. Reproduce unexpected host errors, fix them at the source, and rerun the gameplay and menu checks.

#### Checkpoint 1 tasks

- [x] Compare a stock Terrain3D shader and Chibi's effects on the Fold5.
- [x] Apply the scoped renderer fix and preserve terrain collision, authored paint, and gameplay.
- [x] Check both Godot entry flows and verify Valley on the Fold5. Record captures, pipeline logs, and visual tradeoffs.
- [x] Verify the restored terrain, record the user approval, and confirm `7755066` on `origin/main`.

#### Checkpoint 2 tasks

- [x] Reproduce the frame stalls at spawn and record the short touch route.
- [x] Compare live and cloudless performance and correlate the stalls with per-app timing.
- [x] Time facial transitions and check a diagnostic run that holds the idle expression.
- [x] Install and launch the cloudless build on the Fold5 and pass the host gameplay and menu regressions.
- [x] Prepare facial transition meshes during loading and retain the existing animation and interruption behavior.
- [x] Rerun the Fold5 benchmark with the expressions enabled and verify the signed build.
- [x] Record the user's approval and include the verification record in the dedicated Rooftop commit.

### Other active work


Add each active target here with its owner, status, and a short description. Check the current project and reread this file before editing. Update your own entry and preserve edits from other agents. When work is verified, move it to the relevant section below with the date and the checks that ran.

## Completed work

- **Chibi’s right-shoulder scarf · 2026-12-03** · User-approved. Both scarf tails join the collar and drape over Chibi’s right shoulder. Verified the resting fit and the run and ordinary-jump clearance in the Windows release. The glide stow still has brief contact with the hoodie and sleeve. [Plan, verification and approval](changelog/2026-12-03-scarf-hood-clearance.md)

- **Shared pause journal artwork · 2026-12-03** · User-approved. Each layout uses one repaired book background, with Map and Journal illustrations layered above the paper. Verified all five tabs, Title Options and Resume in desktop and simulated landscape touch. [Plan, verification and approval](changelog/2026-12-03-pause-journal-left-edge.md)

- **First Steps checkpoint 7 colony building and fairy villager work · 2026-12-03** · User-approved. The first Branch Wood pickup shows a Gear hint. Fern’s card shows the job and bin stock, and LAN guests can order and cancel their own work. Verified the Atlas route on desktop and simulated touch, save reopen, and a two-process ENet delivery, cancellation, retry, withdrawal, and reconnect. [Checkpoint approval and handoff](changelog/2026-12-02-colony-demo-07-colony.md#approval-and-handoff--2026-12-03)

- **Six-slot gameplay hotbar · 2026-12-03** · User-approved. Gear keeps its 24-cell inventory grid and equipment. Six shortcuts support keys 1–6, controller cycling, and landscape touch. Legacy saves retain their assignments and selection. Verified with 405 gameplay checks, rendered desktop and simulated Fold5 layouts, save reopen, and LAN reconnect. [Plan, verification and approval](changelog/2026-12-03-six-slot-hotbar.md)

- **First Steps checkpoint 5 gathering, Gear, and carry · 2026-12-03** · User-approved. Gathering shows the accepted quantity. Gear provides a separate Clear shortcut action, and spending a stack frees its shortcuts. Chibi lifts and carries items in a chest-high hover, with both palms up, and regains the pose after traversal. River Pebbles stay carry-only until the Trail Bench unlocks. Verified in the macOS Atlas route, simulated landscape touch, Rooftop traversal, and LAN and save fixtures. [Checkpoint verification and approval](changelog/2026-12-02-colony-demo-05-hotbar.md#approval-and-closeout--2026-12-03)

- **Gear preview shadow and motion · 2026-12-03** · User-approved. Chibi’s shadow stays aimed back-right as she turns, and her scarf tails and ahoge trail the turn and settle after release. Verified with mouse and simulated landscape touch, including Low graphics. [Plan, verification and approval](changelog/2026-12-03-gear-preview-shadow-and-motion.md)

- **Rooftop Gym swing rope physics · 2026-12-03** · User-approved. The rope flexes under load and carries momentum after release. Verified moving catches and jump-off timing with simulated landscape touch, and a keyboard landing on the far pad. [Plan, verification and approval](changelog/2026-12-03-rooftop-swing-rope-physics.md)

- **Rooftop Gym balance rope · 2026-12-03** · User-approved. Chibi grips the corner post while walking the rope in either direction. Scene Builder previews spans, reuses existing posts, and chains spans with Ctrl+click. The gym fixture uses white posts with matching teal rings. [Plan, verification and approval](changelog/2026-12-03-rooftop-balance-rope.md)

- **First Steps procedural woodland replacement · 2026-12-03** · All three checkpoints verified and user-approved. Eight species are editable through Scene Builder, and 18 imported placements now use the native trees. Verified the 11 authored blockers, a pre-migration planted-birch save, the Lookout bench, and both runtime data packs. Native Windows and physical Android checks remain open. [Five-model review](changelog/2026-12-03-woodland-roster-01-five-models.md) · [Scene Builder authoring](changelog/2026-12-03-woodland-roster-02-tree-authoring.md) · [Placement verification](changelog/2026-12-03-woodland-roster-03-first-steps-placements.md) · [Demo handoff](changelog/2026-12-02-chibi-expansion-execution.md#woodland-tree-handoff)

- **First Steps checkpoint 4 tree polish · 2026-12-03** · User-approved. Refreshed Forked Birch, Hollow Oak and Woodland Fir across seven reproducible bakes. The oak has a visible recess and solid trunk. Existing planted birches kept their saved placements and growth. Verified on Apple M1 in Forward Mobile and in fresh Windows and Android data packs. Native device runs remain pending. [Checkpoint plan and evidence](changelog/2026-12-01-procedural-trees.md#2026-12-03--checkpoint-4-art-and-authoring-revision)

- **First Steps streamed clearing and fall recovery · 2026-12-03** · User-approved. A worn trail from the root arch leads uphill past the berry rowan to the clearing. The Valley now recovers out-of-world falls at the entrance, with colony progress intact. Verified Atlas arrival, collision, walking unload and return, save compatibility, and Windows and Android package resources. [Checkpoint 3 plan, verification and approval](changelog/2026-12-02-first-steps-streaming-02-valley.md#reopened-review--2026-12-03)

- **First Steps Valley foliage jiggle · 2026-12-03** · User-approved. Painted and placed blooms sway in the breeze and spring back after Chibi brushes past. Moss on boulders and cushions responds to wind, brushing, and supported contact. Passed 155 foliage checks, 396 gameplay checks, and desktop and simulated landscape-touch routes in Forward Mobile. [Plan, verification and approval](changelog/2026-12-03-first-steps-foliage-jiggle.md)

- **In-game menu shortcuts · 2026-12-03** · User-approved. From First Steps Valley or Rooftop Gym, M opens Map, J opens Journal, I opens Inventory, and K opens Skills. Esc or Resume returns to play. Verified through the rendered macOS route and simulated landscape touch. All 396 gameplay checks passed. [Plan, verification and approval](changelog/2026-12-03-ingame-menu-shortcuts.md)

- **First Light at the Creek startup screen · 2026-12-03** · User-approved. The dawn-lit creek carries from the boot splash into the live stitched progress ribbon. Verified launch, keyboard and touch Retry, both Fold5 display shapes in simulation, and both export data packs on macOS. All 396 gameplay checks passed. [Plan, verification and approval](changelog/2026-12-03-first-light-startup-screen.md)

- **First Steps streaming checkpoint 2 review · 2026-12-03** · User-approved. Nearby scenes load quietly, recoverable failures retry, and confirmed missing or invalid content shows one compact alert. Verified both crossings, collision readiness, retirement, Retry, save reopen, and the normal route on Fold5. The playable budget is two gameplay scenes over four resident Terrain3D regions. [Plan, verification and approval](changelog/2026-12-02-first-steps-streaming-01-prototype.md#reopened-review--2026-12-03)

- **First Steps architecture checkpoint 1 revision · 2026-12-03** · User-approved. Placement and Fern’s gather and cancel commands return typed results and retain the save and LAN formats. Plant growth and Fern’s movement still use the live clock between saves. All 396 core gameplay checks passed, along with desktop and simulated touch routes, legacy save replay, and loopback LAN reconnect. [Plan, verification and approval](changelog/2026-12-02-godot-master-chibi-architecture.md#reopened-checkpoint--2026-12-03)

- **Luna Max implementation delegation · 2026-12-02** · User-approved. `AGENTS.md` requires GPT-6 Luna subagents at Max reasoning effort after plan approval. The lead agent assigns ownership, reviews and integrates the changes, and verifies the result. Verified by diff review. [Plan, verification and approval](changelog/2026-12-02-luna-max-implementation-delegation.md)

- **First Steps chunk loading distance · 2026-12-02** · User-approved. Valley chunks load within 64 m and retire beyond 88 m. Creek Lookout is ready about 43 m before the first trail sign, and the clearing stays ready on the return trail. Desktop and simulated landscape touch passed in both directions with no new chunk-loading hitches. All 396 gameplay checks passed. [Plan, verification and approval](changelog/2026-12-02-first-steps-chunk-loading-distance.md)

- **Shared stitched focus and UI gallery · 2026-12-02** · All three checkpoints player-approved. Shared purple stitched focus, unified Title and pause Options, and reusable Gear and HUD controls are demonstrated in the kitchen-sink gallery. Desktop and simulated touch passed. The physical Android visual check remains open. [Stitched focus and gallery](changelog/2026-12-02-stitched-menu-focus.md) · [Shared Options and dialogs](changelog/2026-12-02-shared-options-and-dialogs.md) · [Shared Gear and HUD](changelog/2026-12-02-shared-gear-and-hud-feedback.md)

- **2026-12-02 · Galaxy Tab S11 Ultra pause journal polish.** Repaired the book binding, unified the five tabs and Resume, restored the illustrated Gear selectors, and verified the traveller portrait and wrapped guidance. The user approved the checkpoint after reviewing the signed build on the S11. [Plan, verification and approval](changelog/2026-12-02-s11-pause-journal.md)

- **First Steps Creek Lookout · 2026-12-02** · Added a streamed creek crossing, an oak lookout with Retry, and a signed higher trail back to the clearing. Verified both bridge directions and colony save/reopen within the four existing terrain regions. [Route, visual reference and verification](changelog/2026-12-02-first-steps-map-expansion.md)

- **First Steps colony-builder demo · 2026-12-02** · All 11 core checkpoints verified under the upfront approval. The Atlas route includes inventory and carry, saved planting and building, Fern’s gather jobs, Colony Craft, Pip and the eight-species woodland grove. An in-process two-client harness verifies the same colony authority and private snapshots. [Execution plan and Antigravity handoff](changelog/2026-12-02-chibi-expansion-execution.md) · [Map expansion](changelog/2026-12-02-first-steps-map-expansion.md)

- **Godot skills consolidation · 2026-12-02** · User-approved. Kept the eight Chibi skills, Godot Master and Godot Version Migration. Verified that Codex discovers all ten, migration examples resolve through the hub, and the Forward Mobile title launches. [Plan and verification record](changelog/2026-12-02-godot-skills-consolidation.md)

- **Standalone Godot domain skills · 2026-12-02** · Verified. Added all 99 standalone Godot packages and the shared GDAS-reader dependency. Codex discovered 100 Godot skills, the eight Chibi skills and the reader. The normal Forward Mobile title launch passed. [Plan and verification record](changelog/2026-12-02-game-dev-agentic-skills-standalone.md)

- **Godot Master hub import · 2026-12-02** · User-approved. Installed the pinned hub and verified upstream file integrity, Codex discovery, normal Godot startup, and both menu flows. [Plan and verification record](changelog/2026-12-02-game-dev-agentic-skills.md)

- **Rooftop giggle eye-fade warmup · 2026-12-02** · User-approved. Rooftop draws the eye fade under the Atlas clouds. On Windows Vulkan, the first visible giggle dropped from 74.7 ms to 18.8–20.0 ms in fresh-cache runs and kept its original sound. The reveal took about 0.29 seconds longer. [Plan and verification record](changelog/2026-12-01-rooftop-giggle-eye-fade-warmup.md)

- **Shared baked face transitions for Rooftop and Valley · 2026-12-01** · User-approved. Both levels load the shared face meshes, and interrupted blends continue from the displayed expression. The S11 Ultra recorded zero presentation gaps of at least 50 ms in both Rooftop running passes with expressions enabled. All 397 Windows gameplay checks passed. [Plan and verification record](changelog/2026-12-01-tab-s11-ultra-rooftop-running-hitches.md)

- **First Steps grass interaction sphere visibility · 2026-12-01** · User-approved. Hid the grass interaction sphere in parkour and climbing views while preserving the grass response. Verified camera switches and creek gameplay on desktop and simulated landscape touch, plus 397 gameplay checks. [Plan and verification record](changelog/2026-12-01-grass-interaction-sphere-visibility.md)

- **Shared water placement and First Steps waterfall · 2026-12-01** · Both checkpoints user-approved. The Chibi Water dock places still and flowing water, and the playable Valley creek now drops 1.26 m into a lower pool at its southeast outlet. Verified swimming, the lower bank exit, terrain regeneration, the Windows export, and 397 gameplay checks. [Water Placement and scene tree icons](changelog/2026-11-30-water-placement-01-editor.md) · [Waterfall placement and playable verification](changelog/2026-11-30-water-placement-02-waterfall.md)

- **First Steps Valley-wide Interactive Meadow · 2026-11-30** · User-approved. The Terrain3D swatch grows interactive grass and bellflowers across all four Valley terrain regions. Verified native painting, region seams, stone clearings, save and reopen, Forward Mobile gameplay, and 390 gameplay checks. [Plan and verification record](changelog/2026-11-30-valley-wide-interactive-meadow.md)

- **First Steps Valley editor grass rendering · 2026-11-30** · User-approved. Interactive Meadow uses the authored blade texture and lighting in the Godot editor. Verified matched Forward Mobile captures, terrain brush edits, stone clearings, the playable creek route, and 390 gameplay checks. [Plan and verification record](changelog/2026-11-30-first-steps-editor-grass.md)

- **Game design documentation rules · 2026-11-29** · Documented where gameplay and progression rules belong and how to review player-skill changes. [Game direction index](docs/README.md)

- **First Steps Valley and Rooftop Gym editor water previews · 2026-11-29** · User-approved. First Steps shows the continuous terrain-fitted river path and Rooftop Gym shows its translucent pool footprint. [Plan and verification record](changelog/2026-11-28-water-editor-preview.md)

- **First Steps Valley continuous creek river · 2026-11-29** · User-approved. Extended one terrain-fitted river from the northwest inlet through the swimming bend to the southeast outlet, with local current, caustics, refraction, foam, waves, and sun sparkles. Verified the editor preview, swimming, and desktop Forward Mobile rendering. [Plan and verification record](changelog/2026-11-29-first-steps-continuous-creek-river.md)

- **First Steps Valley terrain paint detiling · 2026-11-29** · User-approved. Terrain3D's built-in rotation and shift reduce visible repeats in Meadow Grass and Creek Earth. Verified native brush operations, matched Forward Mobile views and the Windows export. The full-journey dry-crossing failure reproduced with detiling off. [Plan and verification record](changelog/2026-11-29-terrain-paint-detiling.md)

- **Stylized art direction and Blender skills · 2026-11-29** · User-approved. Added separate guides and skills for flowers, creatures, and terrain, with a shared Blender-to-Godot workflow. Verified the bellflower, Pip, and Terrain3D pilots in Godot and checked skill discovery and guidance in Codex and Antigravity. [Plan and verification record](changelog/2026-11-29-stylized-art-and-blender-skills.md)

- **Scene, script, and asset migration · 2026-11-29** · All four checkpoints user-approved. Grouped shared features, level-specific files, and menus by responsibility. Audited 188 moves and 84 moved resource UIDs. Verified clean Godot import, gameplay, desktop and landscape-touch menus, the Windows resource pack, and Android package signing. [Shared placeables](changelog/2026-11-29-structure-01-shared-placeables.md) · [Runner and Rooftop Gym](changelog/2026-11-29-structure-02-runner-and-rooftop.md) · [First Steps Valley and water](changelog/2026-11-29-structure-03-valley-and-water.md) · [Menus and final dependency audit](changelog/2026-11-29-structure-04-menus-and-audit.md)

- **Chibi contributor instructions and skills · 2026-11-29** · User-approved. Documented feature ownership, the shared world clock, and verification workflows. Verified five repository skills, six references, and the normal Godot startup. [Plan and verification record](changelog/2026-11-29-godot-best-practices-skill.md)

- **First Steps Valley Interactive Meadow paint · 2026-11-29** · User-approved. Added a Terrain3D swatch that grows interactive grass and bellflowers on the creek bank. Stones clear vegetation under their footprint, and moving or removing them restores the original scatter. Verified native brush operations, the playable route and Forward Mobile performance. [Plan and verification record](changelog/2026-11-29-first-steps-interactive-meadow-paint.md)

- **First Steps Valley interactive creek vegetation · 2026-11-29** · User-approved. Added tinted interactive grass, rooted plant bending, and a cushion that compresses, leans, and rebounds on the west creek approach. Verified the exported route, reentry, desktop and landscape-touch menus, 387 gameplay checks, and paired Forward Mobile timings. [Main integration](changelog/2026-11-29-first-steps-interactive-creek-vegetation.md) · [Grass test](changelog/2026-11-29-first-steps-interactive-grass-test.md) · [Grass tint](changelog/2026-11-29-first-steps-creek-grass-tint.md) · [Plant and moss prototype](changelog/2026-11-29-first-steps-creek-vegetation-prototype.md)

- **First Steps woodland Scene Builder palette · 2026-11-29** · User-approved. Added 14 flowers, nine plants and leaf props, four decorative strawberries, and eight updated trees. Verified terrain placement, save and reopen, and all 35 additions in a Windows export. [Plan and verification record](changelog/2026-11-28-woodland-palette.md)

- **First Steps Valley tree placements · 2026-11-29** · Restored the twelve reviewed placements using all eight updated tree models at the Trailhead, Bend, and Back Grove. Retired the legacy ElderTree trunk. Verified the current river scene, canopy route, breeze, and full First Steps journey. [Plan and verification record](changelog/2026-11-28-first-steps-tree-placement.md)

- **First Steps Valley water shading · 2026-11-29** · User-approved across both checkpoints. Warm caustics with a spectral fringe show through clearer shallows. Soft depth bands, refraction, broken foam, render waves, and sun sparkles follow the river profile. [Warm caustics, depth, and refraction](changelog/2026-11-29-water-shading-01-caustics-and-depth.md) · [Foam, vertex waves, and sun sparkles](changelog/2026-11-29-water-shading-02-foam-waves-and-sparkles.md)

- **First Steps Forest Strawberry foliage · 2026-11-29** · User-approved. Rebuilt the large leaf blades on both Forest Strawberry Plants with rounded olive foliage and light veins. Preserved the fruit, blossoms, dew, stems, and saved placements. Verified the foliage shader and 227 Scene Builder checks. [Plan and verification record](changelog/2026-11-29-woodland-foliage-02-forest-strawberry-leaves.md)

- **First Steps Autumn Leaf Bridge · 2026-11-29** · User-approved. Added a rolled edge, raised veins and matte amber-to-rust color. Preserved the original bounds and palette settings. Verified the saved placement, 51 central-span samples, and 227 Scene Builder checks. [Plan and verification record](changelog/2026-11-29-woodland-foliage-01-autumn-leaf-bridge.md)

- **Landscape touch pause page cleanup · 2026-11-29** · User-approved. Removed the cover fringe on Map, Journal, and Options, cleaned the Journal Resume edge, and blended stray marks into the Journal paper. Verified the simulated-touch menu flow and matched 1560 × 720 Forward Mobile captures. [Plan and verification record](changelog/2026-11-29-landscape-pause-page-cleanup.md)

- **First Steps Valley river · 2026-11-29** · User-approved across all three checkpoints. The Terrain3D placement tool fits an editable reach to the valley. Chibi drifts with the downhill current, and shoreline waves and foam show where the water meets the banks and rocks. [Terrain3D placement](changelog/2026-11-28-first-steps-river-01-placement.md) · [Downhill reach and swimmable current](changelog/2026-11-28-first-steps-river-02-current.md) · [Shoreline waves and obstacle foam](changelog/2026-11-28-first-steps-river-03-shoreline.md)

- **In-game Gear preview polish · 2026-11-29** · User-approved. Centered the Gear captions, restored visible descriptions, smoothed the live previews and contact shadow, and repaired the landscape page stitching. Verified desktop and simulated landscape-touch menu flow and 370 gameplay checks. [Plan and verification record](changelog/2026-11-28-gear-preview-polish.md)

- **First Steps Boulder Shelves and VaultFooting · 2026-11-28** · User-approved. Replaced both creek shelves with rounded mossy outcrops and the vault plinth with a continuous stone landing. Preserved the authored landing collider. Verified Dry Crossing, the full First Steps journey, and the gameplay suite. [Plan and verification record](changelog/2026-11-28-first-steps-boulder-shelves-vault-footing.md)

- **First Steps boulders and moss compression · 2026-11-28** · User-approved. Fitted full-rock collision to seven boulders, removed both landing caps, replaced all three Moss Pillows, and added moss compression under Chibi’s feet and hands. Kept the three approved boulders in Scene Builder and retired the original. Dry Crossing, the First Steps journey, and 370 gameplay checks passed in isolation. [Plan and verification record](changelog/2026-11-28-first-steps-boulder-collision.md)

- **First Steps Mossy Stone footprint ripples · 2026-11-28** · User-approved. Each footfall sends a subtle ripple through the painted moss while the footprint recovers at its existing pace. Verified in Godot with 69 desktop footprint and capture checks, 27 checks with subdivision disabled, and 370 gameplay checks. [Plan and verification record](changelog/2026-11-28-mossy-stone-footprint-ripples.md)

- **First Steps Moss Mound replacement · 2026-11-28** · User-approved. Replaced nine legacy mounds and both Trailhead accents, retired the old source and runtime asset, and verified all eleven placements. Wind, Scene Builder and the isolated First Steps journey passed. [Plan and verification record](changelog/2026-11-28-first-steps-moss-mound-replacement.md)

- **First Steps Mossy Stone paint relief · 2026-11-28** · User-approved. Painted moss rises about 10 cm, compresses to ground level under Chibi’s feet, and springs back after each step. Verified in Windows Forward Mobile with 53 footprint and capture checks and 370 core gameplay checks. [Plan and verification record](changelog/2026-11-28-raised-mossy-stone-paint.md)

- **Atlas loading track smoothing · 2026-11-28** · User-approved. Smoothed the cloth ribbon edges, rounded ends and moving fill tip. Verified with matched Forward Mobile captures and both level launches on desktop and simulated landscape touch. [Plan and verification record](changelog/2026-11-28-loading-track-smoothing.md)

- **Fading footprints and surface effects · 2026-11-28** · User-approved. Larger shoe impressions dip into dirt and grass in First Steps. Dirty rooftop prints follow deck sections, ramps, and platforms. Verified in Godot and the Windows export with 370 core gameplay and 36 footprint checks. [Plan and verification record](changelog/2026-11-28-fading-footprints.md)

- **First Steps woodland tree collection · 2026-11-28** · User-approved. Eight editable Blender trees with species-specific foliage, rounded overlapping roots and a recessed, tilted oak hollow. Verified in Blender and the Godot Mobile preview. Includes two matched review sheets and the oak close-up. [Plan and verification record](changelog/2026-11-28-first-steps-tree-collection.md)

- **Jade and Shaun Blender plan · 2026-11-28** · The player marked the standalone plan superseded by the approved [character editor and shared wardrobe](#character-editor--shared-wardrobe).

  1. [Model proportions and clothing](changelog/jade-shaun-01-models.md) · Retained as the original art and likeness record.
  2. [Body rig and deformation](changelog/jade-shaun-02-body.md) · Superseded by the [shared fit on Chibi’s rig](changelog/wardrobe-01-fit.md).
  3. [Faces and expressions](changelog/jade-shaun-03-faces.md) · Superseded by the [shared expression implementation and captures](changelog/wardrobe-01-fit.md).
  4. [Godot motion and export review](changelog/jade-shaun-04-godot.md) · Superseded by the [playable presets](changelog/wardrobe-02-presets.md) and [editor and export verification](changelog/wardrobe-03-editor.md).

- **Jade and Chibi UV repair · 2026-11-28** · User-approved. Added missing UVs to Jade, modular Chibi, and the original Chibi runner. Verified the Godot imports, wardrobe and gameplay tests, and matched Rooftop Gym renders. [Plan and verification record](changelog/2026-11-28-jade-chibi-uvs.md)

- **Shaun wardrobe UV repair · 2026-11-28** · User-approved. Added the 35 missing UV maps and verified the clean Godot import, wardrobe tests, and matched Rooftop Gym renders. [Plan and verification record](changelog/2026-11-28-shaun-wardrobe-uvs.md)

### First Steps · Woodland prop art

**Approved** 2026-11-28 · **Checkpoints** 3/3 · **Final tasks** 3/3

#### 1. [Moss Boulder and Moss Mound](changelog/2026-11-28-moss-boulder-redesign.md)

- [x] Sculpt and shade both editable Blender revisions.
- [x] Render matched comparisons.
- [x] Build and render the raised-moss boulder revision.
- [x] Build and compare three Moss Boulder variants at the same scale.
- [x] Review and approve the three boulders.
- [x] Import and verify the three boulders in Godot.
- [x] Match Moss Mound to the boulders' moss and render the revision.
- [x] Review and approve the Olive Cushion mound style.
- [x] Build and compare three Moss Mound variants at the same scale.
- [x] Review and approve the Moss Mound set.
- [x] Import and verify the Moss Mound palette entries.

**Player-visible check.** Moss Boulder looks like a First Steps creek stone, and Moss Mound reads as soft ground cover.

#### 2. [VaultRoot and NaturalGate](changelog/2026-11-28-first-steps-root-arches.md)

- [x] Sculpt both rounded root forms and compare them with the First Steps concept.
- [x] Verify Dry Crossing vault reach and trailhead clearance with the revised meshes.
- [x] Refine VaultRoot's bark, tapered roots, and raised moss using the close-up reference and approved boulder material.
- [x] Add height-driven bark relief and capture matching before-and-after views.
- [x] Fade VaultRoot bark relief between 3 m and 6 m from Chibi.
- [x] Match NaturalGate's bark, moss and distance fade to VaultRoot.

**Player-visible check.** Both forms read as growing tree roots, with a readable vault and a clear trailhead passage.

#### 3. [BalanceLog birch dressing](changelog/2026-11-28-first-steps-balance-log.md)

- [x] Make a fallen birch trunk and compare its silhouette and bark with the supplied reference.
- [x] Verify the visible log aligns with the balance path and run Dry Crossing after integration.
- [x] Recess the bark scars up close, fade the effect from 3 m to 6 m, and capture matching views for review.

**Player-visible check.** The crossing looks like a fallen birch and reads as a continuous route between the landings.

### Character editor · Shared wardrobe

**Approved** 2026-11-28 · **Checkpoints** 3/3 · **Final tasks** 3/3

#### 1. [Shared fit in Blender](changelog/wardrobe-01-fit.md)

- [x] Assemble interchangeable pieces on Chibi’s animation skeleton
- [x] Verify the fit standing, sprinting and hanging
- [x] Check the mixed outfit on the playable rig and capture it for review
- [x] Fit Chibi’s original expressive mouth to Jade and verify rooftop reactions
- [x] Test gentle wind movement at the ends of Jade’s long hair and capture it in motion
- [x] Sculpt Shaun’s curls into a connected silhouette and render matched front, side and back views
- [x] Fit Chibi’s original mouth to Shaun and capture smile, pout and gasp
- [x] Give the outer curls a short wind response and verify it on the playable rig

**Player-visible check.** Jade’s hair and glasses, Chibi’s hoodie and scarf, and Shaun’s cropped pants and sneakers move together.

#### 2. [Playable presets and appearance catalog](changelog/wardrobe-02-presets.md)

- [x] Prepare three complete modular presets and color channels
- [x] Apply mixed pieces in gameplay and verify functional equipment across looks
- [x] Move character selection into the Atlas postcard and show the selected face beside Play
- [x] Verify the four-card picker, dismissal and focus return, and the selected character in gameplay

**Player-visible check.** Each original look and its mixed pieces work in the same level.

#### 3. [Editor, saved looks and export](changelog/wardrobe-03-editor.md)

- [x] Implement New Chibi access from the Atlas, preview, swatches and a custom picker
- [x] Save independent named characters and verify Atlas selection, editing, apply, cancel and restore
- [x] Exercise desktop, landscape touch, gameplay and an exported build

**Player-visible check.** Players can create, save, play, and edit named Chibis from the Atlas. Godot verified the desktop and landscape-touch flows, the wardrobe checks, and the Windows export.

- **Glide leg motion (2026-11-28)**. User-approved. The legs trail and sway more visibly in gameplay and the Gear preview. [Plan and verification record](changelog/2026-11-28-glide-leg-motion.md)

### [Strawberry pickup model replacement](changelog/2026-11-28-strawberry-pickup-model.md)

The Rooftop Gym pickup now uses the approved strawberry model. Verified collection and journal progress in Godot 4.7.2 on Mobile. The gameplay suite passed 370 checks. Approved on 2026-11-28.

- Fixed the right-page Gear artwork seam and added interactive scarf, glide, and underwater equipment previews on desktop and touch. [Gear artwork verification](changelog/2026-11-28-gear-page-line.md) · [Gear preview verification](changelog/2026-11-28-gear-preview.md)

- **Strawberry loading trail · 2026-11-28** · User-approved. The strawberry follows Atlas loading progress and leaves fairy dust, red fabric, and gold stitching. Desktop and landscape-touch launch flows and all 370 gameplay checks passed in isolation. [Plan and verification record](changelog/2026-11-28-strawberry-loading.md)

- **Quit to Main Menu · 2026-11-28** · User-approved. Pause Options returns to the title. Desktop and landscape-touch flows passed, along with all 370 gameplay checks. [Plan and verification record](changelog/2026-11-28-quit-to-main-menu.md)

- **Roaming Atlas and First Steps Valley · 2026-11-28** · User-approved, **11/11 checkpoints**. Final checkpoint tasks completed **7/7**.
  1. [Art and tracker](changelog/2026-11-27-atlas-art-and-tracker.md)
  2. [Title and transition](changelog/2026-11-27-title-and-transition.md)
  3. [Working atlas](changelog/2026-11-27-working-atlas.md)
  4. [Terrain and designer defaults](changelog/atlas-04-terrain-and-designer-defaults.md)
  5. [Water and caustics](changelog/atlas-05-water-and-caustics.md)
  6. [First dry crossing](changelog/atlas-06-first-dry-crossing.md)
  7. [Ambient breeze](changelog/atlas-07-ambient-breeze.md)
  8. [Root ledges](changelog/atlas-08-root-ledges.md)
  9. [Canopy gap](changelog/atlas-09-canopy-gap.md)
  10. [Strong wind and finish](changelog/atlas-10-strong-wind-and-finish.md)
  11. [End-to-end verification](changelog/atlas-11-end-to-end-verification.md)

- [Rooftop sun, moon and time of day · 2026-11-28](changelog/2026-11-28-rooftop-celestial-lighting.md) · User-approved. Verified phase-driven moonlight and measured at most 0.45 ms median GPU overhead across the active preview variants.

- [Rooftop cloud optimisation · 2026-11-28](changelog/2026-11-28-rooftop-weather-performance.md) · User-approved. Median GPU frame time with clouds fell 34–38% across six views on Apple M1.

- [Rooftop movement and rope polish · 2026-11-28](changelog/rooftop-30fps-movement.md) · Player-approved. All 370 checks passed at 30 fps, 60 fps and variable timing.

- [Chibi rooftop expressions · 2026-11-28](changelog/chibi-gameplay-expressions.md) · All three checkpoints approved, including automatic rooftop reactions and the exported emoji picker.

- [Title and transition · 2026-11-27](changelog/2026-11-27-title-and-transition.md)
- [Atlas art and tracker · 2026-11-27](changelog/2026-11-27-atlas-art-and-tracker.md)
- [Project structure · 2026-11-27](changelog/2026-11-27-project-structure.md)
- [Source art · 2026-11-27](changelog/2026-11-27-source-art.md)
- [Woodland assets · 2026-11-27](changelog/2026-11-27-woodland-assets.md)
- [In-game menus · 2026-11-27](changelog/2026-11-27-in-game-menus.md)
- [Main menu · 2026-11-27](changelog/2026-11-27-main-menu.md)
- [Concept art · 2026-11-27](changelog/2026-11-27-concept-art.md)
- [Concept art · 2026-11-26](changelog/2026-11-26-concept-art.md)
- [Rooftop gym · 2026-11-27](changelog/2026-11-27-rooftop-gym.md)
- [Rooftop gym · 2026-11-26](changelog/2026-11-26-rooftop-gym.md)
- [Chibi movement and animation · 2026-11-27](changelog/2026-11-27-chibi-movement-and-animation.md)
- [Chibi movement and animation · 2026-11-26](changelog/2026-11-26-chibi-movement-and-animation.md)
- [Camera and controls · 2026-11-26](changelog/2026-11-26-camera-and-controls.md)
- [Water · 2026-11-26](changelog/2026-11-26-water.md)
- [Builds and exports · 2026-11-26](changelog/2026-11-26-builds-and-exports.md)
- [Verification · 2026-11-27](changelog/2026-11-27-verification.md)
- [Verification · 2026-11-26](changelog/2026-11-26-verification.md)
