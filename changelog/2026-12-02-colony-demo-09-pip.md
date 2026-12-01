# Colony demo · 9. Pip follower

**Owner** Codex · **Status** Queued for First Steps integration · **Checkpoint** 9 of 11

Pip floats near Chibi with a small, readable hover and catches up smoothly during ordinary movement. Pip keeps Chibi, the way ahead, the overhead item and touch controls visible.

- [ ] Reuse the fairy visual and imported hover action from the [villager checkpoint](2026-12-02-colony-demo-07-colony.md). Check the scale and facing from the [verified pilot](2026-11-29-stylized-art-and-blender-skills.md). Keep Pip's name, hover behavior and follower binding independent of the villager's job.
- [ ] Bind the follower to the local runner from the Valley session. Use a softly damped side perch, modest idle drift and bounded catch-up. Adjust the perch or fade when it would cross the camera, face, overhead item, geometry, or water surface. Reset to a safe perch on respawn, long teleport, or route reload. Keep the follower collision-free and the runner as the streaming focus.
- [ ] Verify one Pip spawns via the normal Atlas route and releases on exit. Check neutral idle, sprint, a tight turn, climb, swim, glide, hotbar carry, placement, pause, retry, chunk crossing, and a landscape-touch view. Recheck exports and record matched clips or captures with and without Pip.

**Acceptance.** Pip stays recognizable at gameplay distance, follows without jitter or blocking traversal, stays out of the camera and selected item's important space, and returns without doubling after respawn and replay.
