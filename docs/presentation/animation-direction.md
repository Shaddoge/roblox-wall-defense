# Wreck Ball animation direction

Status: **Exaggerated Arcade Action** is the approved project-wide direction. Animation authoring and runtime integration are deferred; retain the approved direction for later work.

Players retain their own Roblox R15 avatar models. Arcade Ace is the canonical UI and promotional illustration character only; its face, outfit, outlines and cel shading do not prescribe player appearance. Consistent gameplay animations, equipment, VFX and audio establish the game's identity across avatars. This records presentation direction, not a claim that a custom animation set is implemented.

Exaggerated Arcade Action complements [Dynamic Toon Arcade](art-production-policy.md#approved-visual-identity). Use fighting games for expressive attacks and quick recovery, table tennis for forehand snap and torso rotation, tennis for extension and wide arcs, and Omega Strikers for athletic arcade presentation and clean strike effects. Use these as movement references. Author original Wreck Ball poses.

## Pose and timing workflow

Lead action with the torso, waist and shoulders. Use body lean, weight shifts and the free arm to make direction and force readable. Keep normal R15 proportions and extend limbs through natural joint rotations. Exaggerate pose differences, arcs and acceleration while keeping anticipation compact and recovery quick. Preserve the paddle's recognizable silhouette and grip.

Prefer Roblox Studio's Animation Editor for initial R15 work. Block the strongest silhouette first, then establish roughly **4–6 meaningful poses** for a quick action. Choose interpolation and acceleration deliberately so the motion snaps into the action pose. Add keys where they correct an arc, grip, joint rotation or transition. Retain default Roblox locomotion until approved replacements are ready.

Codex and Claude can author initial R15 clips from approved storyboards and preserve editable keyframes for direct developer inspection in Studio. Start with a simple local clip rather than a rendered review package. The developer owns artistic approval before production authoring or release. Use Normal Strike to evaluate this workflow before starting the other core clips. See the [expressive animation skill](../../.agents/skills/roblox-expressive-animation/SKILL.md) for the authoring workflow.

## Full-body action playback

Use one expressive full-body animation per action. Natural hips, waist, torso, shoulders, arms and an athletic leg stance take priority over preserving the lower-body locomotion pose throughout a short action. Normal Strike uses the same clip while stationary or moving. Apply the same simple full-body approach to Dash, Power Strike Activate and Power Strike Strike where appropriate; no stationary/moving variants, additive systems or complex animation graphs are required at this stage.

Play non-looping action clips at an appropriate Action priority, temporarily overriding locomotion visually on the authored joints. Keep ordinary locomotion running underneath and use short blend-in and blend-out transitions so it becomes visible immediately as the action releases its influence. Start with roughly 0.02–0.04 s fades and adjust only for visual responsiveness; do not delay action eligibility or add a recovery lock. Retain existing action interruption and eligibility rules. Minor foot sliding during these very short actions is acceptable.

Full-body posing is presentation only: character movement and controls continue uninterrupted. Do not anchor the character, lock movement, change authoritative position through root motion, or change strike timing, range, cooldowns, Ball physics, client prediction or reconciliation. Hip rotation and leg stance are visual joint poses, not displacement of the gameplay root.

## Core authored animation library

| Asset name | Direction | Provisional visual timing |
| --- | --- | --- |
| `wb_anim_paddle_idle` | Athletic ready stance with a slightly lowered center of gravity, relaxed dominant-side grip and restrained torso motion | 2–3 s loop |
| `wb_anim_paddle_walk` | Purposeful steps, subtle upper-body motion, steady grip and free-arm counterbalance | 0.7–1.0 s loop |
| `wb_anim_paddle_run` | Athletic stride, visible forward lean and shoulder drive, stable grip and clear travel direction. Match playback to movement speed. | 0.5–0.7 s loop |
| `wb_anim_strike` | One full-body forehand smash with natural hip/waist/torso rotation, athletic legs, full striking-arm extension and cross-body follow-through | Approximately 0.24 s |
| `wb_anim_dash` | Explosive lean in the configured dash direction, low athletic posture, expressive shoulders and a secure grip. Return quickly to locomotion. | Match the configured Dash duration |
| `wb_anim_power_strike_activate` | Sharp shoulder-led brace with the paddle ready and immediate gold/orange feedback even outside Ball range | 0.15–0.25 s |
| `wb_anim_power_strike_strike` | Escalated Normal Strike with more torso rotation, body lean and forceful follow-through, while retaining full extension and fast recovery | 0.25–0.40 s |

Treat these as visual starting points. Adjust them after reviewing motion and responsiveness in Studio. Gameplay timing comes from existing gameplay rules and configuration.

## Normal Strike forehand storyboard

Use the [approved swing storyboard](../../assets/references/animation/wb_ref_animation_storyboard.png) as the primary movement reference. Its amplified Strike row establishes the wind-up, wide sweep and cross-body finish. The sequence below scales that movement to Normal Strike timing and emphasis. The prior vertical paddle lift was a size and grip fixture.

| Pose | Provisional time | Direction |
| --- | ---: | --- |
| Ready | 0.00 s | Hold the paddle naturally on the dominant side. Set a relaxed athletic stance with bent knees and balanced hips. |
| Anticipation | 0.03 s | Coil the hips, waist, torso and shoulders naturally. Shift visual weight through the legs, extend the striking arm outward and behind the body, and open the free arm for balance. |
| Smash / Contact | 0.07 s | Uncoil the hips and torso into the strongest silhouette. Drive a broad, mostly horizontal sweep with the shoulder and waist. Fully extend the striking arm without hyperextension and lean forward slightly. |
| Follow-through | 0.12 s | Continue naturally across the body as the hips and torso finish rotating. Let the legs support the athletic stance and bend the striking arm as the paddle reaches the opposite side. |
| Recovery | 0.24 s | Return quickly to ready or locomotion. Keep the end pose brief enough for responsive repeated actions. |

The smash should read as a fast fighting-game attack performed with a paddle. Use a wide cross-body trajectory and strong counterbalance. Avoid a bent-elbow contact, vertical lift, isolated wrist flick or short poke. Use the provisional **3.5-stud Extended Arcade Striker** for grip and readability review. Coordinate the broad white/light-blue sweep with the accent pose and reserve contact feedback for the contact outcome. See [Normal Strike VFX](vfx-direction.md#normal-strike).

These pose times describe visual accents, not authoritative contact or strike windows. Fade quickly back to the current locomotion at the end of the approximately 0.24-second clip; do not wait for a particular footfall or introduce a gameplay recovery period.

### Animation work deferred

As of 2026-12-09, animation authoring and runtime integration are deferred. The earlier upper-body preview was superseded by the full-body direction. Its local clips, pose-generation script, screenshots and recordings are excluded from this commit snapshot; no current animation asset or completed full-body implementation is claimed. Retain the approved storyboard and pose targets above for the next authorized iteration. No animation asset was uploaded.

## Power Strike presentation

Power Strike requires only **Activate** and **Strike** as dedicated authored animations. Activate must work whether or not stopping succeeds. Strike plays on the player's valid manual empowered strike, never automatically after activation. The brief stopped/energized Ball uses gameplay state, VFX and an appropriate ready pose; no separate Capture, Hold or Timeout animation is required. Timeout has no swing or strike-impact effect. This supersedes earlier wording that treated capture/hold/release as separate required animation assets.

The [supplied animation key-pose sheet](../../assets/references/animation/wb_ref_animation_arcade_ace_concept.png) illustrates Normal Strike, Dash, Power Strike Activate and Power Strike Strike, plus the stopped Ball state. On no-strike expiry, the approved presentation dissipates the energy as the Ball resumes travel in its saved direction at the configured effective base speed. Show no swing or impact. The [gameplay clarification](../gameplay-rules.md#power-strike-clarification-2026-12-07) owns the behavior. The [Art Bible](art-bible.md#power-strike-animation-correction-2026-12-07) records the reference and Figma status.

## Responsiveness and review

- Start local presentation immediately for eligible actions. Use full-body Action playback with short fades, preserve prediction/reconciliation, and retain existing interruption rules for repeated inputs, state exit and respawn. Keep visual anticipation and recovery separate from gameplay eligibility.
- Eligible swings and ability activation should feel immediate; a miss still plays attempt feedback. Successful stopping is distinct from an activation attempt. Do not predict an empowered strike merely because activation succeeds. Synchronize stationary energy, manual strike and timeout presentation to their gameplay states; deduplicate confirmation/reconciliation effects and clean up persistent energy on state exit or rejected prediction.
- Keep stance and rotation visual. Preserve authoritative position, movement, hitboxes, strike range, cooldowns, Ball physics and validation. Use markers for VFX or audio synchronization only.
- Keep animation IDs configurable; use placeholders until approved assets exist. Verify ownership for the game's publishing identity; publishing requires approval.
- For early iterations, provide a simple editable local clip and let the developer inspect its keys and playback directly in Studio. Briefly check duration, natural full-body motion, paddle grip and quick locomotion return where needed. Do not automatically record videos, generate exhaustive screenshot reviews or run unrelated verification. Broaden checks only for a concrete issue or requested integration; local/remote playback and lifecycle validation remain necessary when implementing runtime animation. Require developer visual approval before finalizing production animation.

Deferred categories include goal celebrations, victory and defeat, elimination reactions, cosmetic emotes and character cut-ins.
