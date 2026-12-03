# Godot Master upstream source

Divergent AI authors [Game Dev Agentic Skills](https://github.com/thedivergentai/Game-Dev-Agentic-Skills).

Chibi vendors Godot Master and Godot Version Migration from the upstream [skill collection at `db004d74c40686ca2f7a35fe067b119a9cda593e`](https://github.com/thedivergentai/Game-Dev-Agentic-Skills/tree/db004d74c40686ca2f7a35fe067b119a9cda593e/skills).

The upstream repository's [GNU Lesser General Public License v3.0](LICENSE) applies to both packages. Chibi links the hub to the local migration guide and links migration examples to the hub's bundled scripts. [Consolidation record](../../../changelog/2026-12-02-godot-skills-consolidation.md)

Chibi maintains a shorter hub and [module index](references/module-index.md), plus targeted corrections to the signal, rendering, physics, loading, and migration guidance and their affected examples. The [signal-up example](scripts/signal_architecture_signal_up_call_down_pattern.gd) is a runnable Chibi-specific demonstrator: injected authority, typed command result, post-commit local notification, snapshot recovery for a late view, and replay without a second signal. It preserves the upstream pattern while modeling the current Chibi boundary. When refreshing the upstream revision, review these local diffs with the [checkpoint record](../../../changelog/2026-12-02-godot-master-chibi-architecture.md).
