# Roadmap

Work through milestones in order, one at a time. The developer moves the **current** marker. Completed learning carries over from the incremental project; implementation in this repository must be verified separately.

## Phase 1 — Foundation

- [x] Refresh Luau modules, types, tables and Roblox execution lifecycle (incremental project).
- [x] Complete native RemoteEvent/RemoteFunction and secure +1 stat exercises (incremental project).
- [x] Verify new repository, project names, Git remote, Rokit, pesde, Rojo mappings, packages, Studio MCP and agent docs.
- [x] Establish lightweight service/controller initialization and player lifecycle handling.

## Phase 2 — Immediate-entry sessions

- [x] Define session, match, round and admission vocabulary; document initial rules and acceptance tests.
- [x] Implement minimal server-owned session creation, join/leave, capacity and cleanup. 
- [x] Build the lobby island with a Free Battle entry platform and venue; move players between them and route respawns.
- [x] Add placeholder Free Battle token collection with spawn/respawn and late joining. Consider server-granted temporary stat modifiers (buffs) here if pickups need them; clear them on death, leave and session end.
- [x] Add server-owned timer, map reset/rotation and safe player transitions; test exit and disconnect.

## Phase 3 — Queue and admission

- [x] Observe Volley Bomb join/queue UX and document the desired interaction and cancellation rules.
- [x] Implement automatic individual queueing (on join and after every Match), a Leave Queue toggle, an idle check that unqueues inactive players and requeues them on input, eligibility, capacity and duplicate-request protection.
- [x] Allow Free Battle while queued; validate independent queue and activity state.
- [x] Run the Mode Vote, reserve participants and Venue, handle the starting countdown and "Game cancelled", pull players out of their activity and transition safely.
- [x] Support configurable participant requirements, team assignment and subsequently party/group entry; test insufficient players, disconnect and failed reservation.

## Phase 4 — Matches and rounds

- [x] Add finite match lifecycle, countdown ("Game starts in…" in the top strip, synced to server time), active play, results and return flow.
- [x] Add configurable speed-up checkpoints during a Match, announced in the top strip, that a mode reacts to.
- [x] Validate a timed/score-based queued contest without rounds.
- [x] Implement optional rounds/intermissions, reset rules and configurable match/round timers.
- [x] Implement placeholder solo FFA Arena with elimination, last-standing outcome and spectator/return policy.
- [x] Add a KO feed in the top right, Counter-Strike style: each KO shows killer and victim, and the entry fades after a few seconds. The server announces each Arena elimination to every client, and a mode credits a killer through `ArenaService.eliminate`. Ported from the developer's earlier Dodgeball project, rebuilt with Fusion.
- [x] Implement placeholder team Arena with team outcome and multiple rounds; validate tie/timeout precedence and respawn rules.
- [x] Extract only proven shared behavior into a small mode boundary; verify distinct mechanics reuse orchestration.

## Phase 5 — Reusable UI and data

- [x] Integrate Replica for suitable session, queue and match state; keep server authority.
- [x] Implement minimal Fusion queue status, join/leave controls, countdown and timer; add temporary debug feedback earlier as needed.
- [x] Implement reusable scoreboard, results and round indicators; verify mobile usability.**← current**
- [x] Integrate ProfileStore for minimal persistent player data (Stats, Coins, Titles, Login Days, owned and equipped Cosmetics); keep live session state separate.
- [x] Implement a placeholder Lobby UI to equip Cosmetics in the five slots, open a Gacha and a Free Spin, and equip Titles.
- [x] Build a physical Free Spin wheel in the Lobby area, replacing the Store window's Free Spin: one segment per prize showing its chance, a countdown above it until the next spin, and a prompt to spin while the player has spins. The server picks the prize, and the wheel animates to land on it.
- [x] Build physical Gacha stations in the Lobby area, replacing the Store window's Gacha: one station per Gacha (Pack) with a board of its items and their chances, the price, and a prompt to buy. Support more than one Gacha config, each drawing only from its own items.
- [x] Build physical Leaderboards in the Lobby area (boards in the world, not a HUD window) for Solo Wins, Team Wins, Win Streak and KOs, each toggling between All-Time and Weekly. Ranks this server's Players only; the next step makes them cross-server.
- [x] Implement cross-server Leaderboards with Seasons, and grant tiered Title Prizes per Stat (ranks 1, 2, 3, 4 to 10, 11 to 100) at the weekly reset, plus Login Days milestone Titles.

## Phase 6 — Template validation and release

- [x] Test Free Battle while queued, solo Arena, team Arena and timer-only/multi-round configurations with multiple clients. (A-15, the round-timer draw, is untested: no mode configures `RoundSeconds` yet.)
- [x] Test multiple isolated sessions/Venues and queues, duplicate requests, stale actions, map resets, disconnects, cancellation, repeated matches and cleanup.
- [x] Verify Free Battle never grants Wins and no session can affect another's state.
- [x] Document configuration, mode integration, supported combinations and how to create a standalone game repository (see `docs/template-guide.md`).
- [ ] Tag and release reusable arena template v1.0 after validation.

## Current milestone notes

This repository is independent of the incremental project. Verify copied configuration and remove stale incremental/rocket-specific assumptions in this repository only. The agent implements each step and the developer reviews the diff; there are no guided exercises. Use placeholders, small changes and multiplayer test steps. Do not implement later milestones until the current one passes.

## Deferred

Rocket deflection, projectile simulation and destructible territory belong to a future commercial game derived from the template. Also defer ranked/cross-server matchmaking, elaborate parties beyond validated requirements, complex assets, cosmetic content and shops, monetization, analytics, automated publishing and shared-package extraction until justified. No incremental training, evolution or rebirth systems in this template.
