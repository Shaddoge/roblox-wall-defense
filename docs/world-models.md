# World models

Props in the world that code drives, such as the Free Spin wheel, the Gacha stations and the Leaderboard boards, start as placeholder parts in `src/world/*.model.json` and are later replaced with modeled art. Code finds each prop by its CollectionService tag and the names of its children, never by shape, size or position. A replacement only has to keep that contract, and no code changes.

## Free Spin wheel

Tag: `FreeSpinWheel` (in `src/shared/FreeSpinWheel.luau`). Any number of wheels can exist; the server accepts a spin from a Player standing near any of them.

| Child | Type | Contract |
| --- | --- | --- |
| `Base` | BasePart, anchored | Stays still. The spin prompt sits on it, and the server measures the Player's distance from its position. |
| `Disc` | BasePart, anchored | The part that turns. Nothing else may be welded to it unless it should turn too. |
| `Disc.Face` | SurfaceGui | Left empty: the client draws one segment per Prize on it from `FreeSpinConfig`. The Disc turns around this face's normal, so set `Face` to the side players look at. Use a side face (Front, Back, Left or Right), and orient the Disc so the canvas's top edge points at the Pointer when the Disc is at rest. |
| `Pointer` | BasePart, anchored | Stays still and marks the winning segment, above the Disc's center. |
| `Pointer.Countdown` | BillboardGui with a TextLabel `Text` | Shows the Player's spins, the countdown and the prize. |

Set the Model's `ModelStreamingMode` to Atomic, so a client receives the whole wheel at once.

The segments are drawn by code, not painted into the art, so changing the Prizes in `FreeSpinConfig` needs no new model. Painting colored wedges into the Disc's texture looks better but ties the art to the number of Prizes; if a game does that, keep the drawn segments transparent apart from their labels, and remake the texture whenever the Prize count changes.

## Gacha station

Tag: `GachaStation` (in `src/shared/GachaStation.luau`), with a string attribute `GachaId` naming a Pack's `Id` in `GachaConfig`. Several stations may sell the same Pack.

| Child | Type | Contract |
| --- | --- | --- |
| `Base` | BasePart, anchored | The buy prompt sits on it, the Pack's popup appears on top of it, and the server measures the Player's distance from its position. |

Everything else in the Model is free decoration. The popup is built by code from `GachaConfig`, so changing a Pack's items or odds needs no new model. Set the Model's `ModelStreamingMode` to Atomic.

To add a station, copy one of the `src/world/GachaStation*.model.json` files, give it a new position, and set `GachaId` to the Pack it sells.

## Leaderboard board

Tag: `LeaderboardBoard` (in `src/shared/LeaderboardBoard.luau`), with a string attribute `LeaderboardStat` naming a Stat in `LeaderboardState`: `SoloWins`, `TeamWins`, `WinStreak` or `Goals`. Several boards may show the same Stat.

| Child | Type | Contract |
| --- | --- | --- |
| `Screen` | BasePart, anchored | Flat and upright. The client draws the Stat's name, the All-Time and Weekly tabs and the ranking on its Front face (the face toward -Z when the part is unrotated). Use a part of about 6:7 width to height, as the placeholder's 12 by 14 studs. |

Everything else in the Model is free decoration. The layout is drawn as shares of the Screen's size, so a different aspect only changes how the rows stretch. The list shows 10 and a half rows, set by `LeaderboardState.VisibleRows`. Set the Model's `ModelStreamingMode` to Atomic.

To add a board, copy one of the `src/world/LeaderboardBoard*.model.json` files, give it a new position, and set `LeaderboardStat`. To try scrolling without a full server, run `game.ServerScriptService.DebugFillLeaderboard:Fire(25)` from the command bar during a Studio playtest; boards then rank that many made-up Players. `Fire(0)` removes them. Studio playtests keep scores in memory, never in the real store; `game.ServerScriptService.DebugSettleWeek:Fire()` ends the current week at once and grants the weekly Title Prizes from it.

