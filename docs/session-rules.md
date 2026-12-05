# Session Rules

Initial rules for admission, Sessions and player state, plus acceptance tests for the Phase 2 milestones. Terms are defined in [GLOSSARY.md](../GLOSSARY.md). These rules are a starting point: placeholder modes will confirm or change them, and this file is updated when they do.

## Wall Defense exceptions (planned, not implemented)

The rules below are the inherited, working rules and still describe the code. Wall Defense will differ in these ways, each applied only in the milestone named. Until then, the rules below are what the code does.

- **Solo Practice (0.1):** a Studio-only Session outside Arena. It is not a Match and has no Queue State of its own: the Player is kept out of the Queue while practicing. It grants no Rewards, Stats, Coins or Points. Leaving or disconnecting ends it and frees everything it owns, as for any Session.
- **No Rounds (0.7):** Wall Defense Arena Modes omit `Rounds`, so rules 16 and 17's round and intermission behavior does not apply. Survivors keep their state when someone is eliminated.
- **No speed-ups on movement (0.7):** Wall Defense Arena Modes set no `SpeedUpSeconds`, so Participants never run faster.
- **Players per Match (0.7):** 2 to 4 Participants, `TeamSize = 1`, instead of the placeholder Solo's 2 to 8.
- **Elimination (0.7):** the wall, not the character, is what fails. A wall failure calls `ArenaService.eliminate`, and the rest of the elimination rules (leave at once, requeue, Goal feed, Goal credit only for a living, different killer) are unchanged.
- **Outcome:** LastStanding, unchanged. At the longest length with several survivors the Match is a Draw, unless a wall-health tiebreak is adopted after playtesting.
- **Free Battle:** its rules and the Points-only policy are unchanged. Its Wall Defense gameplay is not designed yet.

## World layout

Everything happens in one server and one shared world:

- **Lobby:** a rest area outside any Session, for activities such as shops or card opening. Players spawn here when they join the server.
- **Free Battle Entry Platform:** stepping on it admits the Player to Free Battle.
- **Arena Queue:** every Player is queued automatically. They can wait in the Lobby or play Free Battle until a Match is ready, and can opt out by switching the Auto Queue toggle off. There is no Arena platform.
- **Venues:** where Free Battle and Arena Matches are played, in the same world.

## Player state

Every Player has two independent pieces of state. Changing one never silently changes the other.

- **Queue State:** not queued, queued or reserved.
- **Activity:** Lobby, Free Battle, transitioning, Match or results.

### Allowed combinations

| Activity | Not queued | Queued | Reserved |
| --- | --- | --- | --- |
| Lobby | ✅ | ✅ | ✅ |
| Free Battle | ✅ | ✅ | ✅ (about to leave) |
| Transitioning | ✅ | ❌ | ✅ |
| Match | ✅ | ❌ | ❌ |
| Results | ✅ | ✅ | ❌ |

A Player cannot join the Queue while transitioning or in a Match. They can queue again from the results screen.

## Sessions

1. A Player is a Participant in at most one Session at a time. The Lobby is not a Session.
2. Joining a Session first removes the Player from their current Session.
3. Each Session owns its Participants, Venue, timers, Points and connections. No Session reads or changes another Session's state.
4. Leaving a Session, voluntarily or by disconnect, removes the Player's Points, character state and connections in that Session immediately, and returns them to the Lobby.
5. Leaving a Session does not change Queue State.
6. Cleanup is idempotent: ending a Session twice, or removing a Player who already left, does nothing.

## Admission

### Free Battle

1. Admission is immediate when the Player is eligible and the Session is below Capacity.
2. Default Capacity is the server's maximum player count, so Free Battle never turns anyone away by default.
3. A Player is eligible when their Activity is Lobby or results.
4. Late Join is always allowed. A late joiner enters the current Map Cycle.
5. A full Session rejects the request and the Player stays in the Lobby.
6. A request to join Free Battle while already in it is ignored.
7. A Player leaves Free Battle by pressing the exit button or by dying. There is no exit platform.

### Arena

**Queue**

