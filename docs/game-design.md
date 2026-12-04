# Game Design

## Project goal

Build a reusable arena game template for mobile-friendly, asset-light competitive arcade games. The template provides a lobby, Free Battle, queued Arena matches, session management, maps, teams, optional rounds, results and shared UI. Validate these systems with placeholder mechanics before choosing a commercial game. Retain the incremental template in its own repository.

## Reference experiences

- Volley Bomb: reference for the lobby, automatic queueing and playable Free Battle while queued. Observe the exact UX before reproducing its useful patterns.
- Slap Battles: reference for immediate-entry FFA.
- The developer's earlier dodgeball game: Free Battle with timed maps and Arena with last-player-standing rules.
- TF2 community Dodgeball, Rocket League Dropshot and Blade Ball: future gameplay references, not requirements for the base template. Use original branding, assets and rules.

## Session formats

| Setting | Free Battle | Arena |
| --- | --- | --- |
| Admission | Immediate; capacity defaults to the server size | Queue and reservation; match size set per mode |
| Participants | FFA initially; teams supported | Individual entrants or teams |
| Late join | Allowed | Normally disabled during active play |
| Respawn | In the lobby after 1 second; optional Auto Rejoin returns the player to Free Battle | Configurable; disabled for elimination |
| Session structure | Continuous play in timed map cycles | Single contest or multiple rounds |
| End conditions | None; map cycles repeat | Timer, score, survival or mode-defined |
| Map rotation | Timed or configured boundary, or none with a single map (the default); timer pauses while empty | Between matches or configured rounds |
| Rewards | Points only, never saved | Wins (solo or team), Coins and Stats, saved |

These are initial presets, not mutually exclusive hardcoded services. A queued match can be timer-based without rounds; a round can have a time limit; a team session need not require a queue. Individual queue entry is independent of FFA versus team assignment. Party/team entry is a separate capability to validate after individual queueing works.

## Player experience

A loading screen covers the game on joining until the place has loaded, the assets the game lists for preloading have downloaded and the player's saved data is ready; it says "Still loading..." after 10 seconds. A player whose data has not loaded can be queued but cannot vote or be put in a match. Players spawn in a shared lobby, a rest area for activities such as shops and card opening. Every player is queued for Arena automatically, on joining and again after every match, and can opt out by switching the Auto Queue toggle off. An entry platform admits the player to Free Battle immediately, so they can play while they wait. There is no persistent queue indicator: once at least two players are queued, a short vote picks the Arena mode (such as Solo, Duos or Trios), then the top strip counts down "Arena starting in…" and pulls every reserved player into the match, even from Free Battle. After the match, results show for 10 seconds and everyone returns to the lobby. Players leave Free Battle with an exit button or by dying. An Auto Rejoin toggle next to the exit button sends them straight back to Free Battle after each respawn. Leaving Free Battle does not cancel queue membership; leaving the queue does not end Free Battle.

When a match is ready, reserve eligible participants and a Venue, then safely leave the existing activity before entering the match. A failed reservation or cancelled countdown releases resources and restores a valid activity/queue state according to a documented policy. Prevent overlapping active gameplay memberships. Define handling for disconnects, respawns, full Venues, ties and insufficient participants. Support spectating or returning to the lobby after elimination according to mode rules.

Free Battle allows drop-in/drop-out play and rotates or resets maps on configured boundaries. Queued Arena assigns participants, starts a contest, optionally repeats rounds, resolves results and returns players to the lobby. Free Battle serves as the practice area and reuses a game's core mechanics, but it grants Points only; Wins come only from Arena matches.

## Lobby

The lobby holds the Free Battle entry platform and the following, all reachable through UI:

- **Cosmetics:** players equip one Cosmetic in each of five slots: equipment skin, projectile skin, trail, KO effect and win effect. The template provides the slots, saving and the equip UI. The cosmetics themselves and how a mode displays them are decided by each game. Gameplay-affecting equipment, such as different ball types, is also game-specific.
- **Coins and Gacha:** Coins are earned in Arena, from Wins, KOs and game-defined Bounties, and from a Free Spin. A spin is earned for every 20 minutes spent in the server, up to 3 unused spins build up, and a game can add Cosmetics to the spin's prize pool. Players spend Coins on a Gacha draw for a random Cosmetic. Odds are shown, nothing is guaranteed, and a duplicate refunds some Coins by rarity. The template provides the draw, the spin, their server-side randomness and odds configuration; each game defines the pools, odds, prices and amounts.
- **Leaderboards:** one board per stat, each in an all-time and a weekly version, ranking players across all servers. They are physical boards standing in the Lobby area, not a HUD window, and each board toggles between All-Time and Weekly. Initial stats are Wins (solo and team), Win Streak and KOs, all earned only in Arena. KOs only appear where a mode defines them. The weekly Win Streak is its own tracker. The week resets every Monday at 4:00 AM Philippine Time, and each Stat awards its own Titles to the top 100 players of each week, named for the Season, Stat and rank, such as S1 Champion #1, where each game names the Stat. A Season lasts 4 weeks and changes nothing else; a game can use it as a theme.
- **Login Days:** a saved count of the different days a player has joined, with the day changing at 4:00 AM Philippine Time. Milestones grant Titles, whose names each game chooses. It is not ranked.
- **Fair play:** Arena assigns opponents and teams randomly, and players cannot choose them. A Win against an opponent the player recently beat counts for less. Free Battle never grants Coins or Stats, so it can't be farmed for them.

