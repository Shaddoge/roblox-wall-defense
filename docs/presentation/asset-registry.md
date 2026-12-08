# Asset registry

Dynamic Toon Arcade prototype inventory. The developer approved uploading the two supplied icons and integrating them into the existing Fusion HUD. Both were uploaded through official Studio MCP on 2026-12-07, verified as approved Image assets, and configured in `AbilityUiConfig`. Names follow the [asset naming convention](asset-naming-convention.md); dimensions and export budgets belong to the [resolution guide](asset-resolution-guide.md).

Intended and verified published owner of both icons: Laro Land (Community/group `967944501`), confirmed by each Assets API response's `creationContext.creator.groupId`. The new experience (universe `10782084230`, place `130614782331682`) is also verified as group-owned; see [publishing ownership](../publishing/roblox-ownership.md). The developer confirmed their Owner role, approved export folder and absence of prior copies in private Images/Decals before upload. Both local 256 x 256 transparent PNGs retain their verified SHA-256 hashes and artwork. Source authorship/license remains developer-supplied rather than independently verified.

| Asset | Category | Source / asset ID | Owner / license | Status | Feature |
| --- | --- | --- | --- | --- | --- |
| Dash illustrated icon | PNG, verified 256 x 256 RGBA | [wb_icon_ability_dash.png](../../assets/presentation/icons/wb_icon_ability_dash.png); cloud name `wb_icon_ability_dash`; Image ID `122382183638822` | Developer-supplied; verified published owner: Laro Land group 967944501 | Moderation Approved; integrated; live ImageLabel loaded and visually verified | Dash HUD; primary Dynamic Toon Arcade reference |
| Power Strike illustrated icon | PNG, verified 256 x 256 RGBA | [wb_icon_ability_power_strike.png](../../assets/presentation/icons/wb_icon_ability_power_strike.png); cloud name `wb_icon_ability_power_strike`; Image ID `85898092760801` | Developer-supplied; verified published owner: Laro Land group 967944501 | Moderation Approved (initially Reviewing); integrated; live ImageLabel loaded and visually verified | Power Strike HUD |
| Dash geometric glyph | Native UI | `src/client/AbilityIcon.luau` | Project-authored | Implemented but hidden; superseded as primary art direction | Dash HUD |
| Power Strike geometric glyph | Native UI | `src/client/AbilityIcon.luau` | Project-authored | Implemented but hidden; superseded as primary art direction | Power Strike HUD |
| Paddle swing | R15 animation | No retained runtime clip or published ID; see [animation direction](animation-direction.md) | Project-authored work planned | Authoring and runtime integration deferred; superseded upper-body experiment excluded from snapshot | Normal Strike |
| Capture cue | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Held-ball cue | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Empowered trail | Native VFX | TBD | TBD | Planned / verify existing | Power Strike |
| Strike contact sound | Audio | TBD | TBD | Planned / verify existing | Strike |

Verification: both existing HUD ImageLabels reported `IsLoaded = true` in a solo Studio client. Screenshots were inspected on iPhone 7, iPad Pro M5 (13in), HD 1080 and Xbox presets: artwork fits, transparent backgrounds render, and existing dimming/borders remain. `ActiveIcon` stays empty to reuse each illustration. Device simulation was restored; physical-device input, Largest text, reduced-motion review and the full ability-state sweep remain unrun in this asset-only check. No experience publication or gameplay change was made.

Add records as needed. Mark verified placeholders, approved production assets and retired assets explicitly. Do not use TBD as a runtime asset ID.

## Art Bible reference pack v2

### Subsequent animation correction reference

