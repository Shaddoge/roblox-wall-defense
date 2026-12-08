---
name: roblox-toon-vfx
description: Design, produce or review Wreck Ball stylized gameplay VFX, reusable effect textures, mesh layers and timing. Use for strikes, Dash, ball energy, wall impacts and scoring feedback; complements native implementation and prediction skills without defining gameplay or a new effects framework.
---

# Wreck Ball toon VFX

## Define the effect

Read [VFX direction](../../../docs/presentation/vfx-direction.md), the [Art Bible](../../../docs/presentation/art-bible.md) and task-relevant local references. The current written Power Strike clarification supersedes old capture/held/release annotations in concept images. Read the gameplay contract and existing presentation hooks when implementing; do not infer state transitions from art. Omega Strikers is artistic inspiration, not a source of assets to reproduce.

Describe the gameplay cue, viewer distance, palette, directional shape, layers, timing and cleanup condition before production. Keep a clear intensity hierarchy: ordinary swing/contact < empowered contact < scoring payoff. Distinguish exposed-goal vulnerability from actual scoring. Cut-ins, cosmetic goal explosions and victory styles remain deferred polish.

## Shape and layer

- Prefer sharp tapered streaks, exaggerated crescents, compact starbursts, expanding rings, energy ribbons, controlled lightning accents and chunky fragments. Use strong value contrast and short, deliberate motion rather than particle density.
- Give each layer a job: brief anticipation when appropriate, peak flash/contact shape, directional body, then restrained secondary decay. Keep the Ball, opponents and arena boundaries readable throughout.
- For Strike effects, follow the [forehand storyboard and pose targets](../../../docs/presentation/animation-direction.md#normal-strike-forehand-storyboard). Accent the fast cross-body swing with a broad horizontal arc. Keep attempt and contact cues distinct, and review the effect alongside the R15 motion at gameplay distance.
- Use the state-specific palette and behavior in VFX direction. An eligible attempt may give immediate local feedback; contact feedback requires a predicted or confirmed interaction. Activation must read even outside Ball range. Stationary energy has no movement trail; timeout dissipates it without a swing/contact effect. Only Activate and Strike are required Power Strike authored animations.
- Avoid photorealistic smoke, elaborate magical circles, excessive bloom and persistent clutter. Outlines and cel shading are selective tools, not requirements for every layer.

## Choose the simplest production route

Use ParticleEmitters, Beams, Trails, Attachments, Highlights where justified, lightweight noncolliding mesh layers and existing tween/presentation utilities. Load `roblox-world-building` and relevant `roblox-performance` guidance for implementation; use `roblox-geometric-presentation` for simple native placeholders. Load `roblox-characters-animation` only for animation integration.

Start with reusable static white/grayscale masks when runtime tinting suffices; use authored colors when necessary for the toon shape. The [reusable asset kit](../../../docs/presentation/vfx-direction.md#reusable-asset-kit) lists proposed categories. Use [asset naming](../../../docs/presentation/asset-naming-convention.md) and [resolution budgets](../../../docs/presentation/asset-resolution-guide.md), with editable sources separate from runtime exports.

Consult `roclicks-vfx-reference` selectively for layer/value design, graphic textures, motion, mesh layers or flipbook comparison. It is an adapted supporting reference, not the source of Wreck Ball's art direction or runtime architecture.

Consider procedural texture drawing when it yields clean graphic shapes; dependencies and bundled scripts still require review and applicable approval. Choose flipbooks only when static textures and native motion cannot express the effect. Check cells, padding, transparency and actual playback rather than judging the sheet alone. Use Blender selectively for crescent/ring/swirl meshes or rendered flipbooks; load `roblox-low-poly-arcade` and the existing Blender workflow. Blender is unnecessary for simple effects. Do not assume its shader graphs transfer into Roblox.

## Integrate without changing gameplay

Use existing prediction/presentation hooks. Load `roblox-client-prediction` and `roblox-networking` when modifying synchronization. Track attempt, provisional outcome, confirmation and rejection; deduplicate confirmations, suppress replayed one-shots and cancel or correct persistent effects on rejection or state exit. Clean up on completion, timeout, reset, elimination, respawn and session termination.

VFX never determines damage, contact, cooldowns or ability eligibility. Animation markers synchronize presentation only. Preserve authoritative collision and strike validation; do not add remotes or adopt an external Emit/Build framework merely because a skill suggests them. Keep Rojo-managed implementation on disk, following repository-required skills and checks.

## Verify visually

Inspect several moments across anticipation, peak and decay, both close up and from the actual gameplay camera. Check direction, silhouette and color/value separation against the reference, plus low graphics settings and mobile screen readability. Check moving actors and Ball tracking in actual gameplay. Technical validity is not artistic approval: show lightweight previews for developer feedback before finalization or uploads.

Verify overlapping effects at intended concurrency, transparency overdraw, particle/mesh counts and cleanup; measure performance with the existing performance skill. For prediction/replication changes, test multiple clients and simulated latency, including rejection and reset. Report what was observed and what remains untested. Follow the asset registry and existing upload/ownership approvals; this skill grants no production or publishing authorization.
