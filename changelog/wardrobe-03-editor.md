# Wardrobe editor and saved looks

**2026-11-28 · Design review.** The [playable presets and Atlas picker](wardrobe-02-presets.md) were approved and pushed to `origin/main` in `13cc2d3`. Start the editor from New Chibi on the Atlas picker.

1. Open the editor from New Chibi on the Atlas picker. Reuse the journal 3D preview approach, with rotation and full-body and face framing. Present independent piece selectors, curated swatches, a custom color picker and per-color reset.
2. New Chibi starts a draft from Chibi, Jade, or Shaun. Give it a name and save it as a separate Atlas entry. Apply selects that saved character for play. An Edit control opens its saved record again without creating a duplicate. Cancel discards draft changes. Preserve the original presets and validate styles and colors against the catalog on load.
3. Verify desktop and landscape-touch navigation, entry and return focus, relaunch, session cancellation, preset isolation and in-place gameplay resume. Run the menu flow and gameplay suite; check the catalog, meshes, materials and saves in a fresh export.

The [generated concept](<../source_art/wardrobe/New Chibi editor concept.png>) uses the approved Atlas overlay and playable lineup as references. It shows the Hair tab, a rotatable standing preview with face framing, three existing hair styles and six color choices. The mockup uses provisional Apply and Cancel labels.

**Review decision, 2026-11-28.** The player approved separate saved characters with a starting preset, name and an Atlas entry for playing or editing them. Implement the approved flow.

### 2026-11-28 · New Chibi implementation and verification

New Chibi opens the editor above the Atlas. Choose Chibi, Jade or Shaun as the starting look and enter a name. Select a piece and color by category. The live preview rotates and switches between face and full-body framing. Apply saves a separate character and highlights it in the picker. Its Edit button reopens that character with the same ID. Restore base clears draft styles and colors while keeping the name. Cancel discards draft edits and returns focus to the picker.

The [editor](../ui/menu/character/chibi_editor.gd) and [Atlas picker](../ui/menu/atlas/atlas_character_picker.gd) use the production appearance builder. Edited characters appear on a scrollable rail with New Chibi pinned. The [thumbnail renderer](../ui/menu/character/chibi_thumbnail.gd) renders the saved look for the card and postcard portrait. [GameSettings](../settings/game_settings.gd) saves IDs, names, base presets, styles, colors and the selected ID. It preserves other settings and only updates the active record after the settings file has been replaced successfully.

Captured [the in-game editor](<../source_art/wardrobe/New Chibi editor in-game.png>) and [Juniper’s saved card](<../source_art/wardrobe/Saved Chibi in Atlas.png>) in Godot 4.7.2 with Vulkan Forward Mobile at 1280 × 720. The same flow passed at 1560 × 720 with simulated landscape touch. The [wardrobe regression](../tests/test_wardrobe_presets.gd) checked named creation, distinct IDs for two characters using Jade as a base, live previews, custom color, Cancel and Restore base, edit and reload, card selection, and launch of the chosen mix and tint into Rooftop Gym. The Atlas menu regression passed on desktop and landscape touch. The gameplay suite passed 370/370.

The fresh Windows export booted the title and passed the wardrobe regression from its exported resources. In separate processes, the exported resources saved a test character and restored the same ID, name, base and selected hairstyle on the next start. An isolated write-failure check preserved the previous selection and records.

### 2026-11-28 · Hairstyle thumbnails and crayon edit control

The player asked for the Hair tab to match the concept’s isolated hairstyle thumbnails and for a crayon next to each saved name. Rendered only the hair meshes from the approved wardrobe bundles to make the three transparent thumbnails. Replaced the Edit text with a crayon icon and kept its named edit action, tooltip, and focus behavior.

The wardrobe regression passed on Godot 4.7.2 Forward Mobile at 1280 × 720 with mouse input and 1560 × 720 with simulated landscape touch. It confirms the three hair-only textures load and the crayon opens the saved character for editing. The sprint fixture now gives the runner time to settle and measures its peak speed over the run.

[Hair tab capture](<../source_art/wardrobe/Hair-only selector in-game.png>) · [Saved card capture](<../source_art/wardrobe/Crayon edit in Atlas.png>)

### 2026-11-28 · Atlas lineup and scrollbar

New Chibi now follows the built-in and saved characters in the same horizontal lineup. The scrollbar uses a cream track and berry-colored stitched grip. Godot 4.7.2 Forward Mobile captured [the end of the lineup](<../source_art/wardrobe/Atlas stitched scrollbar.png>) at 1280 × 720. The wardrobe regression passed at that size and at 1560 × 720 with simulated landscape touch. It checks that New Chibi is last and that moving focus to it scrolls the lineup to reveal the card.

### 2026-11-28 · Editor buttons and tabs

Cancel and Apply reuse the Atlas postcard’s stitched fabric patch. Category tabs sit on a cream paper strip with a berry fill for the active tab. Starting looks, preview modes, piece and color tabs use the same selection treatment. Utility buttons use a raised paper style, and the selected style card keeps a berry outline around its artwork.

The wardrobe flow passed on Godot 4.7.2 Forward Mobile at 1280 × 720 with mouse input and at 1560 × 720 with simulated landscape touch. A targeted check clicked Hair, Clothes, Face and Accessories and verified the berry highlight followed the active tab on both layouts. [In-game editor capture](<../source_art/wardrobe/New Chibi styled controls.png>)

### 2026-11-28 · Stitched tabs and preview controls

