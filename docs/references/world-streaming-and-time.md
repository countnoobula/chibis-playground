# World Streaming and Time

This reference describes the current First Steps streamer and colony clock, and the rules to carry forward as Chibi grows. The reusable gameplay streamer serves the Valley’s demo clearing and Creek Lookout and has a two-region verification fixture. The loaded colony world owns the shared clock, durable placements and source records, Fern's saved gather jobs and bin delivery, and private player records.

## Current project entry points

[First Steps Valley](../../levels/first_steps/first_steps_valley.tscn) is the playable woodland level. Its [Terrain3D scene](../../levels/first_steps/terrain/creek_terrain.tscn) points to the Valley’s own region data. The [terrain guide](../../levels/first_steps/terrain/README.md) records the 64 meter region size, the four current Valley regions, and the separate starter data directory. The [Valley controller](../../levels/first_steps/scripts/first_steps_valley_controller.gd) binds the runner, entrance recovery, terrain effects, and journal progress for that level.

The [First Steps colony world](../../features/colony/colony_world.gd) owns the live clock and durable colony records for the loaded Valley. It is authoritative for both solo play and the LAN host. A guest uses a read-only [replica](../../features/colony/session/colony_client_replica.gd) and applies the host's scoped snapshots and revisioned patches. [Rooftop sky preview](../../levels/rooftop_gym/scripts/rooftop_sky_preview.gd) keeps its editor time-of-day control for previewing sky and moon settings.

## Terrain and gameplay chunks

Keep gameplay chunks as the default content streaming unit over a continuous Terrain3D surface. A gameplay chunk owns its local placements, reusable feature instances, and nearby actors. Shared feature scenes remain in the feature library. The level or chunk owns the placement records and tuning. Scene Builder remains the editor catalog for shared scenes and Rooftop Gym fixtures, while player build eligibility stays in the in-game build rules.

