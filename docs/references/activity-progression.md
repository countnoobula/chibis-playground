# Activity progression

These defaults describe a future Chibi progression system. The current project has no runtime activity XP, skill-level, unlock, or completion-save service. [GameSettings](../../settings/game_settings.gd) persists preferences and wardrobe records. [JournalLevelProgressProvider](../../ui/hud/journal_level_progress_provider.gd) exposes the area heading. The runner-owned inventory records accepted pickups for the current visit.

## Player intent

Chibi completes a weaving, painting, or farming activity and receives one clear progress award. Each player keeps their own skill progress when a scene changes or a world chunk unloads.

## Editable definitions

Keep designer-authored activity definitions in checked-in data, keyed by stable IDs. A definition names a skill, the completion events that can award it, explicit integer XP rewards, ordered cumulative XP thresholds, and the stable IDs of unlocks at each threshold. Use the same definition for gameplay checks and UI labels so the journal cannot invent progress rules.

Start with explicit thresholds and unlocks so designers can tune each skill’s pace. Leave actual values and rewards to the feature’s design plan.

Keep IDs independent of names and balance values. A renamed skill or translated unlock keeps its ID. Retired IDs need an intentional migration when saves depend on them.

## Player records

Store a versioned progress record per stable player ID. Key cumulative XP by skill ID. Keep progress in player data so it survives a scene unload, restart, or reconnect. A level and its threshold unlocks can be derived from cumulative XP and the matching definition version.

Load and validate saved records before use. Keep editable definitions separate from live per-player state so changing one player's XP cannot mutate a shared Resource. If reward or threshold definitions change after release, migrate saved records deliberately and preserve earned unlocks.

## Stable completion credit

When an activity finishes successfully, resolve a stable player ID, skill ID, and completion ID. A completion ID identifies one finished unit of work and stays the same when the request is retried. Use the pair of player ID and completion ID as the idempotency key. A retry of an applied completion returns its previous result without another award.

Apply an eligible reward once, update cumulative XP, and evaluate every threshold in ascending order. Grant every crossed unlock once, even when one reward crosses several thresholds. Save the updated XP, unlock result, and applied completion ID together. Failed or cancelled activities receive no completion award.

For example, `player-17` has 90 XP in `weaving` and finishes a web that awards 170 XP. With example thresholds at 100, 250, and 500, the new total is 260 and the first two unlocks are granted. Retry completion `web-42`, restart from a save, and retry `web-42` again. The player still has 260 XP and both unlocks. Painting and harvesting use the same completion path with their own skill IDs and rewards.

When a world edit also grants activity XP, award the completion through the same commit described in [Commit player edits](colony-building.md#commit-player-edits).

## Open co-op credit decision

The credit rule for cooperative activity is still open. Decide whether completion credit follows the finisher, listed contributors, or another explicit rule before enabling cooperative awards. Store contributor IDs and the completion ID so the chosen rule can be retried without duplicate credit.

## Inspirations

These are architecture references for future Chibi work. Their examples do not define Chibi's skill names or balance.

- [RPG Stats at the pinned upstream revision](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-rpg-stats/SKILL.md) informs editable stat and progression definitions with separate persistent character records.
- [Save and load systems at the pinned upstream revision](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-save-load-systems/SKILL.md) informs versioned saves, data validation, and retry-safe persistence.
- [Resource data patterns at the pinned upstream revision](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/blob/db004d74c40686ca2f7a35fe067b119a9cda593e/skills/godot-resource-data-patterns/SKILL.md) informs the separation between reusable definitions and instance state.
- [Godot Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html) documents editable, serializable resource data.