The player asked to bring the in-game menu stitching onto the editor tabs, pad the name field, and make the preview controls easier to recognize. Use stitched outlines for selected and unselected tabs, with purple on the selected tab. Give rotation its own arrow icons and support dragging the preview. Use full-body and face silhouettes with tooltips for the two views.

Verify the Atlas-to-editor flow at desktop and landscape sizes. Check both rotation buttons, drag rotation, the two framing buttons, and the four category tabs. Capture the updated editor in Godot for review.

The [editor](../ui/menu/character/chibi_editor.gd) uses the journal’s purple for selected tabs and contrasting stitching around every tab. The name field has 14 pixels of horizontal inset. Mirrored arrow icons turn the preview in 45-degree steps, and dragging turns it continuously. The full-body and face icons have hover tooltips and accessible names.

The [wardrobe regression](../tests/test_wardrobe_presets.gd) passed on Godot 4.7.2 Forward Mobile at 1280 × 720 with mouse input and 1560 × 720 with simulated landscape touch. It verifies category switching, both turn buttons, drag and release, and both preview modes. The headless gameplay suite passed 370/370. [In-game capture](<../source_art/wardrobe/New Chibi stitched tabs and preview.png>)

### 2026-11-28 · Journal fabric button states

The editor keeps its rounded selection buttons and uses [cloth derived from the journal art](../ui/menu/art/buttons/journal_cloth.png) for the category, starting look, piece, color channel, and preview controls. Resting buttons use peach cloth with cream stitches. Selected buttons use lilac cloth and add berry flourishes where the caption leaves room. Hover and keyboard focus turn the stitches berry while the cloth still shows the current selection.

The wardrobe flow passed on Godot 4.7.2 Forward Mobile at 1280 × 720 with desktop input and 1560 × 720 with simulated landscape touch. The desktop check confirmed Clothes could be hovered while Hair stayed selected, and the [in-game capture](<../source_art/wardrobe/New Chibi journal cloth buttons.png>) shows both states alongside the resting buttons.

### 2026-11-28 · Face close-up framing

The Face preview fits the active face, hairstyle and eyewear using the bounds of the live wardrobe parts. The zoom holds steady during rotation. Juniper’s [Face tab capture](<../source_art/wardrobe/New Chibi Face close-up.png>) shows Jade’s face and glasses with Shaun’s curls selected.

The wardrobe regression passed on Godot 4.7.2 Forward Mobile at 1280 × 720 desktop and 1560 × 720 simulated landscape touch. It checks the active hairstyle, the head bounds within the close-up, and fixed zoom during rotation.

### 2026-11-28 · Shared hair on Face cards

The player approved the close-up framing and asked to compare faces with the selected hairstyle. The Face cards now render each face with the draft’s hair style and tint using [the shared thumbnail renderer](../ui/menu/character/chibi_thumbnail.gd). The cards use larger head portraits at the same scale, with default facial colors and a clear view of the eyes.

The wardrobe regression passed in Godot 4.7.2 Forward Mobile at 1280 × 720 desktop and 1560 × 720 simulated landscape touch. It checks that all three portraits render and that all three update after changing hair. [Face comparison capture](<../source_art/wardrobe/New Chibi matching hair Face cards.png>)

### 2026-11-28 · Accessories on the active face and hair

The Accessories cards use the draft’s current face, hair, and colors. Eyewear compares the frames with a bare-face option. Scarf cards include the current eyewear and top and show the same character with and without the scarf. Swatches update the cards immediately, and custom colors update the cards when the color picker closes.

Godot 4.7.2 Forward Mobile verified all eyewear and scarf options at 1280 × 720 desktop and 1560 × 720 simulated landscape touch. The check changed the active face and hair and verified that all eyewear cards updated. The first landscape run failed a later Jade sprint assertion and the landscape rerun passed. [Eyewear capture](<../source_art/wardrobe/New Chibi eyewear comparison.png>) · [Scarf capture](<../source_art/wardrobe/New Chibi scarf comparison.png>)

### 2026-11-28 · Clothes on the current Chibi

The Clothes cards show the whole draft outfit. Every card swaps just the top, bottoms, or shoes being compared while retaining the draft’s face, hair, accessories, other clothes, and color choices. The full-body thumbnails use matching framing and refresh when colors change.

Godot 4.7.2 Forward Mobile verified the nine choices at 1280 × 720 desktop and 1560 × 720 simulated landscape touch. The checks confirmed that each card replaces only the chosen piece and that applying a swatch refreshes the images. [Tops capture](<../source_art/wardrobe/New Chibi top comparison.png>) · [Bottoms capture](<../source_art/wardrobe/New Chibi bottoms comparison.png>) · [Shoes capture](<../source_art/wardrobe/New Chibi shoes comparison.png>)

### 2026-11-28 · Approval verification

A clean checkout of the staged checkpoint passed the wardrobe regression in Godot 4.7.2 Forward Mobile at 1280 × 720 desktop and 1560 × 720 simulated landscape touch. The desktop menu regression passed through the title, Atlas, level launches, pause and resume, and replay. A fresh Windows release export booted, and the wardrobe regression passed using its exported pack with the matching Terrain3D library for the test runner. Clean import reported missing UVs for tangent generation on existing Shaun model surfaces and completed successfully.

**Review decision, 2026-11-28.** The player approved checkpoint 3, closing all three wardrobe checkpoints, and requested the dedicated character editor commit and push to the tracked branch, `origin/main`.
