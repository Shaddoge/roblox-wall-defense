# Wreck Ball (working title; "Wall Defense" is only the repository name)

A casual competitive, mobile-first arcade arena game (not a traditional sport): Players strike a shared ricocheting Ball and break each other's Walls. It runs on an inherited foundation where Players gather in a shared Lobby, drop into continuous Free Battle, and queue for competitive Arena Matches, moving between them without losing their place in the Queue. Wall Defense terms are under Wall Defense below; the rest is the inherited vocabulary.

## Language

### Formats

**Free Battle**:
A continuous Session with immediate admission, where Players drop in and out and Map Cycles repeat. It has no Matches, and its points are never saved.
_Avoid_: Practice, Free For All, public server

**Arena**:
The queued competitive format: Players enter through a Queue and Reservation, and play a Match.
_Avoid_: Ranked, competitive mode

**Arena Mode**:
One configured way to play Arena, such as Solo, Duos or Trios, with its own Team layout and fewest Players needed.
_Avoid_: Gamemode, playlist

**Mode Vote**:
The short vote among queued Players that picks the Arena Mode for the next Match.
_Avoid_: Poll, map vote

### Structure

**Session**:
An isolated gameplay instance with its own Participants, Venue, rules and lifetime. It may run continuously or for a finite time.
_Avoid_: Game, room, server

**Match**:
A finite competitive contest inside a Session, with an Outcome. It is either one timed contest or a series of Rounds.
_Avoid_: Game, fight

**Round**:
An optional subdivision of a Match with its own start, end and reset rules. In Wall Defense it is an **elimination round**: it starts with the Ball launched from the middle of the Court and ends when a Participant is eliminated. It resets the Speed Tier.
_Avoid_: Stage, wave

**Map Cycle**:
One bounded run of a map inside a continuous Session, ended by a reset or rotation. It has no Outcome.
_Avoid_: Round

**Venue**:
The reservable physical space, with its map, in which a Session plays.
_Avoid_: Arena (for the space), stage, field

### People

**Player**:
A person connected to the server.

**Participant**:
A Player admitted to a Session, whether still playing or eliminated.
_Avoid_: Member, competitor

**Spectator**:
A Player watching a Session without taking part, such as after elimination.

**Team**:
A group of Participants within one Session who compete together. Independent of how they entered the Queue.
_Avoid_: Side, squad

**Party**:
A group of Players who enter a Queue together. Deferred until individual queueing works.
_Avoid_: Group, squad

### Admission

**Admission**:
The server's decision to let a Player join a Session, either immediately or through a Queue.
_Avoid_: Matchmaking

**Eligibility**:
Whether a Player may be admitted right now, for example not already in a Match.

**Capacity**:
The most Participants a Session or Venue accepts.

**Late Join**:
Admission after a Session or Match has already started.

**Queue**:
The waiting list of Players for Arena Admission. Players join it automatically on entering the server and after every Match, and can opt out. Membership is independent of what the Player is currently doing.
_Avoid_: Lobby queue, waiting room

**Queue State**:
Where a Player stands in the Queue: not queued, queued or reserved.

**Reservation**:
A hold on the Players and the Venue for a ready Match. It is released if the Match fails to start.
_Avoid_: Lock, booking

**Activity**:
What a Player is currently doing: in the Lobby, in Free Battle, transitioning, in a Match, or on the results screen.
_Avoid_: Status, mode

**Lobby**:
The shared rest area outside any Session, where Players wait for Arena, reach Free Battle, equip Cosmetics and see Leaderboards.
_Avoid_: Hub, spawn

**Entry Platform**:
A spot in the Lobby that admits a Player to Free Battle when they step on it.
_Avoid_: Pad, portal

### Wall Defense

**Court**:
The playing field of one Session inside a Venue: its walls, each Participant's Territory, the Ball spawn and the reset boundary. Each Court has its own Ball.
_Avoid_: Arena (for the space), map, pitch

**Duel Court**:
A Court for two Participants, with one Territory at each end, a midline between them and a Wall on each end wall.
_Avoid_: 1v1 map

**Layout**:
The shape and dimensions of a Court for a number of Participants, from 2 to 8: a rectangle for 2, otherwise a regular polygon of twice that many sides, alternating Walls and neutral walls. When a Participant is eliminated the Match changes to the Layout for the survivors.
_Avoid_: Map, arena size

**Neutral wall**:
A side of a Layout that belongs to nobody and always reflects the Ball.
_Avoid_: Closed wall

