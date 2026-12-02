# Colony demo · 9. Pip follower

**Owner** Codex · **Status** Verified · authorized in the upfront plan · **Checkpoint** 9 of 11

Pip floats near Chibi with a small, readable hover and catches up smoothly during ordinary movement. Pip keeps Chibi, the way ahead, the overhead item and touch controls visible.

- [x] Reuse the fairy visual and imported hover action from the [villager checkpoint](2026-12-02-colony-demo-07-colony.md). Check the scale and facing from the [verified pilot](2026-11-29-stylized-art-and-blender-skills.md). Keep Pip's name, hover behavior and follower binding independent of the villager's job.
- [x] Bind the follower to the local runner from the Valley session. Use a softly damped side perch, modest idle drift and bounded catch-up. Adjust the perch or fade when it would cross the camera, face, overhead item, geometry, or water surface. Reset to a safe perch on respawn, long teleport, or route reload. Keep the follower collision-free and the runner as the streaming focus.
- [x] Verify one Pip spawns via the normal Atlas route and releases on exit. Check neutral idle, sprint, a tight turn, climb, swim, glide, hotbar carry, placement, pause, retry, chunk crossing, and a landscape-touch view. Recheck exports and record matched clips or captures with and without Pip.

**Acceptance.** Pip stays recognizable at gameplay distance, follows without jitter or blocking traversal, stays out of the camera and selected item's important space, and returns without doubling after respawn and replay.


## Dated record

**2026-12-02 · Integration and verification.** Started from `300432e` on `main`. The [Pip scene](../features/fairies/pip_follower.tscn) binds to the local runner for the Valley session. It uses Fern’s shared fairy visual at 72% scale, follows at a spring-like side perch with bounded catch-up, clears water and geometry, and briefly hides where camera depth or overlap would obscure Chibi. It resets on Retry or a large teleport. The runner remains the streaming focus. Pip and Fern have separate scene lifetimes and behavior.

- [Follower fixture](../tests/test_pip_follower_view.gd) passed. It covers idle drift, configured 7.8 m/s sprint, camera turns and near-clip, occlusion, an isolated scene without a camera, water clearance, and reset. Luna High built the follower and ran the independent fixture.
- [Clearing traversal](../tests/test_first_steps_streamed_clearing.gd) passed 34 checks, including one follower across ordinary approach, chunk retirement, Retry and exit. Root Ledges passed 26 and Wind Overlook passed 54 with Pip loaded. The 395-check gameplay suite passed with the continuous creek swim. The old dry-crossing grounding issue is separate.
- Atlas-to-colony testing passed on Forward Mobile/Metal 4, Apple M1, at 1280×720 (29 checks) and simulated 844×390 landscape touch (32 checks). The repeat without Pip also passed at 1280×720. The matching captures are in `/tmp/chibi-c9-desktop/`, `/tmp/chibi-c9-desktop-baseline/` and `/tmp/chibi-c9-touch/`. The side-by-side check caught a first-award toast that could grow too tall. Its short labels now truncate at the width limit rather than wrapping, and the test verifies the card stays compact.
- The Windows project pack reopened on the host and attached the packaged fairy. The Android resource pack contains the same scene and GLB. Physical Android and native Windows remain pending. User authorization covers this checkpoint and its push. Continue with the full woodland roster and integrated route.
