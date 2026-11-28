# First Steps · Approved boulders and whole-rock collision

**2026-11-28 · Owner** Codex · **Review** user-approved for publication on `main`.

Use the approved Creek Skimmer, Olive Cushion and Bank Boulder in the playable valley. Chibi should land directly on the mossy rock and make contact with its sides and shoulders. The two Dry Crossing hops should keep the existing jump rhythm without visible landing discs.

- [x] Replace `BoulderHopA` and `BoulderHopB` with approved models in `levels/first_steps/dry_crossing.tscn`. Preserve the named `Landing` markers and align them to the fitted crowns. Remove both `MossLandingTop` meshes, their inherited overrides, and unused cap resources.
- [x] Fit the two bank rocks, two water rocks, and stepped flank in `levels/first_steps/first_steps_valley.tscn`. Preserve the two water-caustic receiver groups, dive pocket clearance, and the creek exit. The standalone legacy placement was already absent.
- [x] Generate fitted static collision from each approved variant's stone and moss geometry. Cover the base, sides, shoulders, and crown. Share the fitted shapes across placements and use the same transforms for the visuals and colliders.
- [x] Use small Trail Cushions for `Dressing/Bend/MossPillowWest`, `Dressing/Bend/MossPillowEast`, and `Dressing/Bend/BendCoverWest/MossPillow`. Preserve the node names and ground the cushions in the creek bend.
- [x] Add and capture a shallow moss press and spring-back driven by planted feet and supported hand grips. Filter contacts by moss surface and preserve whole-rock collision during compression.
- [x] Keep all three approved Moss Boulder variants in Scene Builder. Retire the original ForestV2 `forest/moss_boulder.glb`, its dedicated FBX, and its export recipe. Verify the old UID is absent from the catalog.
- [x] Launch First Steps through Title → Play → Atlas. Compare views of the two hops and representative shore rocks in Forward Mobile. Verify crowns, sides, live character contacts, clearance, and the configured First Steps route. Confirm the existing shared-worktree exit failure against the before baseline.

2026-11-28 · The user approved the Moss Mound replacements and asked to replace the boulders and remove their separate landing tops. Moss Mound checkpoint `b742561` was published and verified on `origin/main`. The audit found two visible discs over hand-shaped Dry Crossing hulls, with transforms overridden again in the valley instance. The bend and water rocks currently use sphere proxies. Await approval of the boulder and collision scope before editing scenes.

2026-11-28 · The user added Moss Pillows to the review. All three active placements share `valley_understory/moss_pillow.glb` and sit near the creek bend. The plan now includes those three placements. Await approval of the combined plan.

2026-11-28 · User approved boulder replacement, whole-rock collision, removal of the landing caps, and the three Moss Pillows. User requested Luna Max subagents and matched in-game captures. The next message adds boulder moss compression for hand and foot contacts and a Scene Builder cleanup. Inspected `valley_footsteps.gd`, the runner's supported grip contacts, and the checked-in Scene Builder database. The old model UID is already absent from the palette. Await clarification on the three variant entries and approval of the added moss response.

2026-11-28 · Captured the before views of both hops, both bank rocks, and all three Moss Pillows through Title → Play → Atlas in Godot 4.7.2 Forward Mobile on Windows Vulkan at 1280 × 720. Saved the exact camera positions for the after views.

2026-11-28 · User approved moss compression and confirmed that all three approved variants stay in Scene Builder. Retire only the original ForestV2 Moss Boulder. Its old standalone placement is already absent from the current scene. Replace the old Scene Builder terrain test fixture with an approved variant.

2026-11-28 · Luna Max subagents delivered fitted collision and valley placements. `source_art/FirstStepsMossReview/generate_boulder_collision.py` builds the three closed collision shapes in `assets/environment/woodland/boulder_variants/collision/`. Each collider uses 4,800 triangles and omits the decorative shoots. The hop meshes and their physics now share their transforms. The second hop was moved 0.74 m away from the dive line and turned to clear the approach. The east pillow was moved onto open ground beside the larger mound so both silhouettes read.

2026-11-28 · `levels/first_steps/boulder_moss_response.gd` and `boulder_moss_press.gdshader` use contacts from `features/runner/chibi_pose_modifier.gd`. The moss indents up to 2.8 cm and recovers in about 0.20 s. In the playable valley, crown and side rays hit all seven rocks. A running foot on Dive Pocket Rock and a ledge grip on West Bank Rock both triggered the effect, and the moss recovered after release. Scene Builder collection and terrain-placement tests passed. A temporary woodland export produced 66 models and 63 maps with the legacy boulder excluded.

2026-11-28 · Godot 4.7.2 Forward Mobile, Windows Vulkan, 1280 × 720. Review captures: [Dry Crossing](../source_art/FirstStepsMossReview/FirstSteps-Boulders-DryCrossing.png), [creek banks](../source_art/FirstStepsMossReview/FirstSteps-Boulders-Banks.png), [Moss Pillows](../source_art/FirstStepsMossReview/FirstSteps-Boulders-Pillows.png), and [moss compression](../source_art/FirstStepsMossReview/FirstSteps-Boulders-MossPress.png). The compression comparison toggles the effect on the same actual foot and hand poses. The east pillow comparison uses the original model and transform for the before frame to hold the rest of the scene fixed.

2026-11-28 · The isolated `66112f3` checkout with the checkpoint changes passed Dry Crossing (29 of 29), the full First Steps journey (70 of 70), and the gameplay suite (370 of 370). The creek test recorded a 0.71 m dive versus 0.70 m on the baseline. The shared workspace still reproduces its pre-existing log-to-DryExit failure (28 of 29). Final shared-workspace palette and terrain tests passed 50 and 18 assertions respectively.

2026-11-28 · The user approved the boulder and moss compression captures and requested a dedicated commit and push to `main`.
