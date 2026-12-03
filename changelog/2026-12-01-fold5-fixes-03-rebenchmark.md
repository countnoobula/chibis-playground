# Fold5 fixes 3 · Rebenchmark the fixed build · 2026-12-01

**Closure · 2026-12-04.** The user closed the rebenchmark on existing results.

## Player intent

Both playable Atlas destinations render correctly and remain responsive during a sustained Fold5 session.

## Implementation and verification

1. Build and sign the approved fixes. Record the revision and APK hash. Reuse the [Fold5 baseline](2026-12-01-fold5-android-benchmark.md) default camera, resolution, renderer, 60 Hz, and frame analysis.
2. Cold-launch on the unfolded device. Repeat two 20-second views and a repeatable movement route per level, starting from a recorded cool condition and again after sustained play. Record memory, thermal readings, startup, presented FPS, P95/P99, and long frames. Record CPU and GPU times where attributable.
3. Confirm the textured Valley and intact Rooftop course, controls, both level launches, and pause/resume. Compare with the initial baseline and label the earlier Valley measurement as degraded rendering. Record captures, raw data and limitations.
4. Request checkpoint review with the results. On approval, commit and push the verification record and confirm its remote commit.

## Review state

Queued after checkpoint 2 approval.

## Preliminary measurements · 2026-12-01

The requested facial fix verification already measured two clear-sky Rooftop spawn windows and a matching system trace on the unfolded 60 Hz Fold5. It also included a First Steps Valley spawn sample and game-code routes. Fixed Rooftop spawn throughput was 39.24–43.27 presented FPS with zero ≥50 ms gaps in the two windows. The single First Steps Valley spawn sample measured 13.49 FPS with a P95 bin of 86 ms. These results are tied to the tested conditions and guide the later cool and sustained repeats. [Facial fix and device evidence](2026-12-01-fold5-fixes-02-rooftop.md)

## 2026-12-04 · User-accepted closure

The user accepted the measured Fold5 samples and subsequent integration evidence. The matched cool and sustained rebenchmark was waived. [Fold5 device results](2026-12-01-fold5-fixes-02-rooftop.md) · [Integrated startup and dust results](2026-12-02-tired-traveller-05-startup-performance-exports.md)
