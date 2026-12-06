# Vendored skills

Codex reads these skills from `.agents/skills/`. They are unmodified copies of the `roblox-dev` skills (MIT, see `LICENSE-roblox-dev`) from [Crusherfire-Media/roblox-skills](https://github.com/Crusherfire-Media/roblox-skills), plugin version 0.1.4.

Included: `code-comments`, `figma-to-roblox`, `game-architecture`, `game-ui-design`, `luau-style-guide`, `rbx-perf-profiling`, `roblox-performance`, `roblox-testing`, `rojo-workflow`.

Left out on purpose: `vide`, `vide-charm`, `vide-performance`, `vide-ui-labs` (this project uses Fusion, not Vide). Some included skills mention them or `roblox-dev:` prefixes and `CLAUDE.md`; read those as the equivalent skill folder here and `AGENTS.md`.

Not carried over, because they are Claude Code features: the `skill-gate`, `after-edit`, `skill-hints` and `verify-gate` hooks and the `reviewer` subagent. Load the skills by hand as `AGENTS.md` describes and run the checks listed there.

To update, replace a folder with the same folder from a newer plugin release and change the version above. Do not edit the copies in place.
