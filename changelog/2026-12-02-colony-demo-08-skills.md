# Colony demo · 8. Skills, unlocks, and HUD polish

**Owner** Codex · **Status** Queued after gathering, planting and building · **Checkpoint** 8 of 11

Chibi earns progress through successful work. A Skills tab in the in-game journal shows the current level, XP to the next threshold, and the next unlock. The first threshold makes a new colony object available for placement.

- [x] Recover the [original Skills journal mockup](../source_art/concept_art/Menus/skills-journal-reference.png) and copy it unchanged into the concept-art library for the handoff. Record the user's three progression choices in the [player skill design](../docs/player-skils/colony-demo.md).
- [ ] Put the eligible gathering, planting and building actions, XP values, thresholds and unlock IDs in checked-in data. Connect the awards to the existing successful action commits and save XP with the stable player and completion IDs. Rejection, cancel, duplicate confirms and save reopen must not award twice. [Progression guidance](../docs/references/activity-progression.md#stable-completion-credit)
- [ ] Extend the [pause journal](../ui/menu/journal/pause_journal.gd) with a compact Skills page using the recovered layout. Show earned progress and the next unlock. Read a snapshot on open and respond to committed changes. Check tab order and focus for desktop, gamepad and landscape touch.
- [ ] Match the mockup's in-game XP notification. Use the skill icon, readable XP amount, progress bar, and clear level-up and unlock states on the journal-style card. Keep it away from Chibi, the hotbar, placement prompts, and active touch zones at wide and narrow landscape sizes. Keep it readable against bright and shaded Valley backgrounds. Handle back-to-back earned awards without stacking cards over the scene. If the notification offers Open Skills, retain gameplay focus until the player activates it.
- [ ] Wire the proposed trail bench into the build catalog as the first unlock. Verify eligibility before and after crossing the threshold in both the UI and world validation. Test a threshold crossed by the last action in the walkthrough, and saved award state after reopen.

**Acceptance.** Each of the three activity types grants visible feedback once. The player recognizes the level-up, can open Skills, place the unlocked object, and reload with the unlock intact. Compare XP and level-up captures with the mockup in desktop and narrow landscape-touch play. Verify readability while moving and placing an item.
