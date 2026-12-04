# Rooftop Gym Atlas postcard · 2026-12-04

**Owner** Codex lead, with scoped implementation by GPT-6 Luna at Max reasoning. **Status** Scarf revision implemented, verified, and user-approved on 2026-12-04.

When players select Rooftop Gym, the postcard should show the kind of jump they can try and where it happens. The current art shows the Mint Street skyline from roughly the same distance as the map, with the windsock as the main clue. The proposed image brings the view onto the course. Chibi jumps toward a clear landing ledge, with the roofline and the Atlas windsock in the background. The illustration should share the soft, painted look of the First Steps Valley postcard.

## Starting files

- [Atlas catalog](../config/roaming_atlas.json) supplies separate postcard and pin textures. The active postcard uses [rooftop_gym.png](../ui/menu/art/atlas/postcards/rooftop_gym.png). First Steps [postcard art](../ui/menu/art/atlas/postcards/first_steps.png) provides the style reference.
- [Atlas postcard scene](../ui/menu/atlas/atlas_postcard.tscn) crops the picture to fill the stamp. The [postcard controller](../ui/menu/atlas/atlas_postcard.gd) uses a second stamp shape in the landscape touch layout. Both crops should keep Chibi and the landing ledge readable.
- [Playable Rooftop Gym](../levels/rooftop_gym/rooftop_parkour_gym.tscn) supplies the course geometry for reference. The [normal startup scene](../ui/menu/startup/startup_loader.tscn) leads into the Atlas.

## Plan and acceptance

- [x] Inspect the current postcard, its Atlas presentation, the playable scene, and the current project renderer settings. The existing postcard fills a 236 × 199 logical-pixel opening in the desktop scene. The touch layout has its own crop.
- [x] Capture reference views of the current roof and prepare three painted compositions for selection.
- [x] Confirm that the selected composition stays legible in both crops.
- [x] Import the selected PNG and point the Rooftop Gym sticker at it through the Atlas catalog. Scope the integration to that entry and its art.
- [x] Compare before and after through Title → Play → Atlas → Rooftop Gym on Windows Forward Mobile at desktop and simulated landscape-touch sizes. Record the renderer, driver, resolution, and captures. Run the catalog and menu-flow checks in both layouts, plus the gameplay suite. Verify the art loads and the Gym launches from a fresh exported pack.
- [x] Add the requested scarf tail, then confirm that its tip and the landing stay visible in the side and bottom stamp crops. Repeat the catalog and exported texture checks.
- [x] Present the captured desktop and touch postcards for user review and record approval.

**Acceptance** Chibi and the chosen route or action are legible at stamp size on both layouts. The view reads as a rooftop above Mint Street, and the course remains recognizable on launch.

## 2026-12-04 · Planning review

Reviewed the existing [desktop capture](../source_art/LayoutReview/working-atlas-desktop-rooftop.jpg) and the current project files. Proposed the action-focused illustrated direction. The player requested three options before selecting artwork.

## 2026-12-04 · Concept review

Captured three fixed reference views of the playable course at 960 × 800 in Godot 4.7.2 on Windows, Forward Mobile with Vulkan 1.4.357 on an RTX 4070 Ti SUPER. Used the built-in image generation tool with those views, the two Atlas postcards, and the Chibi character art as references. Visually reviewed all three 1374 × 1145 PNGs.

Review files are in the chat's visualization folder `C:/Users/count/.codex/visualizations/2026/12/04/01a2419f-62ee-7413-be9d-f44cebec26e3`.

1. `01-the-jump.png` shows Chibi mid-leap between two pastel-capped gym blocks.
2. `02-the-rooftop-route.png` shows the rooftop course from above, looking toward the windsock.
3. `03-the-climb.png` shows Chibi reaching up the climbing tower, with the pool below.

The player selected **The Jump** and requested to see the Rooftop Gym postcard in the Atlas after integration. In-context crops and export verification are pending.

## 2026-12-04 · In-Atlas review

GPT-6 Luna at Max reasoning imported the selected [PNG](../ui/menu/art/atlas/postcards/rooftop_gym_the_jump.png) and adjusted the Rooftop Gym sticker in the [catalog](../config/roaming_atlas.json). The 1374 × 1145 PNG matches the chosen concept by SHA-256, `2B3D58036531A03D0D18785E5DEF16709573CEA3AA62F940F9732AA30F18808D`.

The lead followed Title → Play → Rooftop Gym and confirmed the new texture path in the running postcard. On Windows, Godot 4.7.2 used Forward Mobile, Vulkan 1.4.357 and an RTX 4070 Ti SUPER. Chibi, the gap and the landing all remain visible in the side and bottom stamp crops. Play opened Rooftop Gym in all three views.

| Capture | Window size | Stamp opening in logical pixels |
| --- | --- | --- |
| `desktop-the-jump.png` | 1280 × 720, desktop | 236 × 199 |
| `landscape-touch-the-jump.png` | 844 × 390, simulated touch | 236 × 199 |
| `compact-touch-the-jump.png` | 1000 × 720, simulated touch | 206 × 204.8 |

The visualization folder also contains matched `*-previous.png` captures. The catalog test and desktop and simulated-touch menu suites passed through Rooftop Gym, pause and resume. The gameplay suite passed 412 checks. A fresh Windows debug export included the imported texture. The exported pack loaded The Jump from the configured startup flow and launched the Gym in a headless harness. A native executable smoke run reached startup. The headless menu and pack runs completed with Godot exit-time resource warnings. Physical-device review is outside this postcard check.

The artwork choice is approved. The in-Atlas review and the checkpoint commit and push are pending.

## 2026-12-04 · Scarf revision

The player marked the area behind Chibi's neck and rear arm for a trailing scarf tail. The built-in image editing tool added one peach cloth tail with a soft wave to the left. Luna Max reimported the revised 1374 × 1145 PNG at the same postcard path using its existing import UID. Revised SHA-256 is `26E121716E499879F694B0E8BD8A94280F177B50A82024C69AFCA7A750F018EC`.

The side and bottom stamps both show the complete tail and the landing. Repeated Title → Play → Rooftop Gym and launched the gym at desktop 1280 × 720, wide simulated touch 844 × 390 and compact simulated touch 1000 × 720 on Windows Forward Mobile with Vulkan 1.4.357. The Atlas catalog test passed, and a fresh Windows export pack loaded the revised texture and launched the gym. The preview folder contains `the-jump-with-scarf.png` and the three in-game captures named `desktop-scarf-the-jump.png`, `landscape-touch-scarf-the-jump.png`, and `compact-touch-scarf-the-jump.png`.

## 2026-12-04 · Player approval

The player approved the scarf version and authorized publication to `origin/main`. The dedicated commit, “Update the Rooftop Gym Atlas postcard”, contains the chosen PNG, its Godot import settings, the catalog entry, and the changelog.
