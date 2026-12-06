@AGENTS.md

# Claude Code specifics

Everything shared (project, architecture, toolchain, approvals, multi-agent rules) is in `AGENTS.md`. Keep this file to Claude-only preferences.

## Skills

The skill rules are in `AGENTS.md` under Skills. Claude Code loads the `roblox-dev` skills from its installed plugin, so the copies in `.agents/skills/` are for Codex. Use installed Matt Pocock skills selectively.

## Models and usage

The model tiers and the end-of-task recommendation are in `AGENTS.md`. Claude Pro usage is limited, so recommend Opus only when the Top tier clearly applies, and implement an approved plan with Sonnet. Use Plan Mode for substantial changes, not minor ones. Do not spawn subagents unless asked.
