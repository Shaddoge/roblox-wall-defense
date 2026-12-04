# Roblox Arena Template

Build a reusable, configuration-driven foundation for arena and competitive arcade games. Support a shared lobby, immediate-entry Free Battle (playable while queued), and queued Arena sessions with FFA or teams, timed or round-based play. Validate with simple placeholder modes before developing any commercial gameplay. Rocket deflection is a future consumer, not a template dependency. See `docs/game-design.md`.

The developer is an experienced Unity/C# multiplayer programmer relearning Roblox and Luau. Client-server synchronization remains the top learning priority. Explain unfamiliar concepts briefly with Unity/C# comparisons. The agent implements each roadmap step and the developer reviews the diff; there are no guided exercises. Work one small step at a time; do not implement entire milestones unless requested.

## Milestones

Work only on the milestone marked **current** in `docs/roadmap.md`. The developer moves the marker. Retain completed learning from the incremental project, but verify this repository independently.

## Architecture

- Gameplay is server-authoritative: clients request actions; the server validates and owns admission, participants, session transitions, scores, damage and rewards.
- Read `docs/architecture.md` before changing systems, remotes, data flows or dependencies; read `docs/game-design.md` before changing game rules.
- Keep queue membership independent of activity. Players can play Free Battle while queued, subject to eligibility rules. Reserve participants before transitioning them into a match.
- Keep admission, participant organization, session timing, rounds, end conditions, respawning and map rotation configurable where practical. Do not force every session through a queue or round lifecycle.
- Shared orchestration must not depend on a particular gameplay mechanic. Prove reuse with minimal modes before extracting abstractions. Start same-server.
- Validate session membership, phase, eligibility and action frequency. Isolate session state and clean up resources on exit, cancellation and disconnect.

## Toolchain

- Rojo syncs `src/` into Studio per `default.project.json`. Rokit pins tools (`rokit.toml`). pesde manages packages (`pesde.toml`, Wally packages via its Wally index); add packages through pesde.
- Edit Rojo-managed scripts on disk. Use Roblox Studio MCP to inspect, playtest (solo and multi-client), and debug.
- Check package APIs against installed source and engine APIs against Roblox docs before using them. Use Trove, Signal, Promise, ProfileStore, Replica and Fusion only where needed; do not assume every package is installed in this repository.
- Fusion is the selected UI library. Keep the HUD mobile-first, minimal and reactive. Keep persistence and replication separate from gameplay; do not assume Replica is suitable for high-frequency simulation state.
- The developer reviews diffs in Sublime Merge: keep each change scoped and reviewable.

## Skills built for another stack

The `roblox-dev` skills assume Module Loader and Vide/Charm: skip the Vide skills (`vide`, `vide-charm`, `vide-performance`, `vide-ui-labs`), treat `game-architecture` as reference only, and apply the rest when relevant (Luau style, performance, Rojo/pesde, testing, game UI design). Use installed Matt Pocock skills selectively for teaching, design, testing, debugging and review; avoid duplicating their instructions or invoking unnecessary skills.

## Approval and reporting

- Propose first, then wait for approval: architectural changes, new dependencies, destructive operations, commits, pushes, publishing, production data.
- After implementing: list changed files, explain key decisions, give concise test steps, and state which checks ran and which still need Studio.
- Do not edit the original incremental repository. Game code and design docs must make sense without AI tooling.

## Agent skills

### Issue tracker

GitHub Issues via the `gh` CLI. See `docs/agents/issue-tracker.md` if configured in this repository.

### Domain docs

Single-context: `GLOSSARY.md` at the repo root and `docs/adr/`. See `docs/agents/domain.md` if configured in this repository.
