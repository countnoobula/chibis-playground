# In-game Gear preview and artwork cleanup

## 2026-11-28 · Plan

**Owner** Codex · **Review state** The user approved the plan on 2026-11-28 and approved the verified checkpoint on 2026-11-29 after the landscape edge adjustment.

The Gear spread should feel like an illustrated journal with a live portrait. The item name and description share Chibi's vertical centerline. Longer copy wraps symmetrically within the right-hand page and maintains a comfortable gap from the portrait and the lower page controls.

- [x] In `ui/menu/journal/pause_journal.gd`, lay out the title and wrapped description as a single caption below the portrait on desktop and landscape touch. Derive the caption's center from the portrait frame and center the measured stack within the space below it. The current labels center within independently positioned boxes. Compare all three titles and descriptions and verify clearance from the portrait and Resume in both layouts.
- [x] Compare the paper with the portrait hidden and inspect the RGBA artwork in `ui/menu/art/pause_journal/desktop_gear.png` and `mobile_gear.png`. Blend the faint residual marks into neighboring paper texture and check the affected cutout edges against the paused scene. Preserve the paper grain, binding, stitched trim, and equipment art. Isolate the deliberately blurred gameplay backdrop from the page during comparison so marks around the silhouette and on the paper can be traced to the correct layer.
- [x] Compare live rotation at fixed angles and look for aliasing, dark fringes, and an overly heavy shadow in `ui/menu/journal/journal_scarf_preview.gd`. The viewport currently uses 2× MSAA at design size and the portrait shadow is a separate radial texture. Test local viewport sampling and shadow adjustments against a matched baseline, including the scarf thumbnail in `ui/menu/journal/journal_scarf_icon_preview.gd` if its edge shows the same issue. Keep each gear pose legible while switching and dragging. Godot 4.7.2's built-in viewport and texture controls fit the configured Forward Mobile renderer. No plugin is needed.
- [x] Capture matched before-and-after views through the title, atlas, Rooftop Gym, and in-game pause Gear page. Use 1280 × 720 desktop and 1560 × 720 landscape with simulated touch. Check the idle preview, deployed Peach Scarf, Underwater Snorkel, Lantern, drag rotation, focus, and Resume. Run `tests/run_tests.gd` plus `tests/test_menu_level_flow.gd` in both desktop and touch modes. Record the Godot version, renderer and driver, resolutions, capture paths, and any gaps. Present for review and record the user's decision before the checkpoint commit and push.

### Planning evidence

The layout review confirmed that both labels already center within their own boxes. In landscape touch, the title box starts seven design pixels above the bottom of the portrait frame, where the two regions can compete for space. Existing menu-flow coverage exercises pause, page navigation, and Resume. Verify the caption position and wrapping directly in the Gear spread.

The saved Gear captures and current source PNGs show faint patches on the right-hand paper. The live portrait and scarf thumbnail show stair-stepping. The preview lights have cast shadows disabled. The contact shadow and the blurred gameplay behind the book are independent layers. Earlier capture locations are documented in [Gear preview improvements](2026-11-28-gear-preview.md) and [Gear page artwork](2026-11-28-gear-page-line.md).

A fresh 1280 × 720 desktop capture on Windows with Godot 4.7.2 Vulkan Forward Mobile reproduced the faint patch to the left of the portrait and jagged silhouette edges. It showed the item names with the description area blank for idle and snorkel. Check label sizing and wrapping so both lines are visible. The captures are in `C:/Users/count/AppData/Local/Temp/chibi-gear-polish-baseline-14cc8f4d6c0b45e9b434690a83600d23`. The Rooftop Gym capture harness produced the images, but the concurrent runner camera and swimming scripts emitted parse errors. This run is visual baseline evidence only. Repeat on a working baseline for clean gameplay verification.

## 2026-11-29 · Implementation and verification

- In ui/menu/journal/pause_journal.gd, measure both labels after assigning their wrap widths and item text, then place the stack on the portrait’s centerline. Descriptions fit on one line on desktop. The two longer descriptions wrap in landscape touch and clear Resume.
- In ui/menu/art/pause_journal/desktop_gear.png and mobile_gear.png, blend color-matched paper from the ImageGen retouch passes into the right-page blemishes. The desktop repair covers the rectangular smudge and two smaller marks. The landscape repair covers faint indentations and the dark blemish at the lower page edge. Pixel comparison found 5,203 desktop and 3,614 landscape RGB changes with identical dimensions and alpha in both files.
- In ui/menu/journal/journal_scarf_preview.gd and ui/menu/journal/journal_scarf_icon_preview.gd, render the portrait and scarf thumbnail at 2× the design resolution with a 1,024 pixel cap on the longest edge and display them with linear texture filtering. The portrait uses a softer contact shadow, with lighter and broader shadows for swimming and gliding.
- Verified in an isolated worktree based on 0b5712e with the Gear changes applied. Godot 4.7.2 on Windows, Vulkan 1.4.357 Forward Mobile, NVIDIA RTX 4070 Ti SUPER. The full tests/test_menu_level_flow.gd passed on desktop at 1280 × 720 and simulated landscape touch at 1560 × 720 with a 60 FPS cap. The test emitted an existing focus warning and shutdown object warnings. The headless tests/run_tests.gd completed with 370 passed and 0 failed.
- The focused capture run passed from Title through Atlas to Rooftop Gym, pause, four Gear states, aligned and fully visible captions, mouse and touch drag, Resume, and return to Title. Before and after used the same resolution, renderer, 60 FPS fixed timestep, preview angle, and animation time. Touch verification used simulated input on desktop.

### Captures

The capture folder is C:/Users/count/.codex/visualizations/2026/11/28/01a22416-9cca-7750-80b1-168b44aac8ce. It contains full-size before and after PNGs for idle, glide, snorkel, and lantern in both layouts.

- [Desktop before and after](/C:/Users/count/.codex/visualizations/2026/11/28/01a22416-9cca-7750-80b1-168b44aac8ce/desktop-before-after.png)
- [Landscape touch before and after](/C:/Users/count/.codex/visualizations/2026/11/28/01a22416-9cca-7750-80b1-168b44aac8ce/landscape-touch-before-after.png)

### Landscape edge review adjustment

The user spotted a dark streak and irregular stitches along the bottom of the landscape touch page. The first cleanup left a pale horizontal band and an uneven section of the lower seam. Rebuilt the affected top edge of the trim with aligned paper and stitches from the landscape Journal spread. The final adjustment changed 4607 RGB pixels within x 475–682 and y 377–402 with identical alpha and image dimensions. Desktop artwork was outside this adjustment.

Godot 4.7.2 on Windows with Vulkan Forward Mobile at 1560 × 720 reimported the corrected texture. The focused Title → Atlas → Rooftop Gym run passed on simulated touch, including all four Gear states, the caption, rotation, Resume, and return to Title. Replaced the landscape review sheet and captured a [bottom-edge comparison](/C:/Users/count/.codex/visualizations/2026/11/28/01a22416-9cca-7750-80b1-168b44aac8ce/landscape-touch-bottom-edge.png).


**Review decision** Approved on 2026-11-29 after the landscape edge correction. The user authorized the dedicated checkpoint commit and push to origin/main. This record is included in that commit.
