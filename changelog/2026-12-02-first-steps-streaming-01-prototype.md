# First Steps streaming · 1. Prototype and terrain budget

## Player intent and review

Chibi can travel across a larger valley and back without seeing a loading screen at ordinary chunk boundaries, encountering missing collision, or losing changes made along the way.

**Owner** Codex · **Status** Implemented and verified · **Checkpoint** 2 of 11

## Starting point

- The playable Valley uses one Terrain3D scene with four 64 m regions, one terrain vertex per meter, and a continuous creek and waterfall. The Valley controller switches terrain collision to `FULL_GAME` and configures checkpoints and caustic receivers at startup. Interactive Meadow queues vegetation for every loaded terrain region and can rescan scene descendants for blockers. These paths give the prototype specific costs and integration assumptions to check. [Playable scene](../levels/first_steps/first_steps_valley.tscn) · [Terrain guide](../levels/first_steps/terrain/README.md) · [Valley controller](../levels/first_steps/scripts/first_steps_valley_controller.gd) · [Interactive Meadow](../levels/first_steps/terrain/interactive_meadow.gd)
- The installed Terrain3D 1.1.0 extension is MIT-licensed, declares compatibility with Godot 4.5–4.8+, and is already exercised on Chibi's Godot 4.7.2 Forward Mobile path. Allocated region maps occupy RAM and VRAM. The current material's `max_regions = 64` caps rendered regions and affects shader uniform use. Terrain3D 1.1 leaves region streaming to a later release. Reuse the installed extension and Godot's loader for this prototype. [Vendor record](../addons/terrain_3d/VENDOR.md) · [Valley material](../levels/first_steps/terrain/materials/creek_terrain_material.tres) · [Terrain3D 1.1 performance](https://terrain3d.readthedocs.io/en/1.1/docs/performance.html)
- The last recorded Fold5 Valley spawn sample averaged 13.49 presented FPS at 2176 × 1812 under its recorded settings. Use it as historical context and capture a fresh matched baseline. The recorded throughput and any chunk-boundary stalls are separate measurements. [Fold5 Valley run](2026-12-01-fold5-fixes-02-rooftop.md#fold5-level-and-movement-checks--2026-12-01) · [Desktop and mobile verification](../docs/references/desktop-mobile-verification.md)

## Prototype tasks

- [x] Build an isolated fixture with two adjacent 64 m regions in a copy of the terrain dataset, the playable runner, and two small gameplay chunk scenes. Try one gameplay cell per terrain region initially. Keep world and chunk IDs in a checked-in index and resolve world positions to X/Z cells with floor division, including negative coordinates and exact boundaries. Give each chunk its own scene entry. Keep the fixtures separate from the production Valley terrain and Atlas. [World streaming guidance](../docs/references/world-streaming-and-time.md)
- [x] Have the loaded world session own the chunk index, requested and active sets, and records. Request nearby scenes with `ResourceLoader.load_threaded_request()` and retrieve only after loaded status. Instantiate and attach on the main thread. Measure each instantiate, scene entry, and registration separately. Split oversized content into independently attachable batches if a single scene exceeds the measured budget. Activate collision and verify it in physics before treating a route as ready. Use separate load and unload distances so a player lingering near a boundary does not repeatedly reload it. Tune prefetch lead from the fastest approach in either direction, observed cold time to collision readiness, and a margin. [Godot background loading](https://docs.godotengine.org/en/4.7/tutorials/io/background_loading.html) · [Godot thread-safe APIs](https://docs.godotengine.org/en/4.7/tutorials/performance/thread_safe_apis.html)
- [x] Define scope and lifetime using the proposed Signal Up, Call Down convention. The session requests activation explicitly and receives readiness or failure from the streamer. It keeps the current or still-needed chunk active until the move is safe. Retire requests that become irrelevant after a turn or exit and discard stale completions. Prove that a test-only object edit or tombstone survives unload and reopening a fixture save, using stable IDs and a simple test clock to derive time-based state. Keep the live nodes and cached resources separate from those records. [Chibi architecture proposal](2026-12-02-godot-master-chibi-architecture.md#proposed-architecture) · [Stable world records](../docs/references/world-streaming-and-time.md#stable-world-records)
- [x] Measure an eager-load control and a streamed run with identical fixture content, route, graphics, and resolution. Repeat crossings, stop and reverse near the boundary, and simulate a failed or slow request. Separately compare the current four-region footprint to scratch datasets of eight, sixteen, and thirty-two regions, as resources allow. Keep gameplay payload and render settings fixed for this sweep. Compare peak and steady process RAM, terrain texture or GPU memory where counters are available, startup, physics cost, and frame pacing. Include the current runtime collision mode so its cost is visible. Mark unmeasured device counters explicitly.
- [x] Record a recommended terrain footprint and gameplay residency budget before shaping a large expansion. If the measured terrain footprint covers the intended scale with headroom, keep one continuous terrain for that footprint. If it does not, compare authored subareas with intentional transitions against a Terrain3D upgrade or streaming approach that can be verified on the project renderer and target GPUs. A third-party change requires checking maintenance, licensing, exporter and renderer compatibility, and the existing mobile shader workaround. Choose the conservative footprint for the first trail, record the evidence and larger-world options, and advance under the [execution plan](2026-12-02-chibi-expansion-execution.md).

## Acceptance and evidence

Cross in both directions at walking and fast traversal speeds with continuous terrain and ready collision. Repeat the route after a cold launch, hover at the boundary, leave and reenter, then reopen the fixture save. The transient node counts return to their expected range, the edit and stable IDs survive, and the failed-load case leaves the current safe route usable. Collect paired route captures and logs with renderer, driver, resolution, thermals, chunk counts, request-to-collision time, worst activation and frame intervals, and P95/P99 frame times. Prefer the normal production Atlas route for its unchanged baseline and an exported device build for resource ceilings.

**Planning record · 2026-12-02.** Inspected the Valley scene, four region files, checkpoint binding, meadow lifecycle, and installed extension. Runtime measurements and upfront approval are pending. Continue to the [Valley integration](2026-12-02-first-steps-streaming-02-valley.md) after the verified prototype commit and push. Keep any unmeasured Android ceiling open.

## Implementation · 2026-12-02

Started on `main` after confirming checkpoint 1 at `641963a` on `origin/main`. GPT-6 Luna High agents own the reusable loader, isolated two-region fixture and persistence checks, and disposable Terrain3D sweep. The lead integrates and verifies. The existing four-region Valley remains the production terrain for the demo. The prototype cell size is 64 m and the two fixture cell IDs must exercise a negative coordinate boundary.

### Pause · 2026-12-02

Paused at the user's request. The three agents, gameplay-suite run and terrain sweep were stopped. The last verified checkpoint on `origin/main` is `641963a`. Checkpoint 2 has uncommitted work in `features/world_streaming/world_chunk_streamer.gd`, `tests/fixtures/chunk_streaming/`, and `tests/test_world_chunk_streaming.gd`. The gameplay log at `/tmp/chibi-c2-gameplay-baseline.log` contains passing checks through the creek dive and surface sequence before interruption. The suite did not finish. The interrupted terrain sweep has scratch files under `/tmp/chibi-terrain-bench.KzMCxp`.

Resume only when the user explicitly asks. Check the working tree, reconnect the loader and fixture agent work, rerun the suite to its summary, then verify the streamed and eager fixture and finish the terrain sweep before publishing checkpoint 2.

### Resumed · 2026-12-02

The user asked to continue the approved sequence and confirmed the Luna delegation, verification, Antigravity updates, and commit-and-push protocol. The same three Luna High agents resumed ownership of the loader, fixture, and benchmark. Checkpoint 1 at `641963a` remains the last published checkpoint.

### Terrain capacity evidence

The disposable sweep kept the original four Valley regions, then added deep copies of an authored region to reach each target count. It used a fixed scene and camera, Terrain3D FullGame collision, Godot 4.7.2 Forward Mobile/Metal 4.0 on Apple M1, and 1280 × 720 with 60 Hz vsync. Each process allowed five seconds to settle and sampled 300 frames. Godot's reported frame interval stayed at the 16.67 ms display cap in all four fixed views.

| Resident regions | Peak process RSS | Godot video-memory proxy | Process wall time |
| ---: | ---: | ---: | ---: |
| 4 | 220,971,008 B | 66,125,824 B | 10.82 s |
| 8 | 221,986,816 B | 66,387,968 B | 11.02 s |
| 16 | 222,396,416 B | 66,912,256 B | 10.91 s |
| 32 | 244,449,280 B | 67,960,832 B | 11.31 s |

FullGame collision rays hit both original and copied terrain. The Metal texture-memory counter returned invalid values, and the physics-object counter stayed at zero despite collision hits. The process wall times include warmup and the sampling window. The display cap leaves uncapped rendering headroom unmeasured. Android remains unmeasured. Retain the current four-region production footprint for the demo and reserve wider terrain authoring for the optional stage. Reproduce the desktop sweep from the local scratch scene in `/tmp/chibi-terrain-bench.KzMCxp` using `/usr/bin/time -l /Applications/Godot.app/Contents/MacOS/Godot --path /tmp/chibi-terrain-bench.KzMCxp --resolution 1280x720 -- 32`, substituting each region count. Scratch logs use `/tmp/chibi-terrain-bench-{ray,copy8,copy16,copy32}.log`.

The lead also exercised two cells sharing one PackedScene path, removed their loader before attachment, and saw both pending requests drain without adding a live node. The Godot 4.7.2 headless probe returned `STREAM_DRAIN_PASS`. The loader balances each successful threaded request with collection, including completed failures and the path-sharing exit case. [Godot resource loading](https://docs.godotengine.org/en/4.7/classes/class_resourceloader.html) · [Engine token handling](https://github.com/godotengine/godot/blob/4.7-stable/core/io/resource_loader.cpp)

### Fixture verification · 2026-12-02

- The [loader](../features/world_streaming/world_chunk_streamer.gd) attaches one scene per process frame, waits through a physics step before publication, and retires its live nodes when their cell leaves interest. The [fixture index](../tests/fixtures/chunk_streaming/index.json) points to gameplay cells `(-1, 0)` and `(0, 0)` over two copied Valley regions. Each control uses the same scenes, continuous Terrain3D, and playable runner. The fixture uses dedicated collision boxes so it can detect chunk collision independently of the resident terrain.
- Run `godot --headless --path . --script res://tests/test_world_chunk_streaming.gd` for the streaming fixture and add `-- --eager` for the control. The headless runs passed 13 and 10 assertions. They drove Chibi across X = 0 in both directions using normal movement input, exercised two ready chunks across the reversal, retired them on exit, reapplied a saved placement and tombstone on reentry, and derived the placed object's age from saved ticks. The invalid-root neighbor left the previously safe chunk available.
- Rendered controls used Apple M1, Godot 4.7.2 Forward Mobile/Metal 4.0 and 1280 × 720. Repeat by dropping `--headless` and adding a `--capture=/tmp/chibi-c2-streamed.png` or `--capture=/tmp/chibi-c2-eager.png` user argument. Both screenshots are the eastward boundary view. They showed matching continuous terrain and runner framing. The streamed capture passed 14 checks. The eager capture passed 11.

| Rendered mode | First ready | Main-thread attachment | Peak live chunks | Route P95 / P99 / max |
| --- | ---: | ---: | ---: | --- |
| Streamed | 76.23 ms | 0.03 ms | 2 | 17.42 / 17.63 / 18.57 ms |
| Eager | 3 ms | 1 ms with synchronous load | 2 | 17.62 / 17.98 / 35.79 ms |

The fixture compares two small scenes and does not predict production loading gains. The eager ready time was measured after physics-frame signals that can run within one process frame. The streamed time includes polling, frame scheduling and a completed physics step. The route frame intervals use wall-clock sampling outside the screenshot readback. Set production load distances from the real approach and collision readiness under checkpoint 3.

The full headless game suite passed 397 assertions with zero failures. The scratch gameplay log is `/tmp/chibi-c2-resumed-gameplay.log`. [World streaming guidance](../docs/references/world-streaming-and-time.md)

The normal Title → Atlas → First Steps and Rooftop flows passed in desktop and simulated-touch menu tests. The existing scarf preview camera diagnostic and teardown warnings remain in the headless logs. Normal Valley terrain and Atlas configuration stay in their original production paths for this checkpoint.

Checkpoint commit title is `Verify the two-chunk First Steps streaming prototype`. Continue at the [streamed demo clearing](2026-12-02-first-steps-streaming-02-valley.md). Bind the loader to the Valley session, add its addressed cell within the existing terrain, and gate retry and registrations on chunk readiness. Android device measurements remain open.
