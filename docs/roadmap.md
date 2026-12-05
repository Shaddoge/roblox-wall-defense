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
- [ ] **0.2 — Classic Defense 1v1 ← current.** Opposite territories, wall lives, self-damage and elimination; local test match flow.
- [ ] **0.3 — Breakthrough 1v1.** Three panels, exposed Danger Zone, destruction and elimination rules.
- [ ] **0.4 — FFA.** Four-player validation, then three-player fairness and layout; survivors keep state and eliminated walls become neutral.
- [ ] **0.5 — Experimental mechanics.** Evaluate parry, empowered strike, ball speed changes and mobile aiming.
- [ ] **0.6 — Scaling.** Validate 5 to 8 Participants and alternate geometry; tune pacing and readability.
- [ ] **0.7 — Arena integration.** Register the real modes, queue and Rewards; practice while queued; Free Battle design; disconnect and requeue; repeated and isolated Sessions.
- [ ] **0.8+ — Presentation and playtesting.** Custom R15 animations, bat and ball assets, Cosmetic presentation, onboarding and commercial validation.

## Deferred

Parry, multiple balls, team modes, ranking, final assets, polished animation, shop content and monetization changes, cross-server matchmaking, parties beyond validated requirements, analytics, automated publishing and shared-package extraction, until justified.
