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

## Powerup visual system

Each future powerup should define an icon, world pickup model, activation burst, active-state aura and impact/result effect. Give each a strong color identity with matching shapes and motion across those five elements. This is an art specification for approved future powerups, not authorization to add mechanics or advance milestones.

## Development assets

- Use simple geometric placeholders and Roblox-native primitives by default, shaped and colored toward Dynamic Toon Arcade. Use approved supplied artwork where available.
- Use basic models for equipment, projectiles, arenas and environmental objects. Keep placeholder visuals easy to replace.
- Use simple trails, rings, discs, highlights, particles and functional animations to communicate gameplay actions.
- Keep cyan/blue as the Dash accent and gold/orange as the Power Strike accent. Use shape and motion as well as color for recognition.
- Defer decorative polish, not gameplay feedback. Avoid unnecessary detail and premature final artwork.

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
