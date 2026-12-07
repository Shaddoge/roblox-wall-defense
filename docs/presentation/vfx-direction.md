# Prototype gameplay VFX direction

Status: presentation guidance, not a new gameplay milestone or implementation requirement. Existing gameplay documentation controls mechanics and timings.

## Normal Strike
Play immediate eligible swing feedback, including misses. Use a short paddle trail or simple geometric arc/streak. Show contact flash only for actual predicted/confirmed contact; distinguish and reconcile provisional outcomes.

## Dash
Cyan/blue streaks or a short Trail aligned with movement. Do not change movement physics to support the effect.

## Power Strike
Inspired by the capture-and-release readability of Omega Strikers' Core Flip, adapted to Wreck Ball.

1. Activation: short gold burst/disc around the player even when the ball is outside strike range.
2. Successful capture: distinct ball-stopping/containment cue on valid predicted or confirmed contact; not simply the activation cue.
3. Hold: unobtrusive persistent gold highlight or geometric field while the ball is held. No orbiting arrows or implied automatic redirect.
4. Manual empowered release: stronger paddle contact flash and distinguishable projectile trail. Clear when the empowered state ends per actual gameplay rules.
5. Miss/rejection/reset: remove invalid persistent visuals and follow the existing ability lifecycle. Do not require world-space instructional text as final feedback; replace prototype text only when equivalent readable feedback exists.

## Arena
Short wall-hit flash, simple geometric damage/destruction effects and readable elimination feedback are future presentation tasks. Effects must not alter wall health, arena contraction or collision.

## Implementation guardrails
Prefer native Trails, Beams, Highlights, noncolliding visual primitives and low-count particles with reviewed textures. Separate local predicted feedback from authoritative confirmation, deduplicate one-shots, avoid replay during resimulation, and clean up on lifecycle transitions. Keep ball and opponent visibility, mobile performance and existing network contracts intact. No generic VFX framework or external asset packs without approval.
