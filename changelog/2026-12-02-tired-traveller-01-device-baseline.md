# First Steps tired traveller · 1. Windows and Fold5 baseline

**Owner** Codex · **Checkpoint** 1 of 6 · **Status** Closed on the existing baseline evidence by user approval on 2026-12-04.

**Sequence approval.** The user approved the six-checkpoint sequence on 2026-12-02. Each checkpoint still has its own review gate. Record the actual run and evidence below; do not treat sequence approval as checkpoint approval.

## Player intent

The first playable version should be comfortable on the actual Windows setup and Galaxy Z Fold5, including the Fold5 cover and inner screens. Chibi should remain controllable through rotation and a live fold/unfold switch, and a test on either platform must not overwrite the other platform’s save.

## Scope and run matrix

This is the pre-feature control run for **First Steps Valley** and **Rooftop Gym**. Record the shipped input path and normal Title → Atlas → Play entry, then use the same build and repeatable route on both platforms. Do not tune a performance target until the comparable cool and sustained samples are recorded and reviewed.

| Device | Required layouts and sessions |
| --- | --- |
| Windows | Record hardware, display resolution and refresh rate. Run both levels once while cool and repeat those routes after sustained play. |
| Galaxy Z Fold5 | Check controls and layout on the cover and inner displays in both landscape directions. Measure both levels once while cool and repeat them after sustained play in one representative landscape setup; do not repeat the full sustained benchmark for every panel/orientation combination. Switch cover → inner and inner → cover while a level is live; verify input, camera, HUD, and saved state without restarting the app. |

Record an external-camera clip showing the actual Fold5 and the player’s thumbs during a short route; pair it with the device screen recording when available. Include the controls in use and the panel/orientation label so ergonomics can be reviewed against the exact display mode.

## Dependencies and starting files

- [Project settings](../project.godot) declare Godot 4.7 Mobile features, landscape handheld orientation, and the Mobile renderer. At run time, record the exact executable patch version, driver/API, build commit, and renderer.
- Enter through [Title and Atlas](../ui/menu/main_menu.tscn); use the existing [menu flow check](../tests/test_menu_level_flow.gd) and level routes for repeatability.
- Play [First Steps Valley](../levels/first_steps/first_steps_valley.tscn) and [Rooftop Gym](../levels/rooftop_gym/rooftop_parkour_gym.tscn) through their normal Atlas entries. Preserve their current input maps and normal save behavior.
- Compare with the earlier [Fold5 benchmark](2026-12-01-fold5-android-benchmark.md), [host warning record](2026-12-01-fold5-fixes-04-host-warnings.md), and [Fold5 rebenchmark plan](2026-12-01-fold5-fixes-03-rebenchmark.md). Reuse results only when device, build, route, renderer, and thermal conditions match.
- Existing Godot, Android export/ADB, screen capture, and project benchmark tools are sufficient. No plugin is planned; avoid introducing a profiling dependency.

## Original verification plan

- [x] Record the approved devices, panels, orientations, levels, live-switch case, thumb footage, and one-independent-profile-per-platform requirement in this plan.
- [x] Record the project’s current renderer feature set and normal game entry point as the comparison baseline.
- [ ] Use one backed-up test profile per platform across both levels, kept independent from the other platform’s profile. Restore it only if a run damages the baseline; record save details only when a persistence issue needs diagnosis. Do not create a separate save per level or hash every run.
- [ ] Run the same Windows and Fold5 routes in cool and sustained conditions. Capture startup-to-control time, frame intervals and long gaps, device temperature/thermal status, memory, input/camera/HUD behavior, and any warnings.
- [ ] On the Fold5, check both panels and both landscape directions, then switch panels in both directions during a live level. Record OS-driven resize or orientation behavior only where it affects the experience.
- [ ] Make one compact contact sheet from the baseline coverage captures. Rank the findings by player impact, attach supporting evidence, and review the ranking with the user as the gate to checkpoint 2; each item must be fixed, deferred, or declined explicitly.

## Player-visible acceptance

Chibi starts, runs, jumps, pauses, resumes, and returns to the same level on Windows and Fold5. Both Fold5 panels work in both landscape directions, and live switching does not strand touch controls, leave stale layout, reset the level, or corrupt the test save. The evidence identifies exactly which device/build/layout/session produced every capture and performance sample.

