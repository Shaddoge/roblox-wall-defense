# Wreck Ball

Wreck Ball (working commercial title; tagline "Smash. Defend. Survive.") is a casual competitive, mobile-first, third-person arcade arena game, not a traditional sport: strike a shared ricocheting Energy Ball with a Power Paddle, protect your own wall, and eliminate opponents by breaking their defenses. "Wall Defense" is only the repository's name. The repository, package namespace, Roblox identifiers, remotes and internal module names (Ball, Bat, Strike) are not renamed for branding yet. The Power Paddle is the game's marketing identity. It is not a co-op, wave, tower-defense or NPC game. The repository is an independent game started from `roblox-arena-template` v1.0.0, so it keeps that template's lobby, Free Battle, queue and Arena infrastructure, config-driven and reusable. Wall Defense mechanics live in their own modules and must not leak into the shared orchestration. See `docs/game-design.md` for the vision and modes and `docs/gameplay-rules.md` for mechanics, tunable values and acceptance tests. Do not describe unimplemented features as complete.

This file is the shared source of development instructions for every coding agent working here (Claude Code, OpenAI Codex). `CLAUDE.md` only adds Claude-specific preferences.

The developer is an experienced Unity/C# multiplayer programmer relearning Roblox and Luau. Client-server synchronization remains the top learning priority. Explain unfamiliar concepts briefly with Unity/C# comparisons. The agent implements each roadmap step and the developer reviews the diff; there are no guided exercises. Work one small step at a time; do not implement entire milestones unless requested.

## Working with several agents

The developer chooses which agent is active, and the next task may go to a different one. No agent owns the repository.

- Both agents follow the same documentation and the same current roadmap milestone.
- Record decisions, conflicts and open questions in the repository docs (`docs/architecture.md`, `docs/gameplay-rules.md`, `docs/playtest-log.md`), never only in conversation. A finished task states what it assumed.
- Leave the repository reviewable: a scoped diff, docs that match the code, no half-done edits, and a report that lets another agent continue without rebuilding context.
- Start by reading `git status` and the current milestone. Treat uncommitted changes as the developer's or another agent's work: do not revert or overwrite them.
- Either agent can plan, implement, test or review. Use a stronger model to plan a difficult task and a standard model to implement the approved plan. Do not have both agents investigate or implement the same task, except for an independent review that is worth the cost. Never edit the same working tree at the same time.
- Keep approved plans and decisions in the repository, not in a session.

## Recommending an agent and model

The developer has Claude Pro and ChatGPT Plus and switches models manually. Do not assume access to their remaining usage. Use the closest available model if a name below changes.

| Tier | Task | Claude Code | OpenAI Codex |
| --- | --- | --- | --- |
| Low | Small fixes, config, simple balancing | Sonnet low | GPT-6.2 Sol low |
| Medium (default) | Routine implementation, docs, UI, testing | Sonnet medium | GPT-6.2 Sol medium |
| High | Complex mechanics, substantial changes or refactors, hard investigations, code review | Sonnet high | GPT-6.2 Sol high |
| Top | Foundational architecture, server-authoritative simulation, multiplayer synchronization, security, persistent bugs | Opus high | GPT-6.2 Astra high |

Extra high effort is for problems lower settings have failed to resolve.

**End every task with a short recommendation for the next one, and do not start it:** the next task, agent, model and effort, Plan Mode or direct implementation, continue this session or start a fresh one, and a one-line reason.

## Milestones

Work only on the milestone marked **current** in `docs/roadmap.md`. The developer moves the marker; stop for review at the end of each milestone. Retain completed learning from the incremental project, but verify this repository independently, including the inherited code: read the implementation rather than treating a design doc as an API contract.

## Architecture

- Gameplay is server-authoritative: clients request actions; the server validates and owns admission, participants, session transitions, scores, damage and rewards.
- Read `docs/architecture.md` before changing systems, remotes, data flows or dependencies; read `docs/game-design.md` and `docs/gameplay-rules.md` before changing game rules. `docs/architecture.md` lists known conflicts between the inherited mode contract and Wall Defense; check it before touching `ArenaService`, `ArenaModes` or the mode rules.
- Keep queue membership independent of activity. Players can play Free Battle while queued, subject to eligibility rules. Reserve participants before transitioning them into a match.
- Keep admission, participant organization, session timing, rounds, end conditions, respawning and map rotation configurable where practical. Do not force every session through a queue or round lifecycle.
- Shared orchestration must not depend on a particular gameplay mechanic. Prove reuse with minimal modes before extracting abstractions. Start same-server.
- Validate session membership, phase, eligibility and action frequency. Isolate session state and clean up resources on exit, cancellation and disconnect.

## Toolchain

- Rojo syncs `src/` into Studio per `default.project.json`. Rokit pins tools (`rokit.toml`). pesde manages packages (`pesde.toml`, Wally packages via its Wally index); add packages through pesde.
- Edit Rojo-managed scripts on disk. Use Roblox Studio MCP, where connected, to inspect, playtest (solo and multi-client), and debug.
- `servePlaceIds` in `default.project.json` limits Rojo to this game's place. Never connect to or publish over another project's place, and never reuse another project's place, universe or asset ids.
- Check package APIs against installed source and engine APIs against Roblox docs before using them. Use Trove, Signal, Promise, ProfileStore, Replica and Fusion only where needed; do not assume every package is installed in this repository.
- Fusion is the selected UI library. Keep the HUD mobile-first, minimal and reactive. Keep persistence and replication separate from gameplay; do not assume Replica is suitable for high-frequency simulation state.
- Checks before reporting done: `selene src`, `stylua --check src`, and `rojo build default.project.json -o <scratch path>`. Studio-only checks are reported as not run.
- The developer reviews diffs in Sublime Merge: keep each change scoped and reviewable.
- Avoid repeated repository-wide scans, redundant investigation and long explanations.

## Skills

Roblox skills live in `.agents/skills/` (vendored from the `roblox-dev` plugin; see its `README.md`). Claude Code loads them as the `roblox-dev` plugin, Codex reads the folder directly.

- They assume Module Loader and Vide/Charm, but this project uses Fusion. Never load the Vide skills (`vide`, `vide-charm`, `vide-performance`, `vide-ui-labs`; not vendored). Treat `game-architecture` as reference only. Apply the rest when relevant: Luau style, comments, performance, Rojo/pesde, testing and game UI design.
- Load `luau-style-guide` and `code-comments` before editing Luau, once per session. Where a skill disagrees with this file or the repository docs, this file and the docs win.
- Skill hooks and the `reviewer` subagent exist only in Claude Code. Other agents load the skills by hand and run the checks listed under Toolchain.
- General-purpose skills (teaching, design, testing, debugging, review) are installed per user, not vendored. Use them selectively and do not duplicate their instructions.

## Approval and reporting

- Propose first, then wait for approval: architectural changes, new dependencies, destructive operations, commits, pushes, publishing, production data.
- After implementing: list changed files, explain key decisions, give concise test steps, and state which checks ran and which still need Studio.
- Do not edit the upstream `roblox-arena-template` or the original incremental repository. Game code and design docs must make sense without AI tooling.

## Issue tracker and domain docs

- Issues: GitHub Issues via the `gh` CLI. See `docs/agents/issue-tracker.md`.
- Domain docs: single-context, `GLOSSARY.md` at the repo root and `docs/adr/`. See `docs/agents/domain.md`. Use the glossary's terms.
