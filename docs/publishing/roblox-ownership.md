# Roblox publishing ownership

Verified on 2026-12-07 (Asia/Manila). The developer published a new copy directly under Laro Land and retained the original personal experience as a backup. This report does not authorize further publishing or asset uploads. Presentation policy, naming, resolution and individual inventory remain in their respective [documents](../index.md).

## Current result: approved uploads and HUD integration

The developer explicitly approved these two uploads and integration. On retry, the official Studio MCP accepted the existing files in their original directory; no allowlist bypass, relocation or alternate authentication was used. Assets API upload operations completed:

| Cloud name | Image ID | Operation ID | Verified creator / moderation |
| --- | --- | --- | --- |
| `wb_icon_ability_dash` | `122382183638822` | `2047192f-cc74-42d2-9706-ff573de0736a` | Group `967944501` / Approved |
| `wb_icon_ability_power_strike` | `85898092760801` | `87954f2b-8320-4f96-bb69-c06a6cf55834` | Group `967944501` / Approved (initially Reviewing) |

Both are directly uploaded Image assets, so their IDs are image content IDs rather than Decal wrapper IDs. GET asset reads verified the names, type, group creator and Approved moderation state. Requests specified expected price 0. The local PNGs were unchanged and their preflight hashes still matched. `AbilityUiConfig` now points to the two IDs; `ActiveIcon` remains empty to reuse the art across states. Rojo source readback confirmed both IDs arrived in the new place before playtesting.

Both existing Fusion HUD ImageLabels reported `IsLoaded = true`; screenshots were visually inspected on iPhone 7, iPad Pro M5 (13in), HD 1080 and Xbox presets. Images fit, transparency works, and existing dimming, borders and layout remain. The full state sweep, Largest text, reduced-motion and physical-device input checks were not run. Studio playtest stopped and device simulation restored to default. Runtime logs contained the existing ProfileStore/API-access and unrelated asset `203785492` warnings; no new icon load error was observed. StyLua and Rojo scratch build passed; Selene was attempted but API-dump retrieval failed. Git whitespace check passed.

The [registry](../presentation/asset-registry.md) owns the final asset records. Gameplay, architecture, roadmap progress and local artwork are unchanged. No experience publication, permission change, commit or push occurred. The experience still requires a separate publishing approval before these local source changes reach a published place.

Earlier audit and preflight findings below are retained as history, including the resolved upload-folder rejection. They do not describe current upload readiness; this result supersedes them.

## Verified publishing context

| Item | Verified value | Evidence |
| --- | --- | --- |
| Experience | Wreck Ball | Both MCP discovery tools and Open Cloud |
| Creator type | `Group` | Official and Chrrxs read-only Studio execution |
| Creator ID | `967944501` | Both Studio connections and Open Cloud `group: groups/967944501` |
| Community | Laro Land | Official group inventory tool lists `967944501` as Laro Land |
| Universe ID | `10782084230` | `game.GameId` and Open Cloud |
| Place/root place ID | `130614782331682` | Both MCP discovery tools, `game.PlaceId` and Open Cloud `rootPlace` |
| Personal backup | Universe `10781100961`, place `80948354916226`; previously verified creator User `3121216` | Prior ownership audit; deliberately retained and excluded from `servePlaceIds` |

Laro Land owns the new experience. This is a separate universe, not a transfer of the original. No transfer, deletion or publication was performed by this task. Intended ownership of future assets is Laro Land; it does not establish the creator of an asset that has not been uploaded or inspected.

## MCP and Rojo verification

