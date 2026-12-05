# First Steps colony demo

**Status** Retired on 2026-12-05. This page records the old prototype. [Current Valley gameplay](first-steps-valley.md) [Execution plan](../../changelog/2026-12-02-chibi-expansion-execution.md)

## Playing solo or on local Wi-Fi

Choose **Play** on the First Steps postcard to open your Valley. The local game server starts automatically in **Private**, so you can play alone or offline. To share this Valley with one friend, pause, open **Valley access**, and select **Public**. Share the address shown there. Your friend chooses **Join by IP** on their own First Steps postcard and enters that address while on the same local network. Change back to **Private** to close the guest slot and end an active visit.

The host’s save owns the Valley and its colony. A guest can gather, plant, build, and help with Fern and the Lookout traveller. Both players see the same placements and remaining supplies. Each player earns their own Colony Craft XP and unlocks. If the connection drops or the host closes the Valley, the guest can wait on the reconnect screen or choose **Back to Atlas**. If the host reopens the Valley, they can switch it to **Public** to let the waiting guest back in. Rejoining the same Valley restores the guest’s items, shortcuts, XP and unlocks. The host can keep playing when a guest leaves. [One-friend LAN checkpoint](../../changelog/2026-12-04-first-steps-lan-modes-reconnect.md)

## Reaching the clearing

