# First Steps grass interaction sphere visibility

**Owner** Codex · **Checkpoint** 1 of 1 · **Status** verified and user-approved · **Approved checkpoints** 1 of 1

## Player intent

Chibi walks through meadow grass without a visible sphere around her. The grass continues to bend in response to her position.

## 2026-12-01 · Plan

- [x] Trace [CreekVegetation](../levels/first_steps/environment/scripts/creek_vegetation.gd), [Chibi's camera controller](../features/runner/camera/chibi_camera_controller.gd), and the [SimpleGrassTextured views](../addons/simplegrasstextured/singleton.tscn). The sphere writes depth to the grass interaction pass on render layer 17. CreekVegetation clears that layer from the main camera during setup. The [PhantomCamera host](../addons/phantom_camera/scripts/phantom_camera_host/phantom_camera_host.gd) applies the selected camera resource's full mask at activation, which can restore the grass-only layer. The existing rendered creek check manually masks layer 17 on a separate fixed camera and misses the player camera path.
- [x] Have the player camera controller exclude the grass interaction layer from the real camera and from both the parkour and climb camera resources. Retain other mask bits and keep the SimpleGrassTextured distance camera's mask. Reuse the installed Godot 4.7.2 camera and SimpleGrassTextured systems on Forward Mobile.
- [x] Verify through Title → Atlas → First Steps Valley with the real player camera. Approach and cross the creek meadow, switch camera modes while the proxy is active, and check that the sphere appears in the grass interaction pass and stays hidden in the player view. Record matched Forward Mobile captures, renderer and resolution, the [creek response test](../tests/run_creek_vegetation.gd), and the [gameplay suite](../tests/run_tests.gd). Stop for review before publishing.

**Acceptance.** Neither player camera shows the sphere while the grass response is active. The grass still bends near Chibi.

## 2026-12-01 · Implementation and verification

- The user approved implementation. The [camera controller](../features/runner/camera/chibi_camera_controller.gd) now excludes layer 17 from the main camera and both PhantomCamera resources. [CreekVegetation](../levels/first_steps/environment/scripts/creek_vegetation.gd) uses the same layer constant for the proxy. SimpleGrassTextured still renders that layer into its distance pass.
- The [creek response smoke test](../tests/run_creek_vegetation.gd) now checks the actual game camera through parkour, climb and return to parkour before starting the existing fixed-camera route. Before the fix, all three views included the proxy layer. After the fix, none did. On Windows Godot 4.7.2 Forward Mobile/Vulkan with the RTX 4070 Ti SUPER at 960 × 540, temporarily hiding the proxy changed 29 local texels in the grass distance buffer. The rendered creek route passed through six dry waypoints and correctly released and reactivated the grass response on re-entry. [Matched climb camera comparison](<C:/Users/count/Documents/chibi-grass-sphere-evidence/climb-camera-comparison.png>) · [Before log](<C:/Users/count/Documents/chibi-grass-sphere-evidence/before.log>) · [After log](<C:/Users/count/Documents/chibi-grass-sphere-evidence/after.log>)

- The 1200 × 554 simulated landscape-touch run passed the same camera handoff and six-waypoint creek route. A separate 960 × 540 run with vegetation response disabled also passed. The headless gameplay suite passed 397 checks with zero failures. The rendered probes logged ObjectDB cleanup warnings after the checks, and the gameplay suite logged the previously observed wading-arm warnings. [Landscape-touch log](<C:/Users/count/Documents/chibi-grass-sphere-evidence/touch.log>) · [Response-disabled log](<C:/Users/count/Documents/chibi-grass-sphere-evidence/off.log>) · [Gameplay log](<C:/Users/count/Documents/chibi-grass-sphere-evidence/gameplay.log>)

## 2026-12-01 · Approval and publication

The user approved the verified checkpoint and requested publication. The dedicated commit, `Hide the grass interaction sphere from player cameras`, includes this record and targets `origin/main`.
