# Prototype UI style guide

Status: **Dynamic Toon Arcade** is approved for the prototype, superseding Style B (Filled Arcade) as the visual identity. The developer-supplied Dash and Power Strike illustrations are approved prototype HUD assets, not a declaration that production artwork is complete. Follow the [art production policy](art-production-policy.md).

## Icon language

- Use bold action silhouettes, thick dark outlines, two-tone or three-tone cel shading and clear directional motion across HUD and future powerup icons.
- Dash: the supplied running character with cyan/blue motion streaks. Its forward pose and trailing wedges communicate movement through shape as well as color.
- Power Strike: the supplied character and chunky paddle with a gold/orange energy arc. The illustration identifies the ability; it does not indicate successful capture or release on its own.
- Keep labels, input badges, cooldown/charge progress and state feedback live in Fusion. Do not bake them into new artwork. Preserve source transparency and aspect ratio.
- Reuse the existing ability slot, input badges and perimeter progress. No ability-name or status text underneath, second progress bar or permanent Click to Strike / Within Range / Move closer instructions.
- PC/console: preserve bottom-center slots and actual key/controller badges. Mobile: preserve touch-button placement, safe areas and world-tap aiming; no keyboard badges. Test input consumption and camera drag behavior.
- Ready/recharge/active/unavailable states remain legible through border progress, opacity and state emphasis. Power Strike readiness does not depend on ball proximity. Activation remains distinct from valid predicted or confirmed capture.
- Keep the arena visually quieter than HUD/action effects and preserve ball tracking. Evaluate illustrated icons at actual HUD size, especially on mobile; approval of the reference is not runtime readability verification.

## Supplied assets and integration

| Ability | Approved source | Runtime configuration |
| --- | --- | --- |
| Dash | [wb_icon_ability_dash.png](../../assets/presentation/icons/wb_icon_ability_dash.png) | `AbilityUiConfig.Dash.Icon` |
| Power Strike | [wb_icon_ability_power_strike.png](../../assets/presentation/icons/wb_icon_ability_power_strike.png) | `AbilityUiConfig.PowerStrike.Icon` |

The repository copies preserve the developer-supplied PNGs byte for byte, including their scoped rename under the [asset naming convention](asset-naming-convention.md). Cloud names must match the filename stems. The new Laro Land experience is verified; uploads remain deferred pending specific approval and the remaining [readiness checks](../publishing/roblox-ownership.md). Both `Icon` strings remain empty, and the geometric glyphs are hidden to leave blank icon placeholders. Slot backgrounds, input badges, perimeter progress and state feedback remain visible. No blank image upload is required.

When uploads are approved, upload these two images under the chosen publishing identity and record verified image content IDs in the [asset registry](asset-registry.md), then set the two `Icon` strings in `src/client/AbilityUiConfig.luau`. Use image content IDs accepted by ImageLabel, resolving a Decal's texture if the upload returns a Decal ID. Do not use a filesystem path or invented asset ID as runtime content.

`AbilitySlot` already fits configured images into ImageLabels and applies state opacity. Its geometric placeholder is explicitly hidden; configuring images later will display them without restoring the geometry. Leave `ActiveIcon` empty to reuse the supplied illustration in active state; the existing progress, border and activation pulse provide state feedback. `AbilityIcon.luau` remains available for future native placeholders, not the approved visual identity. No layout, input, gameplay, network or dependency changes are needed to apply the two image IDs.

The current milestone marker and remaining human playtest gates are unchanged. The existing `canActivateBurst` request guard still checks capture range; changing activation behavior or adding out-of-range attempt feedback is outside this icon update.

## Verification

PNG source copies have been checked against the supplied files. Runtime icon verification is pending upload and configuration; do not treat the retained geometric fallback as proof that these images load.

After integration, check 72 px touch, 80 px desktop and 112 px console visual sizes, including a small landscape phone and tablet. Review Ready, partial charge/cooldown, Pending, Active, Released and Unavailable. Confirm both images load with transparency, retain their outlines without clipping, fit inside perimeter progress, dim correctly and hide the geometric fallback. Check keyboard/controller badges, touch activation and camera drag, Largest text, reduced motion and a ready Power Strike outside capture range. Physical touch/controller usability still requires human review.
