# Chibi changelog

## In progress

### Player map portraits, book repair, and LAN on every level

Owner: Codex. The user approved the three plans on 2026-12-04. Rooftop Gym portrait and book repair was verified and approved on 2026-12-05. Per-level LAN is the next checkpoint. Verified checkpoints approved: 1 of 3.

- [x] [Rooftop Gym portrait and book repair](changelog/2026-12-04-player-map-portraits-book.md#2026-12-05-rendered-and-gameplay-verification). User-approved. Verified the customized portrait and name, waypoint separation and Travel, and the shared book repair.
- [ ] [LAN for each playable level](changelog/2026-12-04-level-lan.md). Start each loaded level in Private, let the host open it to a friend, and end that level's session on exit. Share admitted players' names, appearance, and positions.
- [ ] [Live companion tracking on the maps](changelog/2026-12-04-first-steps-player-map.md). The shared map checkpoint delivered the Valley map and local portrait. Companion markers follow the per-level LAN roster.

### Other active work


Add each active target here with its owner, status, and a short description. Check the current project and reread this file before editing. Update your own entry and preserve edits from other agents. When work is verified, move it to the relevant section below with the date and the checks that ran.

## Completed work

- **Alt+B for Windows bug reports · 2026-12-05** · User-approved for publication. Alt+B opens the reporter during live play and from the pause journal. Mouse look resumes after the report closes. Verified on Windows debug and release, in both levels, with all 419 gameplay checks passing. [Plan, verification, and approval](changelog/2026-12-05-bug-reporter-alt-b.md#2026-12-05--publication-approval)

- **First Steps zipline reach · 2026-12-05** · User-approved after playtesting. The Canopy Gap cable starts 40 cm lower. Chibi can jump from the swing landing after coming to a stop or with a running approach. Verified keyboard, simulated landscape touch, and the full Valley route. [Plan, verification, and approval](changelog/2026-12-05-first-steps-zipline-reach.md#2026-12-05-approval-for-publication)

- **Shared moss and flower response · 2026-12-05** · User-approved in both levels. Soft moss and flowers sway, bend when Chibi walks through them, and spring back. Moss on solid surfaces moves with its support intact. Verified the Scene Builder inventory, authored and streamed placements, desktop and simulated landscape touch, and the full Valley route. [Plan, verification, and approval](changelog/2026-12-05-shared-moss-flower-response.md#2026-12-05-approval-for-publication)

- **Shared low-poly journal map · 2026-12-05** · User-approved. Both playable levels render from generated geometry. First Steps shows Chibi’s portrait, the Trailhead return pin, and three landmark pins. All five Rooftop Travel destinations work. Verified desktop and simulated landscape touch, 419 gameplay checks, 23 Creek Lookout checks, and both export data packs. [Plan, verification, and approval](changelog/2026-12-05-shared-journal-map.md#2026-12-05-approval-and-publication)

- **Rooftop fungus block and small growable response · 2026-12-05** · User-approved. Added a solid fungus step and shared proximity bending for small mushrooms and bellflowers. Pebbles and rocks keep their existing behavior. Verified desktop and simulated landscape touch in Forward Mobile, Scene Builder placement, 154 Valley foliage checks, and 419 gameplay checks. [Plan, verification, and approval](changelog/2026-12-05-rooftop-fungus-and-growable-response.md#2026-12-05-implementation-and-verification)

- **Rooftop Gym reactive grass field · 2026-12-05** · User-approved. Added a raised field with a walk-up ramp, reactive Valley grass, a moss patch, and a solid moss-capped stone. Verified desktop and simulated landscape touch in Forward Mobile, Scene Builder placement, the First Steps creek, both export data packs, and 419 gameplay checks. [Plan, verification, and approval](changelog/2026-12-05-rooftop-reactive-grass-field.md#2026-12-05-implementation-and-verification)

- **First Steps Valley nature and mechanics test level · 2026-12-05** · User-approved. Retired the standing trees and colony demo, added meadow dressing and trail signs, and preserved the logs, roots, Pip, and one-friend LAN. All 419 core checks and 72 full-route checks passed, along with two-process LAN and Windows and Android resource-pack checks on macOS. [Plan, verification, and approval](changelog/2026-12-05-first-steps-scenic-trees.md#2026-12-05-implementation-and-verification)

- **Rooftop Gym portrait and book repair · 2026-12-05** · User-approved. The journal map shows the player's customized face at their location and reveals their name on hover, focus, or tap. A leader separates the portrait from nearby waypoints. The shared desktop book has a repaired top binding. Verified desktop and simulated landscape touch in Forward Mobile, all five Travel destinations, and all 420 gameplay checks. [Plan, verification, and approval](changelog/2026-12-04-player-map-portraits-book.md)

- **Rooftop Gym map and waypoints · 2026-12-04** · User-approved. The pause journal shows a two-page top-down rooftop map with cloud margins, a vertical zoom slider, and five pink markers. Hover shows the name. A selected marker becomes a pin and opens a parchment Travel card. Verified mouse, keyboard, controller, simulated landscape touch, and native gestures on an Android emulator. All 420 gameplay checks passed. [Plan, approval and verification](changelog/2026-12-04-rooftop-gym-map-waypoints.md#2026-12-04--two-page-map-revision)

- **Shared Windows bug reports · 2026-12-04** · User-approved. Shift+B opens the reporter in Windows release and debug. Both save to `%LOCALAPPDATA%\strawberry-hollow\bug-reports` and identify their build in diagnostics. Verified concurrent saves, clipboard, retry, and shared and legacy report retention after rebuilding. All 420 gameplay checks passed. [Plan, verification, and approval](changelog/2026-12-04-shared-bug-reports.md)

- **First Steps one-friend LAN · 2026-12-04** · User-approved on macOS. Play starts in Private. Public lets one friend join by IP for the full colony loop. Guests can reconnect or return to the Atlas and start solo play. The rendered Mac pair passed 48 host and 85 guest checks, and all 420 gameplay checks passed. Windows, physical Android, and offline-to-LAN checks are deferred. [Plan, verification, and approval](changelog/2026-12-04-first-steps-lan-modes-reconnect.md)

- **Windows debug bug reporter UI · 2026-12-04** · User-approved. Shift+B opens the two-column parchment dialog with the higher-angle ladybug and Berry Journal type. Long notes scroll above the fixed actions. The saved footer copies the complete report folder path. Verified the draft and saved states in Windows debug, including native clipboard and active LAN. All 420 gameplay checks passed. [Plan, verification, and approval](changelog/2026-12-04-pc-debug-bug-reporter-ui.md)

- **Gameplay camera wheel zoom · 2026-12-04** · User-approved. Scroll up to bring the camera closer to Chibi and down to pull back. The open-space range is 1.9–3.7 m, with her boots above the hotbar in the closest tested views. Verified in Rooftop Gym and First Steps Valley on Windows Forward Mobile. All 420 gameplay checks passed. [Plan, verification, and approval](changelog/2026-12-04-gameplay-camera-wheel-zoom.md)

- **First Steps checkpoint 10 · 2026-12-04** · User-approved. The grove keeps 12 mature trees across eight species in its original footprint, with a more natural layout that designers can edit in Scene Builder. The duplicate Birch entry is retired and the Growth Garden is editor-only. Verified the editor workflow, the desktop and simulated-touch play routes, legacy saves, and both export data packs on macOS. All 420 gameplay checks passed. [Plan, verification, and approval](changelog/2026-12-02-procedural-trees-grove.md#reopened-checkpoint--2026-12-04)

- **First Steps dry crossing exit · 2026-12-04** · User-approved. Chibi can hold forward and walk off the balance log onto the far bank. All 31 Dry Crossing checks passed headless and in Forward Mobile, including the three swim recoveries. All 420 gameplay checks passed. [Plan, verification, and approval](changelog/2026-12-04-first-steps-dry-exit.md)

- **PC debug bug reports · 2026-12-04** · User-approved. Shift+B captures the game window and opens a local report with a multiline note, game state, and recent actions. Verified Windows debug, live LAN, and shortcut exclusion on Windows release and Android. Six reports survived a rebuild with all 18 files byte-identical. [Plan, verification, and approval](changelog/2026-12-04-pc-debug-bug-reports.md)

- **First Steps checkpoint 9 · 2026-12-04** · User-approved. Pip hovers quietly near Fern in the Colony Clearing. The existing signs and **Check in** prompt guide the Creek Lookout visit. Verified the clearing, Fern’s work, the traveller and bench, save reopen, LAN reconnect, and both exported data packs. All 420 gameplay checks passed. The existing touch notice overlap is deferred. [Plan, verification, and approval](changelog/2026-12-02-colony-demo-09-pip.md#2026-12-04-revision-and-verification)

- **First Steps checkpoint 8 · 2026-12-04** · User-approved. The Trail Bench unlock has a distinct XP notice with **K** and touch paths directly to Skills. The journal shows the bench recipe and placement instruction. Supply Bins are available from the start, and LAN players share Valley progress while keeping personal XP and unlocks. Verified on macOS, in simulated landscape touch, and across LAN reconnect and save reopen. [Plan, verification, and handoff](changelog/2026-12-02-colony-demo-08-skills.md#approval-and-handoff--2026-12-04)

- **Bounded Roaming Atlas zoom · 2026-12-04** · User-approved. Zoom from 1× to 1.6× with the mouse wheel or a two-finger pinch, and pan in both directions when zoomed in. Verified on Windows and the Android emulator. All 420 gameplay checks passed. [Plan and verification](changelog/2026-12-04-atlas-zoom.md)

- **Global Expressions menu · 2026-12-04** · User-approved. The shared HUD provides Expressions on every playable map, with a cream thought cloud below Pause on touch. Verified on desktop, simulated landscape touch, LAN and the Windows export. The signed Android package was verified. [Plan and verification](changelog/2026-12-04-global-expressions.md)

- **Hold Shift to sprint · 2026-12-04** · User-approved. Either Shift key gives Chibi immediate grounded sprint speed from rest or straight-line running. Verified in Rooftop Gym and First Steps Valley, with all 420 gameplay checks passing. [Plan and verification](changelog/2026-12-04-hold-shift-sprint.md)

- **Atlas drag hint artwork · 2026-12-04** · User-approved. Clean parchment and a smoother pointing hand make the Atlas drag cue easier to read. Verified on desktop, simulated landscape touch, and a Windows export pack. All 412 gameplay checks passed. [Plan and verification](changelog/2026-12-04-atlas-drag-hint.md)

- **Rooftop Gym Atlas postcard · 2026-12-04** · User-approved. The Jump shows Chibi clearing the gap with her peach scarf trailing behind her. Verified in the desktop and simulated-touch Atlas layouts and from a Windows export pack. [Plan and verification](changelog/2026-12-04-rooftop-atlas-postcard.md)

- **Muted development audio at startup · 2026-12-04** · User-approved. Editor play sessions and debug builds start with Master muted and preserve the saved volume. Release builds use saved audio preferences or standard defaults. Verified in the editor and native macOS debug and release exports. [Plan and evidence](changelog/2026-12-04-dev-audio-startup.md)

- **Eight plantable Valley trees · 2026-12-04** · User-approved. All eight species can grow together in the Valley clearing, with 6 Colony Craft XP per tree and a one-time gold shower at maturity. New and existing saves receive the seven new seeds. Verified Gear and planting on keyboard, controller, and simulated landscape touch, plus save reopening and LAN inventory restoration. [Plan and evidence](changelog/2026-12-04-valley-tree-planting.md)

- **Eight-species tree growth garden · 2026-12-04** · User-approved garden with smooth growth at 45 and 120 seconds and one falling gold maturity shower per species. The authored Valley woodland starts mature. [Plan and evidence](changelog/2026-12-04-tree-growth-garden.md)

- **Forked Birch smooth growth · 2026-12-04** · Continuous planting growth and a one-time falling gold maturity shower verified and accepted for use as the garden baseline. [Plan and evidence](changelog/2026-12-04-forked-birch-growth.md)

<a id="first-steps-tired-traveller-and-local-lan"></a>

- **First Steps tired traveller and local LAN · 2026-12-04** · All six checkpoints closed. Chibi can discover the traveller at Creek Lookout, use Fern’s delivery to build the oak bench, and reopen the save with the traveller seated. Play hosts the save automatically, and Join by IP connects to it. The user accepted the recorded desktop, simulated-touch, and S11 checks and waived the remaining Fold5 UI and LAN reviews and live network restoration check. [Device baseline](changelog/2026-12-02-tired-traveller-01-device-baseline.md) · [Illustrated UI and accessibility](changelog/2026-12-02-tired-traveller-02-illustrated-journal.md) · [Lookout discovery](changelog/2026-12-02-tired-traveller-03-lookout-discovery.md) · [Fern and the oak bench](changelog/2026-12-02-tired-traveller-04-bench-and-recovery.md) · [Startup and performance](changelog/2026-12-02-tired-traveller-05-startup-performance-exports.md) · [Solo-first LAN](changelog/2026-12-02-tired-traveller-06-local-lan.md)

- **Fold5 Android verification and performance · 2026-12-04** · Closed on the existing device and host evidence. Valley terrain and Rooftop facial transition stalls were fixed and verified. Additional sustained device runs were waived, and remaining host warnings are documented. [Original benchmark](changelog/2026-12-01-fold5-android-benchmark.md) · [Valley terrain](changelog/2026-12-01-fold5-fixes-01-valley.md) · [Rooftop stalls](changelog/2026-12-01-fold5-fixes-02-rooftop.md) · [Rebenchmark](changelog/2026-12-01-fold5-fixes-03-rebenchmark.md) · [Host warnings](changelog/2026-12-01-fold5-fixes-04-host-warnings.md)

- **Android layouts, startup, and Rooftop jump dust · 2026-12-04** · Published implementation and accepted the recorded platform checks. The native S11 comparison covered the first-jump hitch. Further physical Fold5 verification was waived for this review. [Responsive UI](changelog/2026-12-01-android-responsive-ui.md) · [Startup plan](changelog/2026-12-01-startup-splash-loader.md) · [S11 device results](changelog/2026-12-01-tab-s11-ultra-mali-verification.md) · [Hitch isolation](changelog/2026-12-01-tab-s11-ultra-rooftop-hitch-isolation.md) · [Dust warmup](changelog/2026-12-01-rooftop-jump-dust-warmup.md)

- **First Steps fresh-save polish · 2026-12-04** · Accepted the desktop and simulated-touch route, Retry, and save reopen results. The user closed the checkpoint on the existing evidence and waived further physical review of the ending. [Plan and verification](changelog/2026-12-02-first-steps-route-polish.md)

- **Android Back and Atlas pin label · 2026-12-04** · Android Back dismisses one pause layer per press. The Atlas opens with the entire First Steps Valley ribbon visible. Verified the upstream integration on Windows and simulated landscape touch, and verified the signed Android APK. The user approved publication. [Plan and verification](changelog/2026-12-02-android-back-atlas-pin.md)

- **Picnic button frames and states · 2026-12-04** · User-approved. Applied three sizes with dynamic labels, faded pink-red at rest, the approved coral and plum on hover or focus, and gray when disabled. Verified desktop and simulated landscape-touch menus and loading all nine textures from a Windows release. [Approved artwork](changelog/2026-12-03-picnic-button-outlines.md) · [Game integration, verification and approval](changelog/2026-12-03-picnic-button-integration.md)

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
