# First Steps colony demo

**Status** The streamed clearing, gathering, Gear inventory, hotbar, carrying, and saved planting are playable. Villagers, skill feedback, and the follower have their own checkpoints. [Execution plan](../../changelog/2026-12-02-chibi-expansion-execution.md)

## Reaching the clearing

Launch First Steps Valley from the Atlas and turn east from the trailhead toward the colony sign above the dry slope. The existing course remains accessible from the trailhead. Entering the clearing sets a retry checkpoint; its position remains available during the visit when Chibi travels far enough for the clearing to unload. Retry brings the clearing back before moving Chibi there. [Clearing checkpoint](../../changelog/2026-12-02-first-steps-streaming-02-valley.md)

## Inventory and gameplay HUD

Gather the river pebbles just past the clearing checkpoint. A successful gather lifts the item overhead briefly and adds it to Chibi's inventory. Strawberries are ordinary items. The journal shows the area name, and finishing the course still uses its original route.

Pause and open Gear. The left page shows owned items and quantities. The right page shows Chibi with her equipment at the corresponding body positions. Choose an item and assign it to one of the three shortcuts. The gameplay hotbar shares the same inventory quantities. Select with 1–3 on keyboard, hold Alt and click a slot, cycle with the controller directional pad, or tap a slot on touch. Chibi carries the selected item overhead on compatible ground and puts it away while climbing, swimming, or gliding. Shift+number remains available for developer section starts.

The clearing's pebbles, remaining source quantity, inventory, and assigned shortcuts return when you reopen the saved Valley.

Use the [Skills mockup](../../source_art/concept_art/Menus/skills-journal-reference.png) for XP gain and level-up feedback in gameplay. Award and unlock behavior belongs in the [player skill design](../player-skils/colony-demo.md).

## Planting and growth

A new Valley save starts with three Forked Birch seeds. Assign Birch Seed to a Gear shortcut and select it in the clearing. Aim at a spot ahead of Chibi. A green tree and footprint mark a valid spot. The preview explains blocked paths, water, steep ground, nearby objects, range, or missing seeds.

Press F on keyboard or Y on controller to plant. Touch players can tap **Plant**, and mouse players can hold Alt to click it. Cancel with Q, the right shoulder button, or **Cancel**. Resume the preview with the same seed. One accepted planting spends one seed and places one sapling.

The world clock runs while the Valley is active. It stops in pause and when the world is closed. The birch becomes young after 45 active seconds and mature after 120. A tree that grows while its chunk is unloaded reappears at the corresponding age. The Valley restores the same tree and inventory when you return through the Atlas. [Planting checkpoint](../../changelog/2026-12-02-colony-demo-06-planting.md)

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
