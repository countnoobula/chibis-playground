# Shared Gear and HUD feedback · 2026-12-02

**Owner** Codex · **Checkpoint** 3 of 3 · **Status** Planned after shared Options and dialogs.

## Player experience

The same shortcut is recognizable in Gear and the live hotbar. Keyboard, controller, and touch show the relevant action hint. A transient XP award and the persistent Retry action are both readable when they appear together.

## Work and acceptance

- [ ] Compare current Gear and live hotbar views and capture the current Retry and XP placement. Use the previous spacing and safe-area work as the baseline. [Gear](../ui/menu/journal/pause_journal.gd) · [Live hotbar](../ui/hud/inventory_hotbar_hud.gd) · [Earlier HUD review](2026-12-02-tired-traveller-02-illustrated-journal.md)
- [ ] Share icon, amount, number, empty slot, and selected marker presentation. Keep the existing inventory and hotbar data bindings. Preserve distinct assign-from-Gear and activate-from-gameplay actions.
- [ ] Add an input-aware hint, readable progress meter, and paper status panel with an optional action. Apply the components to Expressions, Skills and XP, Retry, First Steps prompts, and applicable startup, Atlas, and connection messages. Keep authored transitions and current progression rules. Use the existing safe-area calculation for interactive positioning. [Safe area](../ui/layout/safe_area.gd)
- [ ] Add live and snapshot gallery examples for slot states, long text, overlapping HUD events, and progress or failure states. Show the compact layout and the keyboard, controller, and touch hints.
- [ ] Run menu, Retry, startup, and First Steps checks. Verify slot assignment and live selection, shortcut labels and quantities, long traveller messages, mixed-input handoff, and simultaneous Retry and XP. Capture Forward Mobile views from both levels on desktop and the landscape test sizes.
- [ ] Review and close the checkpoint with an approved scoped commit and push.

**Player-visible check.** Slot cues match between Gear and gameplay. The active input hint is accurate and the HUD stays usable while Retry, XP and context prompts are visible.
