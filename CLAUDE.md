@AGENTS.md

# Claude Code specifics

Everything shared (project, architecture, toolchain, approvals, multi-agent rules) is in `AGENTS.md`. Keep this file to Claude-only preferences.

## Skills built for another stack

The `roblox-dev` skills assume Module Loader and Vide/Charm: skip the Vide skills (`vide`, `vide-charm`, `vide-performance`, `vide-ui-labs`), treat `game-architecture` as reference only, and apply the rest when relevant (Luau style, performance, Rojo/pesde, testing, game UI design). Load `luau-style-guide` and `code-comments` before editing Luau. Use installed Matt Pocock skills selectively for teaching, design, testing, debugging and review; avoid duplicating their instructions or invoking unnecessary skills.

## Models and usage

The model tiers and the end-of-task recommendation are in `AGENTS.md`. Claude Pro usage is limited, so recommend Opus only when the Top tier clearly applies, and implement an approved plan with Sonnet. Use Plan Mode for substantial changes, not minor ones. Do not spawn subagents unless asked.
