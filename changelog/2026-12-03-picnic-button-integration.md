# Picnic button integration and dynamic labels · 2026-12-03

**Owner** Codex · **Checkpoint** 2 of 2 · **Review state** Integration authorized after the player approved the [outline preview](2026-12-03-picnic-button-outlines.md).

## Player intent

The approved picnic frame appears on the checkered menu buttons, with text and interaction coming from the game. Labels such as Play, Options, Quit, Resume, Cancel, and Apply fit the frame in desktop and landscape-touch layouts. The same clear stitched highlight follows pointer hover and keyboard or controller focus. The buttons activate the same actions by touch, pointer, and keyboard or controller.

## Starting points

- The approved frame PNGs and their preview are the visual reference. [Title controls](../ui/menu/title/title_controls.gd) already create runtime captions. The [Atlas postcard](../ui/menu/atlas/atlas_postcard.gd) already owns its launch label. The [Journal style](../ui/menu/journal/journal_button_style.gd), [Title Options](../ui/menu/options/options_content.gd), and [wardrobe](../ui/menu/character/chibi_editor.gd) use Godot Button text.
- The [shared theme](../ui/menu/berry_journal_theme.tres) owns journal typography and the existing stitch palette. Reuse texture-backed styles and existing button controls where they fit. Use the approved size most appropriate to each slot and preserve checker proportions. The [desktop and mobile verification guide](../docs/references/desktop-mobile-verification.md) identifies the normal entry routes and export presets.

## Tasks

- [ ] Map the three approved sizes to checked controls across Title, Atlas Play, Title Options, Pause Journal Resume, and wardrobe actions. Update the relevant owners and remove legacy tint and seam overlays from migrated controls where the approved art supplies these states. Review the intended behavior for pressed and disabled states alongside the approved preview before wiring them up.
- [ ] Use the existing runtime labels and font. Align them to each frame, check text fit against the smallest relevant content area, and preserve accessible names, button signals, focus order, and touch geometry.
- [ ] Verify desktop and simulated landscape touch from the startup entry through Title, Atlas, Play, pause and Resume, including Atlas Back and focus restoration, Title Options, and wardrobe Cancel and Apply. Run the relevant gameplay, menu and wardrobe regressions. Compare in-game Forward Mobile screenshots at the base viewport and a simulated landscape touch resolution. Confirm the new art is present and loads from an export, and record physical Android verification when hardware is available.
- [ ] Present the integrated result for review. After approval, commit and push the scoped changes and verification record to the current tracking branch and confirm the remote.

## Acceptance and evidence

Approved frames and live labels appear wherever the existing checkered button family is used. Labels stay legible and clear of the stitched frame. A live pointer sweep, a keyboard or controller navigation pass, and a touch activation pass show correct visual states with working controls. Record which resolutions, renderer, and platforms were exercised, link the capture and regression logs, and record the review decision.

## 2026-12-03 · Review state

Integration is planned for after the user accepts the outline artwork. The preview checkpoint owns the initial palette, sizes, and revisions.
