# In-game menu shortcuts

## 2026-12-03 · Plan

**Owner** Codex · **Status** Implemented, verified, and user-approved.

While playing Rooftop Gym or First Steps Valley, one key opens the pause journal directly to the requested page. **M** opens Map, **J** opens Journal, **I** opens Inventory on the Gear page, and **K** opens Skills. These shortcuts open pages from gameplay. **Esc** and **Resume** return to play.

### Implementation

- Add four named keyboard actions to `project.godot`. Bind them to the displayed letters. Accept a single unmodified press and ignore release and key repeat.
- Handle the actions in `ui/hud/touch_controls.gd` when gameplay accepts input and the pause journal is closed. Reuse the existing pause lifecycle and let `ui/menu/journal/pause_journal.gd` select and focus the requested page through the same path as its tabs. Inventory already uses the left page of Gear and shows the runner’s live items.
- Record the bindings in `docs/gameplay/first-steps-colony-demo.md`. Use Godot’s built-in InputMap with the project’s Godot 4.7.2 installation and Mobile renderer.

### Acceptance and evidence

- Extend `tests/test_menu_level_flow.gd` to send real key events after launching each level from the Atlas. Verify all four pages open, the correct tab receives focus, and **I** shows the inventory grid. Start each shortcut check from gameplay so it proves direct navigation, even after visiting a different page.
- Verify that key repeat and modified presses leave gameplay active, and that the existing **Esc**, **Resume**, controller, and touch flows work. Run the gameplay suite and the desktop and simulated landscape-touch menu flows. Exercise the shortcuts from the normal rendered entry point and record the platform, renderer, and any checks that could not run.
- After plan approval, delegate the implementation to GPT-6 Luna Max. Review the changes and record results here. Present the verified checkpoint for user review. After checkpoint approval, commit and push the scoped changes, and confirm the commit on the tracking branch.

### Review

The baseline has one shared pause journal for both levels. It already contains the four destinations, with Inventory inside Gear. There were no existing bindings for these four letters. The user approved the plan on 2026-12-03.

## 2026-12-03 · Implementation and verification

GPT-6 Luna Max implemented the four InputMap actions in `project.godot`. `ui/hud/touch_controls.gd` opens the existing pause journal only during active gameplay. `ui/menu/journal/pause_journal.gd` shares page selection with the tabs, and the HUD restores tab focus after the pause backdrop capture reveals the book. The First Steps gameplay guide lists the bindings.

- `tests/test_menu_level_flow.gd` passed from the configured startup scene in headless desktop and simulated landscape touch. Both level launches tested all four shortcuts, correct tab focus, the Inventory grid, Esc and Resume, and ignored Alt, repeat, and already-paused input. The existing controller navigation and touch menu checks passed.
- The same flow passed in the rendered build on macOS 27.2.1, Apple M1, Godot 4.7.2, Forward Mobile via Metal, at 1280 × 720. The test sent keyboard events through the game viewport and checked focus after the rendered pause capture. The baseline and integrated runs both reported 15 objects at shutdown. Physical Android was outside this run.
- `tests/run_tests.gd` passed all 396 gameplay checks. `git diff --check` passed.

## 2026-12-03 · Checkpoint approval

The user approved the verified shortcuts and requested the dedicated commit and push to `origin/main`. This record accompanies that commit.
