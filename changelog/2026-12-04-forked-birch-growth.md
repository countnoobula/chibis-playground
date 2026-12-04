# Forked Birch smooth growth prototype

**Owner** Codex · **Status** Accepted as the eight-species growth baseline. Verified on macOS.

Plant a Forked Birch and watch its existing fork extend, its trunk thicken, and new leaves unfurl on their branches. The young and mature landmarks remain at 45 and 120 active Valley seconds. Maturity is visual. The player approved prototyping the planted Forked Birch and asked to see a time-lapse before expanding the work.

## Starting points

- [Original planting and save behavior](2026-12-02-colony-demo-06-planting.md) and [gameplay rules](../docs/gameplay/first-steps-colony-demo.md#planting-and-growth)
- [Native tree authoring](2026-12-01-procedural-trees.md), [baker](../tools/trees/bake_trees.gd), and [Forked Birch definition](../features/colony/placeables/forked_birch.tres)
- [Streamed placement view](../features/colony/colony_placement_view.gd), [world clock](../docs/references/world-streaming-and-time.md#authoritative-world-clock), and [Colony Craft credit](../docs/player-skils/colony-demo.md)

## Prototype checklist

- [x] Record the user’s timing and scope decision. Use the in-project baker and native Godot resources. The planted tree’s stable identity, seed, transform, footprint, seed debit, and planting XP use the existing save and command.
- [x] Generate consistent wood and leaf geometry for one seeded birch. Bake matching poses from sapling through maturity and retain stable branch attachments. Render a rooted birch, with visible opening motion in new leaf groups and a collider that follows the trunk size.
- [x] Drive the result from the saved world’s planting time and clock. Check the 45- and 120-second landmarks, fractional ages, pause, unloaded-chunk return, save reopen, and synchronized age from replicated world state. Run the applicable normal Atlas-to-planting regressions.
- [x] Capture the planted birch from a fixed camera in Metal Forward Mobile. Review the transition and leaf motion around the landmarks. Record the build, renderer, resolution, checks, and limitations.
- [x] Review the growth preview and confirm the maturity cue with the user.
- [x] Trigger one short pulse of gold sparkles from the leaves when a loaded birch first reaches 120 active Valley seconds. Give the glints a gentle drift as they fall and let them wink out at the grass. Verify one live pulse and quiet reconstruction after save reopen or unloaded maturity.
- [x] Record the cue in the Colony Clearing for review.
- [x] Confirm the prototype and one-time cue as the baseline for the approved garden.

## Dated record

**2026-12-04 · Approval and baseline.** The user approved the planted Forked Birch prototype with the original timings, visible leaf unfurling, and visual maturity. The starting checkout is `5568e8b` on `main`. The existing comparison shows three discrete model swaps from the same Valley camera.

**2026-12-04 · Implementation.** The [native seed-11 bake](../features/trees/procedural/baked/forked_birch_11_growth.res) shares wood and foliage vertex correspondence through four growth poses and a mature base. The review caught two interior leaf groups changing branches between poses. The corrected bake samples each interior group at a fixed branch and fraction from the mature layout and opens leaves on staggered curves. The mature surface arrays match the published mature birch. The final bake SHA-256 is `26547ae1d1cea9b060a9ff3163b6cfded7f86ebadbc912afee0f61ffca02dba1`. The [placement view](../features/colony/colony_placement_view.gd) derives age from the existing planting tick and world clock. A LAN guest interpolates toward an observed adjacent host tick for up to 0.2 seconds and snaps on a larger jump. The trunk cylinder follows the same growth proportions. The existing save schema, placement validation and credit stay in the colony authority.

```sh
godot --headless --path . --script res://tools/trees/bake_trees.gd -- --growth-morph true --preset res://tools/trees/presets/forked_birch.json --seed 11 --output res://features/trees/procedural/baked/forked_birch_11_growth.res
```

**2026-12-04 · Verification.** Godot 4.7.2 passed 405 gameplay checks, 31 focused growth checks, 83 tree pipeline checks, 22 colony-world checks, 26 two-client checks, and 15 LAN transport checks. The Atlas planting route passed 22 keyboard, 22 controller and 25 simulated landscape-touch checks. A save produced by the prior `5568e8b` build reopened through the Atlas at 71 seconds with the same tree ID, transform, seed and remaining inventory, and used an intermediate growth pose. Windows and Android data packs both loaded the final native mesh and reconstructed its age on macOS. Native Windows and physical Android runs remain unverified. Three growing trees rendered in a scratch Valley fixture. Metal viewport timing counters were unavailable in that run. The ordinary test-exit ObjectDB cleanup warning was also present on the baseline capture.

An independent authoring audit matched branch index, role, tier, and normalized position for all 36 leaf groups across all five poses. The final time-lapse and data packs use that same bake.

**2026-12-04 · Time-lapse.** Captured a tree planted through Title, Atlas and the Gear shortcut on Apple M1, Metal Forward Mobile, at 1280 × 720. The fixed view samples the full 0–120-second curve and the close-up replays the 6–43-second period. The decoded H.264 deliverable, `forked-birch-time-lapse.mp4`, runs 16.75 seconds at 960 × 720 and 24 fps. The capture frames and logs are in `/tmp/chibi-birch-growth-review/`. The user liked the growth preview and suggested a brief pulse of sparkles from the leaves at first maturity. The cue is under review.

**2026-12-04 · Sparkle approval.** The user confirmed a single shower that begins at the leaves, drifts down, and disappears at the grass when a loaded birch first reaches maturity. Reconstructing an already mature tree is quiet. The cue is visual and uses the existing world time and the existing planting credit.

**2026-12-04 · Rendered sparkle.** Captured a tree planted through Title, Atlas and the Gear shortcut, then let the live world advance from age 119. The cue started once at age 120. All 14 glints became visible, drifted down and cleared in about three seconds. Reopening the same mature save through the Atlas started quietly. Godot 4.7.2 ran on Apple M1 with Metal Forward Mobile at 1280 × 720 and the Dummy audio driver. The decoded clip, `birch-maturity-sparkles.mp4`, is 6.5 seconds at 960 × 720 and 24 fps. Capture and logs are in `/tmp/chibi-birch-maturity-review/`.

The [one-shot scene](../features/trees/procedural/fx/forked_birch_maturity_sparkle.tscn) uses positions sampled offline from the mature foliage mesh. Each glint resolves its landing height at its drift endpoint and fades at the grass. The [focused regression](../tests/test_colony_birch_growth.gd) passed 45 checks, including adjacent live maturity, duplicate observations, quiet reconstruction, and reconnect. The normal planting route passed 22 keyboard, 22 controller, and 25 simulated landscape-touch checks. Physical Android and native Windows visual checks remain open.

**2026-12-04 · Review.** The growth and falling sparkle cue were accepted for the eight-species garden. The Valley's existing Birch planting is the shared runtime baseline.
