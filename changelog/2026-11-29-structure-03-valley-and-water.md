# Scene, script, and asset migration · 3 of 4

**Owner** Codex · **Status** Planned, pending checkpoint 2

## Intent

Keep valley-specific course sections, terrain, and weather-independent scenery with First Steps. Make the shared water entry scene easy to place in any level and test independently.

## Tasks

- [ ] Keep `levels/first_steps/first_steps_valley.tscn` as the level entry. Put Canopy Gap, Dry Crossing, Root Ledges, Valley Finish, and Wind Overlook scenes in `course/` and their support scripts in `course/scripts/`. Group the breeze scene, creek vegetation, and boulder moss response under `environment/`, with their scripts in `environment/scripts/`. Put the two loose environment shaders in `shaders/` and the valley controller in `scripts/`. Keep the existing terrain data and materials under `terrain/` and the private balance-log art under `art/`.
- [ ] Keep `features/water/water_body_3d.tscn` at the root. Move the water body, profile, and surface mesh builder scripts into `scripts/` and the default profile resource into `profiles/`. Preserve the existing `river/`, `shaders/`, and `examples/` subtrees and cross-level ownership. Update the valley scene, rocky basin example, rooftop pool and drop-well callers, the river placement tooling, and all affected tests and includes.
- [ ] Clean-import the moved resources, then run the gameplay suite, First Steps full journey, river and creek, Meadow paint, and Scene Builder placement checks. Instantiate the standalone rocky basin. Launch First Steps from the Atlas, inspect the route and pickup progress, and compare matched river and meadow views. Reopen a terrain paint and undo test and verify the same resources in a fresh export.

## Acceptance and evidence

The valley route, water collision and current, and editor meadow preview match the baseline. Both levels and the standalone basin resolve the shared water feature. Record scene and generator paths, Godot version, backend, resolutions, before and after views, export results, and review decision.

2026-11-29. Drafted. Depends on the approved and published [runner and rooftop checkpoint](2026-11-29-structure-02-runner-and-rooftop.md).
