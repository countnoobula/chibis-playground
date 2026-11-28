# First Steps BalanceLog birch dressing

**2026-11-28 · Owner** Codex · **Review** queued as checkpoint 3 after root arch review.

Use the [supplied log reference](../source_art/concept_art/Maps/FirstSteps-BalanceLog-reference.png) for a gently tapering fallen birch with pale bark, dark horizontal marks, a strip of exposed wood, short broken branches, and visible end grain. Keep the branch stubs to the side of the readable walking line.

- [ ] Build the log dressing as editable art and compare it with the current cylinder, at the same crossing angle and at gameplay distance. Inspect the existing woodland Birch Branch material for reusable bark detail.
- [ ] Fit the approved art to `BalanceLog/LogDressing` in `levels/first_steps/dry_crossing.tscn`. Align the top of the log and its endpoints with the existing 8 m balance path and approach heights. Reuse the shared `ParkourBalanceBeam` behavior. Walk across from the normal First Steps entry and run `tests/test_first_steps_dry_crossing.gd` and the gameplay suite. Record renderer, resolution, captures and review outcome.

2026-11-28 · User supplied a birch log image and set this as checkpoint 3. Saved the image in the concept art folder. Confirmed LogDressing is a cylinder with separate end grain meshes parented to the shared balance beam. Next action is user adjustments to checkpoint 1, followed by checkpoint 2.
