# Glide leg motion

## 2026-11-28

Owner: Codex. Plan approved by the user.

- [x] Confirm gameplay and the Gear preview both use the scarf glide body pose in features/runner/chibi_pose_modifier.gd.
- [x] Increase the alternating thigh and knee motion in that shared pose at the current cadence. Preserve a slight rearward boot position throughout the cycle and preserve the grounded touchdown handoff.
- [x] Verify a repeatable airborne glide and landing through Rooftop Gym, and compare the Gear preview under the same renderer. Capture the two ends of the alternating motion and run the gameplay suite.

Acceptance: The legs visibly alternate and trail slightly in both views, with a smooth return to grounded movement. Record renderer, inputs, captures, test results, and review state.

## Implementation and verification

Increased the shared airborne thigh and knee sway while maintaining a slight rearward thigh angle, bent knees, and the existing cadence. The grounded contact weighting is unchanged.

At 1280×720 in Godot 4.7.2 on Vulkan Forward Mobile, the Rooftop Gym touch Jump glide landed into normal running, finished the scarf wrap, and rearmed for the next jump. The desktop and landscape touch Gear checks passed including glide selection and Resume. Opposite-phase captures are in C:/Users/count/AppData/Local/Temp under glide-legs-game-0.png, glide-legs-game-1.png, and glide-legs-gear-{desktop,mobile}-{0,1}.png.

The gameplay suite passed all 370 checks. The user approved the result on 2026-11-28 and requested publication to origin/main.
