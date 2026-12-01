# First Steps colony demo

**Status** The streamed clearing and retry are implemented. The inventory, planting, villagers, skill feedback, and follower remain separate demo checkpoints. [Execution plan](../../changelog/2026-12-02-chibi-expansion-execution.md)

## Reaching the clearing

Launch First Steps Valley from the Atlas and turn east from the trailhead toward the colony sign above the dry slope. The existing course remains accessible from the trailhead. Entering the clearing sets a retry checkpoint; its position remains available during the visit when Chibi travels far enough for the clearing to unload. Retry brings the clearing back before moving Chibi there. [Clearing checkpoint](../../changelog/2026-12-02-first-steps-streaming-02-valley.md)

## Inventory and gameplay HUD

Pause and open Gear. The left page is a grid of owned items and quantities. The right page shows Chibi with equipment slots beside the relevant parts of the body. Keep current gear inspection available from those slots. Assign inventory items to the gameplay hotbar, where they can be selected for carrying or placement. The UI reads one inventory record, so a shortcut never creates another item.

Use the [Skills mockup](../../source_art/concept_art/Menus/skills-journal-reference.png) for XP gain and level-up feedback in gameplay. Award and unlock behavior belongs in the [player skill design](../player-skils/colony-demo.md).

## Fairy villager and animation handoff

Villagers are fairies. The demo worker uses [Pip's model](../../source_art/PipFairy.blend) and hover motion. Pip follows Chibi independently. The worker accepts one gather order and can fly between a resource patch and a supply bin. Show a readable order state while the world owns resource collection and delivery. [Colony checkpoint](../../changelog/2026-12-02-colony-demo-07-colony.md) · [Pip follower checkpoint](../../changelog/2026-12-02-colony-demo-09-pip.md)

| Behavior | Cue for future animation |
| --- | --- |
| Idle or awaiting work | Hover at the current perch. |
| Order accepted and traveling | Turn toward the destination, fly, then settle to the work position. |
| Working | Hold the work position. A future gather or construction clip can play here. |
| Carrying or delivering | Use a carry cue while traveling. Show completion only when the authoritative delivery succeeds. |
| Rejected, cancelled, or no valid route | Leave the work pose and return to idle or an available perch. |
| Chunk unload or save reopen | Restore durable job progress, then reconstruct the corresponding pose and visible carried item. |

Antigravity will author building clips. Record the actual state IDs and animation connections as the demo lands. Keep animation cues driven by accepted state so timing a clip cannot grant materials or commit work.
