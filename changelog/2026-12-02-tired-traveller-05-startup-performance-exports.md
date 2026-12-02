# First Steps tired traveller · 5. Startup, warmup, hitches, and exports

**Owner** Codex · **Checkpoint** 5 of 6 · **Status** Planned · **Approved checkpoints** 0 of 6

**Sequence approval.** The user approved the six-checkpoint sequence on 2026-12-02. Start after checkpoint 4 approval and use checkpoint 1’s reviewed measurements as the comparison baseline. Stop for checkpoint 5 review before multiplayer work.

## Player intent

The player reaches an interactive Title and both playable levels reliably. The first visible Rooftop jump has its normal dust effect without a one-time hitch; the traveller/journal and bench content load from exported builds; warnings and stalls are understood rather than hidden.

## Scope and dependencies

Integrate and verify the approved traveller/journal work with the current startup and performance work on **Windows and Android exports**. Cover cold start, warm return, Atlas launch into both First Steps and Rooftop Gym, first and repeat dust emission, session return, and saved progress. Rebenchmark comparable cool and sustained routes from checkpoint 1. Build clean Windows and signed Android exports from one recorded commit; verify dynamically referenced scenes, illustrations, and shaders inside the packs.

Existing work already has separate records for [startup loader](2026-12-01-startup-splash-loader.md), [Rooftop dust warmup](2026-12-01-rooftop-jump-dust-warmup.md), [Fold5 rebenchmark](2026-12-01-fold5-fixes-03-rebenchmark.md), and [host warnings](2026-12-01-fold5-fixes-04-host-warnings.md). Re-read those records and coordinate ownership before changing shared load scenes or profiling hooks. Reuse a result only when its code hash and conditions match the integrated build.

## Starting files and tools

- Normal entry is `ui/menu/main_menu.tscn`; use current startup/title and Atlas owners, plus `levels/first_steps/first_steps_valley.tscn`, `levels/rooftop_gym/rooftop_parkour_gym.tscn`, and the jump dust effect owned by the existing parkour scene builder.
- Baseline and foldable conditions are in [checkpoint 1](2026-12-02-tired-traveller-01-device-baseline.md). Checkpoint 2 owns the illustrated journal assets/layout; checkpoint 4 owns the committed traveller/bench saves.
- Reuse Godot’s import, profiler, test runner, Android export/ADB and project export presets. No loading, particles, or profiling plugin is proposed. Verify with the current Godot version and Mobile renderer declared in [project settings](../project.godot).

## Tasks

- [ ] Reread the four active component plans and record exact owner, current source hash, build hash, open warning, and handoff before touching overlap.
- [ ] Compare cold and warm Title readiness and both Atlas launches on Windows and Fold5. Record input-ready time separately from splash duration and verify return from each level.
- [ ] Warm the existing Rooftop dust path while it is covered; compare first and repeat jumps with identical route/input and captures. Preserve the normal effect, animation, and sound.
- [ ] Rerun both level routes in cool and sustained conditions on the reviewed devices. Attribute each hitch and investigate each unexpected warning to source, then record accepted disposition or fix.
- [ ] Export a Windows build and signed Android APK from the same commit. Launch both, load all dynamically referenced art/shaders/scenes from the pack, run both levels, exercise traveller save/reopen and first/repeat dust, then check the normal menu/gameplay flow.
- [ ] Compare results to checkpoint 1’s reviewed numeric guardrails; do not invent a new threshold after seeing the data. Attach logs, captures, video, export hashes/signature, test output, and known limitations.
- [ ] Stop for user review; apply revisions and repeat affected Windows and Fold5/export checks. Commit/push the approved checkpoint and report the remote hash before checkpoint 6.

## Player-visible acceptance

On both supported builds, Title becomes interactive promptly, both levels open and return correctly, the first and repeated jump dust look and sound normal, and traveller/journal/bench state survives a save reopen. Cool and sustained measurements meet the checkpoint 1 guardrails or the user accepts a documented exception. Each warning is fixed or assigned an evidence-based disposition; no unexplained warnings remain in the reviewed route.

## Evidence to record

Keep the normal Title action labelled **Play**. Record exact code/build hashes, engine patch, renderer/API, device and thermal conditions, cold/warm startup timings, frame intervals and hitch attribution, warning logs, first/repeat captures, test results, Windows package hash, Android package/signature, dynamic-load checks, save reopen outcome, and any approved performance tradeoff. Do not require save hashes for every run.

## Review and next action

This checkpoint combines prior component evidence but is not complete until the integrated Windows and native Fold5 exports pass. Stop for user review; do not start checkpoint 6 before approval and the dedicated commit/push.

## Dated record

**2026-12-02 · Planning.** Integrated validation is scoped to the existing startup, dust, Fold5, and warning plans. No new benchmark or export result is claimed in this plan.

**2026-12-02 · Scope correction.** Keep the Title button labelled **Play** and verify that the integrated startup/menu work adds no extra host activation step. LAN joinability is verified in checkpoint 6.

**2026-12-02 · Carried device checks.** Before a full device sign-off, repeat the remaining cover landscape orientation and capture simultaneous touch on the Fold5. Compare the saved Valley and Rooftop views and repeatable movement routes from a cool start and after sustained play. Use the signed checkpoint 1 build and its measurements as the baseline. Keep any hardware-dependent checks open if physical operation or new recordings are unavailable.
