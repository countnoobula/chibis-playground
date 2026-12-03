# Gear preview shadow and motion

**2026-12-03 · Owner** Codex · **Status** Verified and user-approved · **Approved checkpoints** 1 of 1

## Player intent

In the in-game Gear tab, Chibi casts a soft shadow diagonally back and to the right of the preview, at about 45 degrees. As the player turns her, the shadow stays anchored in the same direction and its silhouette follows the pose. The loose scarf tails and ahoge trail the turn, then settle when the player stops dragging. The two effects make the Gear portrait feel more like a lit figure on the page.

## Starting files and dependencies

- [Gear preview](../ui/menu/journal/journal_scarf_preview.gd) builds a transparent 3D viewport over a small radial contact shadow. It rotates the model independently from the preview camera and lights. [Pause journal](../ui/menu/journal/pause_journal.gd) owns the preview layout and gear selection.
- [Chibi rig binder](../features/runner/animation/chibi_rig_binder.gd) configures Godot spring chains for both scarf tails and the ahoge on the shared rig. The [preview pose modifier](../features/runner/animation/chibi_pose_modifier.gd) owns the deployed scarf pose.
- [Project settings](../project.godot) select Forward Mobile and launch through the startup loader. Installed Godot reports 4.7.2. Start with built-in lighting and spring tools. Godot supports a transparent shadow receiver and a fixed reference for spring motion. No external add-on is needed. [Spatial shader render modes](https://docs.godotengine.org/en/4.7/tutorials/shaders/shader_reference/spatial_shader.html#render-modes) · [SpringBoneSimulator3D](https://docs.godotengine.org/en/4.7/classes/class_springbonesimulator3d.html)

## Checkpoint tasks

- [x] Identify the Gear preview, drag path, current shadow, renderer, and shared spring chains.
- [x] Add a preview-local shadow aimed about 45 degrees back-right. Verify its direction against the composed portrait and tune for a soft silhouette on the transparent book background. Use a fixed light and receiver in the preview world, with the existing oval available for subtle contact shading if the rendered result benefits from it.
- [x] Add damped spring follow-through to both stowed scarf tails and the ahoge through the existing mouse and touch rotation path. Account for the preview's idle/swim changes, the scarf's deployed pose, and the yaw reset on hide so presentation transitions do not act like drag impulses.
- [x] Launch through Title and Atlas into a playable level and open Pause → Gear. Capture matching default, rotated, released and settled views through quick drags and direction reversals on mouse and landscape touch. Check the deployed scarf, swim and lantern previews, tab reopen, and Resume. Run `tests/run_tests.gd` and `tests/test_menu_level_flow.gd` with desktop and simulated landscape touch. Record the actual renderer, platform, resolution, and captures. Check a physical Android run if a device is available and record device coverage.
- [x] Present the result for checkpoint review.
- [x] Review the staged scope and publish the approved checkpoint on `origin/main`.

## Acceptance

- The shadow reads as a soft cast silhouette behind and to the right of Chibi. It stays anchored through a full turn and fits both Gear layouts.
- Quick turns and reversals produce readable lag in the scarf tails and the ahoge, followed by a brief settle without a snap. Reopening Gear starts from its normal pose. The swim, glide and lantern previews remain usable.

## Dated evidence and review

2026-12-03 · The existing radial shadow is anchored directly under Chibi. The Gear drag already rotates only the model. The playable rig has the three spring chains, while the Gear portrait currently plays imported animation and applies its scarf-glide pose. Implementation and rendered verification are pending the plan review required by `AGENTS.md`.

2026-12-03 · The player approved implementation and confirmed the fixed back-right shadow and a little drag lag and settling for the scarf and ahoge.

2026-12-03 · Implemented a fixed light, transparent [shadow receiver shader](../ui/menu/journal/journal_gear_shadow.gdshader), and the original contact shading in the [Gear preview](../ui/menu/journal/journal_scarf_preview.gd). The [graphics setting](../settings/game_settings.gd) keeps the Gear light enabled at Low. The scarf tails and ahoge reuse the runner's [spring chain definitions](../features/runner/animation/chibi_rig_binder.gd) with lower influence in the portrait. The deployed scarf uses its authored glide pose while the ahoge remains spring-driven. On reopen and gear-mode changes, the preview resets spring history.

2026-12-03 · Verified in game through Title → Atlas → Rooftop Gym → Pause → Gear on Windows with Godot 4.7.2, Forward Mobile, Vulkan 1.4.357, RTX 4070 Ti SUPER, at 1280 × 720 and capped 60 FPS. Mouse and simulated landscape touch both showed a projected shadow angle of 42.8° back-right. A longer touch replay kept the light fixed through 456.3° of rotation. Both scarf tails and the ahoge varied during the quick turn and returned to their reference poses by the 0.7-second settle sample. Reversal, tab reopen, Low graphics, all three gear previews, and Resume passed. The desktop and simulated touch headless menu regressions passed. The menu runner emitted its ObjectDB exit warning. No physical Android device was connected. [Rotation comparison](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/gear-preview-comparison.png) · [Touch capture](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/touch-front.png) · [Touch Low capture](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/touch-low.png) · [Desktop run](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/final-gear-desktop.log) · [Touch run](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/final-gear-touch.log) · [Full-turn replay](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/gear-full-turn.log)

2026-12-03 · The headless gameplay run passed 410 checks with zero failures. The player reviewed the rendered comparison and approved the Gear shadow, scarf tails, and ahoge motion for commit and push. [Gameplay run](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/final-gameplay.log)

2026-12-03 · Before publishing, reapplied only the approved Gear changes on top of `0c84589`. Godot imported the publication worktree and passed the full desktop and simulated landscape-touch menu regressions. In the rendered Gear flow at 1280 × 720 on Windows Forward Mobile, the shadow stayed fixed through more than a full turn with both inputs. Spring settling, reversal, tab reopen, the three gear previews, Low graphics, and Resume passed. The dedicated checkpoint commit is titled **Add Gear preview shadows and spring motion** and targets `origin/main`. [Desktop Gear](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/publish-gear-desktop.log) · [Touch Gear](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/publish-gear-touch.log) · [Desktop menu](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/publish-menu-desktop.log) · [Touch menu](C:/Users/count/.codex/visualizations/2026/12/03/01a23d65-3141-7f70-b1c4-8f63cd4d2aad/publish-menu-touch.log)
