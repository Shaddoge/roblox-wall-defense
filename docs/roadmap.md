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
- [ ] **0.2 — Classic Defense 1v1.** Opposite territories, wall lives, self-damage and elimination; local test match flow. Acceptance tests C-1 to C-11 in [gameplay-rules.md](gameplay-rules.md); plan in [architecture.md](architecture.md#classic-defense-1v1-02-approved-plan-2026-12-05). One step per review:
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
- [ ] **0.4 — FFA ← current.** Four-player validation, then three-player fairness and layout; survivors keep state and eliminated walls become neutral. Acceptance tests F-1 to F-11 in [gameplay-rules.md](gameplay-rules.md); plan in [architecture.md](architecture.md#ffa-04-approved-plan-2026-12-05). One step per review:
  - [x] 1. Plan, decisions and acceptance tests in the docs.
  - [x] 2. Ball rule: N sides in `BallSimulation`.
  - [x] 3. One four-side FFA Court model for both modes (one Wall with 2 HP, or three Panels with 1 HP) and `CloseTerritory` in `Court`.
  - [x] 4. `DefenseRules` for 3 to 4 Participants: closing the eliminated side, relaunch, credit.
  - [x] 5. Test Match Player count in config; eliminated Players kept out of play.
  - [ ] 6. Feedback for N sides, including the launch direction arrow and slow first launch.
  - [ ] 7. Four-player Studio playtest of F-1 to F-9.
  - [ ] 8. Three-player layout and fairness (F-10).
- [ ] **0.5 — Experimental mechanics.** Evaluate parry, empowered strike, ball speed changes and mobile aiming.
- [ ] **0.6 — Scaling.** Validate 5 to 8 Participants and alternate geometry; tune pacing and readability.
- [ ] **0.7 — Arena integration.** Register the real modes, queue and Rewards; practice while queued; Free Battle design; disconnect and requeue; repeated and isolated Sewdssions. Also: site the Arena near the Lobby with spectator walls, opaque low and half transparent high (see [gameplay-rules.md](docs/gameplay-rules.md#future-arena-spectator-view-2026-12-05-for-07)).
- [ ] **0.8+ — Presentation and playtesting.** Custom R15 animations, Power Paddle and Energy Ball assets, Cosmetic presentation, onboarding and commercial validation.

## Deferred

Parry, multiple balls, team modes, ranking, final assets, polished animation, shop content and monetization changes, cross-server matchmaking, parties beyond validated requirements, analytics, automated publishing and shared-package extraction, until justified.