## Venue

Tag: `Venue`, with a string attribute `VenueId` of `FreeBattle` or `Arena`. Verified in `FreeBattleService` and `ArenaService`.

| Part | Contract |
| --- | --- |
| `VenueSpawn` (tag on a BasePart) | A spawn marker anywhere under the Venue. The character is moved 3 studs above the part's `CFrame`, so the part's rotation sets which way the character faces. |
| `TokenArea` (tag on a BasePart, Arena only) | The area the Score rules scatter tokens in. Optional; no Wall Defense mode uses it. |

Free Battle treats every Venue with `VenueId = "FreeBattle"` as a map and rotates them in name order. Arena uses the first Venue found with `VenueId = "Arena"`, takes all its `VenueSpawn` parts in no guaranteed order, and gives them out in the order Participants arrive. The current Arena Venue is a round placeholder island with eight spawns and no walls. There is no territory, wall or ball contract yet.

## Wall Defense Solo Court

Placeholder: `src/world/SoloCourt.model.json`, read by `src/server/Court.luau` (`Court.new(model)`) as a 4-sided Polygon running clockwise from the near wall, which errors at setup with the missing name if the contract is broken. It is a Venue (tag `Venue`) with `VenueId = "SoloCourt"`, so Free Battle and Arena, which only take their own ids, ignore it, and its spawn follows the Venue convention. `PracticeService` clones it for each Solo Practice Session and hides the original in `ServerStorage` at server start; in edit mode it stands in the world as a plain graybox.

| Child | Type | Contract |
| --- | --- | --- |
| `Floor` | BasePart, anchored | Sets the Court's frame: its `CFrame` is the origin and axes of Court space, and its top face is the floor the ball's height is measured from. Court Z grows toward the Player; the far wall has the smaller Z. |
| `LeftWall`, `RightWall` | BasePart, anchored | Ball bounces off their inner faces. Must be axis-aligned with `Floor`; `Size.X` is their thickness. |
| `FarWall` | BasePart, anchored | The return wall: the ball bounces off its inner face. `Size.Z` is its thickness. |
| `NearWall` | BasePart, anchored | The defensive wall. In 0.1 a ball touching its inner face is a Miss (the ball stops and relaunches after a delay); it also keeps avatars from leaving the Court. |
| `PlayerSpawn` | BasePart, tag `VenueSpawn` | The character is placed 3 studs above its `CFrame`, so its rotation is the facing: unrotated, it faces the far wall. |
| `BallSpawn` | BasePart | Only its X and Z in Court space are used, and they must lie inside the walls clear of the ball's radius. The height comes from `WallDefenseConfig`. |

The Court needs the model fixed in place once built (a clone is moved before the Court is built); it reads the frame and bounds once. The ball height, radius, speed and launch spread come from `src/shared/WallDefenseConfig.luau`, not from attributes. The near wall is a Miss: a ball that passes its inner face runs on until it is wholly behind its back face, then relaunches after a delay. The ball is not an Instance in the model: each client draws a local ball from the server's events (see the Presentation row in [architecture.md](architecture.md)), so the Court needs no ball Part. Set the model's `ModelStreamingMode` to Atomic.

## Wall Defense generated Arena

Built at runtime, never authored: `src/server/ArenaBuilder.luau` builds the graybox model of an Arena Layout (`src/shared/ArenaLayout.luau`, from `WallDefenseConfig.Arena.Layouts`) and `Court.fromLayout(model, layout)` reads it back. The Wall Defense mode (`src/server/Modes/WallDefense.luau`) builds one per Arena Match for its starting Player count, centered at (0, 100, 2000); `ArenaPreview` builds all seven at (0, 800, 0) in Studio. The model is not a Venue, so no other service picks it up. Its `ModelStreamingMode` is Atomic.

