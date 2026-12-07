# Asset registry

Dynamic Toon Arcade prototype inventory. The developer approved uploading the two supplied icons and integrating them into the existing Fusion HUD. Both were uploaded through official Studio MCP on 2026-12-07, verified as approved Image assets, and configured in `AbilityUiConfig`. Names follow the [asset naming convention](asset-naming-convention.md); dimensions and export budgets belong to the [resolution guide](asset-resolution-guide.md).

Intended and verified published owner of both icons: Laro Land (Community/group `967944501`), confirmed by each Assets API response's `creationContext.creator.groupId`. The new experience (universe `10782084230`, place `130614782331682`) is also verified as group-owned; see [publishing ownership](../publishing/roblox-ownership.md). The developer confirmed their Owner role, approved export folder and absence of prior copies in private Images/Decals before upload. Both local 256 x 256 transparent PNGs retain their verified SHA-256 hashes and artwork. Source authorship/license remains developer-supplied rather than independently verified.

| Asset | Category | Source / asset ID | Owner / license | Status | Feature |
| --- | --- | --- | --- | --- | --- |
| Dash illustrated icon | PNG, verified 256 x 256 RGBA | [wb_icon_ability_dash.png](../../assets/presentation/icons/wb_icon_ability_dash.png); cloud name `wb_icon_ability_dash`; Image ID `122382183638822` | Developer-supplied; verified published owner: Laro Land group 967944501 | Moderation Approved; integrated; live ImageLabel loaded and visually verified | Dash HUD; primary Dynamic Toon Arcade reference |
| Power Strike illustrated icon | PNG, verified 256 x 256 RGBA | [wb_icon_ability_power_strike.png](../../assets/presentation/icons/wb_icon_ability_power_strike.png); cloud name `wb_icon_ability_power_strike`; Image ID `85898092760801` | Developer-supplied; verified published owner: Laro Land group 967944501 | Moderation Approved (initially Reviewing); integrated; live ImageLabel loaded and visually verified | Power Strike HUD |
| Dash geometric glyph | Native UI | `src/client/AbilityIcon.luau` | Project-authored | Implemented but hidden; superseded as primary art direction | Dash HUD |
| Power Strike geometric glyph | Native UI | `src/client/AbilityIcon.luau` | Project-authored | Implemented but hidden; superseded as primary art direction | Power Strike HUD |
| Paddle swing | Animation | TBD | TBD | Planned / verify existing | Normal Strike |
| Capture cue | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Held-ball cue | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Empowered trail | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Strike contact sound | Audio | TBD | TBD | Planned / verify existing | Strike |

Verification: both existing HUD ImageLabels reported `IsLoaded = true` in a solo Studio client. Screenshots were inspected on iPhone 7, iPad Pro M5 (13in), HD 1080 and Xbox presets: artwork fits, transparent backgrounds render, and existing dimming/borders remain. `ActiveIcon` stays empty to reuse each illustration. Device simulation was restored; physical-device input, Largest text, reduced-motion review and the full ability-state sweep remain unrun in this asset-only check. No experience publication or gameplay change was made.

Add records as needed. Mark verified placeholders, approved production assets and retired assets explicitly. Do not use TBD as a runtime asset ID.