| Integration | Observed result |
| --- | --- |
| Official `Roblox_Studio` | `list_roblox_studios` and `open_cloud_invoke` exposed; Edit connection `6263b515-254b-4ebe-b3c6-e2333bd4638c` reports the new universe/place. Ownership execution succeeded. |
| Chrrxs `robloxstudio` | `get_connected_instances` and read-only execution succeeded for `instance:saz-fwk`; same creator and universe/place, no multiplayer sessions. |
| Open Cloud | GET `/cloud/v2/universes/10782084230` returned 200 and the group/root-place identity above. Separate harmless GET probes with `asset:read` and `asset:write` each returned 200. No write endpoint was called. |
| Rojo target | `default.project.json` allows only place `130614782331682`; the backup is excluded. |
| Source parity | All 112 `src/` Luau files match the new Edit place by normalized UTF-8 byte length and rolling checksum. No source was edited in Studio. |
| Live synchronization | Rojo 7.7.1 started from this checkout on `localhost:34872` with the new allowlist. The plugin was observed disconnected; developer reconnect requested. Source parity is verified, but an active plugin connection/live propagation is not yet confirmed. |

The Rokit proxy could not resolve its executable in this sandbox; checks use the already installed pinned executables directly. No installation or tool configuration change was made. Claude Code must verify its own connections separately.

## Migration settings and existing assets

Read-only Open Cloud snapshot of the new universe:

| Setting | Value | Review implication |
| --- | --- | --- |
| Visibility | `PRIVATE` | Public release and external playtester access remain a separate review. |
| Description | Empty | Marketing copy has not been configured here. |
| Age rating | `AGE_RATING_13_PLUS` | Review audience eligibility and content questionnaire against the intended audience. |
| Devices | Desktop, mobile, tablet and VR enabled; console disabled | Console enablement requires a separate settings review; existing console HUD checks do not enable the platform. |
| Voice chat | Enabled | Review the intended social settings before release. |
| HTTP | `HttpService.HttpEnabled == false` | No enabled HTTP dependency was found in game source; leave unchanged. |
| Streaming | `Workspace.StreamingEnabled == true` | Preserve streaming-aware behavior; copied settings are not a new playtest. |
| Character appearance | `StarterPlayer.LoadCharacterAppearance == true` | No avatar setting was changed. R15 and remaining avatar/security settings still need Dashboard/Studio review. |

A new universe has separate persistence. `ProfileService` uses `PlayerData`; `LeaderboardStore` uses `Leaderboard_` stores and `LeaderboardSnapshots`. Both keep mock/in-memory Studio behavior. Copying a place does not establish continuity of live profiles, Coins, cosmetics, rankings, weekly snapshots or rewards. No production data was read, migrated or reset. Original data remains with the backup. There is no approved data migration in this task.

No hardcoded old universe/place IDs were found in `src/`. The active Rojo target and README were updated. The disposable `tools/studio-panel-timing.luau` safety guard now permits only the new place. Old IDs remain in dated playtest logs, trace JSON/READMEs and the backup record here as historical evidence; use the current project target when reproducing those trials. No Git history, architecture, roadmap progress or gameplay was changed.

The source scan found no configured custom asset IDs beyond illustrative comment examples. `PreloadAssets` lists no images/sounds/fonts; the two ability `Icon` and `ActiveIcon` fields remain empty. The Edit-place asset-property scan found only Studio CoreGui/plugin UI assets, outside game content. No game-owned custom image, mesh, audio or animation references were identified for a permission transfer. Runtime avatar/default animation/audio content and any dynamically loaded assets were not exercised; earlier asset warnings are not cleared by this audit. Private/restricted assets must be checked against the new universe before integration.

Dashboard-only settings remain unverified: Studio API access, full avatar configuration, audience/access controls beyond the snapshot, monetization/products/passes/badges, secrets, collaborator roles and the uploader's actual group asset-management role. Experience copying and granted MCP scopes do not prove those settings or permissions were copied. No settings or permissions were changed.

## Pending Dash and Power Strike upload readiness

The [asset registry](../presentation/asset-registry.md) owns paths, source/license, intended asset owner, verified published creator, dimensions and runtime IDs. The [naming convention](../presentation/asset-naming-convention.md) owns names and the [resolution guide](../presentation/asset-resolution-guide.md) owns export budgets.