1. A Player is queued automatically when they join the server and again when they return from a Match's results, unless they have opted out.
2. Switching the Auto Queue toggle off removes the Player from the Queue and stops automatic queueing until they switch it back on, which queues them again. The toggle shows in the Lobby and in Free Battle, and hides during an Arena Match. It only affects the Queue: a Player in Free Battle stays there. The toggle is not saved between visits.
3. A Player with no input for 3 minutes is idle: they show "AFK" above their head and are not queued, and a Reservation they hold is dropped like switching Auto Queue off. Their next input clears it. Idle and Auto Queue are independent: a Player is queued only when Auto Queue is on and they are not idle, so input never queues a Player who switched Auto Queue off, and switching Auto Queue off shows no "AFK". An idle Participant stays in their Match and is not queued when it ends.
4. Joining or leaving the Queue never changes Activity.
5. Duplicate join or leave requests are ignored.
6. There is no on-screen queue indicator. The Mode Vote and the top-strip countdown are the feedback.

**Mode Vote**

7. When at least 2 eligible Players are queued and a Venue is free, a Mode Vote opens for every queued Player, with "Voting ends in Ns" in the top strip. It lasts 10 seconds by default.
8. Each Arena Mode, such as Solo, Duos or Trios, sets the fewest Players it needs. A mode that needs more Players than are queued is shown locked with "N players required" and cannot be picked.
9. A Player can change their vote until voting ends. The mode with the most votes wins. A tie is broken at random among the tied modes, and with no votes a random available mode is chosen.
10. A Player who joins the server during the vote is queued and can vote once their character has spawned.

**Match start**

11. When voting ends, the server reserves every eligible queued Player, up to the mode's maximum, and a Venue together. If either part fails, nothing is reserved.
12. "Arena starting in Ns" shows in the top strip, 5 seconds by default. A Player who joins during the countdown is added to the Reservation once their character has spawned, if the mode has room.
13. A Player who opts out or disconnects during the vote or the countdown is dropped. If fewer Players remain than the chosen mode needs, the top strip shows "Game cancelled", the remaining Players return to queued and keep their place in line, and a new vote opens once enough are queued.
14. When the countdown ends, reserved Players are pulled out of their Activity at once, including Free Battle, and moved to the Arena Venue. A Player who is dead or waiting to respawn is still included.
15. The server assigns Teams randomly unless the mode says otherwise. Players cannot choose opponents or Teams. Each Arena Mode sets a Team size (1 for Solo, 2 for Duos). When the count does not divide evenly, one Team is a Player short, so everyone reserved still plays.

**After the Match**

16. A Match runs these phases, all announced in the top strip from the server clock. Countdown: "Game starts in 3s" while Participants are held in place on the Venue. Active: the time left in a Match without rounds, or the round number in a rounds Match. With rounds, an Intermission sits between rounds. Results: the winner, "Draw" or "Time's up!" for 10 seconds. Then every Participant returns to the Lobby and is queued again unless they opted out.
    Each Arena Mode can set speed-up checkpoints, in seconds into Active. At each one the top strip shows "Speed up!" for 3 seconds to every client and the server tells the running mode, which reacts. The placeholder reaction makes Participants run 4 studs/s faster per checkpoint. Speed resets when the Match ends.
    An Arena Mode can add Rounds, so an elimination gives everyone a breather. Each elimination, whether a death or a disconnect, ends the round when more than one Team is left: the eliminated Player returns to the Lobby as usual, the survivors get fresh characters at the spawns and are held in place for the intermission (5 seconds by default), and the next round starts. The strip shows who is out and the next round number. The mode decides when eliminations happen, such as a hot-potato ball. A mode can also set a round timer, and a round that runs out is a drawn round: the survivors reset and nobody is out. Speed-ups restart each round. Rounds require the LastStanding end condition.
    An Arena Mode sets its end condition. LastStanding (Solo, Duos) is described below. Score has no elimination and no rounds, and no Arena Mode ships with it: a Participant who dies respawns on the Venue, the mode gives Points, and at the timeout the Participant with the most Points wins. A tie for the most, including everyone on zero, is a Draw. A Score Match ends only at the timeout or when nobody is left.
    The Match ends when at most one Team has Participants left, and the last Team is announced as the winner. A Match has a longest length (5 minutes for Solo and Duos), so the Venue always frees up for the queued Players,. If it runs out with several Teams standing, the Team with the most living members wins, and a tie for the most is a Draw. A Participant who dies leaves the Match at once and is queued again. If every Participant leaves, the Match ends without Results.
17. After a Match ends, the next Mode Vote waits a 5-second rest, even if enough Players are already queued. Nothing is shown during the rest.

**Elimination and return**

