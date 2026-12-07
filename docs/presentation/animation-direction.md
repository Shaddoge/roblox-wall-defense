# Prototype animation direction

Status: planned presentation direction. Do not interpret this as completion or authorization to advance the roadmap.

Players retain their own Roblox R15 avatar models. Arcade Ace is the canonical UI and promotional illustration character only; its face, outfit, outlines and cel shading do not prescribe player appearance. Consistent gameplay animations, equipment, VFX and audio establish the game's identity across avatars. This records presentation direction, not a claim that a custom animation set is implemented.

Follow [Dynamic Toon Arcade](art-production-policy.md#approved-visual-identity) through strong action poses and clear directional motion that read across player avatars at gameplay distance. Keep the chunky signature Power Paddle recognizable during both normal and Power Strike actions; avoid realistic sports-equipment styling. These are visual targets, not a character-rig or gameplay change.

Use R15 and retain default Roblox locomotion until custom production animations are appropriate. Prefer functional Roblox Studio Animation Editor animations before external tools. Victory, defeat, goal celebrations and character cut-ins remain deferred polish.

## Core authored animation library

| Asset name | Direction |
| --- | --- |
| `wb_anim_paddle_idle` | Shared equipped idle/ready posture |
| `wb_anim_paddle_walk` | Shared equipped walk; default locomotion retained initially |
| `wb_anim_paddle_run` | Shared equipped run; default locomotion retained initially |
| `wb_anim_strike` | Fast directional paddle swing and clear follow-through |
| `wb_anim_dash` | Athletic movement pose with readable directional lean |
| `wb_anim_power_strike_activate` | Quick athletic brace, paddle ready; immediate gold/orange activation feedback regardless of Ball proximity |
| `wb_anim_power_strike_strike` | Explosive full-body swing, greater torso rotation/follow-through than Normal Strike; golden directional arc, contact feedback and empowered trail |

Power Strike requires only **Activate** and **Strike** as dedicated authored animations. Activate must work whether or not stopping succeeds. Strike plays on the player's valid manual empowered strike, never automatically after activation. The brief stopped/energized Ball uses gameplay state, VFX and an appropriate ready pose; no separate Capture, Hold or Timeout animation is required. Timeout has no swing or strike-impact effect. This supersedes earlier wording that treated capture/hold/release as separate required animation assets.

The [supplied animation key-pose sheet](../../assets/references/animation/wb_ref_animation_arcade_ace_concept.png) is a visual reference for this correction, not production animation, finalized turnarounds or a playable Arcade Ace model. The brief-stop panel is a state illustration, not a fifth core action animation. Normal Strike, Dash, Power Strike Activate and Power Strike Strike are the primary action poses. See the [gameplay clarification](../gameplay-rules.md#power-strike-clarification-2026-12-07) for configured stopping/expiry rules and the [Art Bible import status](art-bible.md#power-strike-animation-correction-2026-12-07) for the Figma rate-limit blocker.

- Eligible swings and ability activation should feel immediate; a miss still plays attempt feedback. Successful stopping is distinct from an activation attempt. Do not predict an empowered strike merely because activation succeeds. Synchronize stationary energy, manual strike and timeout presentation to their gameplay states; deduplicate confirmation/reconciliation effects and clean up persistent energy on state exit or rejected prediction.
- Keep animation priorities, blending, interruption and respawn cleanup consistent with the existing character system. Verify local and remote visibility.
- Animation markers may synchronize visual/audio feedback but must not be trusted for authoritative gameplay timing or contact validation.
- Keep animation IDs configurable; use placeholders until approved assets exist. Verify ownership for the game's publishing identity; publishing requires approval.
