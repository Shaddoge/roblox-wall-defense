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

Tag: `LeaderboardBoard` (in `src/shared/LeaderboardBoard.luau`), with a string attribute `LeaderboardStat` naming a Stat in `LeaderboardState`: `SoloWins`, `TeamWins`, `WinStreak` or `Kos`. Several boards may show the same Stat.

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

## Wall Defense Court (planned)

Not a contract yet. Milestone 0.1 builds the first placeholder Court and records here what the code actually finds: the tags, child names, spawn-to-Territory mapping, Ball spawn, return Wall, reset boundary and the attributes holding tunable values. Keep it inside the Venue convention above, so it does not need a second way of finding spawns.

## Replacing a placeholder with a Blender model

1. **Model in Blender** at a consistent scale. A Roblox character is about 5 studs tall; import a character-sized reference once, note the scale the importer needs, and keep it for every prop. Keep each part that moves or that code names (Base, Disc, Pointer) as its own object, so it becomes its own MeshPart. Put each object's origin where it should pivot; the Disc's origin must be its center. Apply rotation and scale (Ctrl+A) before exporting.
2. **Keep it light.** A few thousand triangles per prop is plenty for mobile. Roblox limits one mesh to 20,000 triangles. Use one material and texture per object where possible.
3. **Export** as FBX (or glTF/OBJ). For FBX, export the selected objects only, with Forward set to -Z Forward and Up set to Y Up, so the model lands in Roblox the right way up.
4. **Import in Studio** with the 3D Importer (Home > Import 3D). It uploads each mesh and texture as an asset to your account or group, so each MeshPart gets an `rbxassetid://` MeshId. Check scale and orientation in the importer's preview first.
5. **Rebuild the contract** on the imported model: rename the MeshParts to `Base`, `Disc` and `Pointer`, anchor them, add the `Face` SurfaceGui to the Disc and the `Countdown` BillboardGui to the Pointer (copy them from the placeholder), add the `FreeSpinWheel` tag, set `ModelStreamingMode` to Atomic, and place it where the placeholder stood.
6. **Bring it into the repository.** Right-click the Model in Studio, choose Save to File, and save it as `src/world/FreeSpinWheel.rbxm`. Delete `src/world/FreeSpinWheel.model.json`, so Rojo syncs the binary model in its place. The meshes stay hosted on Roblox; the file only references their asset ids, so the same account or group must own the assets for the place that uses them.
7. **Test** in a playtest: the segments line up under the Pointer, the wheel stops on the Prize the result names, and the prompt appears within reach.

To change the art later, edit the `.blend` file, re-export, and use the importer to update the existing MeshParts (or import again and repeat step 5). Keep the `.blend` source files outside `src/`, for example in an `art/` folder or separate storage, since Rojo syncs only `src/`.
