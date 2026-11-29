# Quit to Main Menu

## 2026-11-28 · Plan

**Owner** Codex · **Status** implementation approved on 2026-11-28

The player can open the pause journal, select Options, and choose **Quit to Main Menu** to leave the current level and return to the title screen. The action returns directly to the title when activated.

- [x] Add a shared Options button using the existing button styling and responsive layout in `ui/menu/journal/journal_settings.gd`. Wire its request through `ui/menu/journal/pause_journal.gd` and `ui/hud/touch_controls.gd`. Use the configured main scene in `project.godot` and clear pause on a successful scene change.
- [x] Extend `tests/test_menu_level_flow.gd` to exercise the new route as well as Resume. Run the gameplay suite and launch from the normal Godot entry point. Check desktop keyboard/controller navigation and landscape touch, then start a level again from the title.
- [x] Record test results, renderer, resolutions, captures, and any remaining issues. Submit the result for user review before the checkpoint commit and push.

**Acceptance.** The button is visible and reachable in pause Options on desktop and landscape touch. Activating it opens the title screen with working input, and the player can start another level. Resume still returns to the current level.

**Dependencies.** Existing journal controls, HUD pause handling, and title scene. No plugin or generated scene changes are needed.

**Next action.** Close the approved checkpoint in a dedicated commit on main.

## 2026-11-28 · Implementation and verification

- Added the shared action in `ui/menu/journal/journal_settings.gd`, connected keyboard and controller focus and confirmation in `ui/menu/journal/pause_journal.gd`, and restored the configured title scene and pause state through `ui/hud/touch_controls.gd`.
- Expanded `tests/test_menu_level_flow.gd`. The desktop run used keyboard Down and controller A. The landscape layout used simulated touch. Both passed Rooftop Gym → pause → Resume → pause → Options → Quit to Main Menu → title Play → Atlas → First Steps Valley.
- The configured game entry point launched successfully. Used Godot 4.7.2 on Windows, Forward Mobile with Vulkan, at 1280 × 720. Reviewed [desktop capture](C:/Users/count/AppData/Local/Temp/chibi-quit-desktop.png) and [landscape touch capture](C:/Users/count/AppData/Local/Temp/chibi-quit-touch.png).
- The headless gameplay suite passed all 370 checks. Both menu runs exited successfully. The menu test from HEAD also prints the shutdown warning about three ObjectDB instances without exercising the quit action.

**Review.** The user approved the verified checkpoint on 2026-11-28 and authorized its dedicated commit and push to origin/main.