## HUD layout

- **Top strip:** reserved for Arena announcements and events, such as "Game starts in…", KOs, speed-up checkpoints, timers and the winner. Free Battle shows no timer or Points.
- **Top right, player list:** replaces Roblox's default list and behaves like it. A round player icon button at the right end of the top bar, or Tab, shows and hides the whole list, and it starts hidden on touch devices. Each row shows the player's name and their saved Wins and KOs, sorted by Wins. The name area is where Titles, badges or custom nameplates go, and the look lives in one theme module. Clicking a row opens a menu beside it with the player's headshot, display name and @username, then View Profile, Add Friend (Unfriend when already friends) and Block (Unblock when blocked); friend and block actions use Roblox's own confirmation prompts, and the local player's own row offers View Profile only. Clicking the same row again, clicking elsewhere, hiding the list or the player leaving closes the menu.
- **Center, profile window:** opened by View Profile. It shows the player's headshot, names and saved Solo Wins, Team Wins, Win Streak and KOs, updating live, and closes with its X button or when that player leaves.
- **Top right, below the player list:** the KO feed, listing each Arena elimination for every Player. A row shows the killer and the victim, with the killer's KO count from 2 up, and outlines in red for the killer. A death with no credited killer reads "Name is out". Rows slide out after 5 seconds, and at most 5 show at once.
- **Left edge, middle height:** one column of controls. The Auto Queue toggle shows in the Lobby and in Free Battle and hides during an Arena match. Session controls such as Exit and Auto Rejoin stack above it, shown only while the player is in that session.
- **Toggles:** every on/off button keeps a neutral background with a green border when on and a red border when off, and its text says "On" or "Off" so the state never depends on color alone. Icon buttons that show or hide a panel, such as the player list button, stay gray or black and add a white border while the panel is shown.
- **Lobby panel, left side:** Coins, Inventory, Quests, Profile, Store, Settings and Invite, stacked above the Auto Queue toggle. It is shown only in the lobby and hidden as soon as the player enters Free Battle or an Arena match, which also closes any window it opened. The template has Coins and Inventory so far. Each button opens a centered window with an X, and pressing the same button again closes it.
  - **Inventory:** a Cosmetics tab lists each Slot with "None" and the owned Cosmetics, named with their Rarity in its color, and outlines the equipped one. A Titles tab does the same for owned Titles. Choosing one equips it for everyone to see; an equipped Title shows before the name in the player list.
- **Lobby area, Free Spin wheel:** a wheel standing in the Lobby with one segment per prize, each showing its chance, and a countdown above it until the next spin. Walking up to it offers a prompt to spin while the player has spins; the server picks the prize and the wheel turns to land on that segment, then names the prize above it. The countdown, the prompt and the turning wheel are personal: each player sees their own spins, and a spin turns the wheel only for the player who spun it, so nobody waits for anyone else.
- **Lobby area, Gacha stations:** one station per Gacha (Pack). Walking near one pops up a panel above it: the Pack's name, a grid of tiles with each item's preview image, name and chance per draw, tinted and outlined in its Rarity's color and sorted most likely first, then the price. A grid with more than three rows scrolls by drag or mouse wheel. It shows while the player's character is within about 20 studs, wherever the camera is, and hides when they walk away. Until a Cosmetic has an image, its tile shows its initials. The template has a Starter Pack drawing from every item and one Pack per Slot. Close up, a prompt offers to buy, or says how many Coins it costs when the player can't afford it. Buying shows "Opening..." for a moment, then names what was won or the Coins refunded for a duplicate, and the Coins counter changes only then. Like the wheel, the panel and the reveal are personal to each player.
- Bottom corners stay empty on touch devices, where the thumbstick and jump button sit.

## Placeholder validation modes

- Free Battle: a casual Arena without rounds on a timed map, join/leave anytime, respawn and rotate maps. A game's mechanic decides how Participants fight, as in Arena.
- Solo Arena: individual queue entry and FFA last-player-standing, like Volley Bomb: the last Player or Team remaining wins. A death eliminates the Participant, who returns to the Lobby, and each elimination resets the survivors for a new round. The template provides the elimination boundary (`ArenaService.eliminate`) and each game's mechanic decides who gets eliminated, such as a hot-potato ball, so the template ships no knockout mechanic of its own. The Score end condition supports a timer/score-based contest without rounds, but the template ships no mode that uses it.
- Team Arena: queued entry, configurable team sizes, and the last Team with a living member wins, using the same elimination boundary; validate multiple rounds and intermissions.
- Speed-up checkpoints: an Arena Match can define checkpoints at set times. At each one, the mode speeds up (for example a faster ball) so Matches can't drag on, and the top strip announces it.

These are inexpensive test fixtures rather than commercial game concepts. Reuse the same orchestration and shared UI; keep collection/elimination rules in mode-specific modules.

## Scope

Use basic Roblox parts, default avatars and minimal Fusion UI. Prioritize readable timers, queue status, mobile-friendly interaction, clear transitions and reliable cleanup. Start with one same-server queue and Venue before expanding to multiple sessions and queues. No rocket simulation, destructive-floor mechanics, elaborate assets or game-specific progression in the template milestones. See `docs/roadmap.md`, and `docs/session-rules.md` for detailed rules and acceptance tests.
