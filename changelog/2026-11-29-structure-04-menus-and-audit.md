# Scene, script, and asset migration · 4 of 4

**Owner** Codex · **Status** Planned, pending checkpoint 3

## Intent

Make menus and their private art easy to find, then verify the final layout from import through shipped builds.

## Tasks

- [ ] Keep `ui/menu/main_menu.tscn` as the configured title entry and put its controller in `ui/menu/scripts/`. Group title controls and title art scenes, scripts, and shader under `title/`, Atlas catalog and scenes and their support files under `atlas/`, desktop and mobile settings views under `options/`, pause journal and Gear helpers under `journal/`, and Chibi editor and thumbnail code under `character/`. Retain shared art and controls in the menu’s common folders. Put the loose title-only textures in `art/title/` and the options backdrop in `art/options/`. Put `title_berry.png` in `art/shared/` because title, Atlas, and Valley Finish all use it. Keep its import companion. Keep HUD and settings under their existing roots.
- [ ] Update `.tscn`/`.tres` references, preloads, composed asset paths, and title, HUD, and Atlas callers. Reconcile the final paths in `AGENTS.md`, task references, Scene Builder guidance, and active plans that use moved entry points. Review shared asset roots against importer and exporter inputs. Keep `Data/scene_builder/`, shared libraries, authoring sources, and add-ons at their established roots.
- [ ] Run a clean import and scan for stale runtime paths, unresolved UIDs, and locally cached-only imports. Run the gameplay suite, desktop and simulated landscape-touch menu flows, Atlas catalog, and wardrobe checks. Use the title entry to launch both maps, verify Back and focus restoration, and pause and resume. Compare fixed views for title and menus, especially masks, stamps, and Gear previews.
- [ ] Produce fresh Windows Desktop and Android export packages using the checked-in presets and verify dynamic assets in the Windows pack and on Android when a device is available. Record packaging versus device coverage separately and carry any unavailable checks into the review record. Review the complete migration diff for behavior changes and close the tracker after user approval.

## Acceptance and evidence

The title, Atlas, wardrobe, and pause menus look and respond as before. Both launch routes and shipped art resolve without relying on the old paths or an existing import cache. Record renderer and platform, resolution, build and device details, matched views, output and smoke results, and the final review decision.

2026-11-29. Drafted. Depends on the approved and published [valley and water checkpoint](2026-11-29-structure-03-valley-and-water.md).
