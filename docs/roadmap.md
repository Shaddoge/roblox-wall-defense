# Roadmap

Work through milestones in order, one at a time. The developer moves the **current** marker; do not start a later milestone until the developer approves it. The agent implements each step and the developer reviews the diff. Fun is a human playtest gate.

The inherited template's roadmap, which is complete, lives in the upstream `roblox-arena-template` repository at tag `v1.0.0`. It is not this game's checklist. The infrastructure it built is described in [architecture.md](architecture.md) and [session-rules.md](session-rules.md).

Mechanics and acceptance tests are in [gameplay-rules.md](gameplay-rules.md). Dependencies between milestones may change with developer approval.

- [x] **0.0 — Repository setup.** Create the independent project, verify tooling and the inherited baseline, seed the docs, identify the existing mode and Venue contracts, and plan the Studio-only prototype entry. Stop for developer review before any gameplay.
  - [x] Identity, Rojo and pesde configuration renamed; toolchain and baseline checks run.
  - [x] Documentation and glossary adapted; conflicts with the inherited implementation recorded in [architecture.md](architecture.md).
  - [x] Developer review, and the decisions listed in the setup report.
  - [x] New Roblox experience and place created; its ids are in the README and `servePlaceIds` in `default.project.json` limits Rojo to it.
- [x] **0.1 — Solo Rally.** Graybox return-wall court; one fixed-height ball; reliable ricochets; bat area strike with a directional return; cooldown dash; quick reset; basic feedback; PC and touch controls. No lives or panels, parry, queue integration or polished animation. Acceptance tests R-1 to R-10 in [gameplay-rules.md](gameplay-rules.md).
- [x] **0.2 — Classic Defense 1v1.** Opposite territories, wall lives, self-damage and elimination; local test match flow. Acceptance tests C-1 to C-11 in [gameplay-rules.md](gameplay-rules.md); plan in [architecture.md](architecture.md#classic-defense-1v1-02-approved-plan-2026-12-05). One step per review:
  - [x] 1. Plan, decisions and acceptance tests in the docs.
  - [x] 2. Ball rule: configurable end-wall behavior (Reflect, Miss, owned Wall).
  - [x] 3. Duel Court model and Territories in `Court`.
  - [x] 4. Strike barriers and pending Wall damage in `Court`.
  - [x] 5. Classic Defense rules: Lives, self-damage, elimination.
  - [x] 6. Studio Test Match harness: auto-pair, Countdown, Result, rematch.
  - [x] 7. Feedback: Lives on each Wall, hit flash, result banner, configurable camera shake.
  - [x] 8. Two-client Studio playtest of C-1 to C-10.
  - [x] 9. Server movement history replacing the 16-stud position claim (C-11).
- [x] **0.3 — Breakthrough 1v1.** Three panels, exposed Danger Zone, destruction and elimination rules. Acceptance tests B-1 to B-11 in [gameplay-rules.md](gameplay-rules.md); plan in [architecture.md](architecture.md#breakthrough-1v1-03-approved-plan-2026-12-05). One step per review:
  - [x] 1. Plan, decisions and acceptance tests in the docs.
  - [x] 2. Ball rule: Panels per end wall in `BallSimulation`.
  - [x] 3. Breakthrough Court model and Panels in `Court`.
  - [x] 4. One rules module for both modes (Panels with hits per Panel).
  - [x] 5. Test Match mode in config.
  - [x] 6. Feedback: per-Panel hit flash, broken Panel, Danger Zone strip.
  - [x] 7. Two-client Studio playtest of B-1 to B-11.
- [x] **0.4 — Arenas and Match progression ← current.** Replaces the square FFA design (developer decision, 2026-12-06): a configurable Layout for 2 to 8 Participants (rectangle, then regular polygons with alternating Walls and neutral walls), a Match that contracts through the Layouts as Participants are eliminated with Wall HP kept, Speed Tiers per Round, all running through `ArenaService` as a Wall Defense mode. Acceptance tests L-1 to L-16 in [gameplay-rules.md](gameplay-rules.md); plan in [architecture.md](architecture.md#arenas-and-match-progression-04-approved-plan-2026-12-06). One step per review:
  - [x] 1. Square FFA plan and ball rule, Court and rules for 3 to 4 Participants, Test Match Player count (committed as `8c0ba86`; the neutral-wall closing, relaunch and spectator parts are replaced by the steps below).
  - [x] 2. Layout config and `ArenaLayout` generator for all seven Layouts, with a Studio-only preview and a throwaway Lune validation. No gameplay. (Not yet looked at in Studio: see the step 2 record in [architecture.md](architecture.md#step-2-record-layout-generator-and-preview).)
  - [x] 3. Polygon ball rule in `BallSimulation` (any number of sides, arbitrary normals); the 2-Player rectangle is a 4-gon and must match the current simulation. (Beside the rectangle rule, which step 4 removes; see the step 3 record in [architecture.md](architecture.md#step-3-record-polygon-ball-rule).)
  - [x] 4. `Court` built from a Layout: generated walls and floor, trapezoid and rectangular Territories, containment and dash, client geometry and per-side feedback. (The rectangle rule and the Duel, Breakthrough and FFA Courts are gone; see the step 4 record in [architecture.md](architecture.md#step-4-record-court-built-from-a-layout).)
  - [x] 5. `ArenaService` integration: the narrow hooks, a Wall Defense mode, Studio auto-start; a 2-Player Match played end to end through it. (`RulesId`, `PlaceCharacter`, `Players` and `Eliminate`; `ShowTimer` dropped; see the step 5 record in [architecture.md](architecture.md#step-5-record-wall-defense-through-arenaservice).)
  - [x] 6. Contraction from 8 down to 2: Layout swap during the intermission, persistent Wall HP, clockwise seating, stale-state invalidation. (Built but not yet played in Studio; see the [step 6 record](architecture.md#step-6-record-contraction-from-8-down-to-2).)
  - [x] 7. Speed Tiers: config, `BallSpeedTiers`, absolute ceiling, applied from the next launch or Strike, reset each Round. (Built but not yet played in Studio; see the [step 7 record](architecture.md#step-7-record-speed-tiers).)
  - [x] 8. Latency validation, pacing log and tuning. (Pacing log built. The four-client A/B run at 60 ms each way and 20 ms jitter accepted all 96 predicted hits across 112 matched requests. The separate [paired Panel-change trials](playtest-log.md#2026-12-06-panel-change-timing-in-paired-studio-trials) reproduced four same-course refusals and four intact-Panel acceptances. Open for timing policy review, the 6.5 s goal-to-ball-moving transition and human visual acceptance of the handover. See the [step 8 record](architecture.md#step-8-record-latency-validation-and-pacing-log).)
- [ ] **0.5 — Experimental mechanics.** Evaluate parry, empowered strike (Power Strike at 2.25 times base speed, via a Power Burst; design in [gameplay-rules.md](gameplay-rules.md#future-power-strike-and-power-burst-2026-12-06-for-05-the-parry-milestone)) and mobile aiming (ball speed tiers moved to 0.4).
  - [x] 1. Power Strike speed calculation and config, including Speed Tier caps. No activation or gameplay wiring yet; see the [step 1 record](architecture.md#power-strike-05-step-1-speed-calculation-2026-12-06).
  - [x] 2. Review Power Burst's Energy gain, activation range, control duration, cooldown, expiry and synchronization plan. [Approved for direct implementation](architecture.md#power-burst-05-step-2-proposed-activation-plan-2026-12-06).
  - [x] 3. Capture/release/expiry, server validation and replication, with Studio full-meter fixtures. See the [implementation record](architecture.md#capture-slice-implementation-record-2026-12-06); live activation remains disabled.
  - [x] 4. Match/Practice Energy lifetime and earning, including contraction and exit cleanup. [Verified with three Studio clients](playtest-log.md#2026-12-07-energy-verified-with-three-studio-clients): earned capture/spend, 3-to-2 contraction, winner retention through Results, exit cleanup and fresh Practice/Match ledgers. Local full-Match checks also cover eight Participants down to one.
  - [ ] 5. Fusion activation/status control and Q/gamepad X/touch input; human pacing and latency playtest.
    - [x] Controls, reactive Energy status, pending/refusal feedback and owner/countdown cue. Scripted two-client checks and solo phone/tablet/PC/console screenshots recorded in the [playtest log](playtest-log.md#2026-12-07-power-burst-controls-and-hud).
    - [ ] Ball interaction responsiveness and readability review: investigation report first, then separately approved slices. Scope and goals in the [prediction brief](wreck-ball-prediction-brief.md#scope-decision-2026-12-11-whole-ball-interaction).
    - [ ] Human pacing, aiming and physical touch/controller playtest; tune only after that review. [First feedback](playtest-log.md#2026-12-07-human-power-burst-feedback-responsiveness-unresolved): Burst feels insufficiently responsive; activation versus release delay is being clarified.
    - [x] Implement the approved [cross-platform ability HUD plan](architecture.md#cross-platform-ability-hud-2026-12-07-proposed-awaiting-developer-review) before replacing prototype UI: two bottom-center PC/console slots, circular mobile actions, shared Fusion presentation, placeholder art. Shared placeholders implemented and checked in solo/two-client Studio tests; gameplay/networking unchanged. Final artwork, physical-device input, Largest text and reduced-motion review remain pending.
- [ ] **0.6 — Scaling.** Tune pacing and readability at 5 to 8 Participants and evaluate alternate geometry (the 5 to 8 Layouts themselves are built in 0.4).
- [ ] **0.7 — Arena integration.** The Wall Defense mode, its `ArenaService` hooks and the Studio auto-start are built in 0.4. Remaining: register the real modes, queue and Rewards; practice while queued; Free Battle design; disconnect and requeue; repeated and isolated Sewdssions. Also: site the Arena near the Lobby with spectator walls, opaque low and half transparent high (see [gameplay-rules.md](docs/gameplay-rules.md#future-arena-spectator-view-2026-12-05-for-07)).
- [ ] **0.8+ — Presentation and playtesting.** Custom R15 animations, Power Paddle and Energy Ball assets, Cosmetic presentation, onboarding and commercial validation. Power Burst activation VFX and configurable camera shake are requested presentation work (2026-12-07), not yet built.

## Deferred

Parry, multiple balls, team modes, ranking, final assets, polished animation, shop content and monetization changes, cross-server matchmaking, parties beyond validated requirements, analytics, automated publishing and shared-package extraction, until justified.