18. A Participant is eliminated when their character dies. There is no Spectator in Arena for now: an eliminated Participant leaves the Match at once, respawns in the Lobby and is queued again unless they opted out. A mode eliminates someone through ArenaService.eliminate, and the death handling is the same as for any death.
19. Solo is a free-for-all of single-player Teams, and the last Player standing wins. Duos works the same way by Team, and a Team stays in while any member is alive. If the last two Teams are eliminated in the same instant, the one eliminated second is announced as the winner.
    Outcome precedence, in order: a Match already decided by elimination ends at once and the clock never applies; at the longest length, the most living members wins; a tie for the most is a Draw. A round timer only ever draws the round. Arena has no respawn: a Participant who dies stays out of the Match, and their Team continues while any member is alive.
20. Every elimination appears in the Goal feed for every Player. A mode credits a killer by passing them to ArenaService.eliminate, and a Goal counts only when the killer is still in the Match and is not the victim. Goal counts are kept per Match. A death with no credited killer shows as "Name is out".

## Map Cycles

1. The server owns the Map Cycle timer. Clients only display it.
2. The timer pauses while Free Battle has no Participants and resumes when someone joins.
3. When a Map Cycle ends, the map resets or rotates, every Participant is moved to the new map, and Points for that cycle are cleared. Free Battle Points are tracked by the server but not displayed.
6. A Map Cycle lasts 3 minutes by default, and each game can change it.
4. A Map Cycle has no Outcome and grants no Reward.
5. A game supports one or more Free Battle maps, and the default is one. With one map, the map resets at the end of each Map Cycle and does not rotate. With more, the next Map Cycle uses the next map.

## Respawn

1. Every Player respawns in the Lobby after a configurable delay, 1 second by default.
2. Dying in Free Battle removes the Player from its Session, and their Points are discarded.
3. With Auto Rejoin on, a Player who died in Free Battle is admitted again as soon as they respawn and moved to the venue, as if they had stepped on the Entry Platform. If the Session is full, or the Player is no longer eligible (for example because they are reserved for a Match), they stay in the Lobby.
4. Auto Rejoin is off by default. The Player switches it in the Free Battle UI, next to the exit button. The server owns the setting, and it is not saved between visits.

## Rewards

1. Free Battle ships with no way to earn Points. Any Points a game adds there are never saved and never turn into Coins.
2. Wins and Stats come only from Arena Matches. Coins come only from Arena Matches and the Free Spin. Free Battle grants none of them.
3. Winning an Arena Match grants a Win. It counts as a Solo Win when the Player won as an individual and as a Team Win when their Team won.
4. In Arena, Coins are earned for finishing a Match, for a Win, for each Goal and assist, and from game-defined Bounties. The amounts are configured per game and can differ per Arena Mode. The template's placeholders are 20 for finishing (every starting Participant still in the server when the Match ends, eliminated ones included, Draws too), 40 more for a Win, 10 per Goal and 5 per assist. A mode defines assists, if any, when it eliminates a Participant; each assisting Participant is paid once per elimination, never the victim or the killer. Each Match grants its Outcome Rewards once.
5. A Win Streak counts consecutive Arena Match wins and resets on a loss. Leaving or disconnecting mid-Match counts as a loss.
6. The weekly Win Streak is a separate tracker. It starts at zero when the week starts, follows the same rules as the Win Streak, and does not change the ongoing one. The weekly Leaderboard ranks the best weekly Win Streak.
7. A Win against an opponent the Player recently beat counts for less toward Stats and Coins. By default, each repeat win against the same opponent within 30 minutes counts half as much as the one before. The window and the reduction are configurable.
8. Every Stat has an all-time value and a weekly value. The week starts every Monday at 4:00 AM Philippine Time (UTC+8), and all weekly values reset then.
9. Weekly rewards are granted by rank. See Seasons and weekly rewards.
10. Only the server grants Rewards, and only from a competitive Outcome, the Free Spin or a weekly ranking.

## Gacha

