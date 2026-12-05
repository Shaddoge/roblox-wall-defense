# Wall Defense — repository setup and prototype brief

## Goal and scope

Create `roblox-wall-defense` as an independent game repository from the validated `roblox-arena-template` snapshot. Wall Defense is a competitive, mobile-first, third-person arcade arena sport: strike a shared ricocheting ball with a bat, protect your own wall, and eliminate opponents by breaking their defenses. It is not a co-op defense, wave, tower-defense, or NPC game. References: Volley Bomb (accessibility, pacing and queue experience), Omega Strikers (strikes, movement and experimental core control), Rocket League Dropshot (destructible defenses), Glaive Wars (ricochets), Death Ball (impact feedback and competitive deflection). Use original branding and assets.

This brief authorizes repository setup and documentation only. Do not implement gameplay or later milestones until the developer approves the relevant milestone. Preserve the upstream template unchanged.

## Answers to setup questions

1. **Players and win condition.** Competitive FFA, each player on their own team (`TeamSize = 1`). Use the existing LastStanding outcome. Proposed initial Arena configurations for both Classic Defense and Breakthrough: `MinPlayers = 2`, `MaxPlayers = 4`. Validate duels and four-player FFA first, including three-player admission before enabling public 2–4 queues. Target 2–8 players eventually, including odd counts, subject to geometry and playtesting. No team modes initially. Solo Practice is not a competitive Match.
2. **Match shape.** One continuous Match, without Rounds or intermissions. Survivors retain wall damage and state when someone is eliminated. Aim for short, replayable matches comparable to Volley Bomb; exact duration is unverified and must be tuned. Retain a configurable maximum duration as a safety net. Initially preserve the template's LastStanding timeout behavior (multiple surviving FFA players draw); wall-health tiebreakers are an experiment, not a requirement. Reuse the existing speed-up checkpoint mechanism later if useful.
3. **Elimination.** The wall is the objective, but the player is the eliminated Participant. The ball does not damage characters. A wall failure calls the existing `ArenaService.eliminate(player, killer, assists)` boundary when integrated. Preserve standard handling for disconnects and unexpected character deaths; practice resets instead of competitive elimination. Close eliminated territories with neutral reflecting walls. Self-damage is allowed, with no self-Goal reward. Keep generic LastStanding evaluation independent of ball/wall details. Inspect the actual mode factory and participant lifecycle hooks before implementing game-specific rules; do not assume the existing hooks cover every cleanup event.
4. **Rewards.** Retain inherited Arena Wins, Coins, Stats, Titles, Goal feed and configured rewards, including existing anti-farming policies. Do not introduce per-wave rewards. Solo Practice grants no saved rewards or stats. Free Battle follows the template's Points-only policy; exact gameplay remains deferred. Proposed Goal credit: last eligible opposing striker, if still in the same match, with no credit for a self-hit or unowned ball. Confirm edge cases and assist rules during competitive integration. No new economy tuning initially.
5. **World and Venue.** One shared ball per court/session, at fixed Y-height, reflecting off neutral walls. Players have dedicated defensive territories and a spawn within their own territory facing inward. Begin with a rectangular solo court: side walls, far return wall, near defensive wall, player spawn, ball spawn and reset boundary. Natural reflection returns the ball toward the player's end; provide a quick reset/relaunch for stalled or missed returns. Next use a symmetric two-player court with opposite territories; then a square four-player arena. Test three-player layout/admission before enabling it. Six- and eight-player layouts, separated goal zones, adjacent-shot fairness, and five/seven-player layouts remain experimental. Use placeholder Parts and the template's tag/named-child world-model convention. Exact tags, child names and spawn contracts should follow inspection of existing Venue models; do not invent incompatible contracts or build final art now.
6. **Enemies.** No NPCs, waves, enemy AI or bots. Opponents are other players. The solo return wall is a passive reflecting surface, not an AI opponent.
7. **Lobby features.** Retain Free Battle, queueing, Arena, Gacha, Free Spin, Leaderboards, Titles, ProfileStore, Replica, Fusion, cosmetics and existing lobby UI. Do not remove working infrastructure, implement new content, or redesign the lobby during prototyping. Use a development-only Solo Practice entry/launch path that bypasses lobby and matchmaking without disabling normal game behavior permanently. Later decide how Solo Practice is exposed while queued and how shared Free Battle plays. Keep the five existing cosmetic slots; bats, ball skins, trails, Goal effects and win effects can use them later.
8. **Repo setup.** Repository/folder: `roblox-wall-defense`; working display/project name: `Wall Defense` (not final branding). Use the existing pesde/Rokit/Rojo tooling, lockfiles, mappings, vendored packages and conventions. Inspect actual manifests before updating project-specific identifiers; preserve dependency versions and valid package namespace/syntax. Create a separate Git remote and use a new Roblox experience/place under the developer's account/group. Place ID, universe ID, package namespace and remote URL are not supplied; do not guess or reuse the template's production IDs. Keep Studio mock persistence and verify that live data stores, publishing targets and hosted assets are not accidentally shared with the template. No publishing or remote mutation without explicit approval.