Keep terrain residency and gameplay object residency as separate budgets. Terrain3D 1.1 stores sparse region data and loads allocated regions into memory and VRAM. Its `max_regions` setting limits the regions rendered by its shader. It is not a runtime region streaming switch. The 1.1 performance guide says region streaming is being worked on for a later release. Keep a continuous Terrain3D node for the first gameplay streaming experiment, load and unload surrounding gameplay chunk scenes, and measure terrain RAM and VRAM separately. Revisit Terrain3D region residency only after the project has verified a compatible release and workflow. See the pinned [Terrain3D 1.1 performance guide](https://terrain3d.readthedocs.io/en/1.1/docs/performance.html) and [Terrain3D region model](https://terrain3d.readthedocs.io/en/1.1/docs/introduction.html).

Align gameplay chunk coordinates with the world’s chosen terrain region grid when that keeps placement, collision, and persistence straightforward. Store the world identifier alongside the grid coordinate so separate levels can reuse the same coordinate space safely. A chunk’s root scene is its entry point. Keep private support scenes beneath the chunk folder.

## Stream scenes in bounded work

Use `ResourceLoader.load_threaded_request()` for chunk resources. Poll `load_threaded_get_status()` across frames. Call `load_threaded_get()` after the resource reports completion because retrieving it early can block. Create or remove nodes on the main thread. Queue resource preparation in the background, then add chunk nodes in bounded batches across frames. The [Godot background loading guide](https://docs.godotengine.org/en/4.7/tutorials/io/background_loading.html) documents these APIs and their blocking behavior.

Keep the first runtime prototype deliberately small. Load two adjacent gameplay chunks over two adjacent regions of one continuous Terrain3D data set. Exercise both boundary directions. Unload and reload the far chunk after saving its durable changes. Capture load progress, frame time, object counts, collision readiness, RAM, and VRAM. Use those measurements to set later budgets for neighbor radius, concurrent resource requests, active chunks, and node creation per frame.

[WorldChunkStreamer](../../features/world_streaming/world_chunk_streamer.gd) accepts a cell-to-scene-path index and a level-owned chunk root. It floors X/Z to a cell, applies separate load and unload distances, and attaches one scene per process frame. It emits `chunk_activated` after one completed physics step and pairs that signal with `chunk_retiring` before freeing the published view. Work that finishes outside interest is collected without publishing a view. Scene paths stay strings until requested, so the level resource can load independently.

The world owner supplies runner and peer positions and keeps the saved records. Pair `retain_cell()` with `release_cell()` when an operation explicitly needs a destination. That retention adds to normal position-based interest. Refresh the runner's position after a successful teleport and before releasing the retained cells. The streamer gives a transient failure one delayed retry while the cell remains wanted. Call `has_chunk_failed()` to end a readiness wait at a terminal failure, `retry_failed_cell()` to reattempt a failed cell, and `is_chunk_unavailable()` to identify a confirmed asset problem that can be presented to the player.

Run [the fixture](../../tests/test_world_chunk_streaming.gd) with `--headless --path . --script res://tests/test_world_chunk_streaming.gd` and add `-- --eager` for the control. It combines copied adjacent Valley terrain, the playable runner, and test collision and saved object records. The [checkpoint record](../../changelog/2026-12-02-first-steps-streaming-01-prototype.md) records the paired desktop route and separate terrain sweep. Keep the production footprint at four regions until there is device evidence for wider terrain.

The Valley reads its [chunk index](../../config/first_steps_chunks.json) at runtime. The clearing uses 64 m cell `(0, 0)` and Creek Lookout uses `(0, -1)`. The index sets `load_distance_m` to 64 and `unload_distance_m` to 88, measured horizontally from each cell center. The wider range brings the Lookout in before the clearing exit and retains the clearing for the high return trail. The unload distance also bounds the streamed cells included in a LAN guest's snapshots. Both gameplay cells sit over the four existing terrain regions. Keep chunk scenes directly openable in the editor and use local coordinates relative to the indexed cell origin. Include the index in platform exports so the loader can resolve each scene path. Host-owned planting, building and inventory are durable world records. [Valley integration record](../../changelog/2026-12-02-first-steps-streaming-02-valley.md) · [World saves checkpoint](../../changelog/2026-12-02-colony-demo-06-planting.md)

The Valley uses the top-left HUD for confirmed unavailable trail content. If Chibi falls out of the world, the Valley controller resets her at the resident entrance and refreshes position-based streaming interest there. The same colony session retains supplies, placements, jobs, and player records. [Current Valley recovery](../../changelog/2026-12-02-first-steps-streaming-02-valley.md#reopened-review--2026-12-03)

The pinned [Divergent AI open-world guidance at revision `db004d74c40686ca2f7a35fe067b119a9cda593e`](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-genre-open-world/SKILL.md) calls for background loading, spatially bounded activity, and persistent deltas for unloaded regions. Chibi’s initial scale and single continuous terrain surface make a two-chunk experiment the right place to measure those patterns before choosing broader budgets.

## Stable world records

Use stable identifiers for worlds, chunks, feature definitions, players, and persistent objects. A persistent object ID must survive scene reloads and should come from authored data or a generated identifier saved with that data. Do not derive it from a NodePath or a runtime instance ID.

Keep authored layout and player changes as world records. A chunk scene or resource stores its designed placements and local tuning. A saved world delta stores player or host actions such as a planting, a placed structure, a harvested object, or a changed state. Key each delta by its world, chunk, and stable object ID. Store a definition ID, owner where relevant, transform or state fields, schema version, and the authoritative world time of the change. A deletion record can suppress an authored item when the design permits player removal.

Live nodes are runtime views of those records. On chunk load, build the authored layout and apply saved deltas. Before unload, release transient node references; the loaded world already owns the durable records. Do not serialize the live node tree. Keep static world content in authored scenes or data, and save only changes that must survive a reload. Fern's current job record contains its stable IDs, phase and timing, source/bin IDs, and travel endpoints. The clearing creates the fairy view from that record and the current world tick when the chunk returns. This follows the delta persistence and stable state direction in the pinned open-world guidance while preserving the project’s scene based authorship.

## Authoritative world clock

Give the shared world one continuous authoritative time value. First Steps stores a monotonically increasing integer `world_clock_tick` in the colony snapshot. Planting records its tick; placement views derive growth age from that record and the current clock. Fern's saved job phases and movement endpoints also evaluate against that clock. Other time-based systems should use the same authority rather than a private per-chunk timer. Apply one-time outcomes once even when their timestamps are evaluated again after a reload.

Whether the world advances while closed remains a product decision; the current clock does not implement offline advancement. Unloading an individual chunk never changes the clock's rate because the loaded world keeps ticking while the view is absent.

In normal play, `ColonyWorld` advances the tick and evaluates Fern's job once per live tick. It emits the local `clock_advanced` signal before the corresponding disk save. Dirty clock state is saved after 15 ticks; a job-phase transition attempts an immediate save. Queued `gather_order_updated`, bin, and recovery-state notifications are emitted locally only after that save succeeds. Successful planting and order/cancel commands likewise write their receipts and state before exposing the committed local result. A live tick signal is useful to update growth and movement, but is not a save acknowledgment.

The local game process remains the authority in solo play. In LAN co-op, the host process owns that same `ColonyWorld`; a guest sends command intent and applies the host's scoped, versioned snapshot and ordered revisioned patches. These packets include host-owned live state such as the current tick, so a clock value may reach a guest before the next periodic disk save. Accepted durable command replies follow the host save. The local `clock_advanced` signal does not cross the LAN boundary or promise same-frame delivery to a guest. The verified boundary is local LAN co-op with an authenticated peer-to-actor binding, not internet hosting. [Multiplayer authority record](../../changelog/2026-12-02-colony-demo-11-multiplayer.md)

Keep editor time preview isolated from gameplay time. A preview accepts a chosen world time and evaluates visuals or derived values without changing the saved clock, offline timestamp, crop records, or AI state. The Rooftop sky preview is the current local example of an explicit designer-selected time.

The smooth Forked Birch view samples the host's current tick fraction from the existing clock accumulator. A LAN guest interpolates briefly toward each newly received adjacent tick, capped at that confirmed age. Reopening a save or streaming a tree back in starts directly at the available clock value. [Smooth growth prototype](../../changelog/2026-12-04-forked-birch-growth.md)

## Two-region prototype acceptance

Start from the existing Terrain3D materials and shared feature library. Build a small fixture with two adjacent data regions in one continuous Terrain3D node and two corresponding gameplay chunk entry scenes. Place one persistent object and one time-based object in each chunk. Keep this fixture separate from the saved Valley terrain until boundary and persistence behavior is understood.

The prototype is ready to guide a larger implementation when it demonstrates all of the following:

- The player crosses the shared boundary in both directions without a visible terrain seam or a gap in collision.
- Background resource loading completes without a blocking retrieval. Chunk nodes become active in measured batches on the main thread.
- The unloaded chunk releases its transient nodes. Returning to it restores the same stable object IDs, placement changes, worker job phase, and deleted-item records without duplication.
- A crop calculates the same stage for the same time and saved inputs after returning to its chunk and after restarting from a save. Time continues while its chunk is unloaded.
- An editor time preview changes its requested preview result without changing the persistent gameplay clock.
- Measurements record the renderer, resolution, device, region count, chunk count, frame time, collision behavior, RAM, and VRAM. Terrain memory results remain separate from gameplay chunk streaming results.

## Further reading

- [World authoring and editor previews](world-authoring-and-editor.md) for shared feature ownership, Scene Builder, and editor preview limits.
- [First Steps Terrain3D guide](../../levels/first_steps/terrain/README.md) for region layout, current data directories, and the two current terrain scenes.
- [Terrain3D vendor record](../../addons/terrain_3d/VENDOR.md) for the installed 1.1.0 release, its declared Godot compatibility, and license.
- [Godot background loading](https://docs.godotengine.org/en/4.7/tutorials/io/background_loading.html) for threaded resource requests and status polling.
- [Terrain3D 1.1 performance](https://terrain3d.readthedocs.io/en/1.1/docs/performance.html) for region memory, VRAM use, and the state of region streaming in that release.
