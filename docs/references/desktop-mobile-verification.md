# Desktop and mobile verification

Use this reference to exercise the same gameplay actions across desktop and landscape touch, then measure exported builds on their target devices.

## Current project setup

[The project settings](../../project.godot) use a 1280 × 720 base viewport, `canvas_items` stretch with aspect expansion, and Godot's Mobile renderer. Windows uses Vulkan as its rendering driver. Godot describes the Mobile renderer and its platform tradeoffs in the [renderer overview](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html).

[ChibiInput](../../features/runner/movement/chibi_input.gd) gathers keyboard, mouse, gamepad, and touch values into the runner's shared movement and action interface. [TouchControlsHUD](../../ui/hud/touch_controls.gd) routes each finger to the control where that touch began. The current HUD exposes movement, camera look, jump, slide, pickup, and pause. It clears held touch state when the app loses focus.

The current touch HUD and title controls fit their interactive layout to the safe display area when available. New UI should continue to respect cutouts and system bars with `DisplayServer.get_display_safe_area()`. The [DisplayServer reference](https://docs.godotengine.org/en/stable/classes/class_displayserver.html#class-displayserver-method-get-display-safe-area) defines this as the unobscured area for interactive controls. The desktop preview uses a fallback rectangle, so device verification still matters.

## Desktop and touch flows

Run the title-to-game regression with mouse input, then repeat in the simulated touch layout.

```sh
godot --headless --path . --script res://tests/test_menu_level_flow.gd
godot --headless --path . --script res://tests/test_menu_level_flow.gd -- --mobile-menu
```

The `--mobile-menu` argument selects the mobile menu and HUD layouts and makes the test send touch input. It is a desktop simulation. It exercises the flow through Title, Atlas, level launch, pause, and Resume, along with focus restoration and atlas Back behavior. Use physical-device runs to check touch surfaces, system bars, thermals, and GPU timing.

For visual review, use the normal Godot entry point and inspect the same route at a recorded landscape resolution. Check that thumbs can steer and look while another finger activates an action. Keep important route landmarks visible around the active thumb areas. Check button states with hover, focus, pressed, and disabled styles. Touch users need the same selection and availability cues without hover. The current menus already provide focus visuals for keyboard and controller navigation.

When adding a gameplay interaction, send the same gameplay request from both layouts. For a future colony upgrade, preview, rotate, cancel, and confirm with both mouse and touch. Make invalid placement and missing materials legible while the preview is active. A valid confirmation places one upgrade and spends the same materials in either layout. [Colony building](colony-building.md#preview-and-confirmed-validation)

## Export presets

[The checked-in presets](../../export_presets.cfg) define Windows Desktop as x86_64 and export the executable plus its PCK to `builds/windows/Chibi.exe`. The Android preset exports a signed arm64 debug APK to `builds/android/Chibi.apk`.

The repository build script uses these preset names and export modes. For a direct export, create the output directory first and install export templates matching the Godot editor. Android export also requires configured Android SDK and Java paths.

```sh
godot --headless --path . --export-release "Windows Desktop" builds/windows/Chibi.exe
godot --headless --path . --export-debug Android builds/android/Chibi.apk
```

On Windows, [`tools/build.ps1`](../../tools/build.ps1) creates staging directories and publishes the executable, PCK, or APK after a successful export.

## Device performance checks

Profile the exported Android APK on physical Android hardware with the Mobile renderer. A Windows run with the same renderer provides a controlled desktop comparison. Physical Android runs capture phone GPU throughput, memory pressure, battery policy, and thermal behavior.

Use a repeatable route, camera, movement inputs, graphics settings, warmup, and measurement interval. Record the Godot version, export preset, operating system, device and GPU, driver, renderer, viewport and display resolution, refresh rate, frame limit or VSync setting, and route duration. Capture CPU frame time, GPU frame time, frame pacing, and visible hitches. Repeat each case and compare the distribution and spikes as well as averages. The Godot [profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html) measures script and frame timing. The [Visual Profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/debugger_panel.html#visual-profiler) helps identify rendering CPU and GPU costs. Use device profiling tools when exported-device GPU counters or frame-pacing details are needed.

The current [Windows and Android presets](../../export_presets.cfg) and the `--mobile-menu` simulation cover build and interaction paths. Physical-device measurements complete the performance review. The pinned [Divergent AI desktop-to-mobile adaptation guide](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-adapt-desktop-to-mobile/SKILL.md) is a process reference for adapting and checking desktop workflows on touch devices.
