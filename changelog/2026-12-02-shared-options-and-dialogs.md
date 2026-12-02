# Shared Options and dialogs · 2026-12-02

**Owner** Codex · **Checkpoint** 2 of 3 · **Status** Planned after the stitched UI gallery review.

## Player experience

Audio, Camera, and Graphics appear as the same left-hand tabs in Title Options and the pause journal on desktop and landscape touch. The right-hand page shows the active section. Back in View Controls returns to its opener. Title Back, pause Resume, and Quit to Main Menu keep their host-specific actions.

## Work and acceptance

- [ ] Open the existing Options entry points and capture all four layouts. Recompose the desktop book using the existing paper and illustrated trim. Put headings, tab captions, and setting labels in live controls. [Title and mobile Options](../ui/menu/options/) · [Journal settings](../ui/menu/journal/journal_settings.gd) · [Shared theme](../ui/menu/berry_journal_theme.tres)
- [ ] Build one content scene with the three stitched tabs, labelled sliders, On/Off toggle, and four graphics choices. Bind the existing settings keys and update signals through `GameSettings`. Open on Audio. Up and Down move focus, activation selects, and Tab or Right enters the visible settings. Check that sliders retain adjustment input. Tap selects directly. [GameSettings](../settings/game_settings.gd)
- [ ] Share the paper dialog layout, text field and action row between the controls guide and Join by IP. Retain the action-specific validation, messages, and input bindings. Keep focus inside the top dialog, close one layer per Back, and restore the opener.
- [ ] Add compact and desktop examples for settings rows, all three pages, text input and modal states to the kitchen-sink gallery. Exercise missing or invalid connection values, busy state, retry, and safe-area wrapping.
- [ ] Run desktop and landscape-touch menu regressions plus Join by IP. Set Audio, Camera and Graphics values from either host and confirm they persist on entering the other host and reopening the game. Capture matched desktop, Fold5 cover and inner, and S11 views on Forward Mobile. Record physical and simulated results separately.
- [ ] Review the four layouts and close the checkpoint with an approved scoped commit and push.

**Player-visible check.** All four Options layouts offer the same three tabs in the same order. Changing tabs, editing a setting, and closing a guide behave the same from Title and pause.
