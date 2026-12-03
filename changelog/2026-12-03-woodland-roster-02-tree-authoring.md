# First Steps woodland replacement · 2. Scene Builder authoring

**Owner** Codex · **Status** Implemented, verified and user-approved · **Checkpoint** 2 of 3

A designer can pick any of the eight woodland species in Scene Builder, place it at the intended ground position, and preview a chosen seed, age, season and wind in the Inspector. A placed tree uses the exact native mesh the designer accepted when the scene reopens or Chibi enters the level.

## Starting points

- The user approved the [five-model review](2026-12-03-woodland-roster-01-five-models.md). `ff9b43e5e7343b743ca7761b7d14f4b280cd0a13` was confirmed on `origin/main` before authoring work started.
- Reuse the [base tree scene](../features/trees/procedural/procedural_tree.tscn), [seeded baker](../tools/trees/bake_trees.gd), and [Scene Builder palette](../Data/scene_builder/README.md). The built-in Godot editor APIs already provide Inspector extensions, placement and undo history. The authoring panel can be removed with the editor add-on. Native meshes and shared runtime behavior have their own resource paths.
- The full roster replacement is approved. This checkpoint covers designer controls and placement entries. The 18 gameplay swaps and retirement of the old runtime assets belong to checkpoint 3. Existing planted birches still derive their stage from saved world time.

## Work and acceptance

- [x] Add a **Procedural Trees** collection with eight default seed-11 mature entries using the shared play-ready scene. Verify the isolated default mesh, species metadata and grounded collidable trunk for each item. Reuse the existing Scene Builder placement action and preserve scene ownership, transform, undo, redo and reopen.
- [x] Add a tree authoring section to the Godot Inspector. Read species and seed from the saved bake, choose species, integer seed and age, then explicitly bake and apply. Keep season and wind preview settings available on the existing tree scene. Reuse canonical bakes when they match. Validate generated native resources and save an independent bake for a new choice. Verify existing resources survive a failed request, undo and redo restore the appropriate meshes, and a scene reopened in a fresh process uses its saved bake.
- [x] Verify the editor plug-in loads, both exported packs contain all eight trees, and a custom referenced tree works using its generated native resource. Check that the editor generator and plug-in are outside both runtime packs. Verify the planting path and Scene Builder catalog. Record the designer workflow and platform limits.
- [x] Record the user's approval and close Scene Builder authoring in a dedicated commit.

## Dated record

**2026-12-03 · Start.** The user approved the five additional models and asked to continue. GPT-6 Luna Max agents own the Inspector add-on, Scene Builder entries, and focused export and authoring tests. The lead owns integration, verification and review.

**2026-12-03 · Integration.** The [Procedural Trees catalog](../Data/scene_builder/README.md#procedural-tree-authoring) exposes eight [inherited species scenes](../features/trees/procedural/species/) with seed-11 mature defaults. The [Inspector add-on](../addons/chibi_tree_authoring/plugin.cfg) previews a native bake without editing the placement. **Apply Mesh** assigns the exact resource to the selected tree and records an undoable return to **Use Baked Mesh**. Season and wind use the placed tree's existing preview fields. A repeated request can reuse its existing bake. A new request bakes to a temporary resource, validates the mesh and publishes it under the requested species, seed and stage. The editor refuses a conflicting existing resource. The authored First Steps tree placements, published bakes and planting save format carry forward to checkpoint 3.

**2026-12-03 · Verification.** In Godot 4.7.2 on Apple M1, the integrated project imported from a fresh cache. The [catalog fixture](../tests/test_scene_builder_collection.gd) passed 348 checks and the [authoring fixture](../tests/test_procedural_tree_authoring.gd) passed 20. Two independent custom bakes matched their full wood and foliage arrays. The CLI produced 24 valid seed-37 variants across all eight species and three stages. Scratch checks verified the signed seed endpoints, rejected overflow and preserved a conflicting bake byte-for-byte. The gameplay suite passed 396 checks, the tree pipeline passed 83, and First Steps planting through Title and Atlas passed 22 keyboard and 25 simulated-touch checks, including save and reopen.

**Rendered editor and pack evidence.** A 16-check Metal Forward Mobile editor run used the Scene Builder placement action for Forked Birch, confirmed placement and undo/redo, then baked, previewed and applied a young Weeping Willow at seed 37. The preview dropped its leaves in winter and recovered from zero wind to twice the base strength. Applying and undoing the change preserved the placement's transform, and the editor saved the external override. The disposable scene reopened from the Windows PCK and Android ZIP in separate Godot processes. Both packs contained the eight default entries and the customized tree with its original transform, native mesh, foliage override and grounded trunk collider. The runtime packs excluded the baker and authoring add-on. The tests reopened the exported data on macOS. Native Windows and Android execution were outside this authoring checkpoint. A rendered editor run reported an existing Phantom Camera updater diagnostic and an unrelated duplicate constant in the footstep-trail test. The authoring checks passed.

Evidence is in `/tmp/chibi-tree-authoring.izK1QL/`. `editor-catalog-smoke.log` records the full editor workflow. `scene-builder-inspector.png` captures the controls and `baked-willow-preview.png` captures the rendered seed-37 preview. `reopen-windows.log` and `reopen-android.log` record the independent pack checks.

**2026-12-03 · Approval.** The user approved checkpoint 2, authorized its commit and push, and asked Luna Max to replace the 18 imported First Steps placements in checkpoint 3.
