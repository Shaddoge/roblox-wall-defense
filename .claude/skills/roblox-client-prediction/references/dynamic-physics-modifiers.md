# Dynamic physics modifiers and prediction

Use only when relevant to changing simulation rules, power-ups or ability-state transitions. This is a design/review checklist, not a required framework or Roblox-specific API prescription.

## Start with the existing implementation
- Identify which inputs the shared simulation reads: projectile state, effective tuning, court geometry, collision shape, possession, clock/tick and events. Distinguish base configuration from runtime state. Prefer pure simulation functions over hidden reads of services, wall-clock time or globally mutable config.
- A speed tier or possession change is already a useful test of dynamic simulation rules. Make the existing behavior correct before generalizing.
- Keep only the historical data needed to reconstruct supported actions. A complete snapshot per tick, a versioned configuration plus events, or existing course history may suffice depending on the project. Do not require a generic modifier manager, ECS, full-world rollback or new networking protocol unless justified and approved.

## When a new modifier is actually approved
- Define affected state: speed, acceleration, radius, restitution, collision masks, geometry, strike reach, possession, etc. Cosmetic effects never change authoritative contact.
- Define target and lifetime (player/projectile/round), authoritative activation and expiration simulation time, ordering relative to contacts, replacement/stacking, limits and cancellation. Specify what happens if a target is removed or a round ends. Do not infer these rules from the effect name.
- Validate grant, activation, resource consumption, input time and target server-side. Never trust client-supplied modifier strengths, hit outcomes, RNG results or possession.
- If randomness is required, use authoritative outcomes or reproducible seeded randomness with explicit state/order where prediction is justified. Unknown outcomes must remain provisional or await authority; deterministic simulation alone cannot predict unseen inputs.
- Effective rules should be derived from the applicable base configuration and active effects at simulation time. Prefer shared, stable ordering and explicit clamping where rules require it. Do not silently stack or compound effects.
- Carry enough authoritative state or revision-linked events for a client to reconstruct the correct trajectory and collision geometry. Reuse existing epoch/revision/request identifiers. Add identifiers only when needed. Reconcile physics-affecting state with the ball at the same time, not independently using the current settings.
- Replay crossing activation, expiration, speed checkpoints, captures or geometry changes must apply those transitions once, in the agreed order. Handle collision events at precise time or a defined tick boundary. If required history is missing, use the explicit supported rejection/resync policy, not present-time guessing.
- Irreversible gameplay outcomes (damage, reward, elimination) stay authoritative. Respect commit barriers and conflicting actions; never retroactively erase an accepted outcome without an approved policy. Separate prediction-safe presentation and deduplicate effects after replay.

## Test matrix (select applicable cases)
- Baseline without modifiers remains unchanged; client and server produce equivalent outcomes from equivalent state and inputs (within agreed numeric precision).
- Apply/expire an effect immediately before, on, and after a contact or simulation step. Replay an input spanning the transition. Include high speed swept collisions, corners and changed collision radius/geometry if relevant.
- Overlapping effects and ties follow an explicit ordering; verify no accidental double application, stacking or missed expiry.
- Capture, hold and release interact with modifiers according to approved rules; pending input, refusal, stale messages and late acknowledgement do not leave phantom modifiers or possession.
- Test under latency/jitter and low FPS; compare at the same simulation time, include multiple clients and opposing actions. Verify reset, elimination, disconnect and round transition cleanup.
- Measure corrections, false predictions, expired requests and effect duplication rather than hiding errors with more smoothing or larger tolerances.

## Defer until needed
Do not prebuild multi-ball replication, curve trajectories, random power-up spawning, stacking frameworks, generic ability systems, or full physics rollback. A future feature may require a separate architecture decision. Preserve the project's current approval gate and document only confirmed rules.
