# Laro Land asset naming convention

Approved on 2026-12-07 for source artwork, exported asset filenames and Roblox cloud asset names. This policy is reusable across Laro Land games. Luau identifiers, Studio instance names and player-facing names keep their existing conventions.

## Format and namespaces

Use lowercase snake_case, with underscores separating the fields:

`<game>_<asset_type>_<subject>[_variant]`

File extensions follow the name, for example `wb_icon_ability_dash.png`. The Roblox cloud name matches the filename stem: `wb_icon_ability_dash`. Source artwork uses the same naming structure with its appropriate editable-source extension; keep sources separate from runtime exports.

| Namespace | Use |
| --- | --- |
| `wb` | Wreck Ball assets |
| `shared` | Assets genuinely reusable across Laro Land games |

Assign each future game a distinct namespace before producing its assets. Community ownership alone does not make an asset `shared`. Names identify intended use; they do not prove ownership or usage permission.

## Asset types

| Prefix | Asset category |
| --- | --- |
| `ref` | Reference artwork and concept studies; separate from runtime exports |
| `icon` | UI icons |
| `img` | General UI images |
| `tex` | Surface textures |
| `vfx` | Visual effects and effect textures |
| `anim` | Animations |
| `sfx` | Sound effects |
| `bgm` | Background music |
| `mesh` | Individual meshes |
| `mdl` | Complete models |
| `mat` | Materials |
| `decal` | World-space decals |
| `promo` | Promotional artwork |

Choose the type by its use: an effect texture uses `vfx`, while a surface texture uses `tex`. A UI image uses `icon` or `img` even if Roblox's import workflow returns a Decal asset.

## Subjects, variants and states

Use meaningful subjects and suffixes, such as `wb_vfx_power_strike_capture`, `wb_icon_ability_dash_active` or `shared_sfx_ui_confirm`. State/variant suffixes describe a real difference; keep state out of the artwork name when Fusion supplies that state dynamically.

Use zero-padded numeric suffixes for interchangeable variations, for example `wb_sfx_wall_hit_01` and `wb_sfx_wall_hit_02`. Keep padding consistent within a set, widening it if the set requires more digits. Use version suffixes such as `_v02` only when distinct revisions must coexist, not on every export. Dimensions, ownership, license and publication status belong in their respective records rather than routine filename suffixes.

## Pending ability icons

| Local export | Roblox cloud name |
| --- | --- |
| `assets/presentation/icons/wb_icon_ability_dash.png` | `wb_icon_ability_dash` |
| `assets/presentation/icons/wb_icon_ability_power_strike.png` | `wb_icon_ability_power_strike` |

These are byte-preserving renames of the existing prototype exports. Their verified 256 x 256 dimensions, alpha channels and artwork are retained. Their current Roblox image IDs and publication status are recorded in the [asset registry](asset-registry.md); naming approval alone does not authorize upload or integration.

## Responsibilities and migration

- This convention owns namespaces and asset naming.
- The [resolution guide](asset-resolution-guide.md) owns dimensions, file formats and export budgets.
- The [publishing ownership report](../publishing/roblox-ownership.md) records verified experience ownership, permission evidence and upload readiness.
- The [asset registry](asset-registry.md) owns individual file paths, intended asset owner, verified published creator, source/license, runtime IDs and status. Keep intended ownership distinct from verified ownership.
- The [art production policy](art-production-policy.md) owns visual direction and production approvals.

Before a rename, inspect references and update them with the file in one scoped change. Compare file hashes before and after; preserve artwork and avoid duplicate exports. Existing unrelated assets retain their names until a separate scoped migration is approved. Cloud asset renames and uploads require their own approval.

The initial review found unprefixed filename examples in the resolution guide and references to `dash_256.png` and `power_strike_256.png`. Those examples and references were updated; no unrelated asset was renamed. `CLAUDE.md` inherits this shared policy through its `AGENTS.md` import.
