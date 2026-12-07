# Art and Asset Production Policy

## Production philosophy

Wreck Ball follows a graybox-first, art-later approach. Prioritize gameplay responsiveness, multiplayer synchronization, readability, performance and human playtesting before investing significantly in production artwork. Keep the prototype cohesive with geometry, color and motion.

## Development assets

- Prefer simple geometric shapes, symbolic icons and Roblox-native UI primitives.
- Use basic models for equipment, projectiles, arenas and environmental objects. Keep placeholder visuals easy to replace.
- Use simple trails, rings, discs, highlights, particles and functional animations to communicate gameplay actions.
- Keep cyan/blue as the Dash accent and gold/orange as the Power Strike accent. Use shape and motion as well as color for recognition.
- Defer decorative polish, not gameplay feedback. Avoid unnecessary detail and premature final artwork.

## AI-generated artwork

- AI-generated artwork is not the default approach for development assets. Prefer geometric placeholders over generated illustrations.
- Explore generated concepts only when explicitly requested by the developer. Do not automatically incorporate them into the game or consider them approved production assets.
- Existing illustrated Dash and Power Strike placeholders may be replaced with geometric equivalents when the HUD is next in scope; do not delete source artwork or trigger an unrelated refactor.

## Production artwork

After human playtesting validates the core gameplay and the relevant milestone is approved, establish cohesive art direction and progressively replace placeholders. Prefer original, handcrafted, commissioned or appropriately licensed artwork, particularly for branding, promotional material and signature cosmetics. Evaluate readability, consistency, ownership and mobile performance. Figma and external art tools are optional, not prerequisites.

## Technical requirements

- Keep asset references configurable following existing project conventions and separate from gameplay logic.
- Visual replacement must not alter collision geometry, physics, gameplay timing, damage or ability rules.
- Animation, VFX, audio and camera feedback are presentation, not authoritative gameplay simulation.
- Distinguish attempted actions, predicted interactions and confirmed outcomes. Avoid duplicate effects after confirmation or replay. Reconcile and clean up persistent presentation on rejection, reset, elimination, respawn and session exit.
- Use lightweight effects that preserve projectile and arena readability on mobile.

## Asset management

Use an asset registry when external or published production assets are introduced. Record name/category, ID or source path, creator/source, ownership/license, placeholder/production status and associated feature. Never invent IDs or reuse unrelated project IDs. Purchasing, commissioning, publishing or importing significant external packs requires developer approval.

## Prototype definition of done

An asset is sufficient when it clearly communicates its purpose, follows the prototype visual direction, performs adequately on target devices and can be replaced without changing gameplay. Final artistic quality is not a requirement for a gameplay prototype milestone.
