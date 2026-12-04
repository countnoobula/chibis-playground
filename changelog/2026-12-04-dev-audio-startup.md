# Muted development audio at startup

**Owner** Codex · **Status** Verified and user-approved.

Chibi starts quiet when run from the Godot editor or a debug export. The Master Volume slider starts at zero and can raise the volume for the current session. Starting a development session preserves the saved volumes. A release opens with the player’s saved volumes, or the standard defaults for a fresh install.

## Starting points

- [Game Settings](../settings/game_settings.gd) loads, applies, and saves volume preferences before the startup scene.
- [Options](../ui/menu/options/options_content.gd) already reads Game Settings and provides the same Audio controls in Title and pause.
- [Project audio bus layout](../default_bus_layout.tres) sends Music, sound effects, and their sub-buses through Master.

## Acceptance checklist

- [x] Record the approved build scope and use the existing Audio controls.
- [x] Apply one temporary Master mute per editor or debug process. Keep startup from saving a zero volume over an existing preference.
- [x] Verify the actual Master bus and Audio slider on startup, raising it to the same saved value, and preserving the preference when another setting changes.
- [x] Verify debug and release with native Godot templates. Verify the Title and pause Options flow on the project’s regular entry point.

## Dated record

**2026-12-04 · Approval.** The user asked to implement the pending dev-audio change for the editor and debug builds and preserve normal audio settings in release builds. The Valley planting checkpoint is already closed at `fdd047a`.

**2026-12-04 · Implementation.** Game Settings exposes the current Master level to the existing Audio page and keeps the saved Master level separately while a development launch is muted. Raising the slider clears the temporary mute. Explicit Master adjustments save through the existing settings path. Changing Music, Sound Effects, camera, or graphics while Master starts muted preserves the saved Master level.

**2026-12-04 · Verification.** Godot 4.7.2 on macOS passed five fresh-profile and ten saved-profile checks in each mode: editor gameplay, native debug export, and native release export. The isolated builds used the normal startup and Title scenes. The checks measured the Master bus before Title, the Audio slider after opening Options, independent Music and Sound Effects levels, preference preservation, and the transition from startup mute to the saved volume. Both native test bundles passed local code-sign verification. The [menu regression](../tests/test_menu_level_flow.gd) passed on desktop and simulated landscape touch at 1280 × 720 headless, including the updated Master slider and Title/pause Options. Startup loader and wardrobe regressions passed. The runs used the silent audio driver and isolated settings files. Build and runtime logs are in `/tmp/chibi-dev-audio-check.N4Ym4w/`.

**2026-12-04 · Review.** The player accepted the change and approved committing and pushing it to `main`.
