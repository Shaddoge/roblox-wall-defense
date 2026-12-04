# Architecture

## Principles

- Server-authoritative gameplay: clients request actions; the server owns admission, eligibility, participants, outcomes, scores, damage, rewards and currency.
- Validate remote requests, player state, proximity, session identity, phase and action frequency where applicable.
- Separate persistent data, replicated state, gameplay logic and UI. Prefer strict Luau typing, small modules, explicit ownership and lifecycle cleanup.
- Use plain ModuleScripts and lightweight service/controller initialization. Introduce abstractions only after demonstrated need and developer approval.
- Design for mobile performance; test with multiple clients, disconnects and repeated sessions.

## Session vocabulary

Terms such as Session, Match, Round, Map Cycle, Venue, Queue and Reservation are defined in [GLOSSARY.md](../GLOSSARY.md). Rules for admission, player state and cleanup are in [session-rules.md](session-rules.md).

## Configurable policies

Keep the following dimensions independent where practical; the exact API is decided through working placeholder implementations, not prescribed here.

| Dimension | Options to validate |
| --- | --- |
| Admission | Immediate or queued; capacity and late-join policy |
| Entry unit | Individual or party/group; independent of team assignment |
| Participants | FFA or teams; minimum/maximum, team count and size |
| Lifecycle | Continuous, timed contest, or multi-round match |
| End conditions | Time, score, survival, mode-defined; explicit tie/timeout precedence |
| Respawn | Enabled, disabled, or round boundary |
| Map rotation | Timed, match/round boundary, or none |
| Results/rewards | Optional results; Free Battle grants nothing saved, Arena grants saved Wins, Coins and Stats |

Validate incompatible configurations rather than promising every combination. Timers can coexist with rounds; map duration and match/round duration need not be the same.

## Shared orchestration and mode boundary

Shared modules own player lifecycle, lobby, queues, reservations, team assignment, session/Venue allocation, timers, round transitions, result delivery and cleanup. Mode-specific modules own gameplay setup, actions, simulation, scoring rules and win-condition evaluation. Shared orchestration coordinates outcomes without assuming a projectile, token, elimination rule or particular HUD. A small mode contract can emerge from the placeholder implementations (setup, participant lifecycle, start/stop, outcome, cleanup); do not implement a speculative plugin framework.

Keep queue state (not queued, queued, reserved) separate from activity (lobby, Free Battle, transitioning, match, results/spectating). The server validates compatible combinations. Queueing while playing is allowed; reservation prevents double assignment. Reserve participants and Venue as one logical operation; release them on failure. Stop prior activity safely before match entry. Leaving one activity must not silently cancel unrelated queue membership. Define cancellation/requeue, late join, disconnect, elimination and return policies explicitly.

Each session owns its participant set, map, score, timers, tasks and connections. Route actions to the correct session; reject stale requests and cross-session effects. Cancel timers and clean up idempotently on end or failure. Avoid global mutable match state. Start with one queue and one Venue; validate concurrent isolated sessions later.

## UI and data