## Gameplay design baseline

### Confirmed

- Third-person R15 with standardized competitive character dimensions, identical gameplay ranges and movement rules for all players. Mobile-first controls; PC and touch must both be viable.
- One simple, non-homing ball for the initial prototype; constant Y-height (XZ movement), wall ricochets, no vertical bounce. Start at constant speed. Approximate waist height is a tuning choice.
- Default baseball bat as the visual and marketing identity; placeholder tool and readable swing effect first. Forgiving player-centered strike AoE, with aimed outgoing direction independent of physical bat contact. Start with omnidirectional detection as a testable baseline; aim input and exact radius/window remain tunable.
- Cooldown-based directional dash for interception and emergency saves. Start with movement-only dash; automatic interception is experimental.
- Dedicated defensive territories; own-wall damage allowed. Ball contact alone does not eliminate the avatar.
- Classic Defense: a wall has lives; each distinct ball hit removes one life. Zero lives eliminates the owner. The ball reflects off the wall; three initial lives is a proposed tuning value.
- Breakthrough: each player has exactly three destructible wall panels and a danger zone behind them. Proposed baseline: one hit destroys a panel, the breaking hit still reflects, and a later ball entering the exposed danger zone eliminates the owner. No repair mechanic initially. No global reset after another player is eliminated.
- Short matches, fast requeueing, skill expression through angles, positioning and interception; cosmetic-focused monetization without gameplay advantages.

### Experimental / deferred

- Parry: stop a nearby ball briefly, then return it at increased speed; investigate cooldown, duration and input after core rally validation.
- Acceleration, speed caps, aim assistance, strike window/cooldowns, dash tuning, avatar jump restrictions, panel durability and exact arena geometry.
- Six-to-eight-player formats, multiple balls, team modes, ranking, polished animation, final assets, shop content and monetization changes. Do not implement these in the first milestone.

## Architecture and integration constraints

Retain the template's server-authoritative approach, lightweight services/controllers, strict Luau where used, session ownership and cleanup. Clients request actions; the server validates participant/session/phase, range, finite aim input, cooldown and action frequency, and owns ball trajectory, wall damage and elimination. Do not make the physical bat mesh or client-reported contact authoritative. Keep high-frequency simulation separate from persistent data and choose replication appropriate to the existing implementation. Do not create a global ball state shared between independent courts.

Keep reusable gameplay independent of queue, lobby, ProfileStore and rewards. A solo development harness should use the same ball, strike and dash behavior as future competitive modes. Adapt to existing mode hooks (`OnActiveStart`, `OnActiveEnd`, `OnParticipantDied`, `Evaluate`, `OnTimeout`) and factory registration only when needed. Preserve LastStanding as the outcome policy; inspect whether game-specific rules require composition or a narrowly scoped extension instead of adding ball logic to the generic rules or creating a speculative framework. Reuse the template's `ArenaService.eliminate` and outcome/reward handling, not a duplicate system. Ensure cleanup is idempotent, actions cannot cross sessions, and no ball or callbacks survive a reset or match teardown.

