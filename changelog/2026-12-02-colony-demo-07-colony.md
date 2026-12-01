# Colony demo · 7. Build and give a villager an order

**Owner** Codex · **Status** Queued after the placement transaction · **Checkpoint** 7 of 11

Chibi collects wood, places a small supply bin, and asks one fairy villager to bring a batch from a nearby resource patch to the bin.

- [ ] Reuse the planting preview, occupancy checks and commit path for one simple buildable supply bin. Keep material costs in data. Expose it as a placeable hotbar option and use the clearing to teach the cost and placement interaction. Record the bin and debit together and make delivered supplies visible from the bin interaction. [Colony building](../docs/references/colony-building.md)
- [ ] Export [Pip's existing rig and hover action](../source_art/PipFairy.blend) as a shared fairy visual with the [verified pilot's scale and orientation](2026-11-29-stylized-art-and-blender-skills.md). The demo villager uses that model and a distinct name. Give the fairy one typed gather order with a resource patch, bin destination, and clear pending, working, delivered, or rejected status. Fly along a short authored route. The job owns work progress while movement owns position. Route accepted orders through the world and keep Pip's follower role separate. [Actor state ownership](../docs/references/actor-state-machines.md)
- [ ] Keep the order and its delivered result in stable world records. Verify rejection if the bin or patch cannot be used, cancellation, duplicate requests, one delivery, and recovery across chunk unload and restart. Attribute the villager's delivery to the job and bin. The first demo's player XP rules cover Chibi's own actions. [Stable world records](../docs/references/world-streaming-and-time.md#stable-world-records)
- [ ] Use the existing hover animation for the demo. Record the actual behavior transitions, animation hook points, resource paths, and interruptions in the [fairy behavior handoff](../docs/gameplay/first-steps-colony-demo.md#fairy-villager-and-animation-handoff). Antigravity will author the building clips.

**Acceptance.** Normal Atlas entry leads to a visible wood source. Chibi can build the bin and watch a single assigned job complete. The inventory and delivery are correct after replaying the area or reopening the save. Collect a desktop and touch flow and a trace showing the order, commit and reload.
