# First Steps map and live player tracking

Owner: Codex. Checkpoint 3 of 3. Plan approved on 2026-12-04. Queued after review of per-level LAN.

**2026-12-05 · Deferred for a separate map review.** Use the Valley's reviewed nature and mechanics layout when resuming this work. [Valley test level](2026-12-05-first-steps-scenic-trees.md)

## Player experience

The First Steps journal shows a top-down map of the playable Valley with the same zoom and pan controls as Rooftop Gym. On either map, each player in the loaded level has a face marker at their current location. Hovering shows their character name. A friend can move while you have the journal open and their marker follows. Their marker disappears when they leave.

## Starting points and dependencies

- [First Steps Valley](../levels/first_steps/first_steps_valley.tscn), its [terrain guide](../levels/first_steps/terrain/README.md), and [chunk index](../config/first_steps_chunks.json) define the map footprint, clearing, and Creek Lookout. The [streaming reference](../docs/references/world-streaming-and-time.md) explains how the visible gameplay cells load.
- [Pause journal](../ui/menu/journal/pause_journal.gd) and [menu flow checks](../tests/test_menu_level_flow.gd) currently reference both desktop and mobile placeholder map images.
- Reuse the [Rooftop portrait and book checkpoint](2026-12-04-player-map-portraits-book.md) and bind the [level LAN](2026-12-04-level-lan.md) roster to both maps.

## Tasks and acceptance

- [ ] Generate a top-down Valley map from the playable terrain and authored placements. Record a fixed world-to-map transform and verify recognizable landmarks in the clearing and at Creek Lookout. Keep the map's footprint stable during gameplay streaming.
- [ ] Use the map and portrait controls in both layout sizes. Remove the placeholder images, their import metadata, obsolete illustrative labels, and all code and test references to them.
- [ ] Update each marker from the live roster while the journal is open. Keep the local player's controls suppressed when the multiplayer journal is open. Verify that a peer remains visible and can move across a chunk boundary, that leaving clears the correct marker, and that solo play still pauses as expected.
- [ ] In both levels, open the journal while a friend moves. Check customized faces and distinct hover names, zoom, pan, focus or touch, and waypoint interaction on Rooftop. Run the gameplay suite and menu checks and verify the map and portraits load from a fresh export.

## Evidence and review

The user approved removing the old placeholder artwork. Record desktop and landscape-touch captures, landmark alignment and chunk-boundary checks, rendered host and guest evidence, automated check results, export platform, and renderer. Request final user review before closing the target.