## Documentation to seed

- `README.md`: working identity, snapshot version/commit, setup and how to launch the current prototype.
- `docs/game-design.md`: vision, inspirations, confirmed gameplay and modes; mark proposals and deferred features explicitly.
- `docs/gameplay-rules.md`: mechanics, tunable values (not final balance), acceptance tests and open questions.
- `docs/roadmap.md`: game-specific milestones below, one current marker; retain template roadmap history in upstream, not as this game's active checklist.
- `docs/architecture.md`: retain actual inherited architecture, add gameplay ownership and eventual integration boundary; remove stale template-only identity assumptions where appropriate.
- `docs/session-rules.md`: preserve working admission, rewards and session rules; document game-specific exceptions as planned until implemented.
- `docs/world-models.md`: retain existing prop contracts; add court/ball/wall contracts when verified.
- `docs/playtest-log.md`: create a simple dated observations / changes / next test log.
- Update existing agent instructions and glossary if present. Keep one source of truth for design requirements; do not fabricate source paths or describe unimplemented features as complete.

## Proposed roadmap

- [ ] **0.0 — Repository setup (current):** create independent project, verify tooling and inherited baseline, seed docs, identify existing mode/venue contracts and configure a Studio-only prototype entry plan. Stop for developer review before gameplay implementation.
- [ ] **0.1 — Solo Rally:** graybox return-wall court; one fixed-height ball; reliable ricochets; bat AoE strike and directional return; cooldown dash; quick reset; basic feedback; PC and mobile controls. No competitive lives/panels, parry, queue integration or polished animations yet.
- [ ] **0.2 — Classic Defense 1v1:** opposite territories, wall lives, self-damage and elimination; local test match flow.
- [ ] **0.3 — Breakthrough 1v1:** three panels, exposed danger zone, destruction and elimination rules.
- [ ] **0.4 — FFA:** four-player validation, then three-player fairness/layout; ensure survivors retain state and eliminated walls become neutral.
- [ ] **0.5 — Experimental mechanics:** evaluate parry, empowered strike, ball speed changes and mobile aiming.
- [ ] **0.6 — Scaling:** validate 5–8 participants and alternate arena geometry; tune pacing and readability.
- [ ] **0.7 — Arena integration:** register actual modes, queue and rewards, practice while queued, Free Battle design, disconnect/requeue, repeated and isolated sessions. Adjust phase ordering if integration proves necessary earlier, with developer approval.
- [ ] **0.8+ — Presentation and playtesting:** custom R15 animations, bat/ball assets, cosmetic presentation, onboarding and commercial validation.

### First playable acceptance criteria (0.1)

- Studio Play immediately offers solo practice with no additional players, queue or bots required.
- The ball stays at its configured Y-height, reflects predictably from walls, and never tunnels out or gets permanently stuck at the tested speeds. A missed return resets or relaunches promptly.
- A valid nearby strike redirects the ball toward the intended aim; out-of-range, repeated cooldown and invalid requests do not change its state. Test strikes beside and behind the player for the proposed AoE baseline.
- Dash is directional, obeys its cooldown and enables an emergency interception without granting a passive strike by default.
- PC and touch players can comfortably move, aim, strike and dash. Swing/range feedback is readable and consistent; exact controls can be revised after playtesting.
- Repeated resets leave no duplicate balls, timers, inputs or connections. Normal inherited lobby/Arena behavior remains available outside the development harness.
- The developer can sustain a rally, intentionally bank a shot, and repeat without rewards or elaborate assets. Fun is a human playtest gate, not an automated-test claim.

## Setup report expected from Codex

Report the source snapshot, files changed, new identifiers, configuration decisions, inherited baseline checks actually run, missing IDs or dependencies, any conflicts with the real implementation, and the next proposed milestone. Do not start 0.1 without approval. The current source code and final template release have not been inspected in this design conversation; verify the implementation rather than treating this brief as an API contract.
