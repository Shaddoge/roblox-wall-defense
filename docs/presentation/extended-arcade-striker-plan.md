# Extended Arcade Striker production checkpoint

The [Art Bible](art-bible.md#character-and-equipment-direction) owns the approved silhouette, color roles and production requirements. The retained candidate is the **180-triangle dimensional palette Striker**, with visual approval and a local R15 sizing check. It is not integrated into runtime gameplay, and no production mesh or texture upload is recorded here.

## Retained sources and exports

- [Editable Blender source](../../assets/sources/models/wb_mesh_extended_arcade_striker_palette_relief.blend), with its palette packed into the file.
- [Relief FBX](../../assets/models/wb_mesh_extended_arcade_striker_palette_relief.fbx), ready for a separately approved import/upload workflow.
- [Shared 16 x 16 RGBA palette](../../assets/models/wb_tex_extended_arcade_striker_palette.png), the single standalone palette export.

| Dimension | Retained candidate |
| --- | ---: |
| Overall length | 3.50 studs; leading visual size after the R15 comparison |
| Head length x width | 2.30 x 1.40 studs |
| Grip length | 1.20 studs |
| Overall thickness | 0.25 studs |

One Blender unit represents one intended stud. The head points along +Z and the striking face along -Y. The grip origin is centered 0.60 intended studs from the butt. The local export used FBX Unit Scale, Z Forward and Y Up. For Studio import, start with Scale Unit: Stud, Use Imported Pivot enabled, World Forward: Front and World Up: Top. Verify the imported 1.40 x 3.50 x 0.25-stud size and grip pivot; keep Upload to Roblox disabled until separately approved.

Earlier 108-triangle textured and 164-triangle flat-palette experiments informed this candidate. Their standalone source/export/review files are excluded from this snapshot after the 2026-12-09 cleanup; the comparison sheets below retain useful visual context. They are not maintained alternate production assets.

## Dimensional palette refinement

The default Striker has a specific allowance of approximately **200–300 triangles or fewer** when the extra geometry improves readability or character. Keep the normal budget for other assets. The [relief source](../../assets/sources/models/wb_mesh_extended_arcade_striker_palette_relief.blend) is the retained editable candidate and packs the shared [16 × 16 RGBA palette](../../assets/models/wb_tex_extended_arcade_striker_palette.png). It is one closed mesh with **180 triangles**, **92 position vertices** and **336 distinct position, UV and normal combinations** by the Blender estimate. The source retains the original perimeter, grip origin and 3.50 × 1.40 × 0.25 intended stud envelope.

The colored housing has a protective rim with a single sloping band approximately **0.035 studs** wide. The ivory face sits **0.045 studs** below the rim, separated by a navy bevel. The seat-colored chevron is **0.026 studs** above the ivory with a simple bevel, below the surrounding rim. The rear stays simple and the grip stays plain. The existing palette and preview material are sufficient for these changes.

- [Baseline versus relief](../../assets/reviews/equipment/wb_ref_extended_arcade_striker_relief_comparison.png) shows front, side, rear, three-quarter and close-ups of the rim and chevron. The relief reads most clearly at oblique angles and the side silhouette matches the baseline.
- [All eight Match colors](../../assets/reviews/equipment/wb_ref_extended_arcade_striker_relief_seat_colors.png) use identical geometry and the same palette.
- [Solo Practice camera comparison](../../assets/reviews/equipment/wb_ref_extended_arcade_striker_relief_camera.png) uses the live client camera's 70° vertical FOV, position and orientation, sampled 10.43 studs from focus at a 1285 × 628 viewport. Blender poses both paddles identically at the sampled hand location. At approximately 133 displayed pixels high, the chevron reads in both versions. The rim is subtle at that scale. Studio refused to create temporary EditableMesh-backed MeshParts under the current security settings. This is a matched-camera Blender check. In-engine appearance, Overlay, low graphics and R15 grip checks remain pending.

Visual review is approved. The separate [relief FBX](../../assets/models/wb_mesh_extended_arcade_striker_palette_relief.fbx) and [shared palette PNG](../../assets/models/wb_tex_extended_arcade_striker_palette.png) are ready for the Studio verification gate. The 16,604-byte FBX is one mesh with 180 triangles and 92 position vertices. A Blender 5.3 round trip preserved triangle positions, per-corner UVs, winding, normals, bounds and grip origin. The reimport yielded 324 distinct position, UV and corner-normal combinations. This is an offline estimate of exported vertex splits. The 88-byte PNG matches the packed 16 × 16 RGBA palette byte for byte.

Use the local Studio import settings above and apply the palette as a separate ColorMap in Overlay mode. Compare the ivory face, navy border and grip, and recolorable rim and chevron across all eight seats. Verify close-up, gameplay camera, low graphics and R15 grip at the three planned lengths. Uploads and gameplay integration retain their separate approval gates.

Studio checkpoint (2026-12-08): the developer's relief FBX import measured **1.40 × 3.50 × 0.25 studs** in Studio, with the grip pivot **1.15 studs below the mesh center**. Added a session-local `SurfaceAppearance` to the imported MeshPart using the 16 × 16 swatches through `ColorMapContent` and `AlphaMode = Overlay`. A Studio edit viewport check at 10 studs showed all eight assigned colors on the rim and chevron, with the face and grip retaining their fixed colors. The imported part was left selected with the blue preview.

Three temporary R15 mannequins verified static attachment alignment at 3.0, 3.5 and 4.0 studs (pivot to `RightGripAttachment` position error below 0.000001 stud). Temporary size and color fixtures were removed after inspection.

### Live Solo Practice silhouette check

The [live camera comparison](../../assets/reviews/equipment/wb_ref_extended_arcade_striker_live_silhouette.png) shows the imported relief mesh held by the local R15 avatar at 3.0, 3.5 and 4.0 studs. The default gameplay camera was used at approximately 10.4 studs from focus on desktop and 10.6 on the iPhone 7 landscape preset. A temporary client-only shoulder and elbow sweep held each matched pose for capture. It tested visual motion and grip only. The final authored strike animation remains pending.

| Length | Desktop projected height, ready / mid-swing | iPhone 7 projected height, mid-swing | Maximum desktop horizontal mesh-box reach from root, sampled poses |
| --- | ---: | ---: | ---: |
| 3.0 studs | 120 / 142 px | 87 px | 3.35 studs |
| 3.5 studs | 140 / 167 px | 101 px | 3.68 studs |
| 4.0 studs | 161 / 191 px | 117 px | 4.03 studs |

The projected heights are viewport bounds, including occluded areas. The mesh-box measurements are conservative visual bounds for the sampled poses. Strike uses the existing 6-stud baseline radius around the player independently of the paddle mesh. **Keep 3.5 studs as the leading visual size**: the head stands out more clearly than at 3.0 in the phone view and occupies less of the avatar silhouette than at 4.0. Every sampled pose kept zero measured grip position error.

The edit-time `ColorMapContent` arrived in the client without a source. Play mode also rejected creation of local image content under the current experience security settings. The live comparison uses a solid blue MeshPart and does not establish final Overlay or texture-filtering behavior. The client also rejected changing graphics quality, so the phone test used the existing quality setting. Device simulation was restored and the solo playtest stopped. Recheck the persistent palette at gameplay distance and low graphics after separate texture upload approval.
