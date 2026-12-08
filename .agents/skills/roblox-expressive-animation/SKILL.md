---
name: roblox-expressive-animation
description: Author or review Wreck Ball R15 action poses, editable keyframe clips and simple full-body playback in the approved Exaggerated Arcade Action style. Use for Normal Strike, Dash and Power Strike animation work; not gameplay simulation changes.
---

# Wreck Ball expressive animation

Read `docs/presentation/animation-direction.md` for the approved poses, provisional timing, reference artwork and historical experiment status. Follow `AGENTS.md` and `roblox-characters-animation` for project boundaries and playback mechanics. This skill applies to player R15 avatars; Arcade Ace artwork does not replace player appearance.

## Authoring

- Use one full-body clip per action. Let the hips, waist, torso and shoulders rotate naturally and let the legs support an athletic stance. Prioritize expressive motion over preserving lower-body locomotion poses during short actions.
- Normal Strike is a forehand smash lasting approximately 0.24 seconds: compact anticipation, fully extended striking arm through the main swing, a natural cross-body follow-through and quick recovery. Keep the paddle grip and silhouette readable. Use the same clip while stationary or moving; follow the documentation's pose table for the starting keys.
- Apply the same full-body production approach to Dash, Power Strike Activate and Power Strike Strike where appropriate. Activate is an attempt; an empowered Strike follows valid manual gameplay action, not automatic activation success. Preserve the documented timeout behavior.
- Start with a few simple, editable R15 keyframes in Studio's Animation Editor or a local KeyframeSequence. Preserve the editable local source and identify the rig/clip so the developer can inspect the poses and play them directly in Studio. Add keys only to improve motion, grip or transitions.
- Avoid separate stationary/moving variants, additive systems and complex animation graphs at this stage. Minor visual foot sliding during short actions is acceptable.

## Playback boundaries

Use an appropriate Action priority and short blend-in/out transitions for non-looping actions. Temporarily override locomotion visually on the authored joints while normal locomotion continues underneath; release influence promptly so the current locomotion resumes without waiting for a footfall. Keep existing eligibility and interruption rules.

Movement and controls remain uninterrupted. Visual joint posing must not add movement locks, root motion that changes authoritative position, new gameplay recovery periods, or changes to strike timing, range, cooldowns, Ball physics, prediction or reconciliation. Animation markers can synchronize presentation, not validate hits. Load networking/prediction guidance only if an explicitly approved task reaches those systems.

## Lightweight iteration and delivery

For an early pose iteration, provide the editable local clip and a short account of what changed and what the developer should inspect. Check only what is needed to catch a concrete defect: for example duration, arm extension, grip, natural body rotation or recovery. Do not automatically record videos, generate exhaustive screenshot analysis or run unrelated verification.

Distinguish authored/edited clips from documented targets. Do not claim a historical upper-body preview is a completed full-body animation. Runtime integration still needs relevant playback/interruption, character lifecycle and local/remote checks. Do not upload production animations, publish experiences or advance milestones without developer approval.
