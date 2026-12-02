# First Steps tired traveller · 2. Illustrated journal and Gear/HUD review

**Owner** Codex · **Checkpoint** 2 of 6 · **Status** Implemented and checked headlessly. Native visual repeat carried to checkpoint 5 · **Approved checkpoints** 0 of 6

**Sequence approval.** The user approved the full sequence on 2026-12-02. Start only after the checkpoint 1 baseline has been reviewed and approved. This checkpoint also has an independent review gate.

## Player intent

The pause journal should read as one illustrated book rather than a set of unrelated menu panels. Every page remains legible and usable on desktop and landscape touch, and the player can still reach Gear, return to play, and understand the gameplay HUD at a glance.

## Scope

Complete an illustrated visual pass across **all current player-facing screens and contexts**: Title, Atlas, character picker/editor, launch/loading transitions, Map, Journal, Gear, Skills, Options, pause/resume, and the live gameplay HUD. Preserve the Title button label **Play**. Keep live values bound to the current world and player records. Include the requested initial Gear/HUD review: document the hierarchy and legibility of inventory/shortcuts, selected-item carry, gathering feedback, Colony Craft XP, and retry controls. Record Gear/HUD changes that need a later decision rather than silently expanding the mechanic scope.

Check accessibility across the full screen set: text readability and contrast at the approved sizes, safe areas, focus order and return focus, keyboard/controller operation, readable labels, touch-target size and reach, and information that must not depend on color alone. Record any current limitation; do not add a new accessibility settings system unless the review approves it.

Do not reintroduce the retired strawberry stamps/tally, invent progression values, or change colony rules in this presentation checkpoint. Establish the traveller’s journal illustration style here so checkpoint 3 can add a saved entry consistently.

## Dependencies and starting files

- Complete [checkpoint 1](2026-12-02-tired-traveller-01-device-baseline.md) first; use its approved screen sizes and saved profiles.
- Current UI owners are [main menu scene](../ui/menu/main_menu.tscn), [Title controls](../ui/menu/title/title_controls.gd), [menu controller](../ui/menu/scripts/main_menu.gd), [Atlas postcard](../ui/menu/atlas/atlas_postcard.gd), [character picker](../ui/menu/atlas/atlas_character_picker.gd), [character editor](../ui/menu/character/chibi_editor.gd), [pause journal](../ui/menu/journal/pause_journal.gd), [Colony Skills page](../ui/menu/journal/colony_skills_page.gd), and [gameplay HUD](../ui/hud/touch_controls.gd). Inspect the current branch before editing because the menu and responsive layout have concurrent changes.
- Use the existing desktop/mobile journal artwork in [pause-journal art](../ui/menu/art/pause_journal/) and the [berry-journal concepts](../source_art/concept_art/Menus/). Keep visual decisions consistent with the game’s [art direction](../docs/art-direction/README.md).
- Use the current [gameplay guide](../docs/gameplay/first-steps-colony-demo.md) and [Colony Craft rules](../docs/player-skils/colony-demo.md) for labels and live values. The journal is presentation; authoritative data remains in the world/player records.
- The current Godot UI containers, theme, and capture tools are sufficient. No third-party UI plugin is proposed; keep input and page behavior in existing scripts.

## Tasks

- [ ] Inventory Title, Atlas, character selection/editor, launch transition, all journal pages, pause/resume, and gameplay HUD contexts; list content, actions, focus return, touch targets, contrast, and current responsive behavior before changing artwork.
- [ ] Build a contact sheet covering all screens and contexts on desktop and the Fold5 panels/layouts, with only distinct layouts repeated. Rank accessibility and usability findings by player impact and review that list with the user before closing the visual direction gate.
- [ ] Apply the approved illustrated visual system across the full screen set while retaining page-specific content, contrast, safe areas, input navigation, character selection, and Resume behavior. Keep the Title action text exactly **Play**.
- [ ] Review Gear/HUD together: show where inventory quantities, three shortcuts, selected item, gather notification, retry prompt, and skill XP live during the same flow. Capture the initial review and record accepted follow-ups.
- [ ] Update affected gameplay/UI documentation and record actual scene/script/art paths; run the normal menu flow, keyboard/controller navigation, and focused screen coverage on desktop and simulated touch, then repeat the approved native Fold5 visual/accessibility check.
- [ ] Present the contact sheet, ranked findings, full screen coverage, and Gear/HUD review to the user; resolve each finding as fix/defer/decline, repeat affected checks, and wait for checkpoint 2 approval.

## Player-visible acceptance

Title, Atlas, character selection/editor, launch states, all five journal pages, and the related gameplay/HUD contexts have a coherent illustrated treatment and remain readable and navigable at the approved desktop and Fold5 sizes. The Title action is still labelled **Play**. Keyboard/controller focus and touch operation work; contrast, labels, touch targets, and safe areas pass the review. Gear still changes the live player loadout; Skills shows saved Colony Craft progress; Options persists its settings; Resume restores gameplay and focus. The contact sheet and ranked findings have been reviewed and explicitly dispositioned by the user.

## Evidence to record

Save the contact sheet and equivalent before/after screenshots for every screen/context and distinct layout, with device, resolution, renderer, input mode, and build recorded. Include the ranked accessibility/usability list with each disposition, Gear/HUD review notes, requested revisions, focused test output, normal menu-flow result, and export/device caveats.

## Review and next action

Stop for user review after the complete page set and initial Gear/HUD review are documented. After approval, commit and push the scoped implementation and record the hash/remote result before checkpoint 3.

## Dated record

**2026-12-02 · Planning.** Scope and starting UI owners recorded. Await checkpoint 1 review before implementation.

**2026-12-02 · Scope correction.** This pass includes Title, Atlas, character selection/editor, launch states, every journal page, and gameplay HUD contexts. Accessibility checks and a complete contact sheet with ranked findings are part of the checkpoint review gate; keep the action label **Play**.

**2026-12-02 · Fold5 player finding.** Keep the Gear control in the top-right safe area on both panels. Remove the aspect-ratio move down the right edge. Give Expressions a clear adjacent position and verify taps on both controls after folding, unfolding, and rotating. Capture both levels in the native test. [Baseline review](2026-12-02-tired-traveller-01-device-baseline.md#2026-12-02--player-fold5-review)

### 2026-12-02 · Implementation and headless verification

- Gear stays in the top-right safe area at the surveyed Fold5 sizes. Expressions has a separate labelled touch target. Gear inventory now reserves space for its heading. The Skills spread and tabs use the journal’s paper and colors with more legible mobile labels.
- Retry and Colony Craft XP use the same colors and occupy separate rows. Fern’s order button is 48 px tall in the touch layout. The entry pass preserves the responsive Title and Atlas layouts and improves accessible labels and touch targets for Options, the character picker, and the editor.
- Godot 4.7.2 headless checks pass for the desktop menu, responsive simulated touch through Title, Atlas, Valley and Rooftop, the Gear and Expressions positions, inventory heading geometry, desktop and touch progression, Retry, and wardrobe. Dry crossing still reports its known log-to-DryExit failure. The menu and wading/cleanup diagnostics remain tracked for checkpoint 5.
- The user delegated implementation and asked for no computer use while playing. The baseline screenshots remain the visual comparison. Repeat the changed screens on the physical Fold5 when available. [Headless verification logs](<C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-2>)
