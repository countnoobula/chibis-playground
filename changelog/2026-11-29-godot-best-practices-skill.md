# Chibi contributor instructions and skills

Future sessions should be able to build and verify Chibi features using the repository’s ownership rules and the agreed architecture. This checkpoint changes contributor documentation.

## Plan

- [x] Inspect the existing instructions, terrain and placement tools, expression tests, and desktop and Android export presets. Confirm the documentation approach with the user.
- [x] Extend `AGENTS.md` with ownership, skill routing, and the shared world clock. Add five discoverable skills and six focused references. Cite upstream guidance and label future implementation defaults.
- [x] Validate frontmatter and relative links, check the repository skill list, walk through four representative requests, and run a headless smoke check through the title scene. Review the documentation diff and stop for checkpoint review.

## Acceptance

From the repository root, Codex discovers all five skills. Their references identify the current entry points, guide decisions for the four sample requests, and distinguish proposed systems from shipped behavior. The normal Chibi title scene starts.

## Review and changes

- 2026-11-29. Inspected the [pinned upstream Godot Best Practices skill](https://github.com/jwynia/agent-skills/tree/e02ec7e226a6e4f8419fd3b88a1d8e472d421b32/skills/tech/game-development/godot/godot-best-practices). The original plan proposed installing its 13 Markdown files. The user superseded that install plan in favor of Chibi-specific skills and upstream citations.
- 2026-11-29. The user approved implementation of the documentation plan with firm rules for shared assets and the world clock, plus labeled defaults for future systems. Checkpoint review and publication are pending.
- 2026-11-29. Updated the root [skill routing and world rules](../AGENTS.md#chibi-skills). Three Luna Max agents drafted the references. The integrated review kept offline advancement open and made editor budgets depend on measurements from the two-chunk prototype.
- 2026-11-29. The skill-creator validator passed all five `SKILL.md` files. Codex CLI 0.170.0 returned all five as enabled repository skills through `skills/list`. The relative paths and anchors resolved, and the Git whitespace check passed. A headless Godot 4.7.2 run on Apple Silicon macOS loaded `res://ui/menu/main_menu.tscn` and exited successfully after 120 frames. This was a headless startup check with no visual capture or renderer benchmark.
- 2026-11-29. The documentation walkthroughs covered a boulder edit that survives preview eviction and undo, a retried weaving completion with one XP award, a fairy order through shared validation and per-actor state, and a colony upgrade with matching mouse and touch confirmation. These are guidance checks. Their future gameplay implementations remain separate targets. The documentation checkpoint is implemented and verified, awaiting user review and publication.
- 2026-11-29. The user approved the documentation checkpoint and requested its dedicated commit and push to `origin/main`. See the commit titled `Document Chibi architecture and contributor skills` for the approved publication diff.

## Next checkpoint requested

After this checkpoint closes, plan a portable Blender skill set and Chibi art direction guide for use in Codex and Antigravity. Treat flowers, creatures, and terrain as separate art directions. Start from representative approved assets and captures for each category, then define its style and verification independently.
