# Picnic button outlines · 2026-12-03

**Owner** Codex · **Checkpoint** 1 of 2 · **Review state** Player-approved on 2026-12-03.

## Player intent

The picnic buttons should look like one family of cream-and-coral cloth frames. Checks should stay square, with a consistent scale along the edges and clean turns at the corners. Mouse hover and keyboard or controller focus should give the same clear visual cue while the button keeps its shape and position.

## Starting points

- The [desktop Title ribbon](../ui/menu/art/buttons/ribbon_base.png) and [shared patch](../ui/menu/art/buttons/patch_base.png) have checks, cloth, and embroidery baked into one image. The [Title controls](../ui/menu/title/title_controls.gd) use the ribbon on desktop and the patch on landscape touch. The [idle material](../ui/menu/title/title_idle_rim.gdshader) partially desaturates the coral on unfocused buttons, making the resting palette depend on the original pixel colors.
- The [Atlas postcard](../ui/menu/atlas/atlas_postcard.gd), [Journal button style](../ui/menu/journal/journal_button_style.gd), and [wardrobe](../ui/menu/character/chibi_editor.gd) reuse the patch in several shapes and sizes. For example, Resume is drawn at 174 × 65 and 292 × 83, while the source patch is 378 × 139. The [stitched art shader](../ui/menu/stitched_art.gdshader) picks out seam pixels by color and estimated contour. The [Atlas Back art](../ui/menu/art/atlas/back.png) is a solid red ribbon, outside this checkered artwork pass.
- The [existing UI Gallery](../tools/ui_gallery/ui_gallery.tscn) provides a place for side-by-side and live samples. The project targets [Godot 4.7 and Forward Mobile with a 1280 × 720 design viewport](../project.godot). Built-in Godot controls and lossless generated PNGs cover the review with no new plug-in or dependency. The gallery is excluded by the existing [export filters](../export_presets.cfg).

## Tasks

- [x] Trace the shared art, current state treatments, and button dimensions. Check the working tree before planning.
- [x] Generate three text-free frame sizes at base design dimensions of 160 × 56, 200 × 80, and 290 × 112. Use a single rounded cloth shape, a shared square grid and consistent border thickness. Render the three sizes independently so the checks retain their proportions. Use alpha for the center and outside the outline, and place a separate warm cream center behind the previews.
- [x] Use cream `#FFF0DA`, soft coral `#EAA48F`, and muted berry coral `#C96B6A` in the gingham. Use a quiet inner stitch at rest and the existing plum `#9C427E` for hover and focus. Both states share the same checker colors, shape, and dimensions. Keep stitches on an authored path so their color is independent of the check pixels.
- [x] Add a standalone gallery preview with three size rows and two columns. Default is on the left and Hover / Focus is on the right. Keep the comparison entirely text-free at the player's request. Exercise mouse hover and keyboard focus in a separate live preview mode. Show both a dark backdrop and a warm paper backdrop so the edge and palette can be judged in context.
- [x] Inspect all six variants at their design size and at simulated landscape-touch scale. Check corner joins, symmetric spacing, outline alpha, color consistency, contrast, and the state change. Record renderer and resolution and capture the comparison.
- [ ] Review the captures with the user and repeat affected checks after requested revisions. After the user approves the art checkpoint, commit and push the scoped preview and verification record to the tracked branch and verify the remote before integration.

## Acceptance and evidence

The sheet shows six blank frames at their intended relative sizes. Checks keep a consistent width along the straight edges and follow the corners. The thin seam follows the contour cleanly, and the highlighted frame is recognizable at a glance without a layout shift. Capture the comparison and one live focus or hover check under Forward Mobile. Record any requested adjustments here.

## 2026-12-03 · Baseline and review

Inspected the ribbon and patch images, Title, Atlas, Journal and wardrobe consumers, project settings, and the existing gallery. The working copy contains parallel edits in menu-adjacent files and the changelog. This entry records proposed dimensions and colors for the first pass. No samples have been generated. The next action is user approval of the preview plan.