## Evidence to record

Record the Windows CPU/GPU/driver, Fold5 model and Android version, Godot patch, build commit/hash, renderer/API, panel/orientation/resolution/refresh, route and input steps, cool/sustained duration, thermal state, startup and frame-pacing samples, warnings, baseline profile/reopen outcome, screenshot/video/contact-sheet paths, ranked findings, and any limitation. Keep raw output and captures at a documented task evidence path and link it here; do not substitute host simulation for the native Fold5 run.

## Final disposition

The user accepted the existing captures and measurements and waived the additional verification and evidence requests in the original plan for this checkpoint. The original matrix and run conditions remain part of the record.

## Dated record

**2026-12-02 · Planning.** Created the baseline matrix from the user-approved sequence. The plan does not claim native device measurements or captures; next action is to attach the Windows and Fold5 run evidence above.

**2026-12-02 · Scope correction.** Use one independent baseline profile per platform across both levels, with no per-run save hashes. Capture representative cool/sustained measurements and use short checks for the remaining Fold5 panel/orientation combinations. The contact sheet and ranked findings list are the user review gate.


### 2026-12-02 · Windows and unfolded Fold5 baseline

The tested checkout is main at `8a1fe3e` with the existing local responsive UI edits. The [checkout patch and evidence](<C:/Users/count/Documents/Chibi-review-20261202-delivery>) include the tracked diff and a SHA-256 manifest for the four untracked runtime UI files. The Android test package uses its own app ID and save. The signed APK SHA-256 is `72CA3794176C1C7C4E6A2050BE3EC88DC02145DB5BBF54428A0AAAACAD66034F`. [Android captures and logs](<C:/Users/count/Documents/chibi-fold5-current-checkout-evidence-20261202>)

Windows Godot 4.7.2, Vulkan 1.4.357 Forward Mobile, RTX 4070 Ti SUPER and Intel Core i9-14900K. An external probe loaded the configured Title and timed process launch through the first drawn frame with visible, enabled Play. Three 1280×720 launches took 1910, 1777 and 1775 ms. The rendered Lookout passed 20 checks on desktop and 20 at simulated Fold5 inner size. Colony progression passed 29 desktop checks and 32 simulated touch checks. [Desktop and touch contact sheet](<C:/Users/count/Documents/Chibi-review-20261202-delivery/windows-baseline/windows-baseline-contact-sheet.png>)

The physical SM-F946B ran Android 17 with Adreno 740 at 2176×1812 and 60 Hz. Android activity launch took 676 ms (OS metric). Valley spawn measured 13.31 FPS soon after load and 23.17 and 21.83 FPS in two subsequent fixed-view windows. The phone was already warm, with thermal status 2. Rooftop measured 60.01 FPS twice with zero presentation intervals of 50 ms or longer. Touch taps reached both destinations. Separate movement and camera swipes, pause, Resume, and return to Title were exercised. [Native Title and Atlas beside matched host simulation](<C:/Users/count/Documents/Chibi-review-20261202-delivery/fold5-title-atlas-comparison.png>)

**Ranked findings for review**

1. Valley frame pacing on the phone makes movement less responsive. Repeat the same saved view and movement route at a documented cool starting point and after a sustained run before choosing a performance fix.
2. On physical Fold5 Gear, the top row of slot outlines runs through the Inventory heading. The small Skills tab and equipment labels also differ in scale from the illustrated tabs. Give the heading a dedicated row and review the label hierarchy on the cover display. [Physical Gear capture](<C:/Users/count/Documents/Chibi-review-20261202-delivery/fold5-inner-gear.png>)
3. On the simulated inner panel, Skills uses small copy on a largely empty flat panel that covers the illustrated book. The Skills tab is also markedly smaller than its neighbors. Preview an illustrated spread with a clear current skill, next reward, and readable tabs at actual cover and inner sizes.
4. The simulated touch gather notification touches the Retry panel, and the two panels use visibly different styles. Give them shared spacing, with distinct priority for a transient award and a persistent action.
5. Rooftop’s touch Expressions button still labels itself with the desktop F key. Review its touch artwork alongside the HUD controls.

