---
name: roblox-client-prediction
description: Diagnose and improve responsive server-authoritative Roblox real-time gameplay using client prediction, deterministic projectile simulation, lag compensation, timestamped reconciliation, ability capture/release, dynamic physics modifiers, power-ups, and multi-client latency testing. Use for rubberbanding, delayed strikes, dash interceptions, desync, prediction rejection, stale ball updates, or unresponsive abilities. Not for routine HUD, persistence, or generic performance work.
---

# Roblox client prediction

## Workflow
1. Read only relevant repository architecture, gameplay rules, shared simulation, input handlers, server validators, client prediction/reconciliation and existing tests. Identify current authority, clock, history, message reliability and lifecycle contracts. Do not assume an old plan is implemented.
2. Trace input through local feedback, prediction, server validation, authoritative result and reconciliation. Correlate by request ID, actor, round/rally epoch and state revision. Separate prediction failure from late confirmation, server refusal, conflicting action and rendering artifacts. Measure before tuning.
3. Preserve server authority for shared outcomes, resource/cooldown decisions, possession, damage and elimination. Client intent and position/time claims require validation. Predict reversible local feedback immediately; predict gameplay only with a reproducible, reversible contract. Never accept client-declared outcomes as truth.
4. Use explicit simulation time (not send time) and consistent tick/collision sampling. Reconcile at equivalent times; avoid double advancement. Reuse shared deterministic step functions and configuration, including historical speed tiers and geometry. Acknowledge specific requests; adopt fresh baselines and replay only compatible unresolved inputs. Process genuinely newer authoritative events; discard obsolete epoch/revision effects. Do not install a full rollback framework unless evidence and approval justify it.
5. Keep rendered offsets cosmetic. Contact uses actual modeled state; minimize visible-vs-simulated disagreement. Smooth only real visual corrections; avoid blending through walls or committed goals. Deduplicate effects on confirmation/replay and clean up every transient state at lifecycle boundaries.
6. For abilities with activation, capture, hold and release, trace each stage separately. Check for waiting on network acknowledgement, accidental local gating, pending-input loss and resource-state disagreement. Distinguish immediate predicted activation from confirmed success. Explicitly handle rejected/expired/conflicting requests and release-before-acknowledgement. Never invent gameplay rules to make prediction easy.
7. Evaluate bounded rewind, timestamp admission, movement claims, cooldown scheduling and commit barriers. Do not enlarge radius, tolerance or rewind limits to mask synchronization defects. Report unsupported latency and fairness trade-offs. Native Roblox Server Authority is distinct from custom authority/network ownership; do not migrate without approval.
8. Run baseline and targeted multi-client latency tests; compare local feedback delay, prediction/authority agreement, refusal reason, accepted-state error at matching times, visual settling and duplicate effects. Include jitter, packet loss, low FPS, simultaneous actions, contact near bounces, and reset/round transition. Report only observed test outcomes.

## Extensible simulation (when relevant)
- Keep gameplay-affecting state explicit and reproducible. Distinguish immutable base tuning from effective rules and runtime state; do not read mutable current configuration when replaying historical time. Reuse existing speed-tier and possession contracts.
- For physics-changing abilities or power-ups, identify authoritative activation/expiration times, effect targets, stacking/order rules, and historical state needed for prediction and replay. Apply changes at the same simulation boundary on both sides; represent discrete changes inside a step consistently with collision timing. Do not use wall-clock reads, uncontrolled randomness or hidden mutable state inside shared simulation.
- Reconcile modifier state together with projectile state when it affects the trajectory; unknown or incompatible effects must not be guessed. Separate cosmetic effects from gameplay modifiers. Preserve validated authority over grants, consumption, damage and conflicts.
- Read `references/dynamic-physics-modifiers.md` only when a task touches changing simulation rules, modifiers, power-ups or replay across such events. These are extension criteria, not instructions to build an effect system or change existing gameplay.

## Deliverables
For investigation: confirmed causes with trace and file locations, unknowns, smallest ordered changes, risks, test criteria. Stop for approval when planning is requested or architecture would change. For approved implementation: focused diff, tests actually run, measured before/after, remaining limitations. No unrelated refactors or dependency changes.

## References
Read `references/netcode-sources.md` selectively when a technique/API needs verification. For Wreck Ball, consult the project's current gameplay/architecture docs and the separate `wreck-ball-prediction-brief.md` if present. Project rules override illustrative tuning suggestions, not security or evidence requirements.
