# Art and Asset Production Policy

## Production philosophy

Wreck Ball follows a graybox-first, art-later approach with **Dynamic Toon Arcade** as its approved visual identity, inspired by the developer-supplied [Dash sample](../../assets/presentation/icons/wb_icon_ability_dash.png). Prioritize gameplay responsiveness, multiplayer synchronization, readability, performance and human playtesting before investing significantly in production artwork. Grayboxing controls production effort; it does not restrict the visual identity to geometric-only symbols.

## Approved visual identity

The [Art Bible](art-bible.md) records the approved character/equipment and floating-platform direction, the canonical Figma library and reference status. It preserves the distinction between approved direction, conceptual diagrams and finished production assets.

Colorful, competitive and energetic arcade action: bold silhouettes, thick dark outlines, two-tone or three-tone cel shading, clear action poses and directional motion. Keep forms readable on PC, console and mobile. Apply this language to characters, the Power Paddle, the Energy Ball, HUD icons, powerups, strike/Dash/Power Strike effects, wall and elimination effects, future cosmetics and promotional art.

- The ball must remain easy to track against the arena and through action effects. Use a bright energy core and distinct trail language for normal, fast, captured and empowered states; pair color with shape or motion cues. These are visual mappings of existing state, not new mechanics.
- The Power Paddle is chunky, stylized signature equipment, recognizable at a glance and suitable for normal and Power Strikes. Avoid overly realistic sports equipment.
- Characters use stylized Roblox R15 proportions, chunky expressive silhouettes, simplified faces, cel-shaded clothing and hair, bold outlines and strong action poses. See [animation direction](animation-direction.md).
- Dash uses cyan/blue and a directional silhouette. Power Strike uses gold/orange and distinct activation, successful capture, held and empowered release stages. See [VFX direction](vfx-direction.md).
- Keep arena surfaces and decoration calmer and cleaner than the action effects. Outline and shading choices must preserve ball, paddle, opponent and boundary visibility without excessive rendering cost.
- HUD icons follow the same outlined, cel-shaded action language. The two developer-supplied illustrations are approved prototype icons; see the [UI style guide](ui-style-guide.md) and [asset registry](asset-registry.md).

**Exaggerated Arcade Action** is the approved animation direction alongside Dynamic Toon Arcade. Build strong whole-body silhouettes, sharp acceleration and quick recovery with purposeful pose-to-pose motion. Keep actions responsive at gameplay camera distance and use VFX to reinforce direction and impact. Follow the [animation direction](animation-direction.md) for pose targets and motion review. Production animations require developer visual approval, and uploads retain their separate approval gate.

## Powerup visual system

Each future powerup should define an icon, world pickup model, activation burst, active-state aura and impact/result effect. Give each a strong color identity with matching shapes and motion across those five elements. This is an art specification for approved future powerups, not authorization to add mechanics or advance milestones.

## Development assets

- Use simple geometric placeholders and Roblox-native primitives by default, shaped and colored toward Dynamic Toon Arcade. Use approved supplied artwork where available.
- Use basic models for equipment, projectiles, arenas and environmental objects. Keep placeholder visuals easy to replace.
- Use simple trails, rings, discs, highlights, particles and functional animations to communicate gameplay actions.
- Keep cyan/blue as the Dash accent and gold/orange as the Power Strike accent. Use shape and motion as well as color for recognition.
- Defer decorative polish, not gameplay feedback. Avoid unnecessary detail and premature final artwork.

## 3D texture production

Use simple geometry, intentional color regions and the fewest material and texture assets that preserve the Dynamic Toon Arcade look at the actual gameplay camera distance. Apply this to equipment, the Energy Ball, cosmetics, props, Lobby and Arena decorations, pickups and trophies. Evaluate surface approaches in this order:

1. Native Roblox materials and colors.
2. A compatible shared palette.
3. A small custom palette.
4. Low-resolution UV painting for intentional graphics or surface details.
5. A larger dedicated map when the target view shows a visible improvement.