| Child | Type | Contract |
| --- | --- | --- |
| `Origin` | BasePart, the PrimaryPart, invisible, non-colliding | Its `CFrame` is Court space: the Layout's center on the floor's top face, its X and Z the Layout's. Each Round's ball launches from here. |
| `Floor.Floor<n>` | BaseParts | One slab per side, from the side to the center, top face at the Origin's height. |
| `Walls.<SideId>` | BasePart, or Folder of `Panel1` ... `PanelN`; `CanCollide`, `CanQuery` and `CanTouch` off | Display only: the default camera zooms in front of any opaque part its raycast hits, so walls take no raycasts, and the barriers hold characters in. `Arena.WallHeightStuds` tall. One per side, named by the Layout (`Wall1`, `Neutral1`, `Wall2`, ...), standing outside the side's line so its inner face is the line; thickness `Arena.WallThicknessStuds`, which is also the side's Depth for a goal. A Wall with several Panels (Breakthrough's `PanelsPerWall`) is a Folder of equal Panel parts in order from the side's Start (`ArenaLayout.panelEdges`); the end parts carry the corner extensions. A Wall's color is its seat's. |
| `Territories.Territory<n>` | Folder, attribute `Seat` | One per seat. |
| `Territories.Territory<n>.Spawn` | BasePart, invisible, non-colliding | The Player's spawn: the character is placed 3 studs above its `CFrame`, facing the Arena's middle. |
| `Territories.Territory<n>.Barrier<n>` | BaseParts, invisible, collidable, `CanQuery` and `CanTouch` off, 12 studs tall | Stand just outside every Territory edge (`Barrier1` along the Wall, inside its thickness; then the side edges and the front), so walking and the Dash stop at the line. Fully transparent, so the camera never zooms for them. The ball has no Instance, so they never change its course. |

Clients find a Wall's parts by the `Wall` name the Sync gives each Territory (see `CourtBallMessage`), so `CourtFeedback` can fit its markers to the Panels. The Duel, Breakthrough and FFA Courts this replaces were deleted in 0.4 step 4.

## Replacing a placeholder with a Blender model

1. **Model in Blender** at a consistent scale. A Roblox character is about 5 studs tall; import a character-sized reference once, note the scale the importer needs, and keep it for every prop. Keep each part that moves or that code names (Base, Disc, Pointer) as its own object, so it becomes its own MeshPart. Put each object's origin where it should pivot; the Disc's origin must be its center. Apply rotation and scale (Ctrl+A) before exporting.
2. **Keep it light.** A few thousand triangles per prop is plenty for mobile. Roblox limits one mesh to 20,000 triangles. Use one material and texture per object where possible.
3. **Export** as FBX (or glTF/OBJ). For FBX, export the selected objects only, with Forward set to -Z Forward and Up set to Y Up, so the model lands in Roblox the right way up.
4. **Import in Studio** with the 3D Importer (Home > Import 3D). It uploads each mesh and texture as an asset to your account or group, so each MeshPart gets an `rbxassetid://` MeshId. Check scale and orientation in the importer's preview first.
5. **Rebuild the contract** on the imported model: rename the MeshParts to `Base`, `Disc` and `Pointer`, anchor them, add the `Face` SurfaceGui to the Disc and the `Countdown` BillboardGui to the Pointer (copy them from the placeholder), add the `FreeSpinWheel` tag, set `ModelStreamingMode` to Atomic, and place it where the placeholder stood.
6. **Bring it into the repository.** Right-click the Model in Studio, choose Save to File, and save it as `src/world/FreeSpinWheel.rbxm`. Delete `src/world/FreeSpinWheel.model.json`, so Rojo syncs the binary model in its place. The meshes stay hosted on Roblox; the file only references their asset ids, so the same account or group must own the assets for the place that uses them.
7. **Test** in a playtest: the segments line up under the Pointer, the wheel stops on the Prize the result names, and the prompt appears within reach.

To change the art later, edit the `.blend` file, re-export, and use the importer to update the existing MeshParts (or import again and repeat step 5). Keep the `.blend` source files outside `src/`, for example in an `art/` folder or separate storage, since Rojo syncs only `src/`.
