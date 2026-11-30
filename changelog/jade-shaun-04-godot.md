# Jade and Shaun · Godot motion and export review

**Status.** Superseded by Shared Wardrobe. The original plan is recorded below.

**Player intent.** The approved models retain their likeness in the game’s lighting and move with Chibi’s existing controller.

**References.** [Jade turnaround](<C:/Users/count/.codex/generated_images/01a21f2a-9f68-7031-81fb-79c13f097816/exec-d780cfd9-55d3-472b-ba6c-25cfbc1df653.png>) · [Shaun turnaround](<C:/Users/count/.codex/generated_images/01a21f2a-9f68-7031-81fb-79c13f097816/exec-ad32715c-fb59-4642-93aa-cd2c37b43523.png>) · [approved garden selfie](<C:/Users/count/.codex/generated_images/01a21f2a-9f68-7031-81fb-79c13f097816/exec-8286f360-debc-4c46-b70a-8497949bdde9.png>)

**Dependency.** User-approved checkpoint 3, [Faces and expressions](jade-shaun-03-faces.md).

## Work and evidence

- [ ] **Export and audit both GLBs.** Export separate Jade and Shaun GLBs to assets/characters/ with skin, intended morphs, materials and compatible animation tracks. Compare imported bone/clip inventory and animation target paths against Chibi, and check head attachment alignment with existing dive gear.
- [ ] **Exercise each through the playable runner.** Use a reversible test override for each visual in the actual runner. Enter from Title through the Atlas into Rooftop Gym. Exercise idle, run, jump, landing, ledge hang, swimming and gear. Keep character selection and story roles for a separate decision.
- [ ] **Run gameplay suite and packed smoke test.** Run godot --headless --path . --script res://tests/run_tests.gd and smoke-test both exported models in a fresh pack with a temporary test entry if needed. Verify materials, expressions, grip/foot contacts, and import dependencies.
- [ ] **Review matched captures and record results.** Record Godot version, Mobile renderer, platform, viewport size, camera distance, clip inventory, test outcomes and equivalent gameplay captures for both characters. Review both together before final approval.

## Review record

**Review decision, 2026-11-28.** The player marked this checkpoint as superseded by the [approved playable presets](wardrobe-02-presets.md) and [editor and export verification](wardrobe-03-editor.md). Those checkpoints record the Atlas launch, in-game movement and equipment checks, and Windows pack verification.
