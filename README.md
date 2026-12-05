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
| Display name | Wall Defense |
| Rojo project name | `roblox-wall-defense` |
| pesde package | `shad/roblox_wall_defense` |
| Roblox place | `Wall Defense Game`, place id `80948354916226`, universe id `10781100961` (its own; never reuse the template's) |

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

Open the `.rbxlx`, or the Wall Defense place, and connect. `servePlaceIds` in `default.project.json` makes Rojo refuse to sync into any other place, so the template's place cannot be overwritten by mistake. Another developer adds their own dev place id to that list. Do not publish over the `roblox-arena-template` place.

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

- [AGENTS.md](AGENTS.md): shared instructions for Claude Code and Codex (`CLAUDE.md` adds only Claude-specific preferences)
- [docs/game-design.md](docs/game-design.md): vision, modes, inherited lobby and HUD design
- [docs/gameplay-rules.md](docs/gameplay-rules.md): mechanics, tunable values, acceptance tests, open questions
- [docs/roadmap.md](docs/roadmap.md): milestones
- [docs/architecture.md](docs/architecture.md): ownership, boundaries, the mode contract
- [docs/session-rules.md](docs/session-rules.md): admission, rewards, session rules, acceptance tests
- [docs/world-models.md](docs/world-models.md): prop and Venue contracts
- [docs/template-guide.md](docs/template-guide.md): inherited configuration reference
- [docs/playtest-log.md](docs/playtest-log.md): dated observations
- [docs/wall-defense-brief.md](docs/wall-defense-brief.md): the original setup and prototype brief, kept for history; the docs above are the source of truth
- [GLOSSARY.md](GLOSSARY.md): vocabulary
