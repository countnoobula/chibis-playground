# First Steps colony demo skills

**Status** Retired on 2026-12-05. The user approved these rules for the old prototype on 2026-12-02. [Current Valley gameplay](../gameplay/first-steps-valley.md)

- Gathering, planting, and building earn XP when Chibi successfully completes an eligible action.
- Skill nodes unlock automatically at XP thresholds.
- The first unlock is a new buildable colony object. The Trail Bench is the first reward.

Colony Craft grants 4 XP per successful gather action, 6 per planted tree, and 10 per built structure. At 20 XP, Chibi reaches level 2 and can build a Trail Bench with two River Pebbles and one Branch Wood. One gather action can add multiple items. Rejected and canceled actions, request replays, and villager deliveries grant zero XP. Player data saves XP, completed action IDs, and earned unlocks. [Colony Craft definition](../../features/colony/progression/colony_craft.tres) · [Skills mockup](../../source_art/concept_art/Menus/skills-journal-reference.png)

Any of the eight Valley trees grants the same 6 XP to the player who plants it. Four successful plantings reach 24 XP and unlock the Trail Bench. The one-time seed grant and later tree growth award no XP. [Planting and growth](../gameplay/first-steps-colony-demo.md#planting-and-growth)

The Supply Bin is available from the start and costs three Branch Wood. In LAN play, guests join the existing Valley and see saved and live changes to placements, the traveller, Fern's deliveries, and remaining supplies. Each player earns and keeps their own Colony Craft XP and unlocks in that Valley save. The player confirmed these rules on 2026-12-04. [Checkpoint follow-up](../../changelog/2026-12-02-colony-demo-08-skills.md#checkpoint-8-follow-up--2026-12-04)

At Creek Lookout, the accepted project bench awards the usual 10 XP to the player who builds it. Each player keeps their own action XP. The group shares the finished bench and the resting traveller. Meeting the traveller and taking Fern’s wood from the bin do not grant XP. [Project checkpoint](../../changelog/2026-12-02-tired-traveller-04-bench-and-recovery.md)

| Existing behavior | Connection |
| --- | --- |
| [Activity progression](../references/activity-progression.md) | Compatible. Explicit XP and automatic thresholds already fit the documented design. Eligibility and the first threshold become demo data. |
| [Colony commits](../references/colony-building.md#commit-player-edits) | Dependency. Planting and building award credit only after the authoritative transaction accepts the operation, with a stable ID for retries. |
| [World and player records](../references/world-streaming-and-time.md#stable-world-records) | Dependency. A chunk reload reconstructs views from records. Player progress belongs to the player data and survives the reload. |
| [Pause journal and area provider](../../ui/menu/journal/pause_journal.gd) | Low presentation conflict. The existing strawberry tally and stamps are retired. The Skills tab reads earned progress, and strawberries remain inventory items. |
| [Actor state machines](../references/actor-state-machines.md) | Compatible. Villager work and Chibi's completion awards remain separate until shared credit rules are designed. |

Verify a gathering award, a planting award, a building award, a rejected or duplicated commit, the first unlock, and a save reopen. Check skill navigation and build eligibility on desktop, gamepad and landscape touch. [Checkpoint plan](../../changelog/2026-12-02-colony-demo-08-skills.md)
