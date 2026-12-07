# Prototype gameplay VFX direction

Status: presentation guidance, not a new gameplay milestone or implementation requirement. Existing gameplay documentation controls mechanics and timings.

Follow [Dynamic Toon Arcade](art-production-policy.md#approved-visual-identity). Use crisp arcs, rings, wedges, starbursts, sparks, streaks and shockwaves with bold silhouettes, dark edge definition and two or three distinct tones where practical. Avoid muddy realism and overly soft particle clouds. Keep effects clean, energetic and brief enough to preserve ball tracking; arena visuals stay quieter than action effects.

## Normal Strike
Play immediate eligible swing feedback, including misses. Use a crisp paddle arc/streak that reinforces the Power Paddle silhouette. A compact starburst or sparks can mark actual predicted/confirmed contact; distinguish and reconcile provisional outcomes. A swing alone does not imply contact.

## Dash
Cyan/blue wedges and streaks or a short Trail aligned with movement. Make direction recognizable through shape as well as color, consistent with the supplied Dash icon. Do not change movement physics to support the effect.

## Power Strike
Inspired by the capture-and-release readability of Omega Strikers' Core Flip, adapted to Wreck Ball.

1. Activation: immediate brief orange/gold burst around the player alongside the Activate animation, even outside stopping range. This communicates an attempt, not successful stopping or an automatic strike.
2. Stopped/energized Ball: orange energy, pulsating rings, inward particles and small stylized lightning accents around the stationary Ball. Keep the approved geometry visible. No directional movement trail while stationary, orbiting arrows or implied automatic redirect. Use an appropriate character ready pose; no separate Capture or Hold authored animation.
3. Successful manual empowered Strike: large golden crescent, sharp contact starburst and directional empowered Ball trail, visibly stronger than Normal Strike. Play the dedicated Strike animation for this action, not automatically on activation.
4. Timeout/no Strike: dissipate orange energy and restore normal moving-ball presentation as the Ball resumes its saved direction at configured effective base speed. No character swing or strike-impact effect; no separate Timeout animation.
5. Miss/rejection/reset: remove invalid persistent visuals and follow the existing lifecycle. Deduplicate prediction/confirmation and do not replay one-shots during resimulation. Do not require world-space instructional text as final feedback; replace prototype text only when equivalent readable feedback exists.

These are clarified targets, not completed effects. [Gameplay rules](../gameplay-rules.md#power-strike-clarification-2026-12-07) own state transitions and configuration; animation timing and markers never determine authoritative outcomes.

## Arena
Short wall-hit starbursts/sparks, simple toon fragments or shockwaves and readable elimination bursts are future presentation tasks. Keep their duration and coverage limited so the ball and arena boundaries remain visible. Arena surfaces and decoration remain cleaner than the action. Effects must not alter wall health, arena contraction or collision.

## Energy Ball and powerups

Keep a bright, readable energy core visible through its trail and nearby bursts. Give normal, fast, captured and empowered presentation distinct silhouettes, trail lengths/patterns or containment cues as well as color; map them to existing gameplay state. Avoid trails or blooms that obscure the core or imply a different collision size.

For future approved powerups, follow the [five-part visual system](art-production-policy.md#powerup-visual-system): icon, world pickup, activation burst, active aura and impact/result effect share one strong color identity and matching shapes. New powerups and effects remain subject to milestone approval.

## Implementation guardrails

Use the project `roblox-toon-vfx` skill for effect production and review; use `roblox-low-poly-arcade` for Blender mesh layers. These complement the existing implementation skills without adding a runtime framework.

Prefer native ParticleEmitters, Beams, Trails, Attachments, Highlights and lightweight noncolliding visual geometry with reviewed textures. Use the optional [Blender workflow](art-production-policy.md#blender-and-mcp-workflow) only where custom effect geometry benefits from external modeling. Separate local predicted feedback from authoritative confirmation, deduplicate one-shots, avoid replay during resimulation, and clean up on lifecycle transitions. Keep ball and opponent visibility, mobile performance and existing network contracts intact. No generic VFX framework or external asset packs without approval.

## Reusable asset kit

Proposed categories for future approved production: crescent slash (`wb_vfx_slash_crescent`), impact starburst (`wb_vfx_impact_starburst`), shockwave ring (`wb_vfx_shockwave_ring`), speed streak (`wb_vfx_speed_streak`), lightning accent (`wb_vfx_energy_lightning`), fragment (`wb_vfx_energy_fragment`), swirl (`wb_vfx_energy_swirl`), ball trail (`wb_vfx_ball_trail`) and soft glow (`wb_vfx_soft_glow`). Prefer reusable static white/grayscale transparent shapes with configurable colors; add short flipbooks only where justified. Follow the [resolution guide](asset-resolution-guide.md) rather than external default sheet sizes. No assets in this proposed kit have been generated by the skill-preparation task.
