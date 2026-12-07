## Skills

Roblox project-specific skills live in `.agents/skills/`. Existing skills are vendored from the `roblox-dev` plugin; additional skills may come from reviewed external repositories or locally authored skills.

Claude Code loads the original roblox-dev skills through its plugin. Codex reads the project skills directly. Ensure additional project skills are discoverable by both agents without duplicate installations.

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

Figma is an optional visual design and prototyping tool, not a required development dependency.

- Do not require Figma designs before implementing UI.
- Use Figma MCP only when the developer supplies a relevant design link or explicitly requests Figma integration.
- Respect Starter plan limitations and avoid unnecessary MCP calls.
- Screenshots, reference images, written specifications and existing design documentation are valid UI design inputs.
- Load game-ui-design for general UI work.
- Load figma-to-roblox only when translating supplied Figma designs.
- Translate approved designs into existing Fusion components and Roblox UI primitives.
- Do not introduce React, Tailwind, Vide, Charm or web frameworks based on Figma output.
- Distinguish design annotations from actual visible gameplay UI.
- Validate responsive layouts, safe areas, input modes and runtime states in Roblox Studio.
- Do not modify approved external designs without developer approval.

### Animation

The game uses R15 characters and the Power Paddle as its primary equipment identity.

- Prefer Roblox Studio's Animation Editor for initial custom animations.
- Blender and external animation tools are optional.
- Load roblox-characters-animation when implementing or investigating animation systems.
- Reuse default locomotion animations until custom replacements are necessary.
- Keep gameplay animation references configurable.
- Consider animation priorities, blending, interruption, looping and character respawning.
- Verify animation playback on local and remote characters.
- Use animation markers for presentation synchronization, not authoritative gameplay validation.
- Ensure custom animations are owned by or permitted for the game's publishing identity.
- Do not publish animation assets without developer approval.

### Visual effects

Load roblox-world-building and relevant performance skills when implementing gameplay VFX.

Wreck Ball's visual direction is clean, colorful and readable arcade action.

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

## Proposed addition to AGENTS.md

Merge these rules into the existing Skills / Design and presentation workflow sections; do not replace the entire file. Remove conflicting older art-policy wording only after reviewing it. Preserve all existing approval, milestone and verification rules.

### Art and asset production

- Follow `docs/presentation/art-production-policy.md` for presentation work. Wreck Ball uses a graybox-first, art-later approach: geometric placeholders and native Roblox primitives by default. Do not generate or introduce AI illustrations unless explicitly requested by the developer.
- Use `roblox-geometric-presentation` for prototype icons, graybox visual models and lightweight gameplay VFX. Use `game-ui-design` for general UI work and existing animation/world-building/audio skills when relevant and installed. Load only task-relevant supporting references.
- Read the relevant document in `docs/presentation/` for UI, VFX, animation or audio work. Figma is optional; use Figma MCP only when requested or supplied an appropriate design link.
- Use the existing Fusion UI, input bindings and gameplay/prediction architecture. Keep visual assets replaceable and separate from authoritative simulation. Distinguish attempt, predicted outcome, confirmation and rejection; avoid duplicate effects and clean up persistent presentation.
- Defer decorative polish, not functional feedback. No production asset commissioning, purchasing, publishing, major imports or roadmap advancement without developer approval.

### Skill discovery

The custom skill resides in `.agents/skills/roblox-geometric-presentation/SKILL.md` for Codex. Make the same skill available to Claude Code through the existing project skill-discovery convention (normally `.claude/skills/roblox-geometric-presentation/SKILL.md` if no plugin or shared link already provides it). Avoid duplicate discoverable entries and keep any mirrored copy synchronized.
