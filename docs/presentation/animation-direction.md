# Prototype animation direction

Status: planned presentation direction. Do not interpret this as completion or authorization to advance the roadmap.

Follow [Dynamic Toon Arcade](art-production-policy.md#approved-visual-identity): stylized Roblox R15 characters with chunky expressive silhouettes, thick dark outlines, simplified faces and two-tone or three-tone cel-shaded clothing and hair. Use strong action poses and clear directional motion that read at gameplay distance. Keep the chunky signature Power Paddle recognizable during both normal and Power Strike actions; avoid realistic sports-equipment styling. These are visual targets, not a character-rig or gameplay change.

Use R15 and existing locomotion initially. Prefer functional Roblox Studio Animation Editor animations before external tools. Prioritize Power Paddle equipped pose, Normal Strike swing, Dash, Power Strike activation, hold and empowered release. Victory and decorative animations can wait.

- Eligible swings and ability activation should feel immediate; a miss still plays attempt feedback. Capture/hold animation is distinct from activation and depends on valid predicted or confirmed capture state.
- Keep animation priorities, blending, interruption and respawn cleanup consistent with the existing character system. Verify local and remote visibility.
- Animation markers may synchronize visual/audio feedback but must not be trusted for authoritative gameplay timing or contact validation.
- Keep animation IDs configurable; use placeholders until approved assets exist. Verify ownership for the game's publishing identity; publishing requires approval.
