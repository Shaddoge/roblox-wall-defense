# Prototype UI style guide

Status: Style B (Filled Arcade) approved for the prototype. These geometric icons are prototype assets, not final production artwork.

- Filled geometric symbols, flat colors with two or three shades, darker outlines and small highlights for depth. Keep silhouettes bold, spacing consistent and gameplay readable. Use existing Fusion components and native Roblox UI primitives; no generated illustrations or Figma dependency.
- Dash: thick double forward chevrons. Outline `#2187B9`, primary `#32B8E7`, highlight `#7AE3FF`.
- Power Strike: golden energy ball, segmented containment ring and two opposing capture elements. Primary `#FFCE4E`, ring `#E7A62B`, outline `#B67A22`, highlight `#FFF0B5`, capture elements `#FFE6A4`. The ring is a static capture symbol; it does not imply that a projectile orbits the player or show charge progress.
- Reuse the existing ability slot, input badges and border progress. No ability-name or status text underneath, no second progress bar, no permanent Click to Strike / Within Range / Move closer instructions. Do not bake borders or labels into the glyph.
- PC/console: preserve the bottom-center slots and actual key/controller badges. Mobile: preserve touch-button placement, safe areas and existing world-tap aiming; no keyboard badges. Test input consumption and camera drag behavior.
- Ready/recharge/active/unavailable states should be legible through border progress, opacity and subtle state emphasis. Power Strike readiness does not depend on ball proximity. Activation is distinct from capture; only confirmed or valid predicted capture shows capture feedback.
- Do not rework approved layout, input binding or gameplay logic solely to fit a new symbol. Validate at actual HUD size in Studio before claiming readability.

## Prototype asset implementation

`src/client/AbilityIcon.luau` builds both symbols from relative-sized Frames, rotated bars and UICorner. It owns no ability state or input. `AbilitySlot` owns dimming, the existing activation pulse, input badges and border progress. `AbilityUiConfig` selects the geometric fallback; setting its existing `Icon` / `ActiveIcon` fields switches to fitted ImageLabels without redesigning the slot. No asset IDs, uploads or new dependencies are required.

The approved HUD slice under roadmap 0.5 permits this small prototype replacement; the current milestone marker and remaining playtest gates are unchanged. The slot uses perimeter progress instead of the previous horizontal track and removes the previous ability-name/status labels. Touch target sizes, input handlers and gameplay eligibility remain unchanged.

HUD readiness no longer uses projectile proximity. The existing `canActivateBurst` request guard still checks capture range; changing activation behavior or adding out-of-range attempt feedback is outside this visual replacement's gameplay scope.

## Verification

Local checks: `selene src` passes with zero errors/warnings, `stylua --check src` and `git diff --check` pass, and `rojo build default.project.json` succeeds. Type analysis could not establish engine type correctness because local Roblox definitions are missing.

Studio verification is pending: no Studio instance was connected during implementation. Check the actual HUD at 72 px touch, 80 px desktop and 112 px console visual sizes, including small landscape phone and tablet viewports. Review Ready, partial charge/cooldown, Pending, Active, Released and Unavailable; confirm the static containment ring remains distinct from the outer progress border. Check keyboard/controller badges, touch activation and camera drag, Largest text, reduced motion, and a ready Power Strike with the projectile outside capture range. Confirm the image override hides the geometric fallback. Physical touch/controller readability and usability still require human review.
