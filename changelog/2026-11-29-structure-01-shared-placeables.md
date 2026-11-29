# Scene, script, and asset migration · 1 of 4

**Owner** Codex · **Status** Implemented, verified, and user-approved

## Intent and rollout

Give contributors one entry scene per placeable feature and a clear home for its private resources. Preserve placement, behavior, save compatibility, and the player’s view. This is a resource and ownership migration. Behavior refactors, new fixtures, weather integration, and art redesign have separate plans.

Start with stations and the strawberry pickup. Follow with [runner and rooftop](2026-11-29-structure-02-runner-and-rooftop.md), [valley and water](2026-11-29-structure-03-valley-and-water.md), and [menus and audit](2026-11-29-structure-04-menus-and-audit.md). Stop each time for review. After checkpoint approval, commit its reviewed changes and publish to the current tracking branch before advancing.

## Tasks

- [x] Inspect the flat `features/stations/` and `features/items/` folders, the Scene Builder balance beam item, the rooftop generator, and tests. The rooftop controller compares the strawberry’s `scene_file_path` when it binds pickups, so the move must update that check as well as scene loads.
- [x] Establish a clean Godot 4.7.2 baseline in a disposable checkout at the current revision. Record import warnings, relevant tests, fixture behavior, and a matched view of the beam and strawberry. Capture baseline rooftop generation separately to identify pre-existing generator drift.
- [x] Give the five station scenes their own folders under `features/stations/`: `balance_beam/`, `line/`, `pole/`, `rope_swing/`, and `trampoline/`. Preserve their `.tscn` basenames. Put each station’s private script under its `scripts/` and the swing solver with the swing. Keep the common station palette at the collection level. Move `strawberry_pickup.tscn` into `features/items/strawberry/`, its model and import companion into `strawberry/art/`, and the generic pickup script into `features/items/scripts/`. Keep catalog entries central and update the balance beam proxy and level and generator callers in the same diff.
- [x] Verify a fresh import, Scene Builder collection and terrain placement tests, the gameplay suite, and the desktop and landscape-touch menu flow. Place the beam through Scene Builder, traverse the rooftop stations, and check strawberry pickup and journal counts after reload. Check both Atlas destinations. Record a fresh export smoke for moved resources and compare matching before and after views.

## Migration rules for all checkpoints

- Start from the current branch and review concurrent changes. Use an isolated verification checkout when generating scenes, importing from scratch, or exporting. Include only scoped assets and their direct dependency updates in each checkpoint.
- Move tracked resources with `.uid` and `.import` companions. Preserve scene node names, exported properties, groups, resource UID identity, and authored transforms. Review `.import` source paths and `[deps]`. Refresh import-derived paths through a clean Godot import and check the resulting UIDs and manifest references.
- Inventory `res://` and UID references, `load`/`preload`, dynamically constructed paths, shader includes, editor catalog entries, generators, test fixtures, JSON catalogs, and explicit export includes. Check old runtime paths before and after and explain any historical references left in Markdown.
- Update generators alongside moves. Use `-- --rooftop-only` when only rooftop assembly is affected. Compare scratch output against the baseline generator output and checked-in scenes. Preserve authored properties and carry forward only scoped path changes when current generator output has unrelated drift.
- Keep shared runtime assets and editable sources under `assets/` and `source_art/` respectively. The woodland models, textures, manifest, importer, and shader form one library. Keep their paths and vendored tools stable. No add-on is needed for these moves.

## Acceptance and evidence

Place the same beam from the editor catalog and collect the same strawberry in play. The reachable routes, inventory and journal behavior, and visuals match the baseline. Record the exact moves, import output, test results, render driver, resolutions, matched views, export checks, and review decision here.

2026-11-29. Drafted after the documentation checkpoint was approved and verified at `origin/main` commit `b50cb24`. No moves have been approved for implementation yet.

2026-11-29. The user approved the migration plan and authorized checkpoint 1. Stop for review after verifying the moved assets in Godot.

## Implementation and verification · 2026-11-29

- Moved 22 files including UID and import companions. The five stations now have entry scenes under their individual folders in `features/stations/`. The strawberry scene and model are under `features/items/strawberry/`, and the shared script is `features/items/scripts/pickup_item.gd`. The model bytes and moved scripts are identical to the baseline. Godot preserved the imported model UID `uid://ct4f1rvbu8rtx` and regenerated its cache paths. Updated the First Steps course scenes, rooftop scene and pickup registration, Scene Builder beam item, generator, runner preload, and test paths. Current runtime source has no references to the old resource paths. Updated the historical Atlas notes’ clickable links and retained the strawberry model record’s original paths as a description of that earlier checkpoint.
- Fresh baseline and candidate imports in disposable checkouts passed under Godot 4.7.2 on Apple Silicon macOS. Both reported the same editor script-reload warning. The scratch `--rooftop-only` runs generated equivalent scenes after normalizing the moved paths and generated IDs. The generator already diverged from the authored rooftop scene at baseline, so the playable scene received only seven resource-path changes.
- The baseline and candidate gameplay suite each passed 387 checks. The candidate passed 227 Scene Builder collection checks, 18 terrain placement checks, and 29 Dry Crossing checks. The collection test placed the beam through the catalog entry and walked Chibi across it. A focused game run verified beam placement, undo and redo, strawberry registration, collection, and the journal count after rooftop reload.
- Forward Mobile on Metal passed the normal Title → Atlas flow at 1280 × 720 desktop and 844 × 390 simulated touch. Both launched First Steps and Rooftop Gym and passed pause, resume, quit, and replay. Cold uncapped headless runs hit the First Steps test’s launch deadline before and after the move. The baseline desktop and both candidate layouts passed headlessly at `--max-fps 60`. The paced baseline and candidate logs share a journal scarf preview projection diagnostic that did not appear on Metal.
- Matched 800 × 450 Metal captures of the beam and pickup showed pixel-identical objects. Differences were confined to the sky and were at most four RGB levels per channel. Captures are retained in `captures/baseline/` and `captures/candidate/` alongside the verification logs in the disposable test directory.
- Exported a fresh 257 MiB `.pck` with the Windows Desktop preset. Using the macOS Terrain3D framework in an otherwise empty test directory, Godot opened both levels from the pack, passed the title and Atlas flow, placed the catalog beam, and collected and counted the strawberry. The export logged the existing Callable serialization warning. Native Windows and Android packages are covered by the final migration checkpoint.
- Two Luna Max agents independently audited the moved paths and resource identities and reviewed the test evidence. The focused capture and pack checks independently confirmed that reloading Rooftop Gym after collection restores the journal to zero of one.

**Review.** On 2026-11-29 the user approved checkpoint 1 and requested publication to `origin/main`. The dedicated commit is titled `Organize shared stations and strawberry pickup`.
