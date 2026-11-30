# Jade and Shaun · Body rig and deformation

**Status.** Superseded by Shared Wardrobe. The original plan is recorded below.

**Player intent.** Both characters can run, land and hang with convincing foot and hand contact.

**References.** [Jade turnaround](<C:/Users/count/.codex/generated_images/01a21f2a-9f68-7031-81fb-79c13f097816/exec-d780cfd9-55d3-472b-ba6c-25cfbc1df653.png>) · [Shaun turnaround](<C:/Users/count/.codex/generated_images/01a21f2a-9f68-7031-81fb-79c13f097816/exec-ad32715c-fb59-4642-93aa-cd2c37b43523.png>) · [approved garden selfie](<C:/Users/count/.codex/generated_images/01a21f2a-9f68-7031-81fb-79c13f097816/exec-8286f360-debc-4c46-b70a-8497949bdde9.png>)

**Dependency.** User-approved checkpoint 1, [Model proportions and clothing](jade-shaun-01-models.md).

## Work and evidence

- [ ] **Match the existing deform skeleton.** Starting with the approved meshes, duplicate Chibi’s deform armature in each master. Compare bone names, hierarchy, rest transforms, scale and axes against assets/characters/chibi_runner.glb (35 joints, 36 clips). Keep animation targets compatible with features/runner/chibi_anim_controller.gd and chibi_pose_modifier.gd.
- [ ] **Bind and refine clothing and hair weights.** Bind and inspect weights at hips, shoulders, knees and elbows. Keep glasses and Shaun’s curl mass rigid to the head. Start with weighted skirt panels and Jade’s lower hair locks; add exportable secondary joints only if the pose tests need them.
- [ ] **Exercise representative movement clips.** Play idle, sprint, jump/land, overhead hang and swim on each character. Inspect skirt against knees, long hair against raised arms, waistcoat against hips and tie against chest. Correct weights before considering clip changes.
- [ ] **Review contact and clipping captures.** Save front and side pose comparisons beside Chibi; feet should plant on the same plane and hands meet equivalent grips. Record Blender version, tested clips and any contact or clipping failures.

## Review record

**Review decision, 2026-11-28.** The player marked this checkpoint as superseded by the [approved Shared Wardrobe fit](wardrobe-01-fit.md). That checkpoint records the shared deform skeleton, fitted clothing and hair, and the sprint and hang checks.