Launch First Steps Valley from the Atlas. At the root arch, look for the worn path that bends right past the rowan and up toward the clearing. The original course starts through the arch, and you can follow either route or wander between them. Pip hovers quietly near Fern’s perch. A mixed grove of eight tree species grows on the dry bench east of the clearing. The grove belongs to the clearing chunk and returns with it. [Clearing route](../../changelog/2026-12-02-first-steps-streaming-02-valley.md#reopened-review--2026-12-03)

## Creek Lookout

From the west entrance of the clearing, follow the Creek Lookout signs north along the lower bank. Walk across the timber footbridge to the oak. Cross back and take the signed higher bank trail south to the colony. [Lookout route and verification](../../changelog/2026-12-02-first-steps-map-expansion.md)

The Valley loads nearby scenery as you explore. If a trail asset is unavailable, a brief **Trail unavailable** alert appears in the top left and you can keep exploring nearby. If Chibi falls out of the world, she recovers by the root arch at the Valley entrance with her items and colony progress intact. [Valley recovery](../../changelog/2026-12-02-first-steps-streaming-02-valley.md#reopened-review--2026-12-03)

A tired fairy traveller is already waiting near the oak when you arrive. Approach and choose **Check in** with **E**, the controller’s west face button, or the touch prompt. Open **Journal** to see who you met and what to do next. The entry follows the project from gathering Branch Wood and building a Supply Bin to Fern’s delivery, any missing materials or XP, and the return to the oak. The discovery belongs to the Valley save and is restored after fall recovery, leaving the Lookout, or reopening the Valley. [Traveller discovery](../../changelog/2026-12-02-tired-traveller-03-lookout-discovery.md)

Ask Fern to deliver wood to a Supply Bin, then collect one Branch Wood beside the bin. After unlocking the Trail Bench at 20 Colony Craft XP, bring one Branch Wood and two River Pebbles to the oak’s bench site and choose **Build Bench**. Look near the higher return sign for two additional pebbles if you already spent the clearing supply. When the bench is built, the traveller celebrates and flies over to settle on it while you keep control of Chibi. On later visits, the traveller is already resting. Fern can make one reserve delivery when the patch and all bins are out of wood and the project is otherwise ready. [Bench and recovery](../../changelog/2026-12-02-tired-traveller-04-bench-and-recovery.md)

## Inventory and gameplay HUD

Gather the river pebbles near the Colony Clearing sign. In reach, press **E**, the controller's west face button, or tap the item prompt. A successful gather shows the quantity added to Chibi's inventory as she lifts the item to chest height. Strawberries are ordinary items. The journal shows the area name, and finishing the course still uses its original route.

Pause and open Gear. The left page shows up to 24 stacks of owned items in six columns. The right page shows Chibi wearing or holding the equipment you inspect. Choose an item and assign it to one of the six shortcuts. Use **Clear shortcut** to remove an assignment. Spending the last item frees its shortcuts. The gameplay hotbar shares the same inventory quantities. Select with the top-row keys 1–6, hold Alt and click a slot, cycle with D-pad left and right, or tap a slot on touch. On compatible ground, the selected item bobs just above Chibi's upturned palms at chest height. She puts it away while climbing, swimming, or gliding. Shift+number remains available for developer section starts.

While playing, press **M** to open Map, **J** to open Journal, **I** to open Gear on the inventory grid, or **K** to open Skills. Press **Esc** or choose **Resume** to return to the Valley.

The clearing’s remaining supplies, Chibi’s inventory, and assigned shortcuts are restored when you reopen the saved Valley. Saves with three shortcuts keep their assignments and selection, with slots 4–6 empty. Progress and pickup feedback appear after the world accepts each action.

Gathering, planting, and building show earned Colony Craft XP on a card in the top left. At 20 XP Chibi reaches level 2 and unlocks the Trail Bench. Press **K** or tap **Open Skills** on the notice to see your progress and the bench recipe in the pause journal. Before the unlock, selecting River Pebble simply carries it. After the unlock, select River Pebble to preview the bench. A bench uses two River Pebbles and one Branch Wood. The [player skill design](../player-skils/colony-demo.md) gives each action’s award.

## Planting and growth

A new Valley player starts with three Forked Birch seeds. Each player also receives one seed each for Hollow Oak, Woodland Fir, Berry Rowan, Broad Elder, Leaning Creek Tree, Tiered Hazel, and Weeping Willow. The seven new seeds are a one-time grant for new and existing players. If the inventory is full, the rest arrive as space becomes available when planting or returning to the Valley.

Assign a seed to a Gear shortcut and select it in the clearing. There is room to plant one of every species together while leaving the trail open. Aim at the ground ahead of Chibi. A green sapling and footprint mark a valid spot. The preview explains blocked paths, water, steep ground, nearby objects, range, or missing seeds.

Press F on keyboard or Y on controller to plant. Touch players can tap **Plant**, and mouse players can hold Alt to click it. Cancel with Q, the right shoulder button, or **Cancel**. Resume the preview with the same seed. Each accepted planting spends one seed, places one sapling, and earns the planter 6 [Colony Craft XP](../player-skils/colony-demo.md).

Each planted tree grows in place. Its trunk and branches extend and new leaves unfurl. It reaches its young shape after 45 active Valley seconds and its mature shape after 120. A tree that reaches maturity while its chunk is loaded sheds one shower of gold glints that drift from its canopy to the ground. Existing woodland trees start mature, and a planted tree that has already matured opens quietly.

The world clock stops in pause and when the Valley is closed. A tree that grows while its chunk is unloaded reappears at the corresponding age. The Valley restores the same tree and inventory when you return through the Atlas. [Planting checkpoint](../../changelog/2026-12-02-colony-demo-06-planting.md) · [Eight plantable trees](../../changelog/2026-12-04-valley-tree-planting.md)

## Fairy villager and animation handoff

Fairy villagers share [Pip’s rig and hover](../../features/fairies/fairy_visual.tscn). Look for **Fern · Gatherer** at the clearing perch. Gather six Branch Wood from the bundle near the trail sign. The first accepted pickup from that bundle shows a Gear hint. Assign the wood to any of the six shortcuts, select it, and aim at a spot in the clearing. A Supply Bin costs three Branch Wood. The placement card shows the recipe and explains why a spot or the available materials may prevent building.

Approach Fern and choose **Gather wood** with H on keyboard, left shoulder on controller, or the touch order button. Fern flies to her patch, gathers a batch, and carries three wood to the bin. A resent request returns the original accepted order. The player who gave the order can choose **Cancel order** with the same input until Fern starts carrying the wood to the bin. Wait for her to return before giving the next order.

The bin counts the delivered wood and Chibi’s pack keeps its current contents. After meeting the Lookout traveller, approach a stocked bin and choose **Withdraw 1 wood** with E, the controller’s west face button, or the touch withdrawal button. If the order and withdrawal are both in reach, each action has its own prompt. In LAN play, the host confirms orders and cancellations and saves the shared bin stock. The loaded world saves the job independently of Fern’s visible scene. [Colony checkpoint](../../changelog/2026-12-02-colony-demo-07-colony.md#reopened-review--2026-12-03)

| Saved phase | Current presentation and Antigravity cue |
| --- | --- |
| `pending` | Fern hovers at the perch. The view sends `accepted` to the shared fairy visual. |
| `outbound` | Fern flies between the saved perch and patch positions. The view sends `traveling`. |
| `working` | Fern holds position above her patch for three world ticks. The view sends `working`, where a gather or construction clip can be mapped. |
| `delivering` | The wood prop is visible while Fern follows the saved patch-to-bin path. The view sends `carrying`. |
| `delivered` | The accepted delivery plays the existing celebration and moves the wood prop into the bin as its count updates. Fern returns to her perch. Reconstructing a saved terminal order settles her at the perch. |
| `cancelled` | Fern follows the recorded return-to-perch segment and returns to hover. Retrying waits until this segment ends. |

Antigravity can add building clips by mapping a new accepted behavior cue in [FairyVisual](../../features/fairies/fairy_visual.gd). The [Fern view](../../features/fairies/fairy_gather_worker_view.gd) reads the saved job phase and controls the label, prop, and movement. [ColonyWorld](../../features/colony/colony_world.gd) commits gathering and delivery. Pip’s hover uses the same fairy visual at a fixed perch authored in the [clearing scene](../../levels/first_steps/chunks/colony_clearing.tscn). [Pip checkpoint](../../changelog/2026-12-02-colony-demo-09-pip.md)
