# Fold5 fixes 4 · Address host warnings · 2026-12-01

**Closure · 2026-12-04.** The user accepted the recorded warning disposition.

## Player intent

Wading pose, journal scarf previews, and desktop and touch menu focus behave consistently without the unexpected errors found in the host checks.

## Implementation and verification

1. Reproduce the host logs from the [baseline](2026-12-01-fold5-android-benchmark.md) in Godot 4.7.2. Separate the intentionally triggered invalid Atlas-pin recovery from unexpected reports.
2. Trace the wading arm zero-vector case, journal scarf preview projection, focus attempt and ObjectDB shutdown reports to their owning code. Fix reproducible project defects and document any engine or third-party issues that remain.
3. Run gameplay, desktop menu and simulated touch flows again. Verify wading, opening Gear, selecting the scarf preview, resuming, returning to Title and exiting. Record before and after logs and any unverified path.
4. Request checkpoint review, then commit and push approved changes and verify the remote commit.

## Review state

Queued after checkpoint 3 approval.

## 2026-12-04 · User-accepted warning disposition

The [integrated checkpoint](2026-12-02-tired-traveller-05-startup-performance-exports.md) documents the finite wading-arm fallback and all 395 passing core checks. The desktop and simulated-touch menu tests still reported 19 generic ObjectDB exit references. The user accepted the shutdown warning as a known limitation for this checkpoint. The invalid Intro launch was deliberate recovery coverage.
