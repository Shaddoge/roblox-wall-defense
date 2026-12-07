# Asset registry

Dynamic Toon Arcade prototype inventory. The two supplied icons are approved for prototype use and preserved in the repository. Uploads remain deferred pending specific approval; the HUD uses blank icon placeholders. No new Roblox asset IDs were created. Verify creator ownership, license and runtime permissions before production use. Names follow the [asset naming convention](asset-naming-convention.md); dimensions and export budgets belong to the [resolution guide](asset-resolution-guide.md).

The intended asset owner is Laro Land (Community/group `967944501`). The new experience (universe `10782084230`, place `130614782331682`) is verified as group-owned; the pending local icons have no verified published asset creator or runtime ID. Current experience ownership and upload blockers are recorded in [publishing ownership](../publishing/roblox-ownership.md). Local alpha inspection on 2026-12-07 verified both PNGs are 256 x 256 with transparent backgrounds and all four corner pixels fully transparent. The naming migration preserved both files byte for byte by SHA-256. Existing cloud copies have not been ruled out; inventory verification must precede upload approval.

| Asset | Category | Source / asset ID | Owner / license | Status | Feature |
| --- | --- | --- | --- | --- | --- |
| Dash illustrated icon | PNG, verified 256 x 256 RGBA | [wb_icon_ability_dash.png](../../assets/presentation/icons/wb_icon_ability_dash.png); Roblox image ID pending | Developer-supplied; authorship/license not independently verified; intended upload owner: Laro Land group 967944501 | Approved prototype art; transparent export verified; upload approval, export-folder confirmation and duplicate check pending | Dash HUD; primary Dynamic Toon Arcade reference |
| Power Strike illustrated icon | PNG, verified 256 x 256 RGBA | [wb_icon_ability_power_strike.png](../../assets/presentation/icons/wb_icon_ability_power_strike.png); Roblox image ID pending | Developer-supplied; authorship/license not independently verified; intended upload owner: Laro Land group 967944501 | Approved prototype art; transparent export verified; upload approval, export-folder confirmation and duplicate check pending | Power Strike HUD |
| Dash geometric glyph | Native UI | `src/client/AbilityIcon.luau` | Project-authored | Implemented but hidden; superseded as primary art direction | Dash HUD |
| Power Strike geometric glyph | Native UI | `src/client/AbilityIcon.luau` | Project-authored | Implemented but hidden; superseded as primary art direction | Power Strike HUD |
| Paddle swing | Animation | TBD | TBD | Planned / verify existing | Normal Strike |
| Capture cue | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Held-ball cue | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Empowered trail | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Strike contact sound | Audio | TBD | TBD | Planned / verify existing | Strike |

Add records as needed. Mark verified placeholders, approved production assets and retired assets explicitly. Do not use TBD as a runtime asset ID.
