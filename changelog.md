# Chibi changelog

## In progress

### First Steps colony-builder demo

**Owner** Codex · **Current checkpoint** 2. Two-chunk prototype and terrain budget · **Status** Checkpoint 1 verified, next checkpoint underway · **Authorized checkpoints** 11 of 11

- [x] Prepare the [execution plan and Antigravity handoff](changelog/2026-12-02-chibi-expansion-execution.md) for one upfront review.
- [x] [Godot Master and architecture](changelog/2026-12-02-godot-master-chibi-architecture.md). Patch skill routing and examples, and document Chibi's state ownership and signal direction.
- [ ] [Two-chunk prototype and terrain budget](changelog/2026-12-02-first-steps-streaming-01-prototype.md). Verify traversal and saved state and measure terrain and gameplay costs separately.
- [ ] [Streamed Valley demo clearing](changelog/2026-12-02-first-steps-streaming-02-valley.md). Add the demo route within the current terrain through the normal Atlas entry.
- [ ] [Procedural tree pipeline](changelog/2026-12-01-procedural-trees.md). Prove reproducible birch, oak, and fir presets, age and season previews, and native Godot bakes.
- [ ] [Gathering, inventory, hotbar, and carrying](changelog/2026-12-02-colony-demo-05-hotbar.md). Reuse Gear for the inventory, assign hotbar slots, show the carry pose, and retire the berry tally.
- [ ] [Planting and world saves](changelog/2026-12-02-colony-demo-06-planting.md). Preview, plant, and reload a growing tree without duplicate objects or costs.
- [ ] [Colony building and fairy villager work](changelog/2026-12-02-colony-demo-07-colony.md). Build a supply bin, give a fairy villager an order, and document animation states for Antigravity.
- [ ] [Skills, unlocks, and HUD polish](changelog/2026-12-02-colony-demo-08-skills.md). Match the XP notification mockup, verify the HUD in motion, and unlock a second buildable object.
- [ ] [Pip follower](changelog/2026-12-02-colony-demo-09-pip.md). Bring the existing fairy into First Steps and verify camera-safe following through the route.
- [ ] [Woodland roster and integrated playtest](changelog/2026-12-02-procedural-trees-grove.md). Produce presets for all eight approved trees, add a small streamed grove and verify the complete demo.
- [ ] [Multiplayer readiness](changelog/2026-12-02-colony-demo-11-multiplayer.md). Verify two logical clients against one authority, with retries, conflicting requests, separate chunk interest, and snapshots.

**Optional after the demo** [Expand the Valley map](changelog/2026-12-02-first-steps-map-expansion.md) if quota and the measured terrain budget allow. Keep the handoff current even when this work is deferred.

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
