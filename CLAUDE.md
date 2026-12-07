@AGENTS.md

# Claude Code specifics

Follow the shared instructions in `AGENTS.md`; keep this file limited to Claude-specific preferences and skill discovery.

## Skill discovery

- Use `roblox-dev` plugin skills when available. Discover project supplements through `.claude/skills/`; do not load their canonical `.agents/skills/` copies a second time.
- The custom prediction and geometric presentation entries live at `.claude/skills/roblox-client-prediction/SKILL.md` and `.claude/skills/roblox-geometric-presentation/SKILL.md`. Follow the shared synchronization rules in `AGENTS.md`.
- Custom asset skills are discoverable at `.claude/skills/roblox-low-poly-arcade/SKILL.md` and `.claude/skills/roblox-toon-vfx/SKILL.md`; their routing and production rules are shared through `AGENTS.md`.
- Approved external Blender skills and the local `roclicks-vfx-reference` adaptation use the same `.claude/skills/<name>/SKILL.md` mirror convention. Use these entries once; do not also load their `.agents/skills/` copies.
- If a required skill is absent from Claude's catalog, read its canonical project path as a fallback and report the discovery gap. Inspect the installed plugin before classifying local entries as duplicates; do not install duplicates.

## Models and context

Follow the model tiers and end-of-task recommendation in `AGENTS.md`. Claude Pro usage is limited: recommend Opus only for the Top tier, and use Sonnet to implement an approved plan. Use Plan Mode for substantial changes, direct implementation for minor ones.

- Keep Claude's context focused on the current task; use the shared context-efficiency rules in `AGENTS.md`.
- Do not use auto memory or session summaries to override approved repository instructions.
- When compacting context, preserve the task, milestone, approval boundaries, modified files, decisions, unresolved blockers and verification results. Preserve uncertainty rather than treating unverified work as complete.
