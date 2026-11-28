# First Steps river · Shoreline waves and obstacle foam

**2026-11-28 · Owner** Codex · **Review** approved 2026-11-29 · **Checkpoint** 3 of 3.

From the bank and while swimming, small waves make the water's edge readable. Fixed rocks that break the waterline gain a thin rim of foam and a short wake pointing downstream.

- [x] Start with `features/water/shaders/water_surface.gdshader`, its existing depth and shoreline logic, and the approved river's bank and flow data. Add profile controls for shoreline wave scale, speed, and strength. Animate a shallow band along the river's banks and use visual displacement that keeps the gameplay waterline stable.
- [x] Use depth-based contact foam as the first pass. Review representative fixed creek rocks from two angles. Where screen-space depth gives unstable or missing contact foam, bake an obstacle mask from approved fixed rocks or author local wake emitters. Advect the wake downstream using the same flow direction as Chibi's drift. Wait for stable boulder placements before baking masks. Expose strength and decay controls and keep the new effect opt-in for the river.
- [x] Record matched stills and short scripted clips in Forward Mobile/Vulkan at 1280 × 720 and 844 × 390. Check the banks, upstream rock contact, downstream wake, underwater view, and the creek join. Compare fixed-view frame timings with the effect toggled. Run the water/gameplay checks for surface and camera behavior. Record whether verification used desktop Forward Mobile, an export, or a physical mobile device. Present the visual comparison and any performance limits for approval.

**Acceptance check.** Small waves are readable along the banks, and foam stays attached to each featured obstacle as the camera moves. Wakes trail in the same direction as the current carrying Chibi.

2026-11-28 · The current water shader already has wave animation and depth sampling. This checkpoint depends on the approved river and settled rock placement. No implementation or computer use.

2026-11-29 · User approved checkpoint 3 after the current was published. User requested Luna Max subagents and command-line verification. Stop for review after the visual checks.

### 2026-11-29 · Implementation and verification

- The valley river profile in `levels/first_steps/terrain/first_steps_river_profile.tres` adds shoreward bands at 0.43 m/s and opts into contact foam. The shared shader in `features/water/shaders/water_surface.gdshader` uses bank distance and scene depth for the bands and calls `river_obstacle_foam.gdshaderinc` for rock rims and wakes. The bands change surface shading while preserving the swim surface and camera waterline.
- `features/water/water_body_3d.gd` binds the authored `RiverFoamMarker3D` nodes in `levels/first_steps/first_steps_valley.tscn` to the shader. The existing bend rock has a rim and zero wake. The flowing reach uses a reused boulder model with a collider at the channel shoulder. Its 2.2 m wake uses the current sampled at the rock, about 0.8 m/s toward positive X and negative Z.
- Godot 4.7.2 command-line checks passed the gameplay suite (387 checks), focused water bindings (8 checks), and the Title → Atlas → First Steps Valley and Rooftop Gym level flow with pause and resume. The binding check confirmed alignment with the gameplay current, zero wake in the calm bend, and opt-in behavior at Rooftop Gym.
- Scripted Forward Mobile/Vulkan renders on Windows with an RTX 4070 Ti SUPER captured matched bank, downstream, calm-rock, creek-join, and underwater views at 1280 × 720 and 844 × 390. Side-by-side clips show effects off on the left and on on the right. Captures, clips, and frame timing data are under `C:/Users/count/AppData/Local/Temp/chibi-river-shoreline/captures/` in `river-effects-*-comparison.png`, `river-effects-*-comparison.mp4`, and `shoreline-frame-times.csv`.
- Fixed downstream view, 240 measured GPU frames per state and resolution. Mean viewport GPU time was 0.5344 ms off and 0.5336 ms on at 1280 × 720, and 0.3879 ms off and 0.3874 ms on at 844 × 390. This timing covers the desktop Forward Mobile renderer. Physical mobile hardware remains untested.
- The Windows Desktop debug export built successfully. The exported pack passed all eight focused water binding checks in Godot 4.7.2.
- User approved the shoreline waves and obstacle foam on 2026-11-29. This checkpoint closes the river work. Publication branch: `origin/main`.