**Seat**:
A numbered position in a Layout, from 1, with one Wall and one Territory. Seat 1 is the +Z side and seats run clockwise seen from above. A Seat belongs to the Layout, not to a Participant: a Participant's Wall HP stays with them when the Layout changes and they take a new Seat.
_Avoid_: Slot, side (a side is any Wall or neutral wall)

**Speed Tier**:
A step of the Ball's speed within a Round, raised at set times after the Round begins and reset when the next Round begins. A Tier changes the speed of later launches and Strikes, never a Ball already in flight.
_Avoid_: Level, acceleration

**Territory**:
The defended area of one Participant on a Court, holding their Wall and their spawn.
_Avoid_: Zone, base, goal

**Wall**:
A Participant's defense on their Territory. It has Lives, and when they run out it disappears and opens the Goal Area. Damage to it, not to the character, eliminates its owner.
_Avoid_: Base, tower

**Goal Area**:
The space behind a Participant's Wall. Once the Wall is gone, the Ball reaching it eliminates the owner. Classic Defense has one Wall per Participant and Breakthrough three Panels, and in both the Ball must still reach the Goal Area.
_Avoid_: Goal, Danger Zone (the Breakthrough name for the same area)

**Lives**:
In Classic Defense, a Wall's remaining hits. Each distinct Ball hit removes one; at zero the Wall disappears, but the owner is eliminated only when the Ball then reaches the Goal Area. They persist for the whole Match.
_Avoid_: Health, HP

**Panel**:
In Breakthrough, one of the three destructible pieces, side by side, that make up a Participant's Wall. Breaking one opens a gap onto the Danger Zone at that place; the Panels left standing still reflect. In code, a Classic Defense Wall is a single Panel whose hits are its Lives.
_Avoid_: Brick, tile

**Danger Zone**:
In Breakthrough, the space behind a Participant's Panels. The Ball entering it through the gap of any broken Panel eliminates the owner.
_Avoid_: Goal, kill zone

**Ball**:
The single non-homing projectile on a Court, moving at a constant height and ricocheting off Walls. It never damages a character.
_Avoid_: Projectile (reserve for the Projectile Skin Slot), puck. Its presentation name is the **Energy Ball** (provisional); code keeps Ball.

**Power Paddle**:
The default Equipment: an oversized, flat-faced, short-handled arcade striking tool (provisional name and design). Cosmetic only; it never affects strike range, cooldown, window or ball speed. Code keeps Bat and Strike.
_Avoid_: Racket, baseball bat (the old default, now a possible cosmetic)

**Strike**:
A Player's request to hit the Ball with their Power Paddle. The server decides if it lands and sends the Ball in the aimed direction.
_Avoid_: Swing (for the effect only), hit (alone)

