# Native geometric construction recipes

These are construction patterns, not a required UI or VFX library. Verify APIs and existing Fusion version against the repository and Roblox documentation.

## 2D symbols

Use a square icon container with a UIAspectRatioConstraint where appropriate. Keep decorative children non-interactive; the existing button owns the input. Layout relative to the icon container. Use centered anchors for rotated bars. Check clipping, z-order and scale at the intended on-screen size. Do not add icon labels or progress bars that duplicate existing HUD information.

| Symbol | Construction | Notes |
| --- | --- | --- |
| Movement / dash | Two chevrons, each composed of two narrow rotated Frames; or a few parallel speed streaks | Use one accent and consistent bar thickness. |
| Capture / possession | Central circular Frame, with two short bracket shapes made from bars | Central disc plus brackets conveys containment, rather than a rotating arrow. |
| Impact | Three or four radial bars around a center disc | Keep the silhouette distinct from the capture symbol. |
| Shield (if approved) | Simple outline or compact rectangular frame with a centered mark | Do not introduce a shield feature just because an icon recipe exists. |

For a circle, use a square Frame and UICorner with a half-scale corner radius (UDim.new(0.5, 0)); a ring can be a transparent square Frame with UICorner and UIStroke. A plain UIStroke is a complete outline, not an arc or a partial cooldown meter. Keep any existing cooldown renderer separate. For a chevron, two narrow rectangles rotated in opposite directions meet at a point; test rotation and clipping visually. Use no textures for these symbols. If more complex silhouettes are needed later, manually authored vector art is an option, not a prerequisite.

## 3D graybox

- A ball is a sphere; a paddle can be a short cylinder or block face with a simple handle; a wall can be a colored panel. Preserve existing gameplay geometry and dimensions.
- Separate presentation from hitboxes/collision proxies. Do not derive collision radii, wall HP or contact geometry from the rendered mesh.
- For temporary world effects, use noncolliding, non-touching, non-queryable visual parts where appropriate, and do not anchor parts welded to a moving physical assembly. Local-only effects should not create server-replicated clutter.
- Use existing model pivots and attachments to position equipment and effect origins. Use simple materials with consistent value contrast.

## Lightweight VFX

| Feedback | Native approach |
| --- | --- |
| Swing attempt | Short paddle motion or Trail between attachments; works on a miss. |
| Ball contact | Brief geometric flash at contact position, expanding disc or short radial streaks; gated by actual predicted/confirmed contact. |
| Dash | Short aligned streaks or Trail with short Lifetime; no fake displacement or collision changes. |
| Ability activation | Brief expanding disc or highlight; does not imply capture. |
| Capture | Distinct contact flash and a short containment cue on the held ball. |
| Holding | Persistent, unobtrusive highlight or static geometric containment field; no orbiting arrows. |
| Empowered release | Brief stronger impact and distinguishable Trail; remove when empowerment ends. |
| Wall damage | Short color flash or geometric impact cue; match actual damage outcome. |

A thin cylinder can make a filled disc, not a hollow ring. If a true ring is important, use an existing reviewed ring asset or a small number of simple segments; don't introduce complex geometry just for a prototype. Use Beam or Trail between Attachments for streaks. ParticleEmitter requires a texture (use an existing reviewed/default texture only if appropriate). Keep burst count, lifetime and overlap low. Do not guess asset IDs. Avoid effects with unnecessary per-frame allocation or repeated network events.

## Official references

- https://create.roblox.com/docs/ui/appearance-modifiers
- https://create.roblox.com/docs/ui/size-modifiers
- https://create.roblox.com/docs/parts
- https://create.roblox.com/docs/effects
- https://create.roblox.com/docs/effects/beams
- https://create.roblox.com/docs/effects/trails
- https://create.roblox.com/docs/effects/particle-emitters
- https://create.roblox.com/docs/animation/editor
