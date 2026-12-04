# First Steps · Fresh-save route and traveller polish

**Owner** Codex · **Status** Closed on the recorded route, save, LAN, and export checks by user approval on 2026-12-04.

## Player intent

From Title, a new player can find the traveller, understand how to get help from Fern, see what the bench still needs, and recognize the traveller's gratitude and rest when the project finishes. The same accepted actions work on touch and desktop. The existing recipe, XP threshold, save, and LAN authority govern the loop.

## Approved scope and starting files

- Start with the [normal-entry Lookout route](../tests/test_first_steps_creek_lookout.gd), a separate fresh save per input layout, and the [gameplay rules](../docs/gameplay/first-steps-colony-demo.md). Compare the existing wording and states at the oak, Fern, the bin, and the Journal. Capture anything the fixture exercises through an authority helper so it is distinguishable from player input.
- Improve the traveller Journal, relevant Gear and Skills controls, local gameplay prompts, and the menu route into First Steps where the baseline identifies friction. Use the existing illustrated artwork and Godot controls. Start with [Pause Journal](../ui/menu/journal/pause_journal.gd), [touch HUD](../ui/hud/touch_controls.gd), [traveller prompts](../levels/first_steps/scripts/first_steps_lookout_traveller_controls.gd), and [Fern prompts](../levels/first_steps/scripts/first_steps_gather_controls.gd).
- Clarify Fern's delivery and make the accepted bench build feel like an ending. Start with the [worker view](../features/fairies/fairy_gather_worker_view.gd), [traveller view](../features/fairies/lookout_traveller_view.gd) and [First Steps session](../levels/first_steps/scripts/first_steps_colony_session.gd). Determine cues from committed transitions. Retry, reload and late join reconstruct the final pose without replaying the moment.
- The [LAN review record](2026-12-02-tired-traveller-06-local-lan.md) documents the accepted device coverage and the waived live network restoration check.

## Tasks and acceptance

- [x] Run and review a clean Title-to-bench route in desktop and simulated landscape touch. Record the reachability of the route, points where the next action is ambiguous, and the existing ending.
- [x] Implement the verified UI and payoff fixes with Luna Max agents, under separate file ownership. Provide an in-game next step when materials, the Supply Bin, or the bench unlock are missing. Present Fern's accepted deposit and the traveller's arrival at the bench while the player retains control.
- [x] Repeat both fresh routes and run the menu and authority regressions. Verify the ending on Retry, save reopen and guest replication. Prepare a review build.
- [ ] Review the rendered entry, Journal, Fern and oak ending on the physical device. Record screenshots and any remaining readability or choreography feedback.

## Evidence and review

Record build, engine, input layout, route steps, exact logged results, initial and final Journal/Skills/Gear states, Fern's deposit and the traveller's transition, and restored world state. Log captures and known issues in the dated record. The approved plan covers implementation. The integrated result is for player review.

## Dated record

**2026-12-02 · Fresh-save baseline.** Godot 4.7.2 Windows headless, from the production commit `3410c70`. Fresh, isolated desktop and simulated landscape-touch profiles entered First Steps through Title and the Atlas. The continuous route reached the clearing, followed the lower bank to the bridge, discovered the traveller at the oak, and returned through the upper trail. The existing project fixture then exercised normal pickup plus direct commands for the bin, Fern's order, withdrawal and the bench. The stage and seated actor survived reopening the same save. The run passed **35 desktop** and **36 touch** checks. Parallel test processes competed for the default ENet port and continued solo. Retest with per-process ports to remove that fixture interference. The headless runs established geometry and state flow. Readability and animation still need a rendered review. [Baseline logs](<C:/Users/count/Documents/Chibi-review-20261202-delivery/first-steps-polish>)

- The Journal reads the discovery stage only. It directs a fresh player to a Supply Bin before one exists and keeps the same hint while Fern works and after the player collects wood. The oak prompt gives the first missing rule but rarely says how to satisfy it.
- The Atlas mentions the creek without the traveller's goal. The character portrait doubles as the picker without a visible resting-state cue. The Join action competes visually with Play on the postcard.
- Fern's accepted deposit removes the airborne branch quickly. At the oak, the accepted build switches the traveller from waiting to seated in one frame. The world correctly owns both outcomes. The presentation can respond to the committed events and reconstruct quietly on later visits.

**2026-12-02 · Implementation ownership.** Luna Max agents own the entry UI, in-play and Journal UI, and fairy presentation independently. Codex owns the session wiring, route signs, integrated fixture and this record.

**2026-12-02 · Implementation.** The First Steps postcard names the traveller goal, shows an edit badge on the character portrait, and gives Join by IP a lighter treatment. The revised waymarks name the bridge and return trail to Fern. The Journal and oak prompt show the next step from saved project state, the player's own inventory and XP, and Fern's current job. Compact panels wrap the guidance and keep touch actions within safe bounds. Fern's accepted deposit arcs the branch to the bin. The traveller celebrates with an existing fairy clip, a spatial chime and a 1.8-second flight into the resting pose. Retry, reopen and initial LAN snapshots restore the ending quietly. Project costs, awards and world authority use their existing rules. [Gameplay guide](../docs/gameplay/first-steps-colony-demo.md)

**2026-12-02 · Integrated checks.** Windows Godot 4.7.2, headless. The [fresh-save route](../tests/test_first_steps_creek_lookout.gd) passed **47 desktop** and **52 simulated-touch** checks. It walked the approach, took Fern's job through normal input and ordinary world timing, withdrew from the bin, built at the oak, and verified both Retry and reopening. The scripted seed planting uses the placement authority. Each route used a process-local save and LAN port. The [two-game LAN fixture](../tests/test_first_steps_lan_game.gd) passed in both processes. It checked the guest's private XP guidance, live bench arrival, reconnect and reopening the host save. The focused [ending presentation](../tests/test_first_steps_ending_presentation.gd) passed, along with 395 core, 68 Lookout authority, 21 gather jobs, 26 two-client, and 23 Atlas join checks. The normal menu passed on both desktop and simulated touch. The touch layout also passed at the reference, Fold5 cover and inner, and S11 Ultra window sizes. Some route fixtures retain their prior ObjectDB exit warnings. The separate Dry Crossing fixture again reports 28 passes and fails the continuous balance-log exit to DryExit. The approved traveller route uses the timber footbridge and passed.

**2026-12-02 · Review builds.** Windows x86_64 release reached exported Title and exited successfully in a hidden headless smoke. Android ARM64 debug export verified with APK signatures v2 and v3 and declares Internet permission. The Android template printed a missing themed-icon reference warning during manifest inspection. The production package is ready for physical UI and animation review. [Builds, hashes and logs](<C:/Users/count/Documents/Chibi-review-20261202-delivery/first-steps-polish>)

**2026-12-02 · Publication approval.** The user approved committing the First Steps polish and pushing it to `origin/main`. The physical review remains open.

**2026-12-04 · User-accepted closure.** The polish shipped in `952864c`. The user accepted the existing route, save, LAN, and export evidence and waived the additional physical review of the ending.
