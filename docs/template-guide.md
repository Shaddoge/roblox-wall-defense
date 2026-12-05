# Template guide

Inherited from `roblox-arena-template` v1.0.0 and kept as the reference for the configuration modules, Arena Mode integration, supported combinations and world setup. The "Standalone game repository" section at the end describes how this repository was started and is complete. Wall Defense specifics, and where they differ, are in [gameplay-rules.md](gameplay-rules.md) and [architecture.md](architecture.md).

How to configure the template, plug a game mechanic into it, which combinations are validated, and how to start a standalone game repository from it. Terms are defined in [GLOSSARY.md](../GLOSSARY.md), rules in [session-rules.md](session-rules.md) and structure in [architecture.md](architecture.md).

## Configuration

Game-wide values live in config modules in `src/shared`. A service reads them and never holds the values itself. Each module checks itself when it is required, so a bad value errors at startup instead of in play.

| Module | Configures |
| --- | --- |
| `ArenaModes` | The Arena Modes: players needed, team size, end condition, longest Match, speed-up checkpoints and optional Rounds (intermission and round timer) |
| `MatchmakingConfig` | `DevAutoStart`: skip the queue, vote and reservation countdown to start a chosen mode directly |
| `ArenaRewards` | Coins for finishing, winning, Goals and assists, with optional per-mode overrides |
| `CosmeticCatalog`, `GachaConfig`, `Odds` | Cosmetic Slots and Rarities, Gacha Packs (price, odds, items) and the check that chances add up to 100 |
| `FreeSpinConfig` | Spin interval, maximum spins held and the Prize pool |
| `SeasonConfig`, `LeaderboardPrizes`, `LoginMilestones` | Season length, weekly Title Prizes per rank tier and Login Days milestones |
| `Titles`, `LeaderboardState` | Title ids and names, and the ranked Stats |

Some timings are constants at the top of a service. Change them there, and move them into a config module only when a second game needs a different value:

| Value | Default | File |
| --- | --- | --- |
| Mode Vote length | 10 s | `MatchmakingService` |
| Starting countdown | 5 s | `MatchmakingService` |
| Rest after a Match before the next vote | 5 s | `MatchmakingService` |
| "Game starts in" countdown on the Venue | 3 s | `ArenaService` |
| Results length | 10 s | `ArenaService` |
| Free Battle Map Cycle | 180 s | `FreeBattleService` |
| Free Battle Capacity | the server's player limit | `SessionService.createSession` |

### Prototyping without matchmaking

To work on a mode without the queue in the way, set `DevAutoStart` in `MatchmakingConfig`:

```lua
DevAutoStart = { ModeId = "Solo", MinPlayers = 1 } :: DevAutoStart?,
```

The Match starts as soon as `MinPlayers` Players are queued and the Venue is free, with no Mode Vote, reservation countdown or "Game cancelled". The Match itself runs as usual: the "Game starts in" countdown, Rounds, results, Rewards and the return to the Lobby, and the next Match starts after the usual rest. `MinPlayers` defaults to the mode's own and can be 1 for testing alone. Leave `DevAutoStart` at `nil` for the full queue flow, which is the default.

A one-player Match under LastStanding ends at once, since a single Team is already the last one standing. Use a mode with its own end condition for solo testing.

### Adding an Arena Mode

Add an entry to `ArenaModes`, then follow "Adding an Arena Mode" in [architecture.md](architecture.md) for the rules your mechanic supplies. A mode never touches timers, phases, the Venue or saved data: it decides who is eliminated and who wins through `ArenaService.eliminate` and `context.FinishMatch`.

Rounds need the LastStanding end condition, which `ArenaModes` enforces at startup.

### World setup

The world comes from `src/world/*.model.json`, found by tag and child name:

- A Venue is a model tagged `Venue` with a `VenueId` attribute (`FreeBattle` or `Arena`) and parts tagged `VenueSpawn`. Several Free Battle Venues are maps that rotate in name order.
- The Lobby is a model tagged `Lobby` with a SpawnLocation.
- A platform tagged `EntryPlatform` with `Target = "FreeBattle"` admits Players to Free Battle.
- The Free Spin wheel, Gacha stations and Leaderboard boards are described in [world-models.md](world-models.md).

## Supported combinations

Validated with multiple clients unless noted.

| Configuration | State |
| --- | --- |
| Free Battle, with or without the Player queued | Validated |
| Free Battle map reset at the end of a Map Cycle (one map) | Validated |
| Free Battle map rotation (two or more maps) | Not tested |
| Solo FFA, LastStanding, with Rounds | Validated |
| Duos (teams), LastStanding, with Rounds | Validated |
| Timer-only Match, Score end condition, no Rounds | Not validated: no mode ships with it |
| Round timer that draws the round | Not tested: no mode configures `RoundSeconds` |
| Rounds with the Score end condition | Not supported |
| Queued Players and Free Battle Players at once, in separate sessions | Validated |
| Two Arena Matches or two Arena Venues at once | Not supported: one Venue and one Match at a time |
| Parties or groups entering together | Not supported |

Free Battle never grants Wins, Stats or Coins. Only an Arena Match does.

## Standalone game repository

A game starts as a copy of this template at a tagged version.

1. Clone the template into a new folder, keeping its history.
2. Rename `origin` to `template` and add the game's own repository as `origin`. Template fixes can then come back with `git fetch template` and a cherry-pick or merge.
3. In `pesde.toml` and `default.project.json`, change the package name, repository and project name.
4. Install the toolchain and packages: `rokit install`, then `pesde install`. Start Rojo with `rojo serve` and connect it to a Studio place.
5. Replace the placeholder content: the Arena Modes in `ArenaModes`, the Cosmetics, Gacha Packs and Titles, and the models in `src/world`.
6. Keep the game's mechanic in new modules and modes rather than edits to the shared services, so updates from the template stay easy to merge.
7. Verify Studio's API access is on if you need saved data: ProfileStore and the cross-server Leaderboards use in-memory copies in Studio that are never saved.

Shared changes do not propagate to a game on their own. Bring them in on purpose, one at a time.
