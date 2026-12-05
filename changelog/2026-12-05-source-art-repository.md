# Separate Chibi art repository

**Checkpoint 2 of 2 · Owner Codex · Proposed for later review**

An artist can clone the art library and work in Blender. A player or developer can launch and export the game from a game-only checkout. The game revision records the art revision used when someone needs to regenerate a shipped file. [Layout and exporter checkpoint](2026-12-05-source-art-layout.md)

## Recommended repository setup

Use a sibling checkout named `chibi-art` as the default artist setup. For art exports, take the source root explicitly and pass a scratch output root. Document the tested art commit in the game’s handoff and use a durable reference for live art links. The game’s normal startup, tests, and exports use the shipped assets in the game repository, with no art checkout required.

Keep the Woodland exporter and Godot post-import script with the game. The art snapshot includes the nine selected Unreal meshes as source references alongside their provenance. The nine Scene Builder entries resolve to the Godot variants built from the Clover Bank and Valley Flora FBXs. [Woodland retention decision](2026-12-05-source-art-layout.md#woodland-retention-decision-on-2026-12-05)

Seed a new private repository with the reviewed snapshot and note the game commit it came from. Keep original revisions available in the game history and preserve historical review links against those revisions. Filtering source-only history into the art repo is an alternative if artists need day-to-day access to the old versions there. The source path has about 0.98 GiB of reachable uncompressed blobs from current `HEAD`, including revisions absent from the current folder. A normal cutover commit removes the live folder from the game checkout. Existing game Git history retains its blobs.

Track authored Blender masters and selected large, actively revised binaries with Git LFS from the first art import. Keep Blender autosaves, scratch exports, temporary renders, and disposable capture frames out of the index. Review game-specific `.import` companions as part of the source file map. Decide which `LayoutReview` and moss comparison media belong in the curated art repo and which can be linked by historical revision. On GitHub, every revision of an LFS object occupies its full size in storage, and LFS downloads count toward bandwidth usage. [GitHub LFS billing](https://docs.github.com/en/billing/concepts/product-billing/git-lfs)

## Tasks and verification

- [ ] Confirm the repository owner, name, visibility, snapshot versus source-only history, and historical media policy after checkpoint 1. Resolve provenance for any imported or externally supplied artwork before choosing the publication contents. Check the approved source map against Git and the optional local archive. Record the approved decisions here.
- [ ] Set up a local art repository with the reviewed files, source index, ignore patterns, LFS attributes, and import provenance. Record the originating game revision and check that the LFS-tracked files resolve to actual binaries. Verify active links in a clean art clone and restore missing dependencies before the game cutover. Capture the tested art revision and the local verification results.
- [ ] With publication authorized, verify the remote art commit and LFS downloads from a clean clone. Update live links and the documented art revision in the game. Stage the game cutover only after the remote art clone is verified and the tracked source can be recovered by revision. Preserve existing game history.
- [ ] In a clean game-only checkout, import with Godot 4.7 on Forward Mobile, run the gameplay suite and title-to-rooftop menu flow with pause and resume, open First Steps through the Atlas, and verify the shipped Windows pack and dynamic woodland textures. With an optional sibling art checkout, open the relinked lineup and re-export the runner, scarf, and representative woodland inputs to scratch through the documented entry points. Capture both clone revisions, LFS check, renderer, resolution, test results, and open issues.
- [ ] Show the verified two-checkout workflow to the user. Record review and approval before closing the cutover with a dedicated game commit and verified push to the current tracking branch.

**Acceptance** A fresh game-only clone reaches both levels through the Atlas and runs and exports with its shipped assets. A fresh art clone opens the required Blender masters and regenerates representative assets into scratch output from the recorded revision.

**Review state** No art repository created. Checkpoint 1 must be verified and approved before committing to the cutover.