**Review state** Checkpoint 1 is in progress. The user confirmed the fold/unfold and movement flow in a hands-on run. The reverse cover orientation, a recording of simultaneous input, and a cool-versus-sustained Fold5 repeat are still open. The original Chibi installation and its save are separate from this test. Implementation of checkpoint 2 awaits checkpoint 1 review.

The Windows fixed-view repeat used 1920×1200 with VSync enabled, two 15-second windows and a 120-second idle soak between them. Frame interval P95 was 9.83 ms then 9.80 ms in Valley, and 9.17 ms then 9.18 ms in Rooftop. This is an idle-load comparison. The independently scripted Lookout route is the movement evidence. [Windows benchmark report](<C:/Users/count/Documents/Chibi-review-20261202-delivery/windows-baseline/windows-baseline-report.md>) · [Valley fixed-view log](<C:/Users/count/Documents/Chibi-review-20261202-delivery/windows-baseline/logs/valley-fixed-view-benchmark.log>) · [Physical inner-panel contact sheet](<C:/Users/count/Documents/Chibi-review-20261202-delivery/fold5-native-contact-sheet.png>)

### 2026-12-02 · Reverse landscape on the native inner panel

Valley remained fullscreen across Android window rotations 270° and 90° at 2176×1812 and 60 Hz. Reverse landscape reached Title, Atlas and Valley. The Android activity-launch metric was 609 ms at thermal status 2. The Atlas Play probe showed the loading card at 2.25 seconds and rendered Valley gameplay by the 9.03-second screenshot. The screenshots bracket visible gameplay and do not time input readiness. The original auto-rotation settings were restored. [Reverse landscape launch log](<C:/Users/count/Documents/chibi-fold5-current-checkout-evidence-20261202/logs/reverse-landscape-cold-start.txt>) · [Valley reverse landscape](<C:/Users/count/Documents/chibi-fold5-current-checkout-evidence-20261202/captures/26-valley-reverse-landscape.png>) · [Rooftop manual test starting view](<C:/Users/count/Documents/chibi-fold5-current-checkout-evidence-20261202/captures/37-rooftop-live-ready.png>)

A third 20-second Rooftop fixed-view window after leaving the live spawn idle measured 60.01 FPS, a 16.67 ms p95 and a 17.08 ms maximum across 1,162 presented frames at thermal status 2. [Sustained Rooftop frame sample](<C:/Users/count/Documents/chibi-fold5-current-checkout-evidence-20261202/analysis/surface-latency-rooftop_sustained_parked.csv>)

The native Valley movement route reached the clearing approach using sequential single-touch input. Reaching its checkpoint, planting, Fern’s order and the full Lookout traversal remain unverified on the phone. [Physical baseline evidence index](<C:/Users/count/Documents/chibi-fold5-current-checkout-evidence-20261202/physical-baseline-summary.md>)

### 2026-12-02 · Player Fold5 review

The user confirmed that folding, unfolding, and movement worked well. They found that the unfolded Gear control sat down the right edge and expected it in the top-right corner. The touch HUD selects the lower position whenever the safe area has an aspect ratio below 1.72. Restore the top-right safe-area anchor on both panels in checkpoint 2. Verify the location and tap behavior after each display switch while keeping it clear of the Expressions control. [Touch HUD layout](../ui/hud/touch_controls.gd) · [Unfolded gameplay capture](<C:/Users/count/Documents/chibi-fold5-current-checkout-evidence-20261202/captures/37-rooftop-live-ready.png>)

**2026-12-02 · Autonomous implementation.** The user asked Codex to patch the remaining checkpoints without their involvement and requested no computer use while they play. Their hands-on Fold5 result, native inner-panel checks, signed baseline, and ranked Windows/Android evidence are the comparison for checkpoint 2. Carry the remaining physical cover orientation, multitouch recording, and cool/sustained native repeats to checkpoint 5. Start checkpoint 2 with headless checks. The recorded user walkthrough and missing device evidence remain distinct.

**2026-12-04 · User accepted the existing baseline.** The available evidence includes the physical Fold5 inner-panel route and the hands-on fold/unfold confirmation. The additional cover orientation, recorded simultaneous input, and matched cool and sustained sessions were not rerun. This closes the baseline review on the existing results. [Startup and performance closeout](2026-12-02-tired-traveller-05-startup-performance-exports.md)