1. A game can have several Gachas (Packs), each with its own price, odds and items, and each sold at its own station in the Lobby. A draw is requested at a station and decided entirely on the server. A request from a Player who is not standing at a station for that Pack, or for a Pack that does not exist, is ignored.
2. The server checks the Player has enough Coins, takes the Coins and grants the Cosmetic as one step. If the grant fails, the Coins are returned.
3. Each game configures every Pack's items, odds and price. A draw picks a Rarity by its chance, then one of the Pack's items of that Rarity by weight: an item with weight 2 is twice as likely as one with weight 1 of the same Rarity. A draw only ever grants an item its Pack lists. The station shows every item's resulting chance per draw. Nothing is guaranteed: every draw uses the shown chances, and each Pack's Rarity chances must add up to 100%. The template's placeholder Starter Pack is 100 Coins per draw, with Common 60%, Rare 30%, Epic 9% and Legendary 1%.
4. If the Player already owns the Cosmetic drawn, they receive a Coin refund instead. It depends on the Pack and the Cosmetic's Rarity and is always less than the Pack's price. The Starter Pack's placeholders are 25, 40, 60 and 80 Coins from Common to Legendary.
5. A request that arrives faster than its rate limit, or while a draw is in progress, is ignored.

## Free Spin

1. A Player earns one Free Spin for every 20 minutes they spend in the server by default, which a game can change. The server owns the timer, and it keeps running in every Activity, including Matches.
2. The timer restarts from zero when a Player leaves and rejoins. Its progress is never saved.
3. Earned spins are saved to the Player's profile and build up to a maximum of 3 by default, which a game can change. At the maximum, no more are earned until one is used.
4. Each spin grants one Prize from a pool the game configures. The initial pool is Coins only: 25 (40%), 50 (30%), 100 (20%) or 250 (10%). A game can add other Prizes, such as Cosmetics, without changing the spin. The pool's chances add up to 100% and are shown to the Player.
5. The Player spins at a Free Spin wheel in the Lobby. A request from a Player who is not standing at a wheel, with no spins left, or while another spin is in progress, is ignored.
6. The server uses up the spin and grants the Prize in one step.

## Leaderboards

1. The Lobby has one board per ranked Stat: Solo Wins, Team Wins, Win Streak and Goals. A board is a physical prop in the Lobby, not a HUD window.
2. Each board shows the all-time ranking or the weekly one. Every Player sees All-Time first and switches their own board by clicking or tapping its All-Time or Weekly tab; the switch is not sent to the server and does not change what other Players see.
3. The server ranks Players by the Stat's value, highest first. A Player whose value is zero is not ranked. A tie goes to the Player who reached the value first, then to the lower UserId.
4. A board shows 10 and a half rows, so the half row under the tenth shows the list goes on. The Player scrolls it with the mouse wheel or by dragging. The server keeps the top 50.
5. The server re-ranks every 5 seconds by default and sends only the boards that changed. A Player's own row is highlighted. While it is scrolled out of view, a copy of it is pinned to the top or bottom edge of the list, whichever side it is on, and it disappears when the row itself comes into view. A Player who is not ranked has no row to pin.
6. A board ranks Players across all servers. Each server writes its own Players' scores to storage in batches (about once a minute, when a Player leaves, when the server shuts down, and just before the weekly reset), reads the boards about once a minute, and shows its own Players' live values over what it read. A Player who has left stays ranked from storage. A score holds the value and when it was reached, so ties are decided the same on every server (see Seasons and weekly rewards).
7. Leaderboards only read saved Stats. They never change a Stat, a Session or a Player's data.

## Seasons and weekly rewards

1. A Season is a numbered period of whole weeks, 4 by default. A Season starts at a weekly reset.
2. Leaderboards rank Players across all servers.
3. At each weekly reset, the server takes the final weekly Leaderboard of every Stat for the week that just ended and grants Prizes by rank.
4. Each Stat has its own Titles. A Player receives the Prizes of their highest tier on each Stat.
5. A Title is named for its Season, Stat and tier. A Player can hold each Title only once, so earning it again in a later week of the same Season changes nothing.
6. A tie at a rank goes to the Player who reached the tied value first. The server records when each Stat reached its current value.
7. A game can add other Prizes, such as Coins or Cosmetics, to any tier.
8. Players who are offline at the reset receive their Prizes the next time they join.
9. Nothing else resets or changes when a Season ends. A game can use Seasons as a theme.

The weeks, Seasons, tiers and milestones are set in `SeasonConfig`, `LeaderboardPrizes` and `LoginMilestones`. The first Season starts on the week set by `FirstSeasonWeek`. A week is settled five minutes after it ends, so the last scores flushed by servers are in the snapshot, and a Player who is not in a snapshot's top 100 receives nothing from it.