The player approved generating the three sizes, asked for a text-free side-by-side comparison, and reserved game integration until after art review. Two GPT-6 Luna Max agents own the outline generator and standalone gallery respectively. The sample work is under `tools/ui_gallery/` and the review uses the installed Windows Godot 4.7.2 console.

## 2026-12-03 · Preview and verification

- The [outline generator](../tools/ui_gallery/picnic_outlines/generate.js) independently renders the three sizes as 4× RGBA PNGs. The first render read as stripes at some edges, so the first review sheet used four-pixel checks across an eight-pixel band. The resting stitch is warm `#D4A795` and the highlighted stitch is `#9C427E`. Both follow the same path just inside the cream area, where the plum remains visible on the small frame. Verified exact alpha parity for each pair, transparent corners and centers, and repeatable generation.
- The [standalone preview](../tools/ui_gallery/picnic_outline_preview.tscn) loads the six frames from `tools/ui_gallery/picnic_outlines/`. Its fixed sheet is text-free. Press F6 in the editor to see it, or run the scene with `-- --picnic-preview-live` to exercise the right column. The live preview passed initial focus, keyboard Down navigation, pointer hover, and pointer exit. The headless startup regression passed with Title readiness and focus. [Live preview check](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-live.log) · [Startup regression](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-startup-smoke.log)
- Compared 1280 × 720 desktop and 2316 × 904 simulated landscape on Windows, Godot 4.7.2, Vulkan 1.4.357 Forward Mobile, RTX 4070 Ti SUPER. [Dark comparison](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-button-outlines.png) · [Warm paper comparison](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-button-outlines-warm-paper.png) · [Landscape comparison](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-button-outlines-landscape.png) · [Live focus capture](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-live-focus.png)

**Review decision.** Awaiting art feedback or approval. The preview checkpoint remains open for revisions before commit, push, or game integration.

## 2026-12-03 · Wider checks

The player asked for bigger, wider checks after seeing the first preview. The generator now uses roughly eight design pixels per check along the perimeter, up from four. It fits an even number of checks around each frame so the two rows join cleanly. The two four-pixel rows keep the total band width at eight design pixels.

All six regenerated assets retain the same dimensions and alpha masks as the first preview. Straight sections of the inner stitch matched pixel for pixel. A scan of the large frame measured the checks on the top and left edges at approximately 7.98 pixels, up from 4. Matched captures from Godot 4.7.2 on Windows Vulkan Forward Mobile were inspected at 1280 × 720 and 2316 × 904 simulated landscape. [Revised comparison](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-wider-checks.png) · [Warm paper](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-wider-checks-paper.png) · [Simulated landscape](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-wider-checks-landscape.png)

**Review decision.** Awaiting the player's feedback on the wider checks before closing the preview checkpoint.

## 2026-12-03 · Double the check width again

The player asked to double the checks again. Raise the target from 8 to 16 design pixels along each edge. Keep the two rows in the same eight-pixel frame band and fit an even number of checks around each outline. Compare the six regenerated assets with the prior revision and repeat the Forward Mobile captures for art review.

The generator produced six regenerated assets with the same dimensions, alpha masks, and straight stitch pixels as the previous revision. The measured checks on the large frame were about 16.3 pixels along the top and left edges. Captures completed on Godot 4.7.2 with Forward Mobile at 1280 × 720 and 2316 × 904 simulated landscape. Godot logged raw-image export warnings during the gallery run. The gallery sits under the existing `tools/*` export exclusion. [Revised comparison](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-double-width-checks.png) · [Warm paper](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-double-width-checks-paper.png) · [Simulated landscape](C:/Users/count/.codex/visualizations/2026/12/03/01a23dc3-7063-7df0-826c-cf8907b3d1e3/picnic-double-width-checks-landscape.png)

**Review decision.** On 2026-12-03 the player approved the 16-pixel checks and authorized fitting the three frame sizes to the real menu buttons with dynamic labels, default styling, and hover/focus styling.

The dedicated artwork checkpoint was published from a detached worktree based on the current remote, preserving concurrent workspace edits. Verified the commit at `origin/main` before starting integration. [Published artwork](https://github.com/countnoobula/chibis-playground/commit/bb018886949b93e122d8ee12374f495a0542adef)