For palettes, place UVs safely inside padded swatches. Reuse Art Bible colors and palette assets across compatible models. Use opaque swatches for fixed colors and transparent swatches for assigned colors when Studio verifies `SurfaceAppearance.AlphaMode = Overlay`. Check filtering, mipmaps, asset processing, UV precision and low graphics quality. Increase swatch size or padding when needed for color stability.

Paint large, readable grip markings, graphics, highlights, decorative patterns or stylized shading where painting preserves quality at lower overall cost. Combine paint and palette mapping when useful. Keep editable sources separate from runtime exports. Reuse textures across simple color variants and minimize unique materials, unused atlas space, unnecessary maps and complex Blender preview shaders. Evaluate loading, reuse and maintenance before combining unrelated assets in an atlas.

Compare triangles, vertices after UV and normal splits, MeshParts, materials, texture dimensions and reuse, draw calls, alpha overdraw, download size, and visual quality on mobile. Raw image byte estimates are for comparison. Measure in Studio and profile on target hardware before claiming runtime memory or performance gains. The [resolution guide](asset-resolution-guide.md#3d-textures) gives starting sizes. Use the existing VFX, UI and publishing media guidance for effects, icons and illustrations, including their own screen coverage, transparency, animation and flipbook needs.

## Blender and MCP workflow

Blender MCP is optional, for custom 3D equipment, cosmetic meshes and geometry that benefits from external modeling. Prefer native Roblox Parts for simple platforms, retractable walls and environmental structures; prefer Roblox Studio's Animation Editor for initial R15 gameplay animations and Roblox-native components for [gameplay VFX](vfx-direction.md#implementation-guardrails). Arcade Ace is UI and promotional illustration only: players retain their R15 avatars; do not create a replacement playable character model.

Keep MCP local to the developer's computer, with no remote exposure or tunnels, and disable Blender MCP telemetry. Before scene work, inspect the active connection, add-on status, scene and viewport; confirm telemetry is off. If telemetry is on, disable it with the exposed telemetry control and verify status before continuing. Only one agent may modify a Blender scene at a time; hand off explicitly before another agent edits it.

For an approved modeling task:

1. Read the [Art Bible](art-bible.md) and task-relevant approved local reference images. Follow documented dimensions, palettes and equipment silhouettes; retain provisional dimensions as provisional. Prioritize simple low-poly geometry, clear silhouettes and mobile performance. Smooth shading is appropriate where needed, including spherical surfaces.
2. Preserve editable `.blend` sources separately from runtime exports, following the [asset naming convention](asset-naming-convention.md). Save checkpoints before substantial changes. Do not overwrite approved source assets without developer approval.
3. Before export, verify normals, transforms, mesh complexity, materials, scale, origin and grip placement. Compare multiple views against the approved reference. Confirm export compatibility; Blender shader graphs do not necessarily transfer to Roblox.
4. Verify imported scale, grip alignment and appearance in Roblox Studio before marking the asset production-ready. Keep visual geometry independent of authoritative gameplay collision and strike validation; never adjust gameplay reach to match a cosmetic mesh.
5. Record source/export paths, verification status and ownership in the [asset registry](asset-registry.md). Follow the [resolution guide](asset-resolution-guide.md) and [publishing ownership workflow](../publishing/roblox-ownership.md). Asset uploads and publishing require developer approval.

Downloading third-party models, using external AI model-generation services or introducing dependencies requires developer approval. This workflow does not authorize production, gameplay changes or milestone advancement. Use project skills `roblox-low-poly-arcade` for custom geometry and `roblox-toon-vfx` for effect production; `roblox-geometric-presentation` remains the native placeholder workflow.

Connection verification on 2026-12-07 reported Blender 5.3.0, add-on 2.2 with matching protocol 18, working scene inspection and viewport screenshots, and telemetry disabled. Recheck the live connection for future work; this records verification, not a pinned toolchain requirement.

### External skill review (2026-12-07)

Status: approved selective installation completed on 2026-12-07; **no bundled scripts executed**. Sources below identify reviewed and installed revisions. Inspection covered candidate instructions, supporting references, script inventories, imports and relevant mutation/export/upload paths; this is a static compatibility review, not a full security audit or runtime certification.

| Source and reviewed revision | Finding and recommendation |
| --- | --- |
| [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills/tree/9e2c3aa216bafc7561287b1dcd3a40a09e69f508) | Declares Blender 5.2+, verified upstream on 5.3. Installed `blender-core`, `blender-scene-setup`, `blender-hardsurface-modeling`, `blender-game-optimization`, `blender-export-pipelines` and `blender-asset-qa`, all metadata version **1.2.0**, with complete selected directories and upstream LICENSE in each. `blender-stylized-npr`, `blender-lighting-lookdev` and `blender-rendering` remain excluded. |
| [zriptic/roclicks-skills: roblox-vfx](https://github.com/zriptic/roclicks-skills/tree/a8b66c1bb9cad59cc7c188a0688e80a0637a9f55/roblox-vfx) | Installed local adaptation **`roclicks-vfx-reference` 1.0.0**, not upstream `roblox-vfx`. Retains artistic/technical craft guidance with both MIT notices, including TabooHarmony attribution. Excludes LESSONS precedence, runtime/modules, scripts, dependencies, folder conventions, replication and upload procedures. |
| [adnvli/vfxskill](https://github.com/adnvli/vfxskill/tree/f17b9a60a4ac5af06dfaaff211eed8a379864351) | Similar VFX coverage, but broader animation tooling overlaps existing skills. Node scripts, Open Cloud upload helper and a headless Blender job that resets the scene increase adaptation work. Do not install alongside the preferred source. |
| [ProjectDevRate VFX skill](https://github.com/ProjectDevRate/Roblox-Skill-for-AI/tree/dfb988cd6a18edea0e7b1f5fd69f4e51888a3604/skills/vfx-particles-and-beams) | Compact native-component guidance with cleanup and performance notes; overlaps existing world-building/performance skills and adds less art-production depth. No installation recommended. |
| [ozanzeng/blender-LPM-skill](https://github.com/ozanzeng/blender-LPM-skill/tree/687d0a46f1280bc7d11dbf83539840100ec909dc) | Supplemental silhouette/budget review only. Upstream reports testing on 5.2; 5.3 execution unverified here. Universal flat shading, Unity output conventions and an external paid turnaround-generation path do not fit this project. No installation recommended. |
| [WojciechJelen/roblox-dev-kit](https://github.com/WojciechJelen/roblox-dev-kit/tree/5da8287710294664aa203455e323d2e500cad8f3) | Supplemental export/check guidance only. Its setup stack and shell/API-key upload workflow overlap or conflict with the installed toolchain and Studio-managed authentication. No collection installation recommended. |

All six repositories expose MIT licenses at the reviewed revisions. Applicable licenses/attribution accompany installed files. These licenses cover the skill code/text, not every referenced third-party asset. Only approved Blender directories and the locally adapted VFX reference are vendored; no third-party model or texture assets are included.

Blender scripts use `bpy`, `bmesh`, `mathutils`, bundled `_bpyx` helpers and, in some paths, NumPy. Core can launch a subprocess; scene fixes can purge/transform data; optimization can replace meshes; export writes files and applies temporary changes. Review exact options and target copies before execution. Project naming, grip origins, measured stud conversion and asset budgets override generic presets. QA's Roblox profile must not be treated as an authoritative universal import specification, especially for intentionally open effect meshes. Check current Roblox documentation for the actual asset category before export.

The preferred VFX scripts introduce host NumPy/Pillow, optional ffmpeg/ffprobe, Studio content-folder preview writes/deletion and Blender render/export helpers. Its fixed 1024-pixel flipbook output exceeds the project's default sheet budget. These scripts are excluded from the installed supplement; any later use requires separate review and dependency approval. Blender helpers are plausible on 5.3 but have not been executed here.

Live status rechecked Blender 5.3.0/add-on 2.2. Actual exposed tools include `get_addon_status`, `get_scene_info`, `look` and `execute_blender_code`, matching the proposed Blender execution path. Asset-search/import, generation and telemetry/feedback tools are also exposed; external libraries/generators remain disabled. Both Studio servers expose Luau execution and screenshots (`robloxstudio`: `execute_luau`/`capture_screenshot`; official `Roblox_Studio`: `execute_luau`/`screen_capture`). Basic inspection is therefore adaptable; external Capture/Build helpers are not installed capabilities. No new Studio execution or import tests were run. Keep the existing server-routing, experience verification and upload approval workflow.

Existing world-building, geometric-presentation, character-animation, performance and prediction skills were inspected first. They already cover native construction, R15 playback, cleanup, measurement and reconciliation; the new project skills add asset-specific modeling and effect-production decisions. Codex uses canonical `.agents/skills/` entries and Claude their `.claude/skills/` mirrors. The inspected Claude `roblox-dev` 0.1.4 catalog contains neither new skill. Verify file parity and routing when updating; a future fresh session must confirm live catalog discovery.

#### Installed skills and project overrides

The six Blender directories retain upstream instructions, references and scripts byte-for-byte at the revision above; upstream Git blob hashes were checked before installation. They are technical supporting skills. `roclicks-vfx-reference` is a locally rewritten, reference-only adaptation with its own version and pinned source attribution. Canonical entries are `.agents/skills/<name>/`; complete, byte-identical Claude mirrors are `.claude/skills/<name>/`. No global/plugin installation was added. Updates are manual: obtain approval for the new revision, review changes, preserve notices and synchronize the complete directories. Never automatically pull newer upstream files.

Use `roblox-low-poly-arcade` and `roblox-toon-vfx` first. Resolve upstream conflicts as follows:

- Project naming, asset budgets and approved silhouettes win over Unreal-style prefixes, generic collection layouts and engine-limit presets. A paddle uses its documented grip origin, not a generic prop base origin. Establish and measure the unit conversion for each export/import path; do not assume a metre-based preset matches a stud-based recipe.
- Use live MCP status/scene/viewport inspection first. An upstream instruction to run `env_report.py` or a QA script is not automatic execution approval. Installation does not authorize scene mutation, source replacement or batch cleanup. Review script options, scope operations to the authorized asset and preserve source copies. Do not reset the live scene or silently fall back to a headless workflow.
- Load installed sibling skills only as needed. References to uninstalled baking, PBR, rigging, rendering or other collections are optional future work, not a reason to install dependencies or expand scope. Watertightness, UVs and origin checks must fit the actual category; intentionally open effect surfaces are not failed solid equipment.
- Roblox shaders, supported maps, import limits and runtime fidelity require current Roblox documentation and Studio validation. Generic upstream toon shaders, LOD chains and suggested collision settings do not prescribe this game's runtime. Preserve independent gameplay collision and strike validation.

**NPR decision:** keep `blender-stylized-npr` excluded. Its banded color, shadow tint and shaped-normal ideas can aid look development, but its main implementation inserts Blender shader nodes/drivers, uses EEVEE-only Shader to RGB, and offers Line Art/Freestyle or engine-specific outline passes. It explicitly says node toon shading does not export. Custom outline-normal data assumes a matching engine shader; it is not a Roblox import guarantee. [Roblox's supported PBR maps](https://create.roblox.com/docs/art/modeling/surface-appearance) describe a texture-map workflow rather than importing that Blender node graph. Selective bevels, smooth/hard normals and solid-color materials are already covered by the installed modeling skill and primary project skills. Extra hull geometry/materials would need mobile and Studio evaluation. NPR remains an optional source for a separately requested Blender preview/illustration task, not a prerequisite for Dynamic Toon Arcade runtime assets.

**Validation and discovery:** standard-library checks passed for 18 metadata entries, nine complete directory mirrors, 27 installed upstream content blobs, 69 local links and syntax parsing of 15 Python files without executing them. Licenses were checked against pinned source blobs. No duplicate names were found per agent surface or among the inspected global/plugin catalogs. This is a check of the present simple frontmatter structure, not a general YAML parser. Current Codex catalog already exposes the two custom project skills; the seven newly installed entries require a catalog refresh to confirm automatic discovery. The optional Python validator remains unavailable without PyYAML; no dependency was installed. Upstream `blender-core` also uses a `compatibility` field that this optional validator's narrow allowlist rejects; preserve the upstream field rather than altering it to satisfy that checker.

For exact fresh-session checks:

1. Start a new Codex session with this repository as its working directory. Send: “Check your available skill catalog for these nine names: roblox-low-poly-arcade, roblox-toon-vfx, blender-core, blender-scene-setup, blender-hardsurface-modeling, blender-game-optimization, blender-export-pipelines, blender-asset-qa, roclicks-vfx-reference. Identify their discovered paths. Read their frontmatter only; do not run scripts, change Blender, install anything or create assets.” Confirm all nine names appear once, with canonical `.agents/skills/` paths. Manual file reading alone does not prove catalog discovery.
2. Start a new Claude Code session in the same repository and send the same prompt. Confirm all nine entries resolve once through `.claude/skills/`, without a second plugin/global entry for any name. Confirm `CLAUDE.md` inherits `AGENTS.md` and the two custom skills remain primary. If an entry is absent, report the catalog gap and use its documented path temporarily; do not install another copy.
3. For either agent, explicitly request the relevant skill by its discovered name and ask for a read-only summary of the first modeling test's checks. Confirm it selects project direction first, observes the local overrides and proposes no scene or asset changes. This checks routing; a later approved modeling/export test must still verify execution and imported Studio appearance.

The connection is ready for an approved first modeling test on Blender 5.3.0: status and scene inspection succeed, protocol 18 matches and telemetry consent remains off. Blender's `look` tool is exposed and viewport capture was verified in the initial connection task. A minimal read-only API probe confirmed NumPy is available inside Blender and FBX/glTF export operators are registered; it changed no scene data. This installation does not execute modeling/export scripts or certify their full runtime behavior. Host Python/NumPy paths and exporter round-tripping remain to be checked if the first test needs those optional paths; use existing capabilities and report gaps rather than installing dependencies automatically.

## AI-generated artwork

- AI-generated artwork is not the default approach for development assets. Use simple placeholders where approved artwork is unavailable.
- Explore generated concepts only when explicitly requested by the developer. Do not automatically incorporate them into the game or consider them approved production assets.
- The supplied illustrated Dash and Power Strike icons are explicitly approved for this prototype update. Preserve their source PNGs; do not replace them with geometric equivalents solely because of the former placeholder policy. This approval does not authorize unrelated image generation.

## Production artwork

After human playtesting validates the core gameplay and the relevant milestone is approved, progressively replace placeholders within Dynamic Toon Arcade. Prefer original, handcrafted, commissioned or appropriately licensed artwork, particularly for branding, promotional material and signature cosmetics. Evaluate readability, consistency, ownership and mobile performance. Approval of the visual direction and the two supplied icons does not authorize production commissioning, purchases, unrelated publishing, significant external packs or roadmap advancement. Figma and external art tools are optional, not prerequisites.

## Technical requirements

- Keep asset references configurable following existing project conventions and separate from gameplay logic.
- Visual replacement must not alter collision geometry, physics, gameplay timing, damage or ability rules.
- Animation, VFX, audio and camera feedback are presentation, not authoritative gameplay simulation.
- Distinguish attempted actions, predicted interactions and confirmed outcomes. Avoid duplicate effects after confirmation or replay. Reconcile and clean up persistent presentation on rejection, reset, elimination, respawn and session exit.
- Use lightweight effects that preserve projectile and arena readability on mobile.

## Asset management

Follow the [asset naming convention](asset-naming-convention.md) for source artwork, exports and Roblox cloud names, and the [resolution guide](asset-resolution-guide.md) for export budgets. Record intended asset ownership separately from verified published ownership; the [publishing ownership report](../publishing/roblox-ownership.md) owns experience verification and upload readiness.

Use an asset registry when external or published production assets are introduced. Record name/category, ID or source path, creator/source, ownership/license, placeholder/production status and associated feature. Never invent IDs or reuse unrelated project IDs. Purchasing, commissioning, publishing or importing significant external packs requires developer approval.

## Prototype definition of done

An asset is sufficient when it clearly communicates its purpose, follows the prototype visual direction, performs adequately on target devices and can be replaced without changing gameplay. Final artistic quality is not a requirement for a gameplay prototype milestone.