Titles are named "S{Season} {Stat} {Tier}", where {Stat} is a display name each game sets for the Stat (its `TitleName` in `LeaderboardState`). The ranked Stats are Solo Wins, Team Wins, Win Streak and Goals.

| Rank | Tier | Example |
| --- | --- | --- |
| 1 | #1 | S1 {Stat} #1 |
| 2 | #2 | S1 {Stat} #2 |
| 3 | #3 | S1 {Stat} #3 |
| 4 to 10 | Top 10 | S1 {Stat} Top 10 |
| 11 to 100 | Top 100 | S1 {Stat} Top 100 |

## Login Days

1. Login Days goes up by one the first time a Player joins on each day. A day changes at 4:00 AM Philippine Time.
2. Each game configures milestones, such as a number of days, and the Title each one grants.
3. Login Days is never ranked on a Leaderboard.

## Disconnect

1. A disconnecting Player is removed from their Session, the Queue and any Reservation at once.
2. Other Participants and the Session continue unaffected.
3. Rejoining starts in the Lobby, queued automatically like any new arrival.

## Requests from clients

Every client request is checked on the server before it has any effect:

1. The Player is in the Session the request is for.
2. The Session is in a phase that allows the request.
3. The Player is eligible for the request.
4. The request does not exceed its rate limit.

A request that fails any check is ignored without changing state.

## Acceptance tests

Run these in Studio with at least two clients unless a test says otherwise. Each group names the roadmap milestone it belongs to.

### Session join, leave, Capacity and cleanup

- **S-1:** Given a Session with Capacity 2 and one Participant, when a second Player joins, then both are Participants.
- **S-2:** Given a full Session, when a third Player joins, then the request is rejected and that Player stays in the Lobby.
- **S-3:** Given a Player in a Session, when they request to join the same Session again, then nothing changes.
- **S-4:** Given a Player in a Session, when they leave, then they are back in the Lobby and the Session holds no Points, character state or connection for them.
- **S-5:** Given a Player in a Session, when they disconnect, then the Session behaves as in S-4 and the remaining Participants continue.
- **S-6:** Given a Session that has already ended, when it is ended again, then no error occurs.

### Free Battle spawn and Late Join

- **F-1:** Given a Player in the Lobby, when they step on the Free Battle Entry Platform, then they are admitted and spawn on the current map.
- **F-2:** Given a running Free Battle, when a Player joins mid-cycle, then they spawn on the current map and can play at once.
- **F-4:** Given a Participant with Auto Rejoin off dies, when 1 second passes, then they respawn in the Lobby, are no longer a Participant, and their Points are discarded.
- **F-6:** Given a Participant presses the exit button in Free Battle, then they return to the Lobby and their Points are discarded.
- **F-7:** Given a Participant earns Points and Goals in Free Battle, when they leave, then their Coins, Wins and Stats are unchanged.
- **F-8:** Given a Participant with Auto Rejoin on dies, then after respawning they are moved back to the venue as a Participant with 0 Points.
- **F-9:** Given a Player with Auto Rejoin on dies while Free Battle is full, then they respawn and stay in the Lobby.

### Map Cycle timer, reset and rotation

- **M-1:** Given a running Map Cycle, when clients join at different times, then all show the same remaining time.
- **M-2:** Given a Map Cycle ends, then every Participant is moved to the next map and cycle Points are cleared.
- **M-3:** Given a Player with Auto Rejoin on is waiting to respawn when the cycle ends, then they rejoin on the new map, not the old one.
- **M-4:** Given the last Participant leaves Free Battle, when a Player joins later, then the timer resumes from where it paused.
- **M-5:** Given a game with one map, when a Map Cycle ends, then the same map resets and no rotation happens.
- **M-6:** Given a game with two maps, when a Map Cycle ends, then the next Map Cycle uses the other map.

### Queue, Mode Vote and match start (Phase 3)

