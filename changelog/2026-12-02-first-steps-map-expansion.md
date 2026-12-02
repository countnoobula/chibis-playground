# Optional final checkpoint · Expand First Steps Valley

**Owner** Codex · **Status** Deferred · the core demo fits the current terrain and the physical Android budget is open

Add one walkable extension to First Steps using the measured terrain and chunk budgets. The new route should read as part of the Valley and lead back to the existing demo clearing and Atlas entry.

## Strawberry Hollow concept reference

The user supplied the illustrated Strawberry Hollow map on 2026-12-02 as visual inspiration for the expansion. The original is attached in the Codex chat as `WhatsApp Image 2026-12-02 at 03.47.29.jpeg`. The same filename is in Downloads on this workstation. The current [First Steps top-down study](<../source_art/concept_art/Maps/FirstSteps Top Down.png>) remains the starting point for tracing the playable terrain and authored course.

| Reference cue | How to use it in First Steps |
| --- | --- |
| Tree of Life in the middle of the basin | Frame a distinctive landmark tree from the clearing, the crossing, and the higher return path. Use its silhouette as the first navigation cue. |
| Creek, ponds, bridges, and waterfalls | Let the existing creek organize the route. Give the first crossing a clear view of the destination, then use elevation and a short cliff or forest trail to bring the player back toward the clearing. |
| Sweet Pea Commons and Hearthcraft | Keep a broad, readable commons next to the current clearing, with a short spur toward workshops and storage. Leave room for Chibi and the fairy villager to move beside player-built objects. |
| Four Seasons Grove | Put woodland species and palette variation along a trail edge or on a small terrace. Use the shared procedural roster and measure the grove from the main route. |
| Lotus Pavilion, Bumbleburrow, and Moonweavers Glade | Use the low waterside pavilion, warm cliff village, and cool high glade as distinct silhouettes for later areas. Their elevation and lighting suggest clear destinations on the horizon. |

For the first measured expansion, test a loop from the existing clearing to a creek crossing and landmark overlook, then back along a higher trail. Give the walkable path, connector, water, and landmark separate silhouettes. Keep the illustrated area labels as concept cues while the current playable route uses its authored names.

## Checkpoint tasks

- [x] Start after the core demo handoff is current. Use the [terrain measurements](2026-12-02-first-steps-streaming-01-prototype.md) and the verified [existing clearing](2026-12-02-first-steps-streaming-02-valley.md). If there is insufficient quota or device evidence for a larger terrain footprint, record the exact next terrain task for Antigravity and defer this checkpoint.
- [ ] Choose an adjacent extension within the verified footprint budget. Keep the authored ground, creek, routes and existing chunk and object IDs stable. Add the connected terrain and an addressed gameplay chunk using [the local terrain workflow](../levels/first_steps/terrain/README.md) and shared placement definitions.
- [ ] Check route continuity and collision both ways, normal Atlas entry, checkpoint retry and the existing colony save. Compare frame pacing and terrain and gameplay residency on the same routes and settings. Record evidence and publish a dedicated checkpoint under the [execution plan](2026-12-02-chibi-expansion-execution.md).

**Acceptance.** Chibi can enter, explore and return from the extension, with the original trail and saved colony state intact. The checkpoint record includes the new footprint and its measured cost.


## Antigravity starting point

Use the [paired desktop terrain measurements](2026-12-02-first-steps-streaming-01-prototype.md) and the [12-tree grove baseline](2026-12-02-procedural-trees-grove.md). Repeat the 2-, 4-, and 6-region fixture on the Fold5 or another supported Android device with the intended renderer and a matching export template. Record stable frame times, terrain residency, and the active chunk count on the same route. If the measurements leave room, trace the clearing → creek crossing → landmark overlook → higher return loop as one adjacent authored gameplay chunk. Compare its camera sightlines against the Strawberry Hollow concept and repeat the crossing and save-reopen checks before adding a second district.
