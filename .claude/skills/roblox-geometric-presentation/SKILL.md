---
name: roblox-geometric-presentation
description: Build or review simple Roblox-native geometric icons, graybox models, HUD visuals and lightweight gameplay VFX without generated illustrations, external design tools or unnecessary asset uploads. Use for prototype presentation, not unrelated gameplay, networking, or final art production.
---

# Roblox geometric presentation

## Purpose

Make prototype gameplay clear and cohesive with basic shapes, color, motion and existing engine primitives. Prefer replaceable visuals over art-dependent logic. This is a reusable presentation skill, not a new runtime framework or a requirement to redesign existing UI.

## Before changing anything

- Read the applicable AGENTS.md, current milestone, presentation policy and gameplay contract. The project and approved decisions take precedence.
- Inspect existing components, models, input bindings, events and style tokens; reuse them rather than creating duplicate systems.
- Use the existing UI framework. In a Fusion project, compose native instances through the installed Fusion version; verify its API. Do not introduce a framework or dependency just for visuals.
- For UI-specific, physics-specific, animation, or performance concerns, use the relevant existing skills only as needed.
- Read [native-recipes.md](references/native-recipes.md) for practical construction details, or [verification.md](references/verification.md) for playtest checks. Do not load both by default for trivial tasks.

## Visual construction

- Use a small, consistent set of silhouettes: lines, chevrons, circles, discs, rounded rectangles, wedges and simple combinations. Prefer two or three strong shapes over busy compositions.
- For HUD icons, compose Frames, Rotation, UICorner, UIStroke and UIAspectRatioConstraint as appropriate. Keep glyphs independent of input hitboxes, cooldown indicators and layout. Do not pretend a plain UIStroke supports partial perimeter progress; reuse the existing progress implementation or verify an appropriate solution before changing it.
- For 3D props, use Parts, blocks, balls, cylinders, wedges and Models with sensible pivots. Use simpler collision proxies independent of visual geometry. Avoid CSG, EditableMesh or imported meshes unless the task actually requires them.
- For effects, prefer short native Trails, Beams, Highlights, simple expanding discs, geometric streaks or low-count ParticleEmitters using reviewed textures. Do not invent asset IDs or introduce external art by default.
- Use strong silhouette and value contrast, consistent spacing, and limited accents. Do not rely on color alone to distinguish important states.
- Avoid decorative gradients, heavy neon, excessive particles, and unnecessary UI elements. No Figma requirement. Do not generate artwork unless the developer explicitly requests it.
- Keep geometry and asset references replaceable; follow existing naming and configuration patterns. Do not build a general-purpose icon renderer or effects framework for one or two assets.

## Gameplay and networking boundaries

- Presentation does not own physics, hits, rewards, cooldowns or ability eligibility. Use existing validated or provisional gameplay state and events.
- Respond immediately to eligible local actions where prediction permits. Distinguish an attempted action, a predicted hit, authoritative confirmation and rejection. Do not communicate a successful hit solely because the input fired.
- Ensure confirmations do not duplicate locally played effects. Resimulation must not replay one-shot effects; persistent effects must reconcile and stop when state changes or is rejected.
- Keep decorative world geometry outside authoritative collision and spatial queries. For purely visual Parts use CanCollide=false, CanTouch=false and, where appropriate, CanQuery=false; avoid adding mass or anchored welded parts to physical assemblies. Verify the effect does not affect gameplay or network ownership.
- Use animation markers for presentation timing only, not client-authoritative hit validation. Clean up on effect completion, reset, elimination, respawn and session exit.
- Never change a gameplay tolerance or timing to make cosmetic presentation easier.

## Delivery

1. State the intended visual change and which existing components/assets are reused.
2. Implement the smallest scoped change. Keep prototype visuals configurable and accessible.
3. Verify readability at actual on-screen size, relevant device/input modes, and performance where affected. Check local and remote action feedback if networking is involved.
4. Run repository-required checks and report missing Studio/device evidence. Do not publish or import assets without approval.

If the request is only a design discussion, provide a simple construction specification rather than editing code.
