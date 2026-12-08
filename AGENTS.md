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
- Keep approved plans and decisions in the repository, not in a session. Do not spawn subagents unless the developer asks for delegation.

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
- Keep queue membership independent of activity. Free Battle while queued is an approved design goal for later integration, not a claim of current implementation; follow the current roadmap gate. Reserve participants before transitioning them into a match.
- Keep admission, participant organization, session timing, rounds, end conditions, respawning and map rotation configurable where practical. Do not force every session through a queue or round lifecycle.
- Shared orchestration must not depend on a particular gameplay mechanic. Prove reuse with minimal modes before extracting abstractions. Start same-server.
- Validate session membership, phase, eligibility and action frequency. Isolate session state and clean up resources on exit, cancellation and disconnect.

## Toolchain

- Rojo syncs `src/` into Studio per `default.project.json`. Rokit pins tools (`rokit.toml`). pesde manages packages (`pesde.toml`, Wally packages via its Wally index); add packages through pesde.
- Use the Roblox Studio MCP workflow below for source editing, inspection, playtests and debugging.
- `servePlaceIds` in `default.project.json` limits Rojo to this game's place. Never connect to or publish over another project's place, and never reuse another project's place, universe or asset ids.
- Check package APIs against installed source and engine APIs against Roblox docs before using them. Use Trove, Signal, Promise, ProfileStore, Replica and Fusion only where needed; do not assume every package is installed in this repository.
- Keep the Fusion HUD mobile-first, minimal and reactive. Keep persistence and replication separate from gameplay; do not assume Replica is suitable for high-frequency simulation state.
- For Luau/runtime changes, run `selene src`, `stylua --check src`, and `rojo build default.project.json -o <scratch path>` before reporting done. For documentation and skill-discovery-only changes, check whitespace, links, discovery paths and mirrored content instead. Report unavailable tools and unrun Studio checks explicitly.
- The developer reviews diffs in Sublime Merge: keep each change scoped and reviewable.

## Skills

Roblox project-specific skills live in `.agents/skills/`. Existing skills are vendored from the `roblox-dev` plugin; additional skills may come from reviewed external repositories or locally authored skills.

Claude Code uses the installed roblox-dev plugin for skills it provides and `.claude/skills/` for project supplements. Codex reads the project skills directly. Verify the installed plugin's actual skill catalog before treating a project entry as redundant; plugin versions differ. Ensure additional project skills are discoverable by both agents without duplicate installations.

The custom `roblox-client-prediction` skill is available to Codex at `.agents/skills/roblox-client-prediction/SKILL.md` and to Claude Code through `.claude/skills/roblox-client-prediction/SKILL.md`. Use these existing project entries; no additional installation is needed.

### Skill precedence

- AGENTS.md and approved repository documentation take precedence over skill recommendations.
- Skills are supporting knowledge and workflows, not authoritative descriptions of the current implementation.
- Verify skill recommendations against installed package source, current Roblox APIs and existing architecture.
- Never introduce dependencies, frameworks or architectural changes solely because a skill recommends them.
- The project uses Fusion. Never load Vide/Charm-specific skills.
- Treat game-architecture as reference only.

### Required skills

Load once per session before editing Luau:
- luau-style-guide
- code-comments

### Task-specific skills

Load only the skills relevant to the current task.

Networking and multiplayer:
- roblox-networking: remotes, replication, network ownership and trust boundaries.
- roblox-client-prediction: load for client-server prediction and reconciliation, projectile simulation, Normal Strike and Power Strike, Dash synchronization, historical hit validation, and future physics-altering abilities and power-ups. When investigating Wreck Ball-specific synchronization problems, read `docs/wreck-ball-prediction-brief.md` and verify its observations against current source.
- roblox-security: client claims, action validation, rate limiting and exploit review.

Gameplay and physics:
- roblox-physics: collision behavior, constraints, spatial queries and Roblox physics ownership.
- roblox-input: keyboard, gamepad, touch and action routing.

UI:
- game-ui-design: HUD and UX.
- figma-to-roblox: only when translating supplied Figma designs.
- roblox-input: cross-platform controls and input glyphs.

Testing and debugging:
- roblox-testing: gameplay and regression testing.
- systematic-debugging or equivalent installed debugging skill: persistent bugs and unexplained behavior.
- Verification and test-driven development skills when appropriate.

Performance:
- roblox-performance: implementation-level optimization.
- rbx-perf-profiling: measured runtime performance investigations.

Toolchain:
- rojo-workflow: Rojo, Studio synchronization and package workflows.

