---
name: roblox-low-poly-arcade
description: Model or review Wreck Ball custom equipment, cosmetic meshes, low-poly props and approved environment geometry in Blender, including export readiness. Use for game-ready stylized geometry; use roblox-geometric-presentation for native Roblox placeholders and roblox-toon-vfx for effect design.
---

# Wreck Ball low-poly arcade geometry

## Establish the asset contract

Read the repository's [Blender workflow](../../../docs/presentation/art-production-policy.md#blender-and-mcp-workflow), [Art Bible](../../../docs/presentation/art-bible.md#character-and-equipment-direction) and task-relevant approved local images before modeling. These own approvals, equipment dimensions, palette, source preservation, MCP privacy and scene ownership. Use local references for routine work; live Figma is optional. Arcade Ace remains illustration-only; this skill does not authorize a replacement player model.

Describe the requested asset, source/export paths, intended screen size, dimensions in studs, triangle target, material plan and grip/pivot. Separate approved requirements from provisional choices. Prefer native Parts for simple platforms, retractable walls and structures. Use `roblox-geometric-presentation` when native placeholders suffice.

## Build for the silhouette

- Block out primary forms, compare proportions, then add only detail visible at gameplay distance. Use simple primitives, extruded profiles and controlled bevels; avoid unnecessary subdivision and sculpting.
- Keep chunky silhouettes, clean solid-color materials, minimal surface detail and restrained energy accents. Smooth shading is appropriate for spheres; low-poly does not mean universally flat shading. Preserve hard edges where they define the form.
- Extended Arcade Striker: follow the Art Bible silhouette and the [Striker plan](../../../docs/presentation/extended-arcade-striker-plan.md) for the provisional dimensions and current geometry budget.
- Energy Ball: preserve the spherical shell and single band with identical physical geometry across energy states. Start with 400–800 triangles. These budgets are provisional production targets, not engine limits or permission to change gameplay geometry.
- Count evaluated/exported triangles after modifiers, plus material slots and texture dimensions. Spend geometry on silhouette rather than invisible faces. Keep materials simple enough to reproduce in Roblox; Blender toon node graphs are preview tools, not portable Roblox shaders.

## Choose a surface workflow

Follow the [3D texture policy](../../../docs/presentation/art-production-policy.md#3d-texture-production) and [starting resolutions](../../../docs/presentation/asset-resolution-guide.md#3d-textures). For simple multicolor geometry, check for a shared palette before making a new map. Use padded swatches and treat UV and normal splits as part of the mesh cost. Use low-resolution paint when it keeps graphics readable with less geometry or fewer assets. Compare the whole asset and verify recoloring, filtering and readability in Studio before claiming a runtime improvement.

## Work through the live connection

Discover the actual MCP tools each session. Prefer `get_addon_status`, `get_scene_info` and `look` for inspection; use `execute_blender_code` only for task-required operations. Do not assume older tool names or an installed external skill. Keep Python steps bounded and reproducible where practical; inspect bundled scripts before use. Save checkpoints before substantial edits and preserve an editable source rather than destructively applying its entire modifier stack.

Document the source-unit/export/import scale convention per asset; test it against the documented stud dimensions in Studio. Do not mix an external metre-based preset with a stud-based recipe without an explicit conversion. Keep origins appropriate to the asset: paddle grip, hinge pivot, or prop base as applicable. Work on export copies when applying modifiers or transforms could damage the source.

## Review and deliver

Inspect front, side, rear and three-quarter views, plus wireframe and smoothing where needed. Check normals, transforms, evaluated triangle count, topology, UVs where used, materials, gaps, unintended intersections and z-fighting. Verify scale, origin and grip placement before export. Intentional open VFX surfaces are different from solid equipment; do not apply a generic watertightness rule to every asset.

Follow [naming](../../../docs/presentation/asset-naming-convention.md), [resolution/export budgets](../../../docs/presentation/asset-resolution-guide.md) and the [asset registry](../../../docs/presentation/asset-registry.md). Preserve `.blend` sources separately from runtime exports. Report source/export paths, measured dimensions/complexity, reference comparison and any deviations. Require Studio inspection of imported size, appearance and R15 grip/swing alignment before production-ready status. Report unrun checks explicitly. Cosmetic reach never changes authoritative collision or strike validation.

For effect meshes, use `roblox-toon-vfx` for effect intent and timing. For R15 playback use `roblox-characters-animation`; prefer Animation Editor for initial authored animations. External skills are supporting references only when reviewed and approved for installation; they do not authorize downloads, AI generation, source replacement, dependencies, uploads or publishing.

The installed upstream technical references are `blender-core` (execution/API patterns), `blender-scene-setup` (organization), `blender-hardsurface-modeling` (controlled modeling), `blender-game-optimization` (complexity), `blender-export-pipelines` (export) and `blender-asset-qa` (inspection). Load only those needed, after the [project overrides](../../../docs/presentation/art-production-policy.md#installed-skills-and-project-overrides); their generic art/engine prescriptions do not replace this skill.
