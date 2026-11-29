# Scene, script, and asset migration · 2 of 4

**Owner** Codex · **Status** Implemented, verified, and user-approved

## Intent

Keep the generated `chibi_runner.tscn` entry clear. Make it easy to find movement, animation, expressions, gear, and camera internals. Rooftop Gym owns the reactions it requests from the shared runner.

## Tasks

- [x] Keep `features/runner/chibi_runner.tscn` and the Rooftop Gym Atlas scene at their current entry paths. Move the parkour controller and config, input, balance footing, swim controller, scarf glider, and wind field into `features/runner/movement/`. Group animation controller, pose modifier, rig binder, and IK in `animation/`, camera in `camera/`, dive gear and scarf layout and tail in `gear/`, and appearance in `appearance/`. Put the expression director, face, and cloud scripts under `expressions/scripts/` beside the existing face and cloud data. Put the runner effect coordinator in the existing `vfx/`.
- [x] Move `rooftop_reactions.gd` into `levels/rooftop_gym/scripts/` and update the rooftop controller. Group the other loose rooftop scripts under `scripts/`, retaining `stations/` and `shaders/` for the existing course fixtures and shader assets. Coordinate with the weather plan before moving its starting files. Preserve the reaction rules and existing call surface during this move.
- [x] Update the parkour generator, scarf exporter, production scene references, expression preloads and their computed asset paths, HUD and test callers, and any export include paths that change. Verify regeneration in a scratch checkout. The current full generator emits the runner, rooftop and three particle scenes. Compare baseline output and keep only scoped changes in shipped generated files.
- [x] Run a fresh import, gameplay suite, expression interruption and manual expression checks, wardrobe checks, and real title-to-rooftop play. Compare matched runner and rooftop views. Open the exported game and exercise a face pose, scarf or dive gear, and a tower or station route so dynamic data is resolved from the pack.

## Acceptance and evidence

Chibi’s movement, camera, gear, poses, and rooftop reactions match the baseline. The HUD binds the same state chart and the rooftop retains its authored lighting and course setup. Record the final move map, generator comparison, desktop and landscape touch results, export result, and matching captures. Review before commit and push.

2026-11-29. Drafted. Depends on the approved and published [shared placeables checkpoint](2026-11-29-structure-01-shared-placeables.md).

2026-11-29. The user approved and requested publication of checkpoint 1, then authorized checkpoint 2 with Luna Max delegation. Verified checkpoint 1 on `origin/main` at `89c4b8d`. Checkpoint 2 stops for review after Godot verification.

## Implementation and verification · 2026-11-29

- Three Luna Max agents moved 27 scripts with their 27 UID companions. The runner scripts are grouped by subsystem. Rooftop-only scripts, including the reaction policy, now live in `levels/rooftop_gym/scripts/`. The two entry scenes, expression data folders, and export include paths retain their original locations. Updated 23 runtime and tool files by substituting resource paths, including the scarf layout resource and exporter, generator, wardrobe portrait tool, First Steps wind provider, and Rooftop fixtures. Updated documentation links and refreshed the two starting-file links in the local weather draft.
- The candidate passed a fresh Godot 4.7.2 import on Apple Silicon macOS. The baseline import stopped during texture processing on the first attempt, then finished on retry. The working-tree resources match the tested candidate. Every moved script UID matches the original. A scan found no stale loose-script paths in runtime text or tracked binary resources.
- Both scratch generator runs produced all five scenes. The runner, rooftop, and three particle scenes matched after normalizing the path substitutions and generated IDs. The production scene diff contains only the scoped reference changes.
- The gameplay suite passed 387 checks at fixed 60 FPS. Manual expressions, expression interruptions, wardrobe presets, and tower drop all passed with zero failures on baseline and candidate. The standalone runner also instantiated successfully without the gym.
- Both levels launched through Title → Atlas in Forward Mobile on Metal at 1280 × 720 desktop and 844 × 390 simulated touch. Both passed pause, resume, quit, and replay. The initial uncapped touch run hit the First Steps launch deadline. The baseline and candidate then passed the touch flow with a 60 FPS cap.
- The matched 800 × 450 Metal captures at fixed 60 FPS were pixel-identical for the runner’s bright smile and the rooftop course. Captures and logs are retained in the disposable test directory under `captures-fixed/` and the named test logs.
- A fresh 257 MiB Windows Desktop preset `.pck` passed the manual expression, wardrobe, and tower drop scripts from an otherwise empty macOS test directory with the Terrain3D framework. These runs exercised face and cloud assets, the scarf and dive gear, and the rooftop tower route. The export retained the existing Callable serialization warning. The tower test reproduced the same shutdown resource diagnostic in baseline, candidate, and pack runs. Native Windows and Android packages remain part of the final migration checkpoint.

**Review.** On 2026-11-29 the user approved checkpoint 2 and requested publication to `origin/main`. The dedicated commit is titled `Organize runner and Rooftop Gym scripts`.