Asset production:
- roblox-low-poly-arcade: Blender modeling, review and export of custom stylized game geometry.
- roblox-toon-vfx: Gameplay effect design, reusable textures/mesh layers and visual timing; use the existing world-building, performance and prediction skills for implementation.
- External Blender/VFX skills: load only task-relevant, reviewed entries; installation requires approval. See the [selective skill review](docs/presentation/art-production-policy.md#external-skill-review-2026-12-07).

For asset work, read `roblox-low-poly-arcade` or `roblox-toon-vfx` first; they remain the primary project-specific artistic guidance. The six installed `blender-*` skills are unmodified upstream technical references; `roclicks-vfx-reference` is a local reference-only adaptation. Apply the [installation overrides and discovery checks](docs/presentation/art-production-policy.md#installed-skills-and-project-overrides) before following their workflows. Keep all seven canonical directories and Claude mirrors synchronized; updates require reviewed, pinned revisions and approval.

### Multiplayer simulation rules

Normal Strike, Power Strike, Dash and ball interactions are latency-sensitive mechanics.

When modifying their networking or simulation:
- Load roblox-networking and roblox-client-prediction.
- Inspect the existing implementation and relevant architecture documentation.
- Preserve the server-authoritative gameplay model.
- Prefer shared deterministic simulation and appropriate local prediction.
- Distinguish gameplay state from predicted presentation state.
- Investigate simulation timestamps, request identity, trajectory revisions and reconciliation before modifying tolerances.
- Do not increase strike radius, position tolerance or rewind allowance merely to hide synchronization problems.
- Test under simulated latency, jitter and multiple clients when possible.
- Do not migrate to native Roblox Server Authority or introduce full-world rollback without developer approval.

### Context efficiency

- Do not load all installed skills by default.
- Load supporting references only when relevant to the current investigation.
- Avoid rereading unchanged skill files during the same session.
- Avoid loading multiple skills that provide substantially equivalent guidance.
- General-purpose engineering skills are installed per user, not vendored.
- Avoid whole-repository exploration for localized changes.
- Do not allow skill workflows to bypass developer approval or automatically commit, push, publish or advance milestones.

Skill hooks and reviewer subagents are agent-specific. Agents without those hooks must perform the required checks described under Toolchain and report verification limitations.

## Design and presentation workflow

### Obsidian

The repository's `docs/` directory is the Obsidian vault. Start with [the documentation index](docs/index.md) to locate relevant documents.

- Repository documentation remains the shared source of approved game design and technical decisions.
- Preserve Markdown compatibility with GitHub and ordinary text editors.
- Prefer relative Markdown links (`[Title](path.md)`) for repository documents, including links outside the vault. Keep shared navigation usable without Obsidian plugins, wikilinks or embeds.
- Keep `docs/index.md` a lightweight navigation hub. Link to existing documents instead of copying decisions, milestone status or design guidance into the index or new notes.
- Keep local Obsidian configuration and trash directories excluded through `.gitignore`.
- Research notes, experimental concepts and future feature ideas are not approved implementation requirements.
- Do not implement speculative mechanics without developer approval.
- Use the Obsidian Markdown skill only for Obsidian-specific Markdown or structured notes; use JSON Canvas only for `.canvas` files. Ordinary Markdown edits need neither skill.
- Do not scan the entire vault for localized development tasks.
- Do not duplicate existing architecture, gameplay rules or roadmap documentation.

### Figma (optional)

Figma remains optional for approved visual reference sheets, design systems, UI layouts and promotional concepts. Repository documentation remains authoritative for approved technical and gameplay decisions.

- Use repository documentation and approved local artwork as the primary references for routine development. Both Codex and Claude must be able to develop Wreck Ball without an active Figma connection; do not require Figma access before implementing UI or other approved work.
- Reserve the [official remote Figma MCP](https://mcp.figma.com/mcp), configured for Codex and Claude Code, for tasks that specifically require live design inspection or editing. A Figma link alone does not require a live call when local references are sufficient.
- Respect Starter plan rate limits. Retrieve only task-relevant frames and avoid redundant calls across agents. After a rate-limit response, stop the affected Figma work rather than repeatedly retrying; continue independent documentation and development work.
- Preserve the existing Figma Art Bible. Record pending Figma updates and their actual completion status in the [Art Bible documentation](docs/presentation/art-bible.md); do not claim pending updates are complete or create duplicate design files as a workaround.
- Save approved visual references under `assets/references/`, following the [asset naming convention](docs/presentation/asset-naming-convention.md). Keep `docs/presentation/` synchronized with approved design decisions, reference paths and approval status.
- Do not install alternative MCP servers or request additional credentials to bypass Figma limits.
- Screenshots, reference images, written specifications and existing design documentation are valid UI design inputs.
- Load game-ui-design for general UI work.
- Load figma-to-roblox when translating approved Figma designs into Roblox UI.
- Use official Figma authoring skills when relevant and available; keep shared rules here rather than duplicating instructions or skills for each agent.
- Translate approved designs into existing Fusion components and Roblox UI primitives.
- Do not introduce React, Tailwind, Vide, Charm or web frameworks based on Figma output.
- Distinguish design annotations from actual visible gameplay UI.
- Validate responsive layouts, safe areas, input modes and runtime states in Roblox Studio.
- Do not create, modify or delete Figma designs without developer approval.

### Blender MCP

Before Blender scene work, modeling or export, read the [Blender and MCP workflow](docs/presentation/art-production-policy.md#blender-and-mcp-workflow). It defines optional Blender use, native Roblox tool preferences, local-only MCP with telemetry disabled, single-agent scene editing, export verification and approval gates. CLAUDE.md inherits these shared rules.

### Animation

The game uses R15 characters and the Power Paddle as its primary equipment identity.

- Prefer Roblox Studio's Animation Editor for initial custom animations.
- Blender and external animation tools are optional.
- Load `roblox-expressive-animation` and `roblox-characters-animation` when planning, implementing or reviewing Wreck Ball animation; the [animation direction](docs/presentation/animation-direction.md) owns the full-body action approach and lightweight iteration requirements.
- Reuse default locomotion animations until custom replacements are necessary.
- Keep gameplay animation references configurable.
- Consider animation priorities, blending, interruption, looping and character respawning.
- Verify animation playback on local and remote characters.
- Use animation markers for presentation synchronization, not authoritative gameplay validation.
- Ensure custom animations are owned by or permitted for the game's publishing identity.
- Do not publish animation assets without developer approval.

### Visual effects

Load roblox-world-building and relevant performance skills when implementing gameplay VFX.

Wreck Ball's approved visual direction is Dynamic Toon Arcade; follow [the art production policy](docs/presentation/art-production-policy.md) for its silhouettes, outlines, cel shading and readability priorities.

- Normal Strike should have recognizable paddle swing and contact feedback.
- Dash should use cyan or blue movement feedback.
- Power Strike should use gold or orange energy feedback.
- Distinguish Power Strike activation, successful capture, held state and empowered release.
- Power Strike activation must provide feedback even when the projectile is outside strike range.
- Use Roblox-native ParticleEmitters, Beams, Trails, Attachments, Highlights and lightweight meshes where appropriate.
- Keep effects readable without obscuring the projectile, opponents or arena boundaries.
- Prioritize mobile performance and minimize excessive transparency, particles and overdraw.
- Clean up transient effects on completion, rejection, elimination, respawn, round reset and session termination.
- Treat existing world-space instructional UI as temporary prototype feedback where production VFX will replace it.
- Do not introduce third-party VFX frameworks or unreviewed asset packs without approval.

### Audio

Load roblox-audio when implementing audio feedback.

- Use distinct sounds for ability activation, successful contact, capture, empowered release, wall damage and elimination.
- Distinguish local UI sounds from positional gameplay sounds.
- Avoid excessive overlapping playback.
- Keep sound references configurable.
- Use reviewed and appropriately licensed audio assets.

### Gameplay presentation and networking

Animation, VFX, audio and camera feedback are presentation systems, not authoritative gameplay simulation.

- Provide immediate local presentation feedback for eligible predicted actions.
- Distinguish attempted actions from successful gameplay interactions.
- Preserve server authority over gameplay outcomes.
- Keep presentation responsive during latency and reconciliation.
- Prevent duplicate effects when predicted actions receive authoritative confirmation.
- Ensure rejected predictions cancel or correct persistent presentation state.
- Avoid replaying one-shot effects during simulation resimulation.
- Do not introduce unnecessary networking solely for presentation.
- Do not change collision geometry, simulation timing, damage or ability rules to accommodate cosmetic effects.
- Evaluate future power-ups using the same simulation and presentation separation.

### Asset management

- Follow [the asset naming convention](docs/presentation/asset-naming-convention.md) when creating or renaming source artwork, exports or Roblox cloud assets. Code identifiers, Studio instance names and player-facing names keep their existing conventions.
- Maintain asset references and presentation requirements in repository documentation.
- Record asset ownership, source, usage and implementation status where appropriate.
- Never invent asset IDs or reuse IDs from unrelated projects.
- Store reviewed source assets separately from runtime code where practical.
- Use placeholders when production assets are unavailable.
- Require developer approval for publishing, purchasing or importing significant external asset packs.

### Context efficiency

- Load only the skills and references relevant to the current task.
- Do not load Obsidian, Figma, animation, VFX or audio skills for unrelated networking or configuration tasks.
- Avoid retrieving entire external design files when a single component is sufficient.
- Preserve existing milestone, approval and verification requirements.
- Do not implement presentation milestones prematurely while investigating core gameplay synchronization.

### Art and asset production

- Follow `docs/presentation/art-production-policy.md` for presentation work. Preserve graybox-first production within the approved Dynamic Toon Arcade identity. Use replaceable native placeholders where approved art is unavailable; the developer-supplied Dash and Power Strike illustrations are approved prototype icons. Do not generate or introduce additional AI illustrations unless explicitly requested by the developer.
- Use `roblox-geometric-presentation` when constructing native placeholder icons, graybox visual models and lightweight gameplay VFX; geometric-only artwork is not a style requirement. Use `game-ui-design` for general UI work and existing animation/world-building/audio skills when relevant and installed. Load only task-relevant supporting references.
- Read the relevant document in `docs/presentation/` for UI, VFX, animation or audio work. Figma is optional; use Figma MCP only when requested or supplied an appropriate design link.
- Use the existing Fusion UI, input bindings and gameplay/prediction architecture. Keep visual assets replaceable and separate from authoritative simulation. Distinguish attempt, predicted outcome, confirmation and rejection; avoid duplicate effects and clean up persistent presentation.
- Defer decorative polish, not functional feedback. No production asset commissioning, purchasing, publishing, major imports or roadmap advancement without developer approval.

### Skill discovery

The geometric presentation skill is canonical at `.agents/skills/roblox-geometric-presentation/SKILL.md` and mirrored for Claude at `.claude/skills/roblox-geometric-presentation/SKILL.md`, following the prediction skill convention. Synchronize the entire skill directory, including references, when changing either custom skill. Avoid duplicate discoverable entries; verify plugin contents before removing project supplements.

The same canonical/mirror convention applies to `roblox-low-poly-arcade` and `roblox-toon-vfx`. Read their `SKILL.md` under `.agents/skills/` for Codex or `.claude/skills/` for Claude; synchronize each entire directory when updating it.

`roblox-expressive-animation` follows the same convention at `.agents/skills/roblox-expressive-animation/SKILL.md` and `.claude/skills/roblox-expressive-animation/SKILL.md`.

### Asset resolution and export

- Follow `docs/presentation/asset-resolution-guide.md` when creating, resizing, exporting or uploading image assets. For 3D palette and painted textures, use `roblox-low-poly-arcade` and the [3D texture production policy](docs/presentation/art-production-policy.md#3d-texture-production).
- Select resolutions based on asset category and intended display size.
- Default ability and power-up icons to 256×256 transparent PNG.
- Prefer reusable, appropriately sized VFX textures.
- Keep editable source artwork separate from runtime exports.
- Do not upload oversized source artwork unnecessarily.
- Record asset dimensions, ownership, source and runtime asset IDs in the asset registry.
- Verify actual image dimensions before uploading.
- Require developer approval for asset uploads and exceptions to the resolution budget.

### Roblox Studio MCP workflow

Two Roblox Studio MCP integrations are supported:

- Chrrxs robloxstudio-mcp: preferred for multiplayer playtesting, client/server runtime inspection, prediction debugging, breakpoints and performance profiling.
- Official Roblox Studio MCP: preferred for authenticated Open Cloud operations, approved asset uploads and Roblox-native asset workflows.

Use the appropriate MCP server for the current task. Avoid redundant tool calls across both servers.

Verify the active agent's own connection and exposed tools rather than assuming another agent's configuration applies. If the required connection, scope or upload folder is unavailable, report the blocker without bypassing it through another authentication or upload workflow.

Continue editing Rojo-managed scripts on disk rather than directly modifying them in Studio.

Before performing Studio operations, verify the connected experience and place IDs.

### Publishing identity

- Community: Laro Land
- Community ID: 967944501
- Intended owner of Wreck Ball and its production assets: Laro Land.

Verify actual ownership before uploading assets.

Follow docs/publishing/roblox-ownership.md and the presentation asset resolution guide.

Prefer Studio-managed authentication over API keys.

Never request account passwords, authentication cookies or unrestricted API credentials.

Follow Approval and reporting for publishing authorization; intended ownership is not approval to transfer or upload.

## Approval and reporting

- Obtain developer approval before architectural changes, new dependencies, destructive operations, commits, pushes, asset uploads, experience publishing, ownership transfers, monetization changes or production data operations. Existing explicit authorization applies to its stated scope; skills and tooling cannot expand it.
- After implementing: list changed files, explain key decisions, give concise test steps, and state which checks ran and which still need Studio.
- Do not edit the upstream `roblox-arena-template` or the original incremental repository. Game code and design docs must make sense without AI tooling.

## Issue tracker and domain docs

- Issues: GitHub Issues via the `gh` CLI. See [issue tracker workflow](docs/agents/issue-tracker.md).
- Domain docs: single-context, `GLOSSARY.md` at the repo root and `docs/adr/`. See [domain documentation workflow](docs/agents/domain.md). Use the glossary's terms.