| Export / intended cloud name | Dimensions and alpha | SHA-256 after byte-preserving rename |
| --- | --- | --- |
| `wb_icon_ability_dash.png` / `wb_icon_ability_dash` | 256 x 256 RGBA; prior pixel check: 33,820 fully transparent and 30,772 partial-alpha pixels; corner alpha all 0 | `e4c24262754ceb36c6b17440643b4c14a54aea2b373a6c4196c5d1c9c108e714` |
| `wb_icon_ability_power_strike.png` / `wb_icon_ability_power_strike` | 256 x 256 RGBA; prior pixel check: 22,701 fully transparent and 41,935 partial-alpha pixels; corner alpha all 0 | `c6691f17d5ff590ed840277d8723a6160325a80275be68634439442bcb707f71` |

Both local exports are ready by naming, dimensions and byte preservation. Authorship/license is developer-supplied, not independently verified. No published creator or image ID is recorded for either icon. Existing cloud copies have not been conclusively ruled out.

Official `search_asset` calls explicitly targeting Laro Land `groupId=967944501`, type Image, with empty, `dash` and `power` queries returned success with zero results. However, the tool's context incorrectly reported creator `User/0`, contradicting both live Studio APIs and Open Cloud. Treat this inventory result as inconclusive for duplicate detection; inspect the group's private images/decals and thumbnails in Creator Dashboard before uploading. Do not substitute public Creator Store results for private inventory evidence.

The exact existing export directory is:

`C:/Users/Adriel/Desktop/RobloxDev/Personal/roblox-wall-defense/assets/presentation/icons`

Its approval in this new experience's MCP Permissions remains unverified; the developer has been asked to confirm. Do not move or duplicate files to bypass the allowlist. Read-only tools cannot prove an actual upload would succeed, and no upload probe is authorized.

Roblox's [official Open Cloud MCP guide](https://create.roblox.com/docs/studio/mcp-open-cloud) documents per-person/per-game permissions, approved upload folders and uploads owned by the open game's owner. The official `rbx-permissions` skill supplied the harmless scope-probe procedure. Both asset scopes are granted here; actual group role permission and the file allowlist remain separate checks. Use Studio-managed authentication; no credentials or alternate upload path were used.

## Local verification for the copy and naming migration

Rojo scratch build passed with the new target. StyLua checks passed for `src` and the updated disposable probe. `selene src` was attempted but could not collect the Roblox standard library because its API dump request failed; no Selene pass is claimed. JSON parsing, the single-place allowlist, absence of a UTF-8 BOM and Git whitespace checks passed. Local Markdown links resolve, excluding the existing literal `[Title](path.md)` syntax example in `AGENTS.md`. Both renamed PNGs were rechecked as 256 x 256, 32-bit alpha images with all four corner alpha values 0; SHA-256 matched before and after each rename. No Studio playtest, actual upload, runtime icon integration or live data check was performed.

## Agent instruction audit

Restoration and synchronization completed on 2026-12-07 with developer approval for documentation and skill-discovery configuration only. Missing sections were merged from `0faa32e`; the current file was not reverted. `1622048` was not needed for the restoration. The newer skills, prediction, Dynamic Toon Arcade presentation, asset resolution, MCP and Laro Land publishing instructions remain in place.

| Restored material | Verified result |
| --- | --- |
| Project introduction and developer context | Restored game/template boundaries, Unity/C# learning context and small-step expectations. |
| Working with several agents | Restored handoff, dirty-tree preservation, scoped diffs and avoiding concurrent worktree edits; retained developer control of delegation. |
| Recommending an agent and model | Restored the four-tier model table, effort guidance and end-of-task recommendation. |
| Milestones | Restored current-marker ownership and milestone review gates; no roadmap edits. |
| Architecture | Restored authority, orchestration boundaries, configurable sessions, isolation and required-doc reading. Clarified Free Battle while queued as a future integration goal rather than current behavior. |
| Toolchain and verification | Restored Rojo/Rokit/pesde, package-source verification, Fusion and source checks (`selene src`, `stylua --check src`, Rojo scratch build). Documentation-only work uses whitespace, link and discovery/mirror checks; unavailable checks must be reported. |
| Approval and reporting | Restored general approvals and completion reporting, with newer upload/transfer/monetization boundaries consolidated into the shared authorization list. |
| Issue tracker and domain docs | Restored pointers to existing `docs/agents/issue-tracker.md`, `docs/agents/domain.md`, glossary and ADR workflow. |

