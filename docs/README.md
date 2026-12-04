# Chibi game direction

`docs/` is the source of truth for approved game direction. A page marked **Proposed** records design for review. Mark decisions approved when the user confirms them and record outstanding choices where the next contributor will find them.

| Location | Owns |
| --- | --- |
| `gameplay/` | What the player does, minigame controls and feedback, world effects, and villager behavior. |
| `player-skils/` | What earns XP, how levels are reached, what unlocks, and who receives credit. |
| [References](references/) | Current system behavior, architecture, and technical verification guidance. |

The [world and scene architecture](references/world-architecture.md) records Chibi's current ownership and command boundaries, including the First Steps colony authority, and marks design defaults for systems that are not implemented yet.

Change the owning page when a mechanic changes. Cross-link related rules and update any affected pages in the same change. If approved direction and observed behavior diverge, record the discrepancy and its resolution in the active changelog record.

[Running and sprinting](gameplay/running.md) describes how Flow builds speed and how to sprint with Shift.

[Gameplay camera](gameplay/camera.md) describes mouse-wheel zoom during play.

The proposed [First Steps colony demo skills](player-skils/colony-demo.md) records the user's XP and unlock choices for the demo.

The proposed [First Steps colony demo gameplay](gameplay/first-steps-colony-demo.md) records the inventory layout, HUD feedback, and fairy behavior and animation handoff.

[Expressions](gameplay/expressions.md) describes how to open the shared picker and use manual expressions during play.

[Rooftop Gym balance rope](gameplay/rooftop-balance-rope.md) describes crossing the rope and rounding a corner post.

[Rooftop Gym rope swing](gameplay/rooftop-rope-swing.md) covers catching the moving handle and jumping to the far pad.

[Rooftop Gym map and waypoints](gameplay/rooftop-gym-map.md) covers inspecting the roof and travelling to a practice area.

[Roaming Atlas](gameplay/roaming-atlas.md) describes zooming, panning, and choosing a destination.
