# First Steps Valley · Interactive Meadow paint

**Owner** Codex · **Checkpoint** 1 of 1 · **Status** completed · **Approved checkpoints** 1 of 1

## Player and designer intent

Paint Interactive Meadow with the native Terrain3D texture brush on the west creek bank. Creek Earth painted over it clears coverage. Stones hide the generated grass and small flowers under their footprint. Moving or deleting the stone exposes the same planted positions. Grass still parts near Chibi, and the approved hand-placed creek props retain their behavior.

## Starting files and dependencies

- Use the working [valley scene](../levels/first_steps/first_steps_valley.tscn), [Terrain3D asset palette](../levels/first_steps/terrain/woodland_terrain_assets.tres), and existing [grass and plant response](../levels/first_steps/environment/scripts/creek_vegetation.gd). Preserve active paint tuning.
- Use Terrain3D 1.1.0 control and height data, the integrated MIT SimpleGrassTextured 2.1.1, and the existing woodland assets. Forward Mobile is the verification renderer. The first authoring area is the west creek bank.

## Checkpoint tasks

- [x] Add a fifth texture swatch and a bounded, deterministic editor/runtime scatter. Use the paint blend to taper density, preserve the existing meadow footstep treatment, and regenerate the affected preview from paint or sculpt edits. Seed only the demonstrated region.
- [x] Track the standard Scene Builder stone models and explicit custom blockers. Mask only generated instances underneath stone footprints. Refresh after place, move, hide or remove without altering terrain paint.
- [x] Verify swatch paint and erase, save/reopen, placement, move and removal restoration, and the playable grass response. Capture the creek workflow on Forward Mobile and compare fixed-view frame times with and without the clearing stone. Record coverage and refresh cost.

## 2026-11-29 · Approval

The user approved the creek-bank brush, automatic stone clearing and restoration, and requested a clip and Mobile frame times. Stop at the integrated result for review.

## Implementation and verification · 2026-11-29

- The [Interactive Meadow controller](../levels/first_steps/terrain/interactive_meadow.gd) reads texture slot 4 from the [woodland palette](../levels/first_steps/terrain/woodland_terrain_assets.tres). It generates deterministic grass and bellflowers on the west creek bank within X −24 to −17 and Z −10 to −5. [Creek response](../levels/first_steps/environment/scripts/creek_vegetation.gd) applies Chibi's interaction to the live scatter. [Seeding](../tools/seed_interactive_creek_meadow.gd) touched only [region −1, −1](../levels/first_steps/terrain/valley_data/terrain3d-01-01.res). The [terrain guide](../levels/first_steps/terrain/README.md) records the authoring workflow.
- The [native brush check](../tests/test_interactive_meadow_paint.gd) drove Terrain3D brush API strokes with an undo bridge. Replacing the centre of the meadow with Creek Earth took it from 466 tufts to 204. Repainting, undo and redo passed. Reopening the saved valley restored the original 466 grass and nine flowers at the same positions. Godot's editor also opened the scene in a headless import.
- The [stone capture](../tests/run_interactive_meadow.gd) placed the Scene Builder Creek Skimmer over the painted patch, clearing 11 grass tufts and one bellflower. Moving it reopened the original footprint and cleared the new footprint. Deleting it restored all 466 tufts and nine flowers at their exact original positions. The control paint value stayed intact. Scatter refreshes took 2.888 ms on placement, 1.831 ms on move, and 2.745 ms on removal, excluding the 0.20 s polling interval.
- Rendered the creek route and Atlas re-entry with the interactive grass, flowers, shrubs and moss enabled. Verified grass interaction reactivates near the patch and deactivates outside its range. The headless game suite passed 387 checks. The Windows debug export passed the same rendered creek route and Atlas re-entry from its exported pack. [Export smoke log](<C:/Users/count/Documents/chibi-meadow-evidence/pack-smoke.log>) Some standalone harness runs emitted Godot object/resource warnings at shutdown after the assertions completed.
- Timed six 30-second runs, three per state after seven seconds of warmup. Godot 4.7.2 Forward Mobile, Vulkan 1.4.357, RTX 4070 Ti SUPER, 844 × 390 at 100% render scale, VSync and cap disabled. Median of the three run medians and p95s was 0.932/1.350 ms with the meadow open and 0.927/1.349 ms with the stone placed. Open per-run medians ranged from 0.835 to 0.936 ms. Stone medians ranged from 0.927 to 0.928 ms. The two frame-time results are within run-to-run variation. A physical mobile device was unavailable. [Run data](<C:/Users/count/Documents/chibi-meadow-evidence/frame-times.csv>) · [Raw samples and logs](<C:/Users/count/Documents/chibi-meadow-evidence/meadow-frame-data.zip>)
- [Review clip](<C:/Users/count/Documents/chibi-meadow-evidence/interactive-meadow-stone.mp4>) · [Placed and moved comparison](<C:/Users/count/Documents/chibi-meadow-evidence/interactive-meadow-stone.png>). The user approved the checkpoint and authorized its dedicated commit and push to main.

## Publication review · 2026-11-29

The reviewed captures, Windows export and timings came from the development checkout. For publication, the meadow scene and swatch were applied to main with its existing terrain tuning. The seeded creek region matched the reviewed file byte for byte.

The publication checkout passed a clean Godot import, native brush paint/erase/undo/redo and reopen, the rendered Forward Mobile stone placement/move/removal and Chibi route, and all 387 gameplay checks.
