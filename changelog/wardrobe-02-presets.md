# Playable wardrobe presets

**2026-11-28 · Approved for implementation.** Checkpoint 1 was approved and pushed as `f0a697f`. Reproduce Chibi, Jade and Shaun as three starting looks that all use the runner skeleton.

1. Author the remaining interchangeable pieces. Add a checked-in catalog of hair, tops, bottoms, shoes, eyewear and scarves with original preset selections, main colors and applicable accent colors. Include eye color and skin tone. Check the three original looks against their front, profile and rear references.
2. Share an appearance component between the preview and gameplay. Verify each piece on all three characters, including idle, sprint, jump, hang, swim and glide. Exercise dive gear and the scarf canopy and restore the chosen cosmetics after each ability.

The mixed-outfit proof exposed a dependency in the rooftop expression driver. It searches the original Chibi mesh for the mouth. Bind expression controls to the selected face and mouth in this checkpoint. Verify that a rooftop reaction visibly changes each preset’s face and returns to its resting expression, including when the player swaps eyewear.

The runner accepts a preset at spawn for this checkpoint. A launch option selects the preset for normal play and review. The catalog also defines slots and tint channels for the editor checkpoint. Retain Chibi’s default appearance for existing scenes and test mixed outfits on the same skeleton. Jade’s dress and Shaun’s camp shirt will keep their original collar silhouettes and still deploy the shared scarf canopy.

### 2026-11-28 · Implementation and verification

The first playable pass offered a selector on the title screen. The Atlas revision below replaces it. Selection lasts for the session. The launch argument `-- --character=jade` or `-- --character=shaun` selects a starting look for direct level launches. Chibi is the initial preset and uses the shipping runner mesh.

[The catalog](../config/wardrobe.json) describes the original looks, interchangeable slots and tint channels. [The appearance builder](../features/runner/appearance/runner_appearance.gd) assembles parts on the production runner’s skeleton. It validates each bind by name and rest transform before replacing the visual meshes. [The Blender exporter](../source_art/wardrobe/export_presets.py) writes all three bundles from ChibiRunner.blend and the approved character masters. It accepts `-- --chibi`, `-- --jade` or `-- --shaun`. The source meshes and runtime textures live under assets/characters/wardrobe. Jade and Shaun wear their approved outfits and omit the visible stowed scarf. The shared canopy deploys for all three, and separate cosmetic eyewear yields to the dive mask and returns on dry land.

Godot 4.7.2 on Windows captured the [front, side and back lineup](<../source_art/wardrobe/Playable presets.png>) and [the mixed outfit](<../source_art/wardrobe/Playable mixed outfit.png>) at 840 × 720 with Vulkan Forward Mobile. In Rooftop Gym, each preset and two mixed looks jumped, sprinted, grabbed the overhead line, swam and deployed a visible scarf canopy. All five used the shared gasp, reacted to a rooftop fall and returned to rest. The tinted scarf carried its color into the canopy, and the wardrobe restored dry appearance after both abilities.

The [preset regression](../tests/test_wardrobe_presets.gd) passed in Forward Mobile and against the resources in a fresh Windows export. The exported executable also booted the title. The full gameplay suite passed 370/370. Both expression regression scripts passed, and the standard menu flow passed on desktop and at 1560 × 720 with landscape touch layout. The new title-to-atlas check launched Jade into the rooftop and resumed her from the pause journal. Splitting Chibi's brows onto their own surface initially left an empty surface during expression changes. The final regression verifies that the face keeps its surface layout when the expression overlay hides the original brows.

**Review state.** Checkpoint 2 is implemented and verified. Await player review before its dedicated commit and push.

### 2026-11-28 · Atlas character picker revision

The player asked to move character selection from the title screen to the level selector. Add a circular portrait for the current preset immediately left of the Atlas postcard’s Play button. Keep the selection across destination changes. Tapping the portrait opens a modal with full standing views of Chibi, Jade and Shaun and their names underneath. Capture both the face portraits and standing views from the approved playable models. A fourth card shows a plus and “New Chibi” and reserves the editor entry point for checkpoint 3.

Selecting a preset closes the overlay, updates the postcard portrait, and leaves the player on the Atlas. Back or Cancel closes the overlay and returns focus to the portrait. Use the existing session selection in the runner and remove the title selector. Check the postcard and overlay at desktop and wide landscape widths, test touch and keyboard/controller focus, and confirm Play launches the selected preset. Rerun the Atlas menu and wardrobe preset checks.

### 2026-11-28 · Atlas picker verification

The player approved the revision with New Chibi as a placeholder. The [postcard](../ui/menu/atlas/atlas_postcard.tscn) displays a circular face beside Play and the [picker](../ui/menu/atlas/atlas_character_picker.gd) shows three standing presets and the disabled New Chibi card. The portrait and standing art come from the playable models via [the render script](../source_art/wardrobe/render_atlas_portraits.gd). Selection updates the portrait without reopening the level selector or changing the destination.

Captured [the postcard with Jade selected](<../source_art/wardrobe/Atlas character portrait.png>) and [the open picker](<../source_art/wardrobe/Atlas character overlay.png>) at 1280 × 720. Also captured [the landscape picker](<../source_art/wardrobe/Atlas character overlay landscape.png>) at 1560 × 720. Both runs used Godot 4.7.2 Forward Mobile with Vulkan on Windows. The first capture exposed the postcard stitching above the overlay. Raising the modal draw order fixed it.

The preset regression passed with mouse input and simulated landscape touch, including keyboard access from Play, controller navigation through the cards, Cancel focus return, selection across postcard changes, and launching Jade into Rooftop Gym. The Atlas menu flow passed in both layouts.

**Review decision, 2026-11-28.** The player approved the playable presets and Atlas picker in checkpoint 2 and requested a generated New Chibi editor mockup before settling the mechanics.
