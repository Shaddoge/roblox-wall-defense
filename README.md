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

There is nothing Wall Defense-specific to launch yet. Playing now runs the inherited template: spawn in the Lobby, step on the Free Battle platform, or queue with a second client for the placeholder Solo and Duos Arena modes. Prototype 0.1, Solo Rally, will add a Studio-only practice entry; its plan is in [docs/architecture.md](docs/architecture.md).

## Checks

```bash
selene src
stylua --check src
rojo build default.project.json -o roblox-wall-defense.rbxlx
```

`luau-lsp analyze` reports inherited Fusion type diagnostics in the client UI; see [docs/playtest-log.md](docs/playtest-log.md) for the baseline recorded at setup.

## Documentation

Start with the [documentation index](docs/index.md) for project decisions, references and workflow. The `docs/` directory is also the project's Obsidian vault; shared documentation uses standard Markdown and relative links.
