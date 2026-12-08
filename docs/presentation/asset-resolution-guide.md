# Wreck Ball — Asset Resolution Guide

Status: proposed project standard; developer approval required for exceptions and uploads. Applies to prototype and production assets. Visual direction: Dynamic Toon Arcade; keep functional graybox assets where suitable.

## Principles

- Source/master artwork is separate from the runtime export. Keep editable vector/layered sources or raster masters at roughly 2–4× the planned export size when useful. Do not upload masters by default or upscale low-resolution art just to meet a tier.
- Export the smallest size that looks good at the largest intended display size; for detailed UI art, start around 1.5–2× displayed pixels. Use 64/128/256/512/1024 tiers for square sprites; retain the original aspect ratio for strips and backgrounds. These are project defaults, not engine restrictions.
- Prefer native Fusion/Roblox primitives for simple borders, fills, progress, text and flat geometry. Use original or explicitly approved art; do not generate or introduce artwork without developer approval.

## UI exports

| Category | Default (px) | Exception ceiling (px) |
| --- | --- | --- |
| Utility icon | 64×64 | 128×128 |
| Keyboard/gamepad glyph | 64×64 | 128×128 |
| Currency, status, buff | 128×128 | 256×256 |
| Ability, power-up, item, paddle cosmetic, rank badge | 256×256 | 512×512 |
| Decorative UI element | 256×256 | 512×512 |
| Character portrait, reward illustration | 512×512 | 1024×1024 |
| Large menu illustration (preserve aspect ratio) | 1024×1024 bounding box | 2048×2048 bounding box |
| Fullscreen image (16:9 example) | 1280×720 | 1920×1080 |
| Custom 9-slice panel | 128×128 | 256×256 |

Existing Dash and Power Strike: 256×256 transparent PNG; no automatic re-export at larger size. Keep artwork separate from slot frame, keybind badge, progress border and labels. Inspect at actual display size, including mobile and high-DPI desktop. Use appropriate ImageLabel ScaleType and aspect constraints; do not stretch art unintentionally.

## VFX exports

| Category | Default (px) | Exception ceiling (px) |
| --- | --- | --- |
| Spark, dot, debris, small glow | 64×64 | 128×128 |
| Starburst, lightning sprite, small impact | 128×128 | 256×256 |
| Slash, energy ring, shockwave, capture symbol | 256×256 | 512×512 |
| Trail/beam strip (example aspect) | 256×64 | 512×128 |
| Large hero burst | 512×512 | 1024×1024 |
| Flipbook sheet | 512×512 | 1024×1024 |

Default to reusable white/grayscale masks tinted with ColorSequence (or applicable color property) for effects shared across mechanics. Use authored multicolor textures when necessary for toon outlines and cel shading. Avoid excessive alpha overdraw; reuse textures and limit persistent particles. Gameplay readability must survive low graphics settings; flipbooks may be disabled under memory pressure. Do not rely on a particle alone for authoritative state or essential telegraphs.

### Flipbooks

Use equal-size cells, exact grid dimensions and consistent pivot; check FlipbookIncompatible and runtime playback. Examples: 2×2 at 128 px/frame = 256×256; 4×4 at 128 px/frame = 512×512; 8×8 at 128 px/frame = 1024×1024. Prefer short 4–16 frame effects; use 64 frames only when justified. Avoid frame-edge bleed with sufficient transparent margins inside cells.

## 3D textures

Follow the [3D texture production policy](art-production-policy.md#3d-texture-production). Choose the smallest starting size that keeps the intended result readable in Studio. These ranges guide iteration. Increase resolution only when filtering, stability, screen coverage or detail warrants it, and record the reason.

| Category | Start at | Increase when needed |
| --- | --- | --- |
| Simple equipment and Energy Ball palette | 16×16 or 32×32 | 64×64 for filtering or color stability |
| Simple environment prop palette | Shared 16×16 to 64×64 | Compare the available shared swatches first |
| Painted low-poly equipment | 64×64 | 128×128 for meaningful graphics |
| Detailed cosmetic equipment | 128×128 | 256×256 when visual review justifies it |
| Larger environment meshes | Native material, shared palette or atlas | 64×64 to 256×256 when a dedicated map is needed |

Preview at the gameplay camera distance on mobile and at low graphics quality. Inspect swatch margins after filtering and mipmapping. PBR maps have separate Roblox constraints. Verify the relevant requirements before authoring.

## Publishing media

| Category | Default (px) | Exception ceiling (px) |
| --- | --- | --- |
| Experience icon / community logo source export | 512×512 | Check destination requirements |
| Experience thumbnail | 1920×1080 (16:9) | Check destination requirements |

Use the publishing destination's requirements for marketing media and the UI table for in-game artwork.

## Export and upload checklist

- Transparent sprites: PNG with alpha, sRGB color intent, no baked background, text, slot borders, or keycaps. Opaque photo-like backgrounds: JPEG when appropriate. Do not assume WebP is accepted by the upload endpoint.
- Keep consistent safe padding (about 8–12% per edge for ability icons as a starting point), visual weight and center alignment. Preserve aspect ratio; resize with high-quality resampling and inspect edges on both light and dark backgrounds.
- Follow the [asset naming convention](asset-naming-convention.md) for source artwork, exported filenames and cloud names. Organize new upload-ready files under `assets/ui/`, `assets/vfx/textures/`, `assets/models/` etc.; retain existing export directories during scoped renames. Keep editable source files separate; avoid committing large redundant masters unless needed.
- Record category, dimensions, file path, author/source/license, owner, approval/moderation status and runtime image asset ID in `asset-registry.md`. Verify the approved experience/community and image ID (not merely a decal ID).
- Require developer approval before uploading/publishing, replacing assets or exceeding the project budgets. Do not upload duplicates. Verify asset loads and screenshot actual HUD/effects in Studio; report unrun device checks.
- Use ordinary PNG compression to reduce transfer/storage size; it does not imply lower decoded texture memory. A raw RGBA8 estimate is width × height × 4 bytes (before compression/mips/engine overhead): 128²=64 KiB, 256²=256 KiB, 512²=1 MiB, 1024²=4 MiB. Actual Roblox memory differs. Profile on target hardware.
- Consider UI sprite sheets only for many small, commonly used images when measurement warrants it; keep initial assets separate. World texture streaming can load an entire atlas at requested quality, so don't combine unrelated textures by default.

## Official references

- [Texture specifications](https://create.roblox.com/docs/art/modeling/texture-specifications)
- [Performance optimization](https://create.roblox.com/docs/performance-optimization/improve)
- [ParticleEmitter](https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter)
- [Textures and decals](https://create.roblox.com/docs/parts/textures-decals)
- [ImageLabel](https://create.roblox.com/docs/reference/engine/classes/ImageLabel)
- [Assets API formats and limits](https://create.roblox.com/docs/cloud/guides/usage-assets)
- [Experience icons](https://create.roblox.com/docs/production/publishing/experience-icons)
- [Experience thumbnails](https://create.roblox.com/docs/production/publishing/thumbnails)

Platform limits differ by asset type and import path. Recheck documentation when needed; these budgets are intentionally smaller than platform limits.
