# Playtest log

Newest entry first. Each entry records what was observed, what changed because of it, and the next test. Fun is judged by the developer; record the verdict in their words, not as a claim.

## 2026-12-05: Repository setup baseline (no playtest)

**Observed (command line only, no Studio playtest was run):**

- `pesde install --locked` installs every package from the committed lockfile with no changes.
- `rojo build default.project.json` succeeds.
- `selene src`: 0 errors, 0 warnings.
- `stylua --check src`: one inherited formatting issue, in `src/server/FreeBattleService.luau` (a missing space after `mapCycleTimer =`). Fixed the same day; the check is now clean.
- `luau-lsp analyze` with the Roblox type definitions reports 77 diagnostics in `src` (54 client, 23 server) and 50 in installed packages. They are Fusion type errors in the client UI (under the old solver there are 58 of the same kind) and `Remotes` children from `.model.json` files that the sourcemap does not expose. They are inherited, and not verified against Studio's own analysis.
- The inherited Lobby, Free Battle, queue and Arena flows were not exercised.

**Changed:** project identity (Rojo project name, pesde package, `.gitignore`, loading screen title), documentation, glossary, `servePlaceIds` for the new place, and the one formatting fix.

**Next test:** with Rojo connected to the Wall Defense place, play the inherited Lobby and Free Battle once with one client, to confirm the baseline before milestone 0.1.