- **Q-1:** Given a Player joins the server, then they are queued. Given they switch Auto Queue off, then they are not queued, and switching it back on queues them again.
- **Q-2:** Given a Player in Free Battle switches Auto Queue off, then they leave the Queue and stay in Free Battle.
- **Q-3:** Given two Players are queued and a Venue is free, then a Mode Vote opens for both, and a mode that needs 12 Players is shown locked.
- **Q-4:** Given the vote ends with one mode ahead, then that mode is chosen. Given a tie, then one of the tied modes is chosen.
- **Q-5:** Given the vote has ended, then "Arena starting in 5" counts down, and when it ends every reserved Player, including one in Free Battle and one waiting to respawn, is moved to the Arena Venue.
- **Q-6:** Given two Players are reserved and one switches Auto Queue off during the countdown, then "Game cancelled" shows, the other Player is still queued, and a new vote opens once another Player is queued.
- **Q-7:** Given a Player joins the server during the countdown, when their character has spawned, then they are added to the Match if the mode has room.
- **Q-8:** Given a Match ends, then results show for 10 seconds, and every Participant returns to the Lobby and is queued again unless they opted out.
- **A-1:** Given a Match starts, then "Game starts in 3s" shows for every client, and Participants cannot move until it ends, and then play starts.
- **A-2:** Given a Solo Match reaches its longest length with three Players alive, then "Draw" shows for 10 seconds and everyone returns to the Lobby and is queued.
- **A-3:** Given a Solo Match with two Players, when one dies, then every client sees "Name wins!", including the Player who died, and the winner returns to the Lobby after 10 seconds.
- **A-4:** Given a Duos Match, when every member of one Team has died, then every client sees the surviving Team's member names, such as "Ann & Bo win!".
- **A-5:** Given the last Participant disconnects during any phase, then the Venue frees up and a new vote can open.
- **A-6:** Given a mode with speed-up checkpoints at 20 and 40 seconds, then "Speed up!" shows for every client 20 and 40 seconds into each round (or into the Match without rounds), Participants run faster each time, and walk speed is back to normal in the Lobby.
- **A-7:** Given a Match ends before a checkpoint, then no speed-up fires and the next Match starts at level 0.
- **A-11:** Given a Solo Match with three Players, when one dies, then that Player returns to the Lobby, every client sees "Name is out!" with "Round 2 starts in 5s", and nobody left can move during the intermission.
- **A-12:** Given the intermission ends, then the survivors are on fresh characters at spawns with normal speed and can move, and the strip shows Round 2.
- **A-13:** Given a round is running with two Teams left and one Player disconnects, then it is treated as an elimination and the round resets.
- **A-14:** Given the second-to-last Team is eliminated, then the Match ends at once with the winner announced and Results show for 10 seconds, with no further intermission.
- **A-15:** Given a mode with a round timer, when the timer runs out, then "Round N draw" shows and the survivors reset for the next round.
- **A-16:** Given a Duos Match reaches its longest length with one Team at two living members and another at one, then the larger Team's names show as the winner. Given both Teams have the same number living, then "Draw" shows.
- **A-17:** Given a Solo Match, when ArenaService.eliminate is called on a Participant, then they return to the Lobby and are queued, and the round resets for the others. Given it is called on a Player outside the Match or one already dead, then nothing changes.
- **A-18:** Given an eliminated Participant returns to the Lobby, then they can play Free Battle while the current Match continues, and the next Mode Vote opens only once the Venue is free.
- **K-1:** Given a Solo Match, when a Participant is eliminated with no killer, then every client shows "Name is out" in the top right, and it slides out after 5 seconds.
- **K-2:** Given ArenaService.eliminate is called with a victim and a killer in the Match, then every client shows "Killer Goal Victim", and the killer's own client outlines the row in red.
- **K-3:** Given the same killer eliminates a second Participant in one Match, then the row shows "2x".
- **K-4:** Given the killer is also the victim, or has already left the Match, then no Goal is credited and the row reads "Name is out".
- **K-5:** Given six eliminations in a few seconds, then at most 5 rows show, oldest first to go.
- **Q-9:** Given a client sends duplicate queue requests, a vote for a locked mode, or a vote outside the voting window, then nothing changes.
- **Q-10:** Given a queued Player sends no input for 3 minutes, then they leave the Queue, and their next input queues them again.
- **Q-11:** Given a Player switched Auto Queue off and then goes idle, when they send input again, then they stay out of the Queue until they switch it back on.
- **Q-12:** Given a Match ends with enough Players queued, then no vote opens for 5 seconds, and then a vote opens.
- **Q-13:** Given a Player with Auto Queue off goes idle, then they show "AFK"; given they send input again, then "AFK" clears and they stay out of the Queue.
- **Q-14:** Given a Participant goes idle and then sends input during the Match, then they are not queued until the Match ends for them.
- **T-1:** Given a Duos Match starts with 4 Players, then there are two Teams of 2.
- **T-2:** Given a Duos Match starts with 5 Players, then there are Teams of 2, 2 and 1, and all 5 play.
- **T-3:** Given a Solo Match starts, then every Participant is on their own Team.
- **T-4:** Given a Participant leaves the Match, then their Team is cleared.
- **T-5:** Given a Duos Match, when one member of a Team is eliminated, then the Team stays in and the round resets for everyone left.
- **T-6:** Given a Duos Match, when the last member of the second-to-last Team is eliminated, then the other Team is announced by member names and the Match ends at once.
- **T-7:** Given a Duos Match with a Team of one because of an odd count, then it plays the same rules and counts as one Team for the outcome.