[wb_ref_animation_arcade_ace_concept.png](../../assets/references/animation/wb_ref_animation_arcade_ace_concept.png): developer-supplied PNG, verified 1491 × 1055, 2,200,969 bytes. SHA-256: `e4de8e8e4cf59c3e3b73d9691e15713cec4ddce18136be8033feaad9c264cb97`. Supplied file retained unchanged; author/license not independently verified; no Roblox runtime ID. Current animation/key-pose direction: two dedicated Power Strike animations (Activate and Strike), with stopped/energized Ball as gameplay/VFX state. Not production animation or a finalized character turnaround. Supersedes any earlier interpretation requiring separate Capture/Hold/Release authored animations; older contextual references remain preserved. **Figma image import pending due to Starter MCP call limit**; text corrections are saved. See [Art Bible status](art-bible.md#power-strike-animation-correction-2026-12-07).

### Original v2 inventory

Canonical library and approval boundaries: [Art Bible](art-bible.md). All files below are developer-supplied reference pack copies under `assets/references/`, visually inspected locally and imported into the existing Figma file on 2026-12-07. SHA-256 comparisons verified byte-identical copies; no existing assets were overwritten or deleted. Dimensions were read from the actual PNG files.

These are reference-library assets, with **no new Roblox runtime IDs**. Source authorship/license is not independently verified. Intended project publishing identity is Laro Land; the external Volley Bomb screenshot remains third-party inspiration and is not Laro Land-owned artwork.

| Reference | Verified pixels | Status / use |
| --- | --- | --- |
| [Arcade Ace](../../assets/references/characters/wb_ref_arcade_ace_concept.png) | 1254 × 1254 | Approved character direction; paddle/ball superseded; final turnaround pending |
| [Palette](../../assets/references/style/wb_ref_palette.png) | 2400 × 1480 | Approved color direction; separate team/ability semantics |
| [Original equipment concept](../../assets/references/equipment/wb_ref_equipment_concepts.png) | 2400 × 1480 | Primary approved design reference for the Extended Arcade Striker and Energy Ball. Dimensions remain provisional. |
| [Normal Strike study](../../assets/references/vfx/wb_ref_strike_prototype.png) | 1254 × 1254 | Character/action/VFX reference only; old equipment; not final icon |
| [Dash prototype](../../assets/references/vfx/wb_ref_dash_prototype.png) | 256 × 256 | Character/action/VFX reference only in this library; older character |
| [Power Strike prototype](../../assets/references/vfx/wb_ref_power_strike_prototype.png) | 256 × 256 | Character/action/VFX reference only in this library; old equipment/character |
| [VFX shapes](../../assets/references/vfx/wb_ref_vfx_shape_studies.png) | 2400 × 1470 | Concept diagram; no final textures or motion |
| [Floating Energy Platform](../../assets/references/environment/wb_ref_floating_energy_platform.png) | 794 × 555 | Primary environment styling; original diagram screenshot, not final materials |
| [Three-platform perspective](../../assets/references/environment/wb_ref_three_platform_world_layout.png) | 812 × 777 | Spatial concept; not to scale; sightlines/elevation untested |
| [Volley Bomb](../../assets/references/environment/ext_ref_volley_bomb_world_layout.png) | 2048 × 1138 | External screenshot; spatial organization only, no copying/runtime use |
| [Retractable wall](../../assets/references/environment/wb_ref_retractable_wall_states.png) | 1032 × 946 | Separate wall-state study; illustrative 2-HP example; actual mode rules authoritative |
| [Laro Land emblem](../../assets/references/branding/shared_ref_laro_land_emblem.png) | 1024 × 1024 | Approved studio emblem reference; developer supplied |

The source pack at `assets/art_bible_reference/` is a handoff, not a second maintained reference library. Canonical project paths are the links above. Supplied `wb_ref_` and `shared_ref_` names follow the reference category. The supplied `ext_ref_volley_bomb_world_layout.png` name is retained as an explicit provenance exception for this external screenshot; it does not establish a new game namespace. Historical UI screenshots and the combined platform/wall diagram were omitted from this import without deleting unrelated repository assets.

### Supplementary Striker turnaround

The developer-supplied generated [Striker turnaround](../../assets/references/equipment/wb_ref_equipment_striker.png) is a verified 1536 × 1024 PNG and is approved for supplementary construction and presentation reference. The [Art Bible](art-bible.md#character-and-equipment-direction) resolves differences in silhouette, dimensions, colors and budget. The sheet is local reference art with no Roblox asset ID.

The retained Extended Arcade Striker is the visually approved [dimensional palette source](../../assets/sources/models/wb_mesh_extended_arcade_striker_palette_relief.blend), its [180-triangle FBX](../../assets/models/wb_mesh_extended_arcade_striker_palette_relief.fbx) and [16 x 16 RGBA palette export](../../assets/models/wb_tex_extended_arcade_striker_palette.png). The Blender source packs the same palette; no duplicate standalone source PNG is retained. Local export checks and the R15 sizing comparison are recorded in the [production checkpoint](extended-arcade-striker-plan.md#dimensional-palette-refinement), together with the retained review images. The leading visual size is 3.5 studs. Intended publishing owner is Laro Land. Production mesh/texture IDs, persistent palette behavior in Play mode, low-graphics verification and gameplay integration remain pending.

Earlier textured and flat-palette experiments and superseded animation preview artifacts are excluded from this commit snapshot. The approved reference artwork, full-body animation direction and expressive-animation skill remain available for later authorized work.
