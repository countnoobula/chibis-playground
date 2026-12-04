# Atlas drag hint artwork · 2026-12-04

## Player intent

At the bottom left of the Roaming Atlas, a pointing hand sweeps between two arrows to show that the map can be dragged. The hand, arrows, and “Drag to explore” should read clearly on the first visit, including at the smallest landscape layout.

## Starting point before replacement

- [Atlas preview scene](../ui/menu/atlas/atlas_preview.tscn) draws a 287 × 62 design-pixel parchment layer with a separate finger over it. [Atlas layout](../ui/menu/atlas/atlas_preview.gd) anchors the hint to the bottom left of the map in both postcard layouts.
- The previous parchment and arrows had painted-over hand marks in the center of the gesture area. The previous hand had a bright fringe and an uneven outline.
- [Finger animation](../ui/menu/atlas/atlas_hint_finger.gd) moves and rotates the hand on a shallow 3.4-second loop. [Working Atlas verification](2026-11-27-working-atlas.md#player-requested-refinements) records that the paper, lettering, and arrows stay fixed.
- Use the existing transparent PNG imports and TextureRects. The installed Godot 4.7.2 and the project’s Mobile renderer support this asset path.

## Plan

- [x] Prepare both regenerated layers for review. Compare the centered hand and the left and right extents over the same map area. Use clean warm parchment, crisp berry-plum arrows, and a simplified peach hand. Keep the wording “Drag to explore”.
- [x] After artwork approval, replace the two imported PNGs with the reviewed 374 × 81 layers. Keep their current resource paths, import settings, scene placement, accessibility name, and animation.
- [x] Verify through the configured startup scene → Title → Play → Atlas on desktop and simulated landscape touch. Capture equivalent crops at the center and both sweep extremes. Confirm a clean paper edge, clear wording, no leftover hand outline, and clearance between the moving hand and the arrows at both screen sizes. Exercise mouse drag, touch swipe, and Atlas Back with the menu-flow regression, run the gameplay suite, and verify both textures from a fresh Windows export pack. Record Godot version, renderer, driver, resolutions, and any pending device check.
- [x] Record player approval to ship the verified artwork. Publish this checkpoint in the dedicated commit “Polish the Atlas drag hint artwork” on the current tracking branch, origin/main.

## 2026-12-04 · Planning and artwork review

The player approved the preview and authorized shipment, commit, and push on 2026-12-04.

- Generated two transparent layers with the built-in ImageGen tool using the current layers as edit references. The approved 374 × 81 PNGs are the [parchment, arrows, and label](../ui/menu/art/atlas/hint_static.png) and the [pointing hand](../ui/menu/art/atlas/hint_finger.png). The new hand sits slightly lower between the arrows to give the fingertip more room at each end of the sweep.
- Captured the installed art and candidate art through startup → Title → Play → Atlas on Windows with Godot 4.7.2, Vulkan 1.4.357, Forward Mobile, and an RTX 4070 Ti SUPER. The candidate textures were loaded into memory for capture only. The [1280 × 720 desktop comparison](../source_art/LayoutReview/atlas-drag-hint/desktop-comparison.png) shows actual-size crops. The [844 × 390 simulated landscape-touch comparison](../source_art/LayoutReview/atlas-drag-hint/touch-comparison.png) enlarges the crops 2×. Both show the same map view at the left, center, and right poses of the existing animation. The saved comparisons use the installed textures in their after rows.

## 2026-12-04 · Implementation and verification

- GPT-6 Luna at Max reasoning installed the approved PNGs at their existing runtime paths. SHA-256 confirmed that the files match the reviewed copies byte for byte. The update uses the existing imports and 3.4-second animation.
- The lead verified a clean checkout with only the two artwork changes. Title → Play → Atlas showed clear lettering and visible separation between the pointing hand and the arrows at the left, center, and right positions. The saved comparison sheets contain those captures at 1280 × 720 desktop and 844 × 390 simulated landscape touch. Godot 4.7.2 ran in Forward Mobile on Windows with Vulkan 1.4.357 and an RTX 4070 Ti SUPER.
- Both headless menu flows passed, including mouse drag, touch swipe, Atlas Back, and returning to play after pause. The gameplay suite completed with 412 passed and 0 failed.
- A fresh Windows Desktop release exported successfully. The export pack reached the Atlas from the configured startup scene, and both imported 374 × 81 texture pixel hashes matched the project imports. The Godot editor probe used its matching Terrain3D debug library in a separate folder. Touch verification used Windows simulation.

<details>
<summary>ImageGen prompts</summary>

**Parchment and arrows**

```text
Use case: precise-object-edit. Redraw this tiny illustrated UI asset for a cozy woodland game's Roaming Atlas. This is the STATIC transparent base layer under a separately animated hand. Keep exactly the extremely wide shallow silhouette (width roughly 4.6 times height), left icon bay about 29% of width, and exact burgundy serif wording "Drag to explore" on the right in large, clearly legible lettering. Keep the cozy cream-peach handmade parchment and deep berry-plum ink. Finish the silhouette with a clean lightly deckled edge, subtly warm and almost flat paper grain, and optional extremely subtle warm inside shading. Draw two clean, balanced short plum arrows above the left bay, arching outward from either side of a blank gap in the center to point left and right respectively. Leave clean uninterrupted parchment through the whole left bay under the arrows, especially the middle and bottom where the separate hand will sit and sweep. Remove all smears, previous hand remnants, discoloration halos, and accidental bright dashes visible in source. No hands, no icons in the blank spot, no other text, no shadow spilling outside the ribbon, no background. True alpha transparency everywhere outside the single wide ribbon. Center whole silhouette in canvas with ample surrounding transparency, fully in frame. Make the label and arrows crisp when shrunk to a 287x62 game slot. This is a polished redraw faithfully based on Image 1, the edit target.
```

**Pointing hand**

```text
Use case: precise-object-edit. Redraw the small source hand as a polished transparent raster sprite for a cozy woodland game's map drag tutorial. Image 1 is the edit target and pose guide. A single illustrated pointing cursor hand almost straight upright, palm faces viewer, one raised index finger nearly vertical, thumb bent out to viewer's left and curled fingertips fall down to the right in a simple shape. Index finger tip at upper center, compact rounded palm, short clean wrist edge. Fill pale peach cream (#ffdfba), outline a single smooth and uniform deep berry plum (#571137), with a minimal warm peach shaded accent inside if helpful. A warm handmade storybook drawing, extremely clear at 37 by 40 pixels. Smooth clean digit outline, rounded corners, proportions like a familiar drag cursor, excellent silhouette. Keep the orientation upright and index raised, no contact rings, glints, arrows, nails, text, border, drop shadow, halo, or external cream stroke. Truly clear alpha background. Center the hand itself as a large subject in the output, with transparent margin and nothing else. The source has lots of empty padding to its right for runtime alignment, do not carry that padding over in this master sprite.
```

</details>
