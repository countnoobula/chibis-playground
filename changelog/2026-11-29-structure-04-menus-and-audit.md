# Scene, script, and asset migration · 4 of 4

**Owner** Codex · **Status** Implemented, verified, and user-approved

## Intent

Make menus and their private art easy to find, then verify the final layout from import through shipped builds.

## Tasks

- [x] Keep `ui/menu/main_menu.tscn` as the configured title entry and put its controller in `ui/menu/scripts/`. Group title controls and title art scenes, scripts, and shader under `title/`, Atlas catalog and scenes and their support files under `atlas/`, desktop and mobile settings views under `options/`, pause journal and Gear helpers under `journal/`, and Chibi editor and thumbnail code under `character/`. Retain shared art and controls in the menu’s common folders. Put the loose title-only textures in `art/title/` and the options backdrop in `art/options/`. Put `title_berry.png` in `art/shared/` because title, Atlas, and Valley Finish all use it. Keep its import companion. Keep HUD and settings under their existing roots.
- [x] Update `.tscn`/`.tres` references, preloads, composed asset paths, and title, HUD, and Atlas callers. Reconcile the final paths in `AGENTS.md`, task references, Scene Builder guidance, and active plans that use moved entry points. Review shared asset roots against importer and exporter inputs. Keep `Data/scene_builder/`, shared libraries, authoring sources, and add-ons at their established roots.
- [x] Run a clean import and scan for stale runtime paths, unresolved UIDs, and locally cached-only imports. Run the gameplay suite, desktop and simulated landscape-touch menu flows, Atlas catalog, and wardrobe checks. Use the title entry to launch both maps, verify Back and focus restoration, and pause and resume. Compare fixed views for title and menus, especially masks, stamps, and Gear previews.
- [x] Produce fresh Windows Desktop and Android export packages using the checked-in presets and verify dynamic assets in the Windows pack and on Android when a device is available. Record packaging versus device coverage separately and carry any unavailable checks into the review record. Review the complete migration diff for behavior changes.

## Acceptance and evidence

The title, Atlas, wardrobe, and pause menus look and respond as before. Both launch routes and shipped art resolve without relying on the old paths or an existing import cache. Record renderer and platform, resolution, build and device details, matched views, output and smoke results, and the final review decision.

2026-11-29. Drafted. Depends on the approved and published [valley and water checkpoint](2026-11-29-structure-03-valley-and-water.md).

2026-11-29. The user approved checkpoint 3 and requested checkpoint 4 with Luna Max delegation. Verified checkpoint 3 on `origin/main` at `5444d05`. Checkpoint 4 stops for review after Godot verification.

## Implementation and verification · 2026-11-29

- Three Luna Max agents moved 73 files, including script and shader UID companions and six texture import sidecars. The controller, title, Atlas, options, journal and Gear, and character editor files now have their own folders. The title scene, shared font, and existing art libraries retain their entry paths. The berry texture now lives under `ui/menu/art/shared/` and is used by the title, Atlas, and Valley Finish. Updated the HUD, Valley Finish, Atlas test, contributor guide, Scene Builder guide, and affected changelog paths.
- The final audit inventoried 188 moves from `b50cb24` across the four checkpoints. No old `res://` paths remained in the 1,707 scanned runtime and authoring resource files. Godot resolved all 84 moved resource UIDs to their new destinations after a fresh import. The complete runtime, test, and tool comparison found path and import-cache updates plus the Atlas test assertion described below. The Scene Builder catalog, shared asset and authoring roots, exporter inputs, and vendored add-ons retain their established locations.
- Godot 4.7.2 on Apple M1 macOS clean-imported the baseline and candidate. The candidate passed 387 gameplay checks and 227 Scene Builder collection checks. The original Atlas catalog test failed on both builds because it expected Tab to skip the wardrobe portrait. Updated the test to check the existing selected pin → portrait → Play focus order. The corrected test passed on baseline, candidate, and the Windows resource pack.
- Forward Mobile on Metal passed the configured title, Atlas Back and focus restoration, both level launches, pause, Resume, quit, replay, wardrobe selection, and custom character persistence at 1280 × 720 desktop and 844 × 390 simulated landscape touch. Eight matched views per layout covered title, options, Atlas, wardrobe, journal stamps, and the scarf, snorkel, and lantern Gear previews. Title, options, Atlas, and wardrobe captures were pixel-identical. Journal and Gear captures shared the same layout and pose after waiting for the backdrop and sampling the same animation time. Their largest mean RGB difference was 0.021 on the 0–255 scale. Captures and the audit inventory are in the local `chibi-menu-audit.JOVeLzm5XQ` test directory.
- The Windows Desktop release preset produced an x86-64 `Chibi.exe`, `Chibi.pck`, and Terrain3D DLL. Both layouts completed the full menu regression using only the PCK and the macOS Terrain3D framework in a disposable folder. Pack checks also loaded the title options backdrop, Atlas mask and postcard artwork, journal stamps, and the three Gear previews. Windows executable launch remains unverified on this macOS host. The known Callable serialization warning recurred during Windows export.
- The Android debug preset produced a signed arm64 `Chibi.apk`. The signature, package metadata, target SDK 36, Terrain3D library, catalogs, moved shaders, and shared berry remap were verified from the APK. The Android packaging tool reported the same themed-icon warning for baseline and candidate. ADB found no connected Android device, so runtime coverage for Android is the desktop landscape-touch simulation.

**Review.** On 2026-11-29 the user approved checkpoint 4 and requested publication to `origin/main` and closure of the migration. All four checkpoints are approved. The dedicated commit is titled `Organize menus and close the asset migration`.
