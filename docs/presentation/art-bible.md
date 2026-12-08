# Wreck Ball — Art Bible

Canonical visual library: [Wreck Ball — Art Bible in Figma](https://www.figma.com/design/QfroNILCoQLsa5NzbNmbs5/Wreck-Ball?node-id=0-1). The developer supplied this existing file; its empty page was populated and named **Wreck Ball — Art Bible** on 2026-12-07. No duplicate Figma file was created. The supplied file's URL/title slug remains Wreck-Ball.

This is a reference library, not production artwork or a replacement for [gameplay rules](../gameplay-rules.md), [architecture](../architecture.md) or the [roadmap](../roadmap.md). The developer's Art Bible brief and reference pack v2 authorize this organization and documentation. No gameplay, Studio geometry, runtime icons or milestones change.

## Status and source hierarchy

Routine development uses this repository's approved documentation and artwork under `assets/references/` as primary references for both Codex and Claude. Live Figma access is optional and reserved for work that specifically needs live inspection or editing. Preserve the existing Figma file while rate-limited; do not retry repeatedly or use alternative MCP servers/credentials to bypass the limit. Keep approved decisions and reference status current here while continuing independent work.

- **Approved direction:** Dynamic Toon Arcade, Arcade Ace character identity, Extended Arcade Striker and single-band Energy Ball direction, three distinct floating platforms and the supplied studio emblem.
- **Concept diagrams:** equipment geometry, VFX shapes, platform materials/arrangement and wall-state examples. Approval of a direction does not finalize diagram dimensions, materials or production assets.
- **Prototype illustrations:** action, character and VFX references only in this library. Dash and Power Strike remain separately approved runtime prototype icons in the [UI style guide](ui-style-guide.md); that does not make them canonical character masters.
- **Pending references:** turnarounds, final models, consistent final ability artwork, actual layout captures, tested sightlines, production textures, UI specimens and marketing art.
- **Future exploration:** character cut-ins and other polish; no current implementation requirement.

The v2 selection supersedes the earlier reference pack. Historical HUD screenshots and the combined platform/wall study are excluded from this library; excluded repository assets must not be deleted. Use current UI documentation. Preserve the original approved masters for future work rather than treating the latest illustration as canonical.

## Figma organization

One page contains nine editable, clearly named reference frames:

1. Visual Foundations: style principles, palette reference and status hierarchy.
2. Character Design: Arcade Ace direction and pending view/pose list.
3. Equipment Design: paddle/ball schematic, states and provisional scale.
4. Abilities, Animation & VFX: prototype action studies, shape language and external links.
5. UI Design System: current Fusion behavior, documentation pointer and pending specimens.
6. Arena, Lobby & Environment: primary platform styling, spatial references and separate wall study.
7. Marketing & Branding: supplied Laro Land emblem and pending promotional references.
8. Asset Guidelines & Visual Consistency: repository policy pointers and production separation.
9. Future Presentation Polish: deferred cut-in references and constraints.

Twelve reusable local paint styles use the prefix `Wreck Ball/`:

| Group | Name and hex |
| --- | --- |
| Team/Blue | Primary #2376E7; Accent #13D7ED; Shadow #1649A4 |
| Team/Red | Primary #E43D45; Accent #FF6269; Shadow #A92336 |
| Shared | Midnight Navy #111C32; Warm Ivory #FFF1D2; Golden Skin #FFCD43; Chestnut Hair #A64B2C; Power Gold #FFB800; Strike Light #DEEAFF |

Paint styles satisfy the requested reusable color foundation; no color variable collection was added. These illustration colors do not replace multiplayer player-color assignments or collapse team, ability, gameplay-state and UI semantics. UI components/variants remain pending verified implementation specimens; this task does not approve new UI layouts.

## Character and equipment direction

**Arcade Ace** is the canonical UI and promotional illustration character only (latest developer clarification, 2026-12-07). Players retain their own R15 Roblox avatars; consistent gameplay animations, equipment, VFX and audio provide visual identity across those avatars, as described in [animation direction](animation-direction.md). Arcade Ace's illustration identity is spiky chestnut hair, yellow Roblox-style skin, two trailing headband ribbons, athletic jacket with white sleeve stripes, white undershirt, navy pants with white side stripes, navy fingerless gloves and chunky sneakers. Red/Blue variants keep identical facial features, hair, proportions and clothing silhouette. Only appropriate jacket, headband and equipment accents change team color.

The headband illustration supplies character direction only: its paddle and ball are superseded by the equipment schematic. Full-body front, side, rear, three-quarter, expressions, outfit/hair details and team comparison remain pending. So do consistent idle, strike, Dash, Power Strike and victory pose sheets.

The [turnaround brief](arcade-ace-turnaround-brief.md) records the reviewed first master-sheet scope and review criteria. Artwork remains pending; review of the brief is not additional production authorization.

The [original equipment concept](../../assets/references/equipment/wb_ref_equipment_concepts.png) is the primary silhouette and proportion reference for the Extended Arcade Striker and Energy Ball. The [generated Striker turnaround](../../assets/references/equipment/wb_ref_equipment_striker.png) is approved as a supplementary reference for construction and presentation views. Its compact silhouette, dimensions, color callouts and printed triangle budget are superseded by the production requirements below. This clarification applies to the local references. The Figma Equipment Design frame has not been updated for it.

**Extended Arcade Striker:** elongated octagonal head with longer tapers at the lower corners, a long narrow grip and a thin profile. The provisional blockout is 3.5 studs long overall, with a 2.3 × 1.4-stud head, 1.2-stud grip and 0.25-stud thickness. Keep the striking face warm ivory (`#FFF1D2`) and the grip midnight navy (`#111C32`). The outer housing, rear housing and flat chevron take the assigned Match color from the existing eight-seat palette. Red and Blue illustrations show promotional color treatments.

The default Striker's dimensional refinement may use approximately 200–300 triangles or fewer where the detail improves the arcade look. The current candidate uses 180 with a protective rim, recessed ivory face and lightly raised chevron. Keep this allowance specific to the Striker. Prefer one shared mesh, a simple bevel and the shared palette. The [Striker plan](extended-arcade-striker-plan.md) records the retained 180-triangle relief candidate, palette and 3.0/3.5/4.0-stud R15 checks. The paddle is visual equipment and leaves hitboxes and strike range unchanged.

**Energy Ball:** ivory spherical shell, one prominent band; cool gray neutral, cyan standard energized, gold empowered presentation. Preserve the physical silhouette and actual gameplay states. Final geometry/trail reference sheets are pending.

Use the [3D texture production policy](art-production-policy.md#3d-texture-production) for equipment and the Energy Ball. Prefer shared palette swatches for simple color regions and efficient low-resolution painting when graphics benefit from it. Preserve the approved color roles, including separate seat colors and ability-state effects.

## Power Strike animation correction (2026-12-07)

The developer-supplied animation patch/key-pose sheet supersedes any reference implying Capture, Hold and Release each need a separate authored animation. Power Strike needs only **Activate** (`wb_anim_power_strike_activate`) and **Strike** (`wb_anim_power_strike_strike`). The primary action poses are Normal Strike, Dash, Power Strike Activate and Power Strike Strike. The brief stopped-ball panel illustrates gameplay/VFX state, not a separate major animation. Existing concept and prototype references remain contextual, not finalized production assets or approved turnarounds.

Activation gives immediate character/gold-orange feedback regardless of Ball range. In valid range, the Ball stops briefly with orange energizing VFX and no directional trail. The player may manually strike using existing empowered speed/aim rules, or let the opportunity expire: restore the previous travel direction at configured effective base speed, clear energy and resume normal presentation, with no swing/contact effect. Activation never auto-strikes. The [gameplay clarification](../gameplay-rules.md#power-strike-clarification-2026-12-07), [animation library](animation-direction.md#core-authored-animation-library) and [VFX states](vfx-direction.md#power-strike) own the details.

Source review found proximity-gated activation, saved incoming speed on expiry and server-confirmed capture/release. These remain separate implementation work; no gameplay/configuration changes are made by this patch.

The developer supplied [the corrected key-pose sheet](../../assets/references/animation/wb_ref_animation_arcade_ace_concept.png), verified as a 1491 × 1055 PNG. Retain that supplied filename rather than creating a duplicate under the suggested `wb_ref_animation_key_poses.png` name. The appearance views are illustrative, not finalized turnarounds; the old action illustration at left does not supersede the approved equipment schematic.

**Pending Figma update — rate-limited:** the official MCP accepted the text corrections, core animation list and pending-import note, which were visually checked. It then returned the Starter-plan tool-call limit when preparing the supplied PNG for import. No image node or upload was completed. `whoami` still confirmed the Starter plan, View seat and Admin role. The existing pending-import note in Figma still says the local file is unavailable; this paragraph supersedes that stale status. On a future task specifically requiring live Figma editing, after access is available, replace that note and import the existing local PNG into section 04 without creating a duplicate file or deleting older contextual references. This remains pending, does not block repository-based development, and is not a reason to poll or retry the rate-limited service.

## Environment direction

The original Floating Energy Platform diagram is the **primary styling reference**: neutral surface, chunky midnight navy base, restrained single cyan strip, simple low-poly geometry and open surroundings. These material/color concepts are not finalized specifications.

Use the three-platform perspective study and Volley Bomb screenshot for **spatial organization**: central social Lobby with match sightlines, distinct Match Arena and separate Free Battle platform. Avoid enclosed stadiums, roofs, grandstands and obstructions. Distances, orientation, elevations, dimensions and transitions need spatial testing; do not derive gameplay geometry from the illustration.

Ahten City is secondary inspiration for court markings, color composition and restrained mechanical/energy details only. Do not copy third-party layouts, characters, textures or assets.

Use the separate retractable-wall state study for presentation. Preserve generated 2–8-player layouts, territory assignments, contraction, spawns, collisions and session isolation. Keep territory visuals configurable. Pending references include actual layout captures, top-down arrangement, lobby sightline testing, court/spawn markings, goal openings, barriers, signage and the modular platform kit. No production map is created.

## Implementation differences and verification

- `WallDefenseConfig.Arena.WallHeightStuds = 6` is verified in source. `Court:SetPanelHeight` proportionally lowers visuals from their original height; ball validation does not read the visual part.
- The wall diagram is an illustrative 2-HP example, not a universal mode contract. Classic Defense starts with 2 Lives; Breakthrough currently configures 3 Panels per Wall and 1 hit per Panel. Zero HP/Panel failure must follow the active mode's rules; exposed goal and actual scoring are distinct.
- Free Battle while queued is a later integration goal, not a completed behavior established by this reference board. Three-platform world organization is approved art direction, not an implemented map or new session system.
- Out-of-range Power Strike activation feedback is a presentation target. The current UI guide records a capture-range activation guard; this task does not change it.
- Some introductory game-design/gameplay prose describes historical milestones. Current scoped architecture records, rules and source must be checked before implementation; this task does not rewrite unrelated gameplay documentation.

The official MCP accepted authoring in the supplied file despite `whoami` reporting a Starter plan, View seat and Admin role. This proves this file's operations worked, not unrestricted authoring permissions. All 12 upload responses confirmed placement; final inspection found 12 image fills, 12 paint styles and no overlapping top-level frames. Environment and character sections were visually inspected. No Studio tests are needed for this documentation/reference-only change.

## Reference inventory and production policy

The [asset registry](asset-registry.md#art-bible-reference-pack-v2) owns the local file inventory, dimensions and status. Copies under `assets/references/` were checked against the supplied pack using SHA-256 and preserve all 12 images byte-for-byte. The untracked source pack remains untouched.

Follow [art production policy](art-production-policy.md), [naming](asset-naming-convention.md), [resolution](asset-resolution-guide.md), [UI](ui-style-guide.md), [animation](animation-direction.md), [VFX](vfx-direction.md), [audio](audio-direction.md) and [publishing ownership](../publishing/roblox-ownership.md). Use existing Fusion components and Roblox primitives. Final ability exports default to 256 × 256 transparent PNG without HUD frames/keycaps; master references retain source resolution. No React, Tailwind, Vide or Charm.

Immediate predicted presentation must distinguish attempts, predicted outcomes, confirmations and rejections; cancel persistent rejected effects and deduplicate confirmations/resimulation. Preserve server authority, gameplay validation and simulation timing. The visual library creates no runtime animations, VFX, sounds, assets or uploads to Roblox.

## External inspiration

These are linked inspiration references, not bundled production assets or independently verified motion studies. No external screenshots were downloaded in this task.

- [Omega Strikers Steam gallery](https://store.steampowered.com/app/1869590/Omega_Strikers/): action and ball readability.
- [Directional arc](https://cdn.cloudflare.steamstatic.com/steam/apps/1869590/ss_dea7e40b696c9cb04e91043d364c668fef9d8ad5.1920x1080.jpg?t=1666983144) and [ball trail](https://cdn.akamai.steamstatic.com/steam/apps/1869590/ss_c7424bfa43f01dc1e2c150b4de7a529e921269f2.1920x1080.jpg?t=1697734055): VFX reference links.
- [Goal explosions](https://omegastrikers.wiki.gg/wiki/Goal_Explosions): scoring feedback inspiration, not a cosmetics implementation.
- [Ahten City](https://liquipedia.net/omegastrikers/Ahten_City): secondary court styling.
- [Character goal cut-in](https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1869590/ss_4afe03fe4daa2b981697626dcd356abae7ca6f7d.1920x1080.jpg?t=1780941066) and [Gamer Juliette showcase](https://www.youtube.com/watch?v=ITds6UkIASA): future cut-ins only. Pack timestamps (Core Strike 2:03, Goal Screen 2:39) are supplied annotations, not independently inspected timing.

Cut-in subject (Arcade Ace, customized illustration or actual avatar), timing and animation remain undecided. Future work must preserve controls, active-play visibility, pacing, mobile performance and reduced-motion access. No final wordmark or promotional art was generated.
