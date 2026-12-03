# First Steps tired traveller · 5. Startup, warmup, hitches, and exports

**Owner** Codex · **Checkpoint** 5 of 6 · **Status** Closed on the recorded startup, export, and S11 verification by user approval on 2026-12-04.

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

## Original verification plan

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

## Final disposition

The user accepted the available desktop, export, and native S11 results for this checkpoint. Additional native Fold5 runs were waived. The host ObjectDB shutdown warning remains in the evidence.

## Dated record

**2026-12-02 · Planning.** Integrated validation is scoped to the existing startup, dust, Fold5, and warning plans. No new benchmark or export result is claimed in this plan.

**2026-12-02 · Scope correction.** Keep the Title button labelled **Play** and verify that the integrated startup/menu work adds no extra host activation step. LAN joinability is verified in checkpoint 6.

**2026-12-02 · Carried device checks.** Before a full device sign-off, repeat the remaining cover landscape orientation and capture simultaneous touch on the Fold5. Compare the saved Valley and Rooftop views and repeatable movement routes from a cool start and after sustained play. Use the signed checkpoint 1 build and its measurements as the baseline. Keep any hardware-dependent checks open if physical operation or new recordings are unavailable.

**2026-12-02 · Integrated baseline.** The source for the isolated baseline APK is `211e08b`. The test adds only a probe autoload and distinct app ID. The connected SM-X936B ran at 2960×1848 with Forward Mobile, Vulkan 1.3.278 and Mali-G925-Immortalis MC12. It followed Title and Atlas, waited six seconds after reveal, and queued the normal runner jump. The worst draw-to-draw interval in the first 250 ms was 144.59 ms for the first request and 16.71 ms for the repeat. Atlas Play to Rooftop available took 3.90 seconds. ADB activity launch was 303 ms. These are separate timing boundaries. The probe observed Godot post-draw intervals. [S11 baseline log](<C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-5/s11-baseline-run.log>)

### 2026-12-02 · Startup, warmup, warnings and exports

The branded startup screen loads large Title art in the background and loads the scene on the main thread once the art is ready. Forcing the entire scene through the background loader reproduced 66 generic leaked references at shutdown. Both the corrected startup and direct Title exit cleanly in a headless comparison. The retry test exercises failure and an interactive Title with focused Play. Exiting gameplay returns straight to Title.

A live instance of the existing jump dust receives a hidden render frame under the Rooftop Atlas cover. The reveal removes the instance and releases the input guard, including on teardown. The first visible jump still calls the ordinary effect. The Android probe supports toggling only the dust warmup and emits timed draw/reveal marks.

The wading arm solver now uses a finite fallback when a hand samples outside the river surface. The core suite passed 395 checks with no warnings or errors. The desktop and simulated-touch menu routes pass from the configured entry through both levels, Gear, Resume and direct Title return. They still report 19 generic ObjectDB exit references. Focus retention is verified without an invalid grab. The invalid Intro resource is intentional recovery coverage.

Windows x86-64 release and signed ARM64 debug Android exports built from the integrated checkpoint. The Windows executable reached the exported Title headlessly and exited cleanly. Android signing schemes v2 and v3 both verify. The Android APK SHA-256 is `E4969A8DBDF8CAC4F89B77E1EB8F8C66C4DDB691C38AA06362D21122E43732E2`. [Builds and logs](<C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-5>) · [Exported Windows startup log](<C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-5/windows-headless-final.stdout.log>)

The S11 accepted and ran the baseline APK, then went offline over ADB while installing the patched probe. Reconnection did not restore the ADB link. The patched probe is built under the separate test app ID and the before/after first-jump result remains open. The remaining physical Fold5 matrix, cool/sustained repeat, and native visual checks also remain open. The user delegated the sequence, so these checks remain explicitly outstanding while the LAN checkpoint proceeds.

### 2026-12-02 · S11 matched jump comparison

ADB reconnected. The initial six A/B runs showed identical first-jump stalls and no warmup draw marks. The covered readiness gate was updated to count actual post-draw signals with a bounded deadline. The six-run repeat used the same signed probe APK, fresh app processes, renamed test-only Vulkan and shader caches, the 2960×1848 S11 Ultra display, and three interleaved runs per condition. The ordinary first jump was sampled after six seconds at spawn.

| Dust warmup | Worst interval within 250 ms of jump request | Atlas Play to Rooftop control |
| --- | --- | --- |
| Active | 16.86, 16.77, 16.90 ms | 4.79, 5.08, 4.87 s |
| Skipped | 147.71, 159.87, 162.63 ms | 4.49, 4.61, 4.79 s |

All active runs logged dust draw and cleanup before cloud reveal. The median reveal cost is about 0.26 s. The first-jump maximum fell from about 160 ms to 17 ms. These are Godot draw-to-draw intervals. The capture does not attribute the separate Lookout route spike or replace manual effect review and Fold5 verification. [Six per-process probe logs](<C:/Users/count/Documents/Chibi-review-20261202-delivery/checkpoint-5>)

**2026-12-02 · S11 player feedback.** The user found performance acceptable on the installed production build `3410c70`. Remaining Fold5 checks stay open. The proposed next pass focuses on First Steps onboarding, the traveller payoff, and visual polish.

## 2026-12-04 · User-accepted closure

The user closed this checkpoint on the existing verification. The accepted evidence covers the Windows and signed Android builds, desktop and simulated-touch menu routes, and the matched native S11 jump comparison. The original plan records the waived native Fold5 startup, display, sustained-route, and first-jump follow-up. [Fold5 baseline](2026-12-02-tired-traveller-01-device-baseline.md) · [Host warning disposition](2026-12-01-fold5-fixes-04-host-warnings.md) · [Later desktop and export checks](2026-12-02-android-back-atlas-pin.md)