### Lobby progression (Phase 5)

- **L-1:** Given a Player with enough Coins, when they draw from Gacha, then the price is taken and one Cosmetic is granted in the same step.
- **L-2:** Given a Player with too few Coins, when they request a draw, then nothing changes.
- **L-3:** Given a Player draws a Cosmetic they already own, then they receive the Rarity's refund and no second copy.
- **L-4:** Given a Player with no spins, when they request a Free Spin, then nothing changes.
- **L-5:** Given a Player has earned two spins, when they leave and rejoin, then they still have two spins and the next one needs a full interval.
- **L-6:** Given a Player is in a Match for a full interval, then they earn a spin.
- **L-7:** Given a Player wins matches before and after the weekly reset, then the weekly Win Streak starts at zero after it and the ongoing Win Streak is unchanged.
- **L-8:** Given the weekly reset passes, then every weekly Stat is zero and the Players ranked 1 to 100 last week hold the Title for their tier, named for the current Season.
- **L-9:** Given a Player holds the maximum number of spins, when another interval passes, then they still hold the maximum.
- **L-10:** Given two Players tie on a weekly Stat, then the Player who reached the value first ranks higher.
- **L-11:** Given a Player earns the same Title in two weeks of one Season, then they hold it once.
- **L-12:** Given a Player joins twice on the same day, then Login Days increases once.
- **L-13:** Given a Player reaches a Login Days milestone, then they receive its Title once.
- **L-14:** Given a Player ranked in the weekly top is offline at the reset, when they next join, then they receive their Title.
- **L-15:** Given a Player with spins who is away from every Free Spin wheel, when they request a spin, then nothing changes.
- **L-16:** Given two Gacha stations for different Packs, when a Player draws many times from one, then every Cosmetic granted is listed in that Pack.
- **L-17:** Given a Player standing at one Pack's station, when they request a draw from another Pack, then nothing changes.
- **L-18:** Given a Player wins an Arena Match, then within the refresh interval the Solo Wins or Team Wins board shows them with their new value, and the weekly board shows their weekly value.
- **L-19:** Given a Player with a Stat of zero, then they are not on that Stat's board.
- **L-20:** Given two Players tie on a Stat, then the one who reached the value first is listed above the other, on every refresh.
- **L-21:** Given more than 10 ranked Players, then a board shows 10 full rows and half of the 11th, and scrolling by the wheel or a drag reaches the last row and stops there.
- **L-22:** Given a Player clicks the Weekly tab on a board, then only their own view changes; another Player's board still shows All-Time.
- **L-23:** Given a Player is playing Free Battle, then no board changes because of it.
- **L-24:** Given a ranked Player leaves, then they stay on every board they ranked on, with the value last saved.
- **L-25:** Given a Player ranked below the rows in view, then their row is pinned at the bottom of the list; when they scroll to it, the pin goes away; and given they rank above the rows in view, it is pinned at the top.
- **L-26:** Given two servers, when a Player in one server wins, then within about two minutes the other server's boards show them at their rank.
- **L-27:** Given a week has ended for a few minutes, then the weekly ranking of every Stat is recorded once, whichever server notices first, and a second server does not change it.
- **L-28:** Given a Player ranked 1, 2, 3, 4 to 10 and 11 to 100 on a Stat in a finished week, then they hold the Title for that tier, named for that week's Season, and no Title for a lower tier of the same Stat.
- **L-29:** Given a Player misses several weekly resets, when they next join, then they receive the Prizes of each missed week (up to 8 weeks) once, and rejoining grants nothing more.
- **L-30:** Given a Player joins on the day their Login Days reaches a milestone, then they hold its Title; given a milestone is added later, then Players past it receive it when they next join.
