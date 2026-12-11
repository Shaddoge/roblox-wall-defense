# Wreck Ball

Working commercial title (provisional; "Wall Defense" is only the repository's name, and Roblox identifiers are not renamed yet). *Smash. Defend. Survive.* A casual competitive, mobile-first, third-person arcade arena game: strike a shared ricocheting Energy Ball with a Power Paddle, protect your own wall, and eliminate opponents by breaking their defenses. See [docs/game-design.md](docs/game-design.md).

## Status

Milestone 0.0, repository setup. No Wall Defense gameplay exists yet. The code is the inherited, validated lobby, Free Battle, queue and Arena infrastructure, unchanged. The current milestone is marked in [docs/roadmap.md](docs/roadmap.md).

## Source snapshot

Derived from `roblox-arena-template` at tag `v1.0.0` (commit `b657b3475628b6bed7c4ed92d7d64e954e5b782b`). This repository started from a fresh `Initial commit` rather than the template's history, so the upstream is not a Git remote here. Template changes do not propagate on their own.

## Identity

| Item | Value |
| --- | --- |
| Repository | `roblox-wall-defense` (`https://github.com/Shaddoge/roblox-wall-defense`) |
| Display name | Wreck Ball |
| Rojo project name | `roblox-wall-defense` |
| pesde package | `shad/roblox_wall_defense` |
| Roblox place | `Wreck Ball`, place id `130614782331682`, universe id `10782084230`; owned by Laro Land (group `967944501`) |

The original personal experience (universe `10781100961`, place `80948354916226`) remains a backup and is excluded from Rojo synchronization. Ownership verification and migration checks are in [publishing ownership](docs/publishing/roblox-ownership.md).

## Setup

Install [Rokit](https://github.com/rojo-rbx/rokit) and [pesde](https://pesde.dev), then from the repository root:

```bash
rokit install      # Rojo, StyLua, selene, luau-lsp, lune (pinned in rokit.toml)
pesde install      # packages into roblox_packages/ and roblox_server_packages/
```

Install the Rojo Studio plugin that matches the pinned CLI (Rojo 7.7.1). To use the Studio MCP tools, also install the Roblox Studio MCP plugin.

## Running in Studio

```bash
rojo build -o "roblox-wall-defense.rbxlx"   # first time only: a place to open
rojo serve                                   # then click Connect in the Rojo plugin
```

Open the Laro Land Wreck Ball place and connect. `servePlaceIds` in `default.project.json` makes Rojo refuse to sync into any other place, including the personal backup and template. A local build is for inspection; do not publish it over another experience.

Studio playtests use in-memory profiles and Leaderboards that are never saved, so testing does not touch live data.

## Current prototype

Studio defaults to a Breakthrough FFA test (last player standing) with automatic rematches:

1. Connect Rojo in the Wreck Ball place. In Studio's **Server & Clients** test mode, choose **2 to 8 clients** and start.
2. Each client first enters its own Solo Practice court, a Studio-only waiting and debugging court, not a game mode. Once at least two players are practicing and no player has joined for three seconds, everyone available (up to eight) enters one Match.
3. A three-second Countdown starts play. Defend your wall and break opponents' Panels; eliminations contract the arena until the last player wins. Eliminated players wait in the Lobby.
4. Results last ten seconds, then connected Match players return to Practice and automatically gather for the next Match. Players who joined during play are included in the next gather.

The preset lives in `src/shared/WallDefenseConfig.luau`: `Practice.Enabled = true` (the gather draws from Practice), `TestMatch.Enabled = true`, `TestMatch.Mode = "Breakthrough"`, `TestMatch.MinPlayers = 2`, and `TestMatch.GatherSeconds = 3`. Layout previews and the two-player strike-overlap fixture are disabled. A single client stays in Solo Practice. Choose `"ClassicDefense"` for wall lives instead of Breakthrough Panels. Stop and restart the playtest after changing config.

This is a Studio-only test entry through the existing `ArenaService`, not the production queue or Free Battle integration. See [the architecture record](docs/architecture.md#studio-ffa-test-preset-2026-12-09).

## Checks

```bash
selene src
stylua --check src
rojo build default.project.json -o roblox-wall-defense.rbxlx
```

`luau-lsp analyze` reports inherited Fusion type diagnostics in the client UI; see [docs/playtest-log.md](docs/playtest-log.md) for the baseline recorded at setup.

## Documentation

Start with the [documentation index](docs/index.md) for project decisions, references and workflow. The `docs/` directory is also the project's Obsidian vault; shared documentation uses standard Markdown and relative links.
