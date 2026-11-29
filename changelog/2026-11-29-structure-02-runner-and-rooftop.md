# Scene, script, and asset migration · 2 of 4

**Owner** Codex · **Status** Planned, pending checkpoint 1

## Intent

Keep the generated `chibi_runner.tscn` entry clear. Make it easy to find movement, animation, expressions, gear, and camera internals. Rooftop Gym owns the reactions it requests from the shared runner.

## Tasks

- [ ] Keep `features/runner/chibi_runner.tscn` and the Rooftop Gym Atlas scene at their current entry paths. Move the parkour controller and config, input, balance footing, swim controller, scarf glider, and wind field into `features/runner/movement/`. Group animation controller, pose modifier, rig binder, and IK in `animation/`, camera in `camera/`, dive gear and scarf layout and tail in `gear/`, and appearance in `appearance/`. Put the expression director, face, and cloud scripts under `expressions/scripts/` beside the existing face and cloud data. Put the runner effect coordinator in the existing `vfx/`.
- [ ] Move `rooftop_reactions.gd` into `levels/rooftop_gym/scripts/` and update the rooftop controller. Group the other loose rooftop scripts under `scripts/`, retaining `stations/` and `shaders/` for the existing course fixtures and shader assets. Coordinate with the weather plan before moving its starting files. Preserve the reaction rules and existing call surface during this move.
- [ ] Update the parkour generator, scarf exporter, production scene references, expression preloads and their computed asset paths, HUD and test callers, and any export include paths that change. Verify regeneration in a scratch checkout. The current full generator emits the runner, rooftop and three particle scenes. Compare baseline output and keep only scoped changes in shipped generated files.
- [ ] Run a fresh import, gameplay suite, expression interruption and manual expression checks, wardrobe checks, and real title-to-rooftop play. Compare matched runner and rooftop views. Open the exported game and exercise a face pose, scarf or dive gear, and a tower or station route so dynamic data is resolved from the pack.

## Acceptance and evidence

Chibi’s movement, camera, gear, poses, and rooftop reactions match the baseline. The HUD binds the same state chart and the rooftop retains its authored lighting and course setup. Record the final move map, generator comparison, desktop and landscape touch results, export result, and matching captures. Review before commit and push.

2026-11-29. Drafted. Depends on the approved and published [shared placeables checkpoint](2026-11-29-structure-01-shared-placeables.md).
