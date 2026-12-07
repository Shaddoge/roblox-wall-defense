# Prototype gameplay VFX direction

Status: presentation guidance, not a new gameplay milestone or implementation requirement. Existing gameplay documentation controls mechanics and timings.

Follow [Dynamic Toon Arcade](art-production-policy.md#approved-visual-identity). Use crisp arcs, rings, wedges, starbursts, sparks, streaks and shockwaves with bold silhouettes, dark edge definition and two or three distinct tones where practical. Avoid muddy realism and overly soft particle clouds. Keep effects clean, energetic and brief enough to preserve ball tracking; arena visuals stay quieter than action effects.

## Normal Strike
Play immediate eligible swing feedback, including misses. Use a crisp paddle arc/streak that reinforces the Power Paddle silhouette. A compact starburst or sparks can mark actual predicted/confirmed contact; distinguish and reconcile provisional outcomes. A swing alone does not imply contact.

## Dash
Cyan/blue wedges and streaks or a short Trail aligned with movement. Make direction recognizable through shape as well as color, consistent with the supplied Dash icon. Do not change movement physics to support the effect.

## Power Strike
Inspired by the capture-and-release readability of Omega Strikers' Core Flip, adapted to Wreck Ball.

1. Activation: short gold/orange burst, ring or wedges around the player even when the ball is outside strike range. This communicates an attempt, not successful capture.
2. Successful capture: distinct ball-stopping/containment cue on valid predicted or confirmed contact; not simply the activation cue.
3. Hold: restrained persistent gold containment ring or highlight while the ball is held, visually distinct from the brief capture burst. No orbiting arrows or implied automatic redirect.
4. Manual empowered release: stronger paddle starburst or shockwave and a distinct gold/orange projectile trail. Clear when the empowered state ends per actual gameplay rules.
5. Miss/rejection/reset: remove invalid persistent visuals and follow the existing ability lifecycle. Do not require world-space instructional text as final feedback; replace prototype text only when equivalent readable feedback exists.

## Arena
Short wall-hit starbursts/sparks, simple toon fragments or shockwaves and readable elimination bursts are future presentation tasks. Keep their duration and coverage limited so the ball and arena boundaries remain visible. Arena surfaces and decoration remain cleaner than the action. Effects must not alter wall health, arena contraction or collision.

## Energy Ball and powerups

Keep a bright, readable energy core visible through its trail and nearby bursts. Give normal, fast, captured and empowered presentation distinct silhouettes, trail lengths/patterns or containment cues as well as color; map them to existing gameplay state. Avoid trails or blooms that obscure the core or imply a different collision size.

For future approved powerups, follow the [five-part visual system](art-production-policy.md#powerup-visual-system): icon, world pickup, activation burst, active aura and impact/result effect share one strong color identity and matching shapes. New powerups and effects remain subject to milestone approval.

## Implementation guardrails
Prefer native Trails, Beams, Highlights, noncolliding visual primitives and low-count particles with reviewed textures. Separate local predicted feedback from authoritative confirmation, deduplicate one-shots, avoid replay during resimulation, and clean up on lifecycle transitions. Keep ball and opponent visibility, mobile performance and existing network contracts intact. No generic VFX framework or external asset packs without approval.