Fusion renders queue status independently from activity and supplies reusable join/leave, countdown, timer, scoreboard and results components. Mode-specific feedback stays outside shared UI. Replica is for suitable server-to-client state; choose dedicated replication for high-frequency simulation if a future mode needs it. The matchmaking and Match state (vote phase, mode votes and locks, match phase, timers as end times, round, results, speed-ups) is one `MatchmakingState` Replica. Its shape is in `src/shared/MatchmakingState.luau`, and only `MatchmakingStateStore` on the server writes it. Small per-player flags (Queued, Afk, Team, InFreeBattle and the rest in `PlayerAttributes`) stay as Player attributes, and transient events such as KOs stay RemoteEvents. ProfileStore holds persistent player data, such as Stats, Coins, Titles and owned and equipped Cosmetics, not live session state. `ProfileService` owns every profile: it starts the session on join, ends it on leave, kicks a Player whose data cannot load or whose session another server takes, and uses the never-saved mock store in Studio. Once a profile loads it sets the `DataLoaded` attribute and fires `ProfileLoaded`; matchmaking counts a Player as ready only after that. The loading screen (`src/first`, run from ReplicatedFirst and built without Fusion because packages have not replicated yet) waits for the place, the assets in `src/shared/PreloadAssets.luau` and `DataLoaded`. Other services change saved data only through its functions, which validate amounts, ownership and Slots and fire `DataChanged`. Economy values live in shared config modules, never in services: `CosmeticCatalog` (Slots, Rarities, items), `GachaConfig` (Packs: price, Rarity odds, items and their weights), `FreeSpinConfig` and `ArenaRewards` (a default with optional per-Arena-Mode overrides). Each validates itself when required, and `Odds` checks that configured chances add up to 100. The equipped Title and each Slot's equipped Cosmetic are public Player attributes. Each Player's private data (Coins, Free Spins and the next spin's time, owned and equipped Cosmetics, Titles) is a `PlayerData` Replica that only they receive; `PlayerDataStore` is its one writer and mirrors the profile on every `DataChanged`, and its shape is in `src/shared/PlayerDataState.luau`. Lobby requests go through `InventoryService` (EquipCosmetic, UnequipCosmetic, EquipTitle), `GachaService` (DrawGacha, which takes a Pack id and checks the Player stands at a station for that Pack) and `FreeSpinService` (UseFreeSpin, which also checks the Player stands at a Free Spin wheel, plus the server-owned spin timer). Each validates the client's arguments and rate, runs without yielding so a draw or spin is one step, and answers draws and spins with a result from `src/shared/LobbyResults.luau`. On the client, `PlayerDataController` holds the PlayerData Replica in a Fusion Value, and `LobbyController` builds the Lobby panel and its Inventory window from it (shared builders in `LobbyUi`, look in `LobbyTheme`); the windows only send requests and show what the server replicates back. `FreeSpinWheelController` builds each Free Spin wheel's segments, prompt and countdown on the client, and turns the wheel locally to the Prize the server answers; other Players never see it turn. `GachaStationController` builds each Gacha station's popup and prompt on the client from its Pack in `GachaConfig`. Both hold the Coins counter (`PlayerDataController.holdCoins`) until their reveal ends. World props that code drives, such as the wheel and the Gacha stations, are found by tag and child names, never by shape, so modeled replacements can drop in (see [world-models.md](world-models.md)). `ArenaService` grants Arena Coins from `ArenaRewards`: KO and assist Coins at each elimination, and completion and win Coins once per Match. A mode passes assisting Participants to `ArenaService.eliminate(player, killer, assists)`. Gacha draws, Free Spins and Coin changes are decided on the server. Leaderboards rank saved Stats and never touch a running Session. `LeaderboardService` ranks Players across all servers: `LeaderboardStore` keeps one OrderedDataStore per Stat and period (weekly boards are keyed by week number) and a DataStore of weekly snapshots, and in Studio an in-memory copy that is never saved. A score packs the value and the time it was reached, so a sort orders ties by who got there first on every server. Each server writes only its own Players' changed Stats in batches (guarded by the request budget, flushed on leave, shutdown and just before the reset), reads the boards about once a minute, and every few seconds merges its Players' live values over those rows and writes only the boards that changed to the `LeaderboardState` Replica (shape and shared limits in `src/shared/LeaderboardState.luau`). Weeks, Seasons, prize tiers and Login Days milestones are config in `SeasonConfig`, `LeaderboardPrizes` and `LoginMilestones`, and `Titles` builds a Title id and its display name. `SeasonService` settles a finished week a few minutes after it ends: the first server to notice saves its final ranking as a snapshot, and every Player is granted the Title for their tier through `ProfileService.grantTitle`, on join for those who were offline (the profile keeps its last granted week). On the client, `LeaderboardBoardController` finds each board by tag, draws its face with `LeaderboardScreen` from the Replica, and switches All-Time and Weekly locally when the Player clicks a tab, so the switch sends no request. The face scrolls with a clipped frame moved by the wheel and drags rather than a ScrollingFrame, whose built-in keyboard scrolling moves it while the Player walks. Titles are stored in the player's profile as identifiers (Season, Stat and tier, or a milestone), not display text, so renaming a Stat never changes what players own. Keep rewards server-authoritative; Free Battle Points are never saved, and Arena is the only source of persisted competitive results (Wins and Stats), and Coins also come from the Free Spin.

## Repository strategy

This repository is an independent game, started from a snapshot of `roblox-arena-template` at tag `v1.0.0` (see [README.md](../README.md)). It has its own history and remote, and the upstream template and the incremental project are never edited from here. Template fixes do not propagate on their own; bring them in deliberately, one at a time. Use short-lived feature branches. Keep Wall Defense mechanics in new modules and modes rather than edits to the shared services, so the inherited infrastructure stays recognizable. Do not build a monorepo or shared package prematurely.

## Dependencies

Managed by pesde (`pesde.toml`), including Wally packages through its Wally index. All of the following install from the committed `pesde.lock` (checked at setup). Verify an API against the installed source before using it.

| Purpose | Package |
| --- | --- |
| Persistence | ProfileStore |
| State replication | Replica (vendored under `vendor/Replica/`; see its README) |
| Reactive UI | Fusion |
| Cleanup | Trove |
| Events | Signal |
| Async | Promise |

Use packages where they earn their place. Verify APIs against installed source and engine documentation. Keep server-only modules out of replicated client mappings where practical.

## Adding an Arena Mode

ArenaService runs every Arena Match: Countdown, Active, Intermission (with rounds), Results, timers, speed-ups, teams, placement and the return to the Lobby. It never decides what happens inside active play. A mode's rules do, behind the contract in `src/server/Modes/ModeTypes.luau`. Each Match builds one set of rules from its end condition's factory, so a mode keeps its state in that closure.

| Hook | Called when | LastStanding | Score |
| --- | --- | --- | --- |
| `OnActiveStart` | each round or Match's active play begins | nothing | spawn tokens |
| `OnActiveEnd` | the Match finishes or is torn down | nothing | remove tokens |
| `OnParticipantDied` | a Participant's character dies | eliminate them | keep them, they respawn |
| `Evaluate` | membership changes, or active play begins | last Team wins, or a new round | nothing |
| `OnTimeout` | the Match reaches its longest length | most living members | most Points |

To add a mode, set its fields in `ArenaModes` and either reuse an end condition or add a module in `src/server/Modes/` that returns `new(context)`, then register it in `rulesFactories` in ArenaService. A mode finishes the Match through `context.FinishMatch(winningTeam, detail)`, passing nil for a Draw; ArenaService turns that Outcome into the announcement and the saved Rewards (Wins, Win Streak), so a mode never touches player data. A mode ends a round through `context.EndRound`, and eliminates a Participant through `ArenaService.eliminate`. Rounds need an elimination condition, so they require LastStanding. Only the hooks above are shared, and anything one mode alone needs stays in that mode.

## Wall Defense ownership (planned)

Nothing in this section is implemented. It records where the game's pieces will live so milestones 0.1 to 0.7 stay consistent.

| Concern | Owner |
| --- | --- |
| Ball position, velocity, ricochets, reset | The server, one simulation per Court, held by the Court's own object |
| Strike, dash and reset requests | Clients request; the server validates Participant, Session, phase, range, finite aim, cooldown and rate (the existing `Cooldown` module and the remote pattern in `InventoryService`) |
| Wall lives, panels, Danger Zone | The server, per Court |
| Elimination | `ArenaService.eliminate(player, killer, assists)` from 0.7; practice never eliminates |
| Rewards, Stats, Titles, KO feed | Inherited, untouched; Solo Practice grants none |
| Tunable values | One shared config module, added at 0.1 |
| Presentation of the ball | A client controller that renders from replicated state; the replication choice is made at 0.1 and recorded here. Replica stays for low-frequency state, not for ball motion |

Reusable gameplay (ball, strike, dash, Court) must not require the queue, Lobby, ProfileStore or Rewards, and must not read global state. Each Court is created for one Session and destroys everything it owns on end, with idempotent cleanup. The same Court runs under the Solo Practice harness at 0.1 and under an Arena Match at 0.7.

## Conflicts with the inherited implementation

Found at setup by reading the code, not the brief. None is fixed yet; each is resolved in the milestone named.

1. **Solo Practice cannot be an Arena Match (0.1).** `ArenaService.startActive` calls `Evaluate` as soon as active play starts, and LastStanding finishes the Match when one Team or fewer is left, so a one-player Match ends at once. `DevAutoStart` with `MinPlayers = 1` does not change that (see [template-guide.md](template-guide.md)). The only end condition that does not end it, Score, respawns players and no mode ships with it. An Arena Match also grants Rewards. Practice therefore runs as its own Session outside `ArenaService`.
2. **Mode rules are chosen by end condition, not by mode (0.7).** `rulesFactories` in `ArenaService` is keyed by `EndCondition`. Both Wall Defense modes use LastStanding but need wall logic. Resolve by composing: a Wall Defense rules module that wraps `LastStanding.new` and adds wall handling, registered under a new key. This needs a narrow change to `ArenaModes.EndCondition` or a per-mode key and developer approval.
3. **No per-Participant or per-court hook (0.4, 0.7).** The contract has no hook for a Participant joining or leaving. A mode learns of a leave through `Evaluate(leftPlayer)`, and of an elimination through `OnParticipantDied`. Closing an eliminated territory and clearing a disconnected Player's state must use those, or the contract gets a small, approved extension.
4. **`OnActiveEnd` runs more than once.** `finishMatch` and then `endMatch` both call it, and it also runs when a Match is torn down before `OnActiveStart`. Wall Defense cleanup must be idempotent and tolerate never having started. Score's token cleanup already is.
5. **Arena modes ship with Rounds and speed-ups.** Solo and Duos set `Rounds` and `SpeedUpSeconds = { 20, 40 }`, and the speed-up reaction raises WalkSpeed by 4 per level (hard-coded in `ArenaService`). Wall Defense modes need no `Rounds`, which LastStanding supports, and must use `SpeedUpSeconds = {}` until a ball-speed reaction exists, because movement rules are identical for all Players.
6. **`ArenaService` is a single global Match (0.7).** One Venue, one Match, module-level state. That suits one Arena at a time, but ball and wall state must live on the Court object, never in `ArenaService`, so a practice Court and an Arena Court can coexist in one server.
7. **The Arena Venue has no territory contract.** `findSpawnPoints` takes the first Venue with `VenueId = "Arena"` and every part tagged `VenueSpawn`, in `GetDescendants` order, and assigns spawns by arrival order, not by territory. Facing follows the spawn part's `CFrame` through `PivotTo`, so facing inward is achievable. The current Arena Venue is a round island with eight unrotated spawns and a `TokenArea`, no walls. A Court needs a spawn-to-territory mapping and a ball spawn; see [world-models.md](world-models.md).
8. **Eliminations remove the Player from the Match.** The only elimination path is `Humanoid.Died`. `eliminate` sets Health to 0, the Participant leaves the Session, requeues, and respawns in the Lobby; there is no Spectator. A Court must stop avatars falling out of play, since any other death also eliminates under LastStanding.
9. **The queue can pull a practice Player away.** Every Player is queued on join. With two or more queued, a Mode Vote opens and reserved Players are moved into the Match even from another Session. Practice entry must keep the Player out of the Queue (`QueueService.setLeaveQueue`), and the client Auto Queue toggle must not undo it.
10. **The placeholder Arena Modes are playable now.** With two clients, Solo and Duos run on the round island with no mechanic, so nobody is eliminated and the Match ends at its 300 second timeout as a Draw. This is expected until 0.7.

## Solo Practice entry plan (0.1, not implemented)

A Studio-only harness, off outside Studio, so normal Lobby, queue and Arena behavior is untouched.

- A `PracticeService`, added to the service list in `src/server/init.server.luau`. It does nothing unless `RunService:IsStudio()` and a flag in the shared config are set, mirroring how `DebugService` gates itself.
- On a Player's join, it creates a Session through `SessionService`, builds one Court for it, keeps the Player out of the Queue, and places them on the Court's spawn. Leaving, disconnecting or Studio stop destroys the Session and the Court; there are no Rewards, Stats or Points.
- The ball, strike, dash and reset code is in modules that take a Court and a Session, never `PracticeService`, so 0.2 and later reuse them unchanged.
- The Court is a placeholder model under `src/world`, found by tag and child name. Its contract is recorded in [world-models.md](world-models.md) once built.
- **Decided:** in Studio, a Player spawns straight into Solo Practice instead of the Lobby, which meets acceptance test R-1. The Lobby, Free Battle and Arena stay reachable by turning the harness flag off.
