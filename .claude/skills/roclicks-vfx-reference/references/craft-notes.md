# Layered effect craft notes

Locally rewritten technical/artistic reference derived from the pinned upstream files `vfx-design.md`, `vfx-craft.md`, `vfx-motion.md`, `vfx-textures.md`, `vfx-mesh-shapes.md`, `vfx-rendered-flipbooks.md` and `vfx-reference.md`. Attribution and both MIT notices are linked from [the entrypoint](../SKILL.md). Upstream observations of other games are inspiration, not measured budgets for Wreck Ball.

## Layering and value

Give layers distinct roles: anticipation prepares the eye, a brief flash identifies the event, a dominant body establishes shape/direction, and secondary elements carry the decay. The whole effect should have one legible peak rather than several competing peaks. Small repeated actions need less coverage than a rare payoff. Choose coverage from the gameplay camera instead of copying another game's world-space sizes or particle counts.

Inspect in grayscale as well as color. A restrained darker backing shape can separate a bright core from a bright arena; avoid turning every layer into white additive glow. Pair a crisp graphic body with a softer light accent only when each remains readable. Brightness is not a substitute for a silhouette, and bloom is not guaranteed at low graphics settings.

Map timing deliberately: record first visible moment, strongest peak, main fade and final visible moment. A layer's tail includes its delay and particle lifetime, not just the period in which it emits. Review the transition between layers so a gap does not make one effect appear to be two unrelated events.

## Direction and motion

A traveling visual can combine a readable head, a short ribbon and sparse shed accents. These are optional roles, not a required three-layer recipe. Keep the head visible and shorten the ribbon when motion makes it obscure play. Decorative paths follow existing gameplay presentation; never replace the authoritative trajectory with an artistic curve.

A slash becomes directional when its energy progresses along the arc rather than flashing everywhere simultaneously. Taper the endpoints and align small accents with the swing. A Dash streak must reinforce actual movement. Stationary energy instead uses inward convergence or controlled pulses; carrying a travel trail through a stopped state miscommunicates movement.

Beams can communicate a stable connection or moving energy through width, end fades and texture motion. Separate a ribbon's width from its lifetime: two attachments establish its span, while motion history determines its length. Compare camera angles for edge-on disappearance. Make attachment, orientation and follow/leave-behind choices intentionally rather than treating a camera-facing sprite as suitable for every direction.

## Graphic textures

Use white/grayscale shapes with alpha when tinting is sufficient. A crisp slash, cel burst or fragment needs a controlled contour; a glint or soft light accent can use a smooth falloff. Preserve negative space for intentional openings, breakup at the edges and tapered tips. Random holes in a flash core can accidentally read as a face or beads.

Test the texture against light and dark backgrounds at its intended size. A strong grayscale silhouette should survive without bloom. Avoid tiny internal strokes that disappear on phones. Reuse a small shape vocabulary and configure colors rather than creating a unique texture for every layer. Project resolution/naming rules take precedence over upstream sheet sizes and output paths. No procedural generator or preview-folder writer is included here.

## Mesh layers

A crescent, ring, swirl or shell can provide controlled perspective when a sprite cannot. Animate silhouette, size and transparency to suggest an expanding wave or narrowing swirl; a mesh is a visual layer, not a reason to introduce a new effect framework.

Inspect thin shapes from the rear and at gameplay distance. Decide whether back-face visibility is needed, and check whether automatic simplification damages a curved silhouette before changing fidelity settings. Verify actual material transparency and UV behavior in Studio instead of assuming every mesh-texture combination behaves like a particle. Geometry outlines and extra transparent layers also have a mobile cost. Use the modeling skill for source/export QA and keep visual surfaces out of collision and hit queries.

## Flipbooks and rendered sheets

Prefer static textures plus native motion when sufficient. For a justified flipbook, keep every cell the same size and pivot, leave margins inside cells, and check the first/last frame and loop seam. Frame the entire motion, not only its peak. Sampling too few distinct animation frames produces unintended held frames.

For rendered sheets, choose transparency, lighting and color management deliberately; judge exported pixels, not only the Blender viewport. Use a separate approved working scene/source and restore temporary render settings. This supplement supplies no renderer or fixed-size sheet helper. Follow project budgets and test actual Roblox playback, including graphics settings where flipbooks may be unavailable.

## Visual comparison and completion

Compare several moments covering start, peak, decay and disappearance. Match the reference's viewing direction and compare proportions within the frame, not raw pixel positions. Camera movement and a different field of view make direct screen-size comparisons unreliable. Read colors from the intended form rather than background-mixed fading pixels.

Check close views for craft and the gameplay view for readability. Refine the largest mismatch first: silhouette, timing, direction, value separation or excessive coverage. Report remaining differences and unrun checks. Existing project skills own performance, lifecycle and prediction tests; artistic review does not establish runtime correctness, and runtime correctness does not imply artistic approval.
