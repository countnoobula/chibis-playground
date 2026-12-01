# First Steps colony demo skills

**Status** Proposed implementation. The user selected the three first-demo progression rules below on 2026-12-02. The full execution plan is awaiting approval.

- Gathering, planting, and building earn XP when Chibi successfully completes an eligible action.
- Skill nodes unlock automatically at XP thresholds.
- The first unlock is a new buildable colony object. A trail bench is the proposed demo reward.

Use one small colony skill track for the demo. Give it stable IDs and tune the reward values so the short demo route reaches the first threshold. Keep player XP, applied completion IDs, and earned unlocks in saved player data. Villager deliveries demonstrate the colony loop independently. The recovered Bug Groomer mockup supplies the journal layout and feedback reference. [Skills mockup](../../source_art/concept_art/Menus/skills-journal-reference.png)

| Existing behavior | Connection |
| --- | --- |
| [Activity progression](../references/activity-progression.md) | Compatible. Explicit XP and automatic thresholds already fit the documented design. Eligibility and the first threshold become demo data. |
| [Colony commits](../references/colony-building.md#commit-player-edits) | Dependency. Planting and building award credit only after the authoritative transaction accepts the operation, with a stable ID for retries. |
| [World and player records](../references/world-streaming-and-time.md#stable-world-records) | Dependency. A chunk reload reconstructs views from records. Player progress belongs to the player data and survives the reload. |
| [Pause journal and area provider](../../ui/menu/journal/pause_journal.gd) | Low presentation conflict. The existing strawberry tally and stamps are retired. The Skills tab reads earned progress, and strawberries remain inventory items. |
| [Actor state machines](../references/actor-state-machines.md) | Compatible. Villager work and Chibi's completion awards remain separate until shared credit rules are designed. |

Verify a gathering award, a planting award, a building award, a rejected or duplicated commit, the first unlock, and a save reopen. Check skill navigation and build eligibility on desktop, gamepad and landscape touch. [Checkpoint plan](../../changelog/2026-12-02-colony-demo-08-skills.md)
