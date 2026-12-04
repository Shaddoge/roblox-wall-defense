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

`roblox-arena-template` is the base repository, separate from `roblox-incremental-template`. Use short-lived feature branches, not permanent branches per game. Keep placeholder modes alongside common modules to verify reuse. Once validated, publish/tag a template version and create standalone game repositories from a snapshot (e.g. GitHub template repository). Shared changes do not automatically propagate to derived repositories; consider a versioned pesde package only when multiple games need common updates. Do not build a monorepo or shared package prematurely.

## Dependencies

Managed by pesde (`pesde.toml`), including Wally packages through its Wally index. The following were present in the incremental project; verify in this repository before use.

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
