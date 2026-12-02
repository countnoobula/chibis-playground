# Colony demo · 8. Skills, unlocks, and HUD polish

**Owner** Codex · **Status** Verified · authorized in the upfront plan · **Checkpoint** 8 of 11

Chibi earns progress through successful work. A Skills tab in the in-game journal shows the current level, XP to the next threshold, and the next unlock. The first threshold makes a new colony object available for placement.

- [x] Recover the [original Skills journal mockup](../source_art/concept_art/Menus/skills-journal-reference.png) and copy it unchanged into the concept-art library for the handoff. Record the user's three progression choices in the [player skill design](../docs/player-skils/colony-demo.md).
- [x] Put the eligible gathering, planting and building actions, XP values, thresholds and unlock IDs in checked-in data. Connect the awards to the existing successful action commits and save XP with the stable player and completion IDs. Rejection, cancel, duplicate confirms and save reopen must not award twice. [Progression guidance](../docs/references/activity-progression.md#stable-completion-credit)
- [x] Extend the [pause journal](../ui/menu/journal/pause_journal.gd) with a compact Skills page using the recovered layout. Show earned progress and the next unlock. Read a snapshot on open and respond to committed changes. Check tab order and focus for desktop, gamepad and landscape touch.
- [x] Match the mockup's in-game XP notification. Use the skill icon, readable XP amount, progress bar, and clear level-up and unlock states on the journal-style card. Keep it away from Chibi, the hotbar, placement prompts, and active touch zones at wide and narrow landscape sizes. Keep it readable against bright and shaded Valley backgrounds. Handle back-to-back earned awards without stacking cards over the scene. If the notification offers Open Skills, retain gameplay focus until the player activates it.
- [x] Wire the proposed trail bench into the build catalog as the first unlock. Verify eligibility before and after crossing the threshold in both the UI and world validation. Test a threshold crossed by the last action in the walkthrough, and saved award state after reopen.

**Acceptance.** Each of the three activity types grants visible feedback once. The player recognizes the level-up, can open Skills, place the unlocked object, and reload with the unlock intact. Compare XP and level-up captures with the mockup in desktop and narrow landscape-touch play. Verify readability while moving and placing an item.

## Dated record

**2026-12-02 · Implementation.** Started from `bbcb1eb` on `origin/main`. Colony Craft grants 4 XP for a gather, 6 for planting, and 10 for building. At 20 XP the player reaches level 2 and can build the Trail Bench with two river pebbles and one branch wood. The Luna agents own the data and bench, the per-player award and unlock transaction, and the journal and notification design. The lead owns the HUD/session binding and integrated checks. The attached Strawberry Hollow map is recorded in the [optional expansion plan](2026-12-02-first-steps-map-expansion.md#strawberry-hollow-concept-reference).


**2026-12-02 · Verification.** [Colony Craft data](../features/colony/progression/colony_craft.tres) defines the rewards and threshold. The host saves completion credit with the player and action, then signals the journal and notification. An award displays the unlock only when the threshold is first crossed. The toast groups closely spaced awards into one card below retry. The Skills tab shows the same track and unlock as placement validation. A failed save, rejected placement, duplicate action and Fern’s deliveries cannot grant extra credit.

- Godot 4.7.2, macOS Apple M1, Forward Mobile and Metal. Normal Title → Atlas → First Steps progression passed 26 desktop checks at 1280×720 and 29 simulated landscape-touch checks at 844×390, with captures in `/tmp/chibi-c8-captures/` and `/tmp/chibi-c8-captures-touch/`. The sequence covers the gather card, combined level-up and reward, Skills during pause, resumed placement and reopening with 34 XP.
- The [authority suite](../tests/test_colony_progression_authority.gd) passed 15 checks, including retry after a failed save and unlock eligibility. The 395-check gameplay suite and default-clock desktop and touch menu regressions passed. The release pack reopened, reached level two and placed the unlocked bench. The Android project pack contained the same skill and bench assets. Native Windows and physical Android play remain open.
- The user authorized this checkpoint and its dedicated push with the execution plan. Luna High handled the award transaction, editable definition, bench, and two UI surfaces. Next checkpoint is Pip's persistent level-session follower.
