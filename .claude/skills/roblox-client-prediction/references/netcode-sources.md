# Reference reading

Primary Roblox sources:
- https://create.roblox.com/docs/projects/server-authority — built-in prediction/rollback model; distinguish native opt-in from custom simulation.
- https://create.roblox.com/docs/projects/server-authority/techniques — conditional visual smoothing (Soccer example), prediction diagnostics and resimulation-safe effects.
- https://create.roblox.com/docs/scripting/security/client-server-boundary — server validation and trust boundaries.
- https://create.roblox.com/docs/physics/network-ownership — client-owned physics and ownership implications.
- https://create.roblox.com/docs/studio/testing-modes — multi-client Studio testing; check current network simulator semantics.

Engine-independent principles:
- https://www.gabrielgambetta.com/client-side-prediction-server-reconciliation.html — input acknowledgement and replay.
- https://www.gabrielgambetta.com/entity-interpolation.html — interpolation trade-offs; do not blindly add delay to predicted interactive projectile.
- https://www.gabrielgambetta.com/lag-compensation.html — historical validation and fairness.
- https://new.gafferongames.com/post/networked_physics_2004/ — predicted physics fundamentals.

Community reference, not a dependency:
- https://devforum.roblox.com/t/server-authoritative-soccer-system/3454547 — community soccer example with prediction and lag compensation; inspect license/current code before reuse.

Use current official documentation for API behavior. Do not infer Blade Ball, Death Ball or Omega Strikers proprietary netcode from player observations. This skill is an original workflow, not a tested middleware package.