**Whiff** (also an unpredicted press):
A Strike press the Player's own screen shows as a miss, because the client did not predict a hit. It stays on the client and is never sent, so it never becomes a late hit. Decided 2026-12-12, not yet built.
_Avoid_: Miss (a Ball reaching an open Wall), refused Strike (the server's answer)

**Dash**:
A cooldown-based directional burst of movement used to intercept the Ball. It moves the Player and never strikes by itself.
_Avoid_: Roll, teleport

**Correction**:
The server putting a Player's character back after it moved further than walking and its accepted Dashes allow, or left its Court. Not the ball's Correct message, which undoes a refused Strike.
_Avoid_: Rubber-band, rollback

**Ball snap**:
The Ball visibly jumping or curving on a Player's screen when the server's answer disagrees with what that screen was showing, such as a hit that was shown and then taken away, or a late hit that was never shown.
_Avoid_: Rubber-band (reserved for a character Correction), teleport

**Ball reset**:
The Ball's timeline being replaced: a stop after a goal past the save window, a launch or relaunch, a round or Match start, or a Court or character change. A Strike made for the old timeline is refused, and the reset is drawn as a reset, not blended. A server clock catch-up after a hitch is not a Ball reset.
_Avoid_: Relaunch (only one kind), generation change (the code's term, which today also covers a clock catch-up)

**Rally**:
One unbroken exchange of the Ball between a Court's resets.
_Avoid_: Round (a Wall Defense Round is the stretch between eliminations; a Rally is only one exchange between Ball resets)

**Classic Defense**:
The Arena Mode where each Wall has Lives.
_Avoid_: Normal, standard

**Breakthrough**:
The Arena Mode where each Participant has three Panels and a Danger Zone.
_Avoid_: Panel mode

**Solo Practice**:
A development-only Session where one Player plays the Ball mechanics alone on a Court with a passive return Wall. It is not a Match and grants no Rewards, Stats or Points.
_Avoid_: Free Battle, solo Match, bot match

**Test Match**:
A development-only, Studio-only Session in which two Players play Classic Defense on a Duel Court, with a Countdown, a Result and a rematch. It runs outside `ArenaService`, so it is not an Arena Match and grants no Rewards, Stats or Points.
_Avoid_: Arena Match, practice match

### Results

**Outcome**:
How a Match or Round ended: a winner, a tie, or a timeout.
_Avoid_: Result (reserve for the screen that shows it)

**Reward**:
Anything saved to a Player for Arena play, such as Wins and Stats. Free Battle grants none.
_Avoid_: Payout, prize

**Coins**:
The saved currency, earned in Arena from Wins, Goals and game-defined Bounties and from the Free Spin, and spent in the Lobby on Gacha.
_Avoid_: Points, gems, cash

**Bounty**:
A game-defined bonus source of Coins in Arena.
_Avoid_: Quest, mission

**Win**:
The Reward for winning an Arena Match. Counted separately as Solo Wins, for individuals in a free-for-all, and Team Wins, for members of the winning Team.
_Avoid_: Trophy, victory

**Points**:
A Participant's score within one Session, discarded when they leave or the Map Cycle or Match ends.
_Avoid_: Currency, coins

### Lobby and progression

**Cosmetic**:
A visual item a Player can equip into a Cosmetic Slot. Where Cosmetics come from and what they look like is up to each game.
_Avoid_: Skin (alone), item

**Cosmetic Slot**:
One place a Player can equip a Cosmetic: Equipment Skin, Projectile Skin, Trail, Goal Effect or Win Effect.
_Avoid_: Loadout slot

**Goal**:
A Participant eliminating another, as defined by the mode (in Classic Defense, the ball reaching an open Goal Area). Not every mode has Goals.
_Avoid_: Kill, frag

**Stat**:
A saved per-Player number, such as Wins, Win Streak or Goals, earned only in Arena. Each Stat keeps an all-time value and a weekly value, and has a display name each game can set.
_Avoid_: Score, metric

**Win Streak**:
The number of Arena Matches a Player has won in a row, reset by a loss. The weekly Win Streak is a separate tracker that starts at zero each week.
_Avoid_: Streak (alone)

**Leaderboard**:
A board in the Lobby ranking Players by one Stat, either all-time or for the current week. Across all servers once cross-server ranking exists; until then, only the Players in this server.
_Avoid_: Scoreboard

**Gacha**:
A Lobby draw that spends Coins to grant a random Cosmetic from a pool, sold at a station in the Lobby. A game can have several, each also called a Pack, with its own price, items and odds: a chance per Rarity, then a weight per item within its Rarity. A duplicate refunds some Coins based on its Rarity.
_Avoid_: Crate, loot box, spin

**Scoreboard**:
A display of Participants' Points inside a Session.
_Avoid_: Leaderboard

**Rarity**:
A Cosmetic's tier, which sets its Gacha odds and the Coins refunded when a Player draws it again.
_Avoid_: Grade, quality

**Free Spin**:
A Lobby spin that grants a Prize. Players earn one for every 20 minutes spent in the server by default, and unused spins are kept up to a limit.
_Avoid_: Daily spin, wheel

**Title**:
A text label a Player can equip and display with their name. It is granted as a weekly Leaderboard reward, named for its Season, Stat and rank (such as S1 Champion #1, where each game names the Stat), or as a Login Days milestone. A Player holds each Title at most once.
_Avoid_: Badge, rank

**Season**:
A numbered period of whole weeks, 4 by default. Titles are named for the Season they were earned in, and nothing else changes between Seasons.
_Avoid_: Era, cycle

**Prize**:
An item the server grants from a reward source such as the Free Spin or a weekly reward: Coins, a Cosmetic or a Title.
_Avoid_: Drop, loot

**Login Days**:
The number of different days a Player has joined, counted at 4:00 AM Philippine Time. Milestones grant Titles. It is not ranked.
_Avoid_: Login streak, attendance

**Auto Rejoin**:
A Player's toggle that admits them back into Free Battle each time they respawn after dying there.
_Avoid_: Auto respawn, requeue