`CLAUDE.md` retains `@AGENTS.md` and now contains Claude-specific skill discovery, Sonnet/Opus usage, Plan Mode and context-compaction preferences. Shared MCP routing, ownership, source-editing and approval rules are referenced through the import rather than repeated. Connection verification and blocker reporting apply to every agent through `AGENTS.md`.

## Project skill discovery

- `roblox-client-prediction`: discoverable in both project directories. `SKILL.md` and both reference files match by SHA-256; the existing mirrored directory was unchanged.
- `roblox-geometric-presentation`: added `.claude/skills/roblox-geometric-presentation/` as a repository mirror of the canonical `.agents/skills/` directory, following prediction's portable convention. `SKILL.md` and both references match by SHA-256. No plugin or dependency was installed.
- Claude's enabled `roblox-dev@crusherfire` plugin resolves to installed version `0.1.4`. Its manifest and actual `skills/` directory were inspected. **None of the seven junction skills exists in that plugin version**, so no duplicates were confirmed: `roblox-audio`, `roblox-characters-animation`, `roblox-input`, `roblox-networking`, `roblox-physics`, `roblox-security`, `roblox-world-building`. All seven junctions still point to their canonical project directories and were retained. Recheck after plugin upgrades rather than assuming later versions have the same catalog.

Local discovery paths and full mirrored-directory contents were verified; Claude's live skill picker was not exercised from Codex. No existing skill, plugin or junction was removed. Documentation links and whitespace checks passed. No gameplay checks were needed for this documentation/discovery-only change.

## Historical upload preflight and resolved folder blocker

### Final preflight, 2026-12-07

This update supersedes the earlier unresolved readiness findings above. The developer confirmed the exact `assets/presentation/icons` directory is approved in Studio MCP upload folders, confirmed their Laro Land Owner role, and manually inspected Laro Land's private Images and Decals inventory with neither ability icon present. Folder approval, role and duplicate clearance are developer-confirmed evidence, not independently read from the Dashboard by the agent. Rojo's connected project panel was observed at `localhost:34872` during the subsequent read-only UI check.

Live official Studio discovery and execution again confirmed creator `Group/967944501`, universe `10782084230`, place `130614782331682`. Separate harmless GET requests carrying `asset:read` and `asset:write` each returned 200 with Open Cloud group `groups/967944501`. A combined request including `universe:read` was refused because that additional scope is not granted; it is not needed for the successful asset-scope probes, and no permission expansion was requested.

Both local PNGs were rechecked as 256 x 256, 32-bit alpha images with transparent corners. Their SHA-256 values still match the table above; file sizes are 57,879 bytes (Dash) and 83,292 bytes (Power Strike). The proposed cloud names are exactly `wb_icon_ability_dash` and `wb_icon_ability_power_strike`, owned by Laro Land through the verified experience context.

The developer subsequently explicitly approved both named uploads and Fusion HUD integration. The first official `open_cloud_invoke` multipart POST for `wb_icon_ability_dash`, asset type Image, creator group `967944501`, expected price 0, was rejected by the local upload-folder gate: the exact PNG path was reported outside approved upload directories. No asset ID or operation was returned. The Power Strike upload was not attempted after this rejection, and no alternate upload path or file relocation was used.

The remaining blocker is saving/confirming `C:/Users/Adriel/Desktop/RobloxDev/Personal/roblox-wall-defense/assets/presentation/icons` in the connected game's Assistant Settings > MCP Permissions > Open Cloud upload directories. Earlier manual confirmation did not establish that the official tool's effective allowlist accepted the file. Existing approval continues to cover these two uploads and integration; no new upload approval is required when this gate is corrected. Afterward verify the returned asset creator and ImageLabel-compatible image IDs, update the registry, configure the existing Fusion HUD and verify rendering in Studio. Moderation and actual runtime loading remain post-upload checks. No successful asset upload, HUD integration, further experience publication, permission change, production data operation, dependency installation, commit, push or milestone advancement was performed.
