# Rooftop rain and wet surfaces

**Owner** Codex · **Status** Static deck probe trial implemented and benchmarked on 2026-11-28, parked on `idea/weather` for later review.

## Player experience

Toggle **Rain** in the Rooftop Gym’s existing Sky preview. A gray cloud bank moves in, rain falls, and each exposed surface gets its own wet sheen. A water film brightens the roof deck and obstacle tops, painted walls catch streaks and glints, and Chibi’s exposed gear gets a subtler finish. Areas under cover stay dry. Turn rain off and watch the shine linger before drying out. The first pass keeps the rain intensity fixed so the look can be judged at Dawn, Dusk and Night under matching conditions.

Rain begins only on an explicit command. The Sky toggle is for inspection, and authored conditions, progress or events can call the rooftop controller’s `set_rain_enabled()` method. Time of day and moon phase are independent of the rain state.

## Starting files

- [Sky preview](../levels/rooftop_gym/rooftop_sky_preview.gd), [rooftop controller](../levels/rooftop_gym/rooftop_gym_controller.gd), and [shared cloud shader](../levels/rooftop_gym/shaders/rooftop_clouds.gdshaderinc) provide manual controls, the existing quarter-resolution cloud pass, and static radiance.
- The [rooftop generator](../tools/build_parkour_scenes.gd) authors standard materials and custom shaders. The [deck shader](../levels/rooftop_gym/shaders/gym_grid.gdshader) currently disables specular highlights. The [pool surface](../features/water/shaders/water_surface.gdshader) has its own ripples and shading.
- Keep Godot 4.7.2 Forward Mobile. Use material specular highlights, sky-coloured reflections and a bounded particle effect. If a location needs recognisable reflected surroundings, evaluate one static reflection probe and profile its cost. No plugin dependency is planned. [Godot rendering feature support](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html)

## Checkpoint 1 · Triggered rain and surface sheen

- [x] Add an explicit Rain toggle in the Sky preview and one rooftop command a gameplay event can call. Blend the existing cloud banks toward overcast and use a bounded rain effect around the camera. Verify rain can start and stop independently of time of day and moon phase.
- [ ] Audit visible rooftop materials and exposure, including deck, ramps, railings, walls, obstacles, gear and covered areas. Use shared wetness and authored shelter masks to keep surface coverage predictable. Vary sheen by material and exposure so glossy paint, wet concrete and damp fabric still read as different materials. Add subtle pool ripples if they help show rain reaching the water.
- [ ] Keep the dry path at its current cost and benchmark rain, wet shading and any reflection probe independently. Preserve the quarter-resolution cloud pass and static radiance. If generated properties change, update the builder and regenerate only the affected rooftop scene.
- [ ] Capture matched dry, raining and drying views under day, dusk and night lighting, including a close view of the deck, a vertical surface, Chibi and an area under cover. Verify keyboard and landscape touch, scene re-entry, the gameplay suite and the title-to-rooftop flow. Record median and 95th-percentile GPU frame time at 1280 × 720 and 844 × 390 on Forward Mobile.

**Player acceptance.** Turning rain on visibly changes the sky and the finish of exposed materials. Reflections and glints move as the camera moves, and keep the route readable. Sheltered surfaces remain dry. Turning rain off leaves a sheen that fades over time.

## Static rooftop deck probe trial

- [x] Add the opt-in **Deck probe** toggle to the [Sky preview](../levels/rooftop_gym/rooftop_sky_preview.gd). Verify keyboard and landscape touch input and keep **Rain** as a separate explicit action.
- [x] Use one [local box-projected probe](../levels/rooftop_gym/rooftop_deck_reflection.gd), captured once when the option is active on a wet deck. Capture static Zone 1 obstacles and apply their reflection to the main deck and vault lane. Restore the original wet coat when the option is disabled.
- [x] Compare the current coat, the smoother film with sky reflections, and that same film with the probe. Use the same 51° camera at `(-2.85, 0.54, 5.75)` aimed at `(2.1, 0.16, -5.2)`, 09:00 lighting, a fixed cloud phase, and full wetness. Capture the matched desktop views with Metal and keep the streak draw active for the GPU benchmark.
- [x] Time steady rendering and the initial capture separately. Probe mode adds soft reflections of the vault bars and gate posts in the foreground.

Steady viewport GPU time in milliseconds, median / p95. Godot 4.7.2 Forward Mobile on an Apple M1 Mac with Vulkan. Three 2.3-second sample windows per variant after capture and warm-up, with alternate run order. The 844 × 390 run used landscape touch simulation on the same Mac.

| Viewport | Current wet coat | Film with sky only | Film with static probe | Probe median cost over same film |
| --- | ---: | ---: | ---: | ---: |
| 1280 × 720 | 4.85 / 5.86 | 4.90 / 5.94 | 5.09 / 6.02 | +0.19 ms |
| 844 × 390 | 3.63 / 4.45 | 3.60 / 4.40 | 3.69 / 4.50 | +0.09 ms |

After renderer warm-up, each of the three capture trials per viewport spanned eight frames. The median sum of the probe capture interval was 4.99 ms at 1280 × 720 and 5.49 ms at 844 × 390. The largest interval in a single frame was 2.91 ms and 3.26 ms, respectively. The probe did not recapture during steady rendering.

## Handoff and review

- **Prototype evidence** Godot 4.7.2 Forward Mobile (Metal, Apple M1) at 1280 × 720 passed an in-game smoke check from Title → Play → Atlas → Rooftop Gym. Checked keyboard toggle, unchanged time and phase controls, exposed deck and obstacle materials, gear wetness, sheltered tunnel materials, stopping and drying, and a dry re-entry. Captured Day, Dusk and Night comparisons.
- **Probe verification** The Metal landscape touch run confirmed that the probe stays active while the deck dries, releases at zero wetness, and returns on the next explicit rain command when opted in. Godot reported seven leaked texture RIDs at shutdown. A minimal Metal scene with a stock `ReflectionProbe` reproduced the warning, and the rooftop coat-only control exited without it.
- **Regression checks** `tests/run_tests.gd` passed all 370 checks. `tests/test_menu_level_flow.gd` passed at desktop and landscape touch sizes, including title, Atlas, Rooftop Gym launch, pause and resume.
- **Open** Review the local probe and smoother film in play, check capture cost on a physical target device, and complete the wider rain performance and surface coverage checks above.
- **Reassessment after pulling** The new First Steps dry crossing and retry HUD in `9a57a03` are separate from the rooftop prototype. They leave the explicit rooftop rain trigger available for authored progression later.
- **Review** The static probe trial was approved after reassessment. In the debug Rooftop Gym, open Sky with `L` or the touch Sky button, enable **Rain**, then toggle **Deck probe** as the surface wets. The prototype is parked on `idea/weather` and the broader checkpoint is open.
