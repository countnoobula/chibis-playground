# Strawberry pickup model replacement

## 2026-11-28 · Planning

Owner: Codex. Implementation plan approved by the user on 2026-11-28.

The collectible strawberry in Rooftop Gym should look like the latest Blender preview: an isolated red berry, larger golden seeds, and rounded green cap leaves with subtle veins and upward-curled tips.

- [x] Inspect the shared pickup scene, script, level references, Godot settings, and the temporary Blender recipe for the selected preview.
- [x] Save editable source under `source_art/` and export a Godot-ready GLB with the preview geometry and materials. Export only the fruit, seeds, and cap. Match the existing pickup's approximate size and origin, and inspect the GLB's bounds and mesh cost.
- [x] Replace the visual children of `features/items/strawberry_pickup.tscn` with the GLB. Preserve the scene root, reach, pickup behavior, and placed level transform. First Steps Valley's TrailStrawberry uses a separate decorative GLB.
- [x] Import in Godot 4.7, run `tests/run_tests.gd`, and launch through Title → Play → Atlas → Rooftop Gym with the Mobile renderer. Capture the pickup in place and verify that collection removes it and updates the journal. Record the build, renderer, resolution, capture path, test results, and any open issues.
- [x] Submit the in-game result for review.
- [x] Obtain in-game approval. The user approved the result and requested commit and push.

Starting files are `features/items/strawberry_pickup.tscn`, `features/items/pickup_item.gd`, and the Blender preview recipe `%TEMP%/chibi-strawberry-renders/render_rounded_tips.py`, which imports the Parkour source FBX. Rooftop Gym already references the shared pickup scene. Blender's GLB exporter and Godot's existing scene importer cover this change.

## 2026-11-28 · Implementation and Rooftop verification

- Editable source: `source_art/StrawberryPickup/StrawberryPickup.blend`. Runtime export: `features/items/strawberry_pickup_model.glb`. The model is 0.43 m tall, approximately 0.38 m wide, and contains 56,344 triangles in four material surfaces. The leaf export uses 32 rings and 32 sides per leaf.
- The shared pickup scene now instances the GLB. The Rooftop Gym placement and collection scripts still use the same pickup scene and root.
- Godot 4.7.2 on Windows imported the asset. The menu flow passed from Title through Atlas to Rooftop Gym on Mobile at 1280 × 720. A temporary extension of the menu check used a fixed close-up camera for the capture, then sent normal pickup input from within reach. The berry disappeared and the Rooftop journal provider increased the collected count by one. Pause, resume, and replay passed.
- Capture: `%TEMP%/chibi-strawberry-renders/godot_rooftop_strawberry.png`.
- Headless gameplay suite passed 370 checks with zero failures. The menu run emitted a focus warning and a one-instance ObjectDB leak warning at exit.
- Review state: implemented, verified, and approved by the user on 2026-11-28. This record accompanies the dedicated strawberry pickup replacement commit.
