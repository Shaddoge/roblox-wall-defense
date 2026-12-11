# Gameplay Rules

Mechanics for Wall Defense. The ball, strike, dash, input and the client's drawing of the ball and strike range are built for the Solo Practice Court (0.1 steps 1 to 7) but not yet checked in a Studio playtest; Classic Defense Lives and elimination run only in the Studio Test Match (0.2). Every value is a starting point to tune by playtesting, not final balance. The vision, modes and rewards are in [game-design.md](game-design.md), terms in [GLOSSARY.md](../GLOSSARY.md), and ownership and the integration boundary in [architecture.md](architecture.md).

Marks: **Confirmed** is a design decision, **Proposed** is a value or rule to test, **Experimental** needs investigation, **Deferred** is outside the current milestones.

## Authority

The server owns the ball's trajectory, wall damage and elimination. A client only requests actions: strike, dash, reset. The server checks the Participant, Session, phase, range, finite aim input, cooldown and request rate. The bat mesh and any client-reported contact are never authoritative. Each Court owns its own ball; there is no global ball state shared between Courts.

## Characters and controls

- **Confirmed:** third-person R15 with standardized competitive dimensions, and identical gameplay ranges and movement rules for every Player.
- **Confirmed:** mobile-first. PC and touch must both be comfortable to move, aim, strike and dash.
- **Proposed:** Speed-up checkpoints inherited from the template raise WalkSpeed (see [architecture.md](architecture.md)). That conflicts with identical movement rules, so a Wall Defense mode must not use that reaction; ball speed is the candidate.
- **Confirmed:** no jumping in a Court. The server sets the character's JumpHeight and JumpPower to 0 on every spawn (`Court:PrepareCharacter`), which also hides Roblox's touch jump button.
- **Confirmed:** movement and camera use the standard Roblox controls on every device. Strike area and cooldowns are the same on every device and come only from `WallDefenseConfig`.

| Action | PC | Controller | Touch |
| --- | --- | --- | --- |
| Strike | M1 | RT | Tap a world point |
| Dash | E | RB | Dedicated button, bottom right |
| Power Burst (HUD: Power Strike) | Q or Power Strike slot | X or Power Strike slot | Circular Power Strike button above and inward from Dash |
| Parry (**Experimental**, not built) | R | LT | None yet |

- **Proposed:** PC and touch aim the strike with the pointer, but never by raycasting the world, so a part behind the character cannot block the aim. The camera ray is intersected with the horizontal plane through the character, and the strike goes from the character toward that point. A ray that never reaches the plane, such as a cursor above the horizon, uses its own flat direction instead. A controller strikes along the flattened camera direction.
- **Proposed:** a dash goes along the held move input (forward, backward, sideways or diagonal), locked when it starts. With no move input it goes toward the pointer on PC (the E key), or along the flat camera direction on controller and touch. Aiming a strike stays independent of the dash direction.
- **Proposed:** on touch, a tap strikes (a touch that ends within 0.3 seconds and 10 pixels of where it began); a longer or moving touch is camera or thumbstick input and never strikes.

## Ball

- **Confirmed:** one simple, non-homing ball per Court.
- **Confirmed:** constant Y-height, movement in X and Z only, ricochets off walls, no vertical bounce.
- **Confirmed (changed 2026-12-05 by the developer, again for pacing):** the base speed is constant (40) and a launch is always at it. A strike sends the ball at `Ball.StrikeSpeedMultiplier` times the base speed (1.5, so 60), computed from the base speed and never from the speed the ball came in at, so strikes in a row do not compound. `Ball.MaxSpeed` (90) is a hard limit on every strike, in `BallSimulation.redirect`, so any future mechanic that redirects the ball is capped on the client and server alike. `Ball.BounceSpeedLoss` is now 0: a neutral wall or corner bounce keeps the speed, so a struck ball stays at 60 for the whole rally. The loss stays configurable (5 was the previous value: 60, 55, 50, ..., down to 40), so playtests can compare the two. Between bounces the speed is constant, so the ball still moves in straight lines and client and server stay in step.
- **Proposed:** waist height as the Y-height.
- A Court that has no ball in play resets or relaunches it promptly after a missed or stalled return.
- **Experimental:** acceleration, speed caps, aim assistance.
- **Deferred:** multiple balls, ball types.

## Strike

- **Confirmed:** a forgiving, player-centered area strike. The outgoing direction is the aimed direction, independent of physical paddle contact.
- **Confirmed:** the default Power Paddle (replacing the baseball bat) is the visual and marketing identity, with a placeholder tool and a readable swing effect first. Equipment is cosmetic-only and never changes strike geometry or any tunable here. Internal names (`Bat`, `Strike`) stay.
- **Proposed:** omnidirectional detection as the testable baseline, so a ball beside or behind the Player can be struck. Aim input, radius, strike window and cooldown stay tunable.
- A strike that is out of range, on cooldown, from a non-Participant or in the wrong phase changes nothing.
- **Proposed, strike timing:** a strike is judged as of the moment the Player pressed the button, within a limit (`Strike.MaxRewindSeconds`), so a Player's latency does not make the ball turn late or jump. The range is checked against where the ball was at that moment. The cost is that reach can grow by up to `MaxRewindSeconds x ball speed` on an approaching ball (8 studs at 0.2 s and 40 studs/s). A strike older than the limit is judged as of the limit, so a Player past it (about 0.2 s one way) finds the server refusing strikes the client showed as hits; the ball then slides back to where it really is.
- **Proposed, strike position (0.2 step 9):** the server's copy of the Player trails the client's (it reaches a position 0.17 to 0.23 s after the strike request arrives), so the request carries the position the Player was at. The server uses it only if it is reachable from its own copy: `Strike.ClaimWalkSeconds` (0.25) of walking, about 4.4 studs, plus the distance of any accepted dash it has not seen yet. A position farther away is refused (`Unreachable`), not moved closer. The server's copy must then pass within `Strike.ClaimMatchStuds` (2) of the position within `Strike.ClaimCheckSeconds` (0.5); if it does not, that Player's strikes are judged from the server's copy for the rest of the Session (the whole Test Match). The server also allows `Strike.ServerToleranceStuds` over the radius and a cooldown shorter by `Strike.ServerCooldownSlackSeconds`. **Cost:** one false position can still gain up to about 4.4 studs, or more along an accepted dash in progress, and that strike stands; a false position is only caught afterwards.
- **Decided (developer, 2026-12-12, not yet built), whiff: no late Normal Strikes.** From the responsiveness map, ticket 6 ([issue](https://github.com/Shaddoge/roblox-wall-defense/issues/6)). Under the guiding rule "what you see is what you get for your own hits", a press the client shows as a miss never becomes a late hit. Today the client sends every Normal Strike press and the server accepts it within 10 studs (`Strike.Radius` plus `ServerToleranceStuds`), so a press the client did not predict (the drawn Ball 8 to 10 studs away) turns the Ball a round trip later: 57 of 57 such presses in the ticket 5 measurement were Ball snaps of 8 to 44 studs ([log](playtest-log.md#2026-12-12-predicted-hit-refusals-and-ball-snaps-for-a-walking-owner-scripted-ticket-5-of-the-responsiveness-map)).
  - **Rule.** The client decides whether it predicts the hit before sending. A press it does not predict is a **whiff** (an unpredicted press): it stays on the client and is never sent. The server and its limit of 10 studs are unchanged; the limit stays the anti-exploit bound, since a modified client can still send a press it did not predict. The rule is a feel rule for honest clients, not a security measure.
  - **Which presses.** Every reason the client does not predict a Normal Strike counts, with no carve-outs: `OutOfRange`, `CourseOutOfRange`, `Stopped`, `NoRoot`, `InvalidAim`, `BallHeld`, `OutsideCursorTime`. The capture and release paths (`ReleasePending`, a Strike pressed while a capture is pending) are not covered here; they wait for the map's "Fitting the Power Burst decisions", which must still obey the same principle.
  - **What the Player sees.** The normal swing and the existing next-frame feedback only: no hit effect, no text, no reach cue. A reach cue is deferred polish.
  - **Cooldown.** A whiff costs no Strike cooldown, as the client already uses the cooldown last so a request that cannot be sent costs nothing. A hit still starts the 0.4 s cooldown. The cost is that a Player can mash and hit on the first frame the Ball is in reach; a short whiff recovery (about 0.1 s) is the answer if playtests show it, and does not change the rule.
  - **Numbers.** The client's reach stays 8 (radius 6 plus `ClientToleranceStuds` 2) and the server's limit stays 10 (plus `ServerToleranceStuds` 4). Invariant: the margin between them must exceed the client and server's disagreement about where the Ball is (about 1 stud at strike speed), so a predicted hit is never refused. Shrinking the server tolerance is left to ticket 7 (the refusal allowance), because it raises the risk of refusing a predicted hit.
  - **Acceptance checks handed to ticket 2.** In a scripted walking run at the 0, 60 and 100 ms labels and the inherited profile, no Normal Strike request reaches the server unless the client predicted it (0 in the trace). A predicted hit never snaps beyond a bound ticket 2 sets: ticket 5 measured predicted hits at p50 about 1.7 studs and a maximum of 3.4, so ticket 2's candidate of 2 studs would have failed on some.
  - **Supersedes.** The `ClientToleranceStuds` comment in `WallDefenseConfig.luau` describing the 8 to 10 band as a deliberate trade, and the "a Player past it finds the server refusing strikes the client showed as hits" reading of strike timing above, for presses the client did not predict.
- **Decided (developer, 2026-12-12, not yet built), refused predicted hits.** From the responsiveness map, ticket 7 ([issue](https://github.com/Shaddoge/roblox-wall-defense/issues/7)). The other half of the guiding rule: a hit the client shows is never taken away, except for the reasons below.
  - **Legitimate reasons to refuse a predicted hit, and the only ones:** the claimed position is unreachable; a **Ball reset** (a Miss or goal past the save window, a launch or relaunch, a round or Match start, a Court or character change); the Player is eliminated or dead; the request is malformed or breaks the server's cooldown. Ordinary latency up to 100 ms each way is never a reason: a refusal caused by it is a defect, as request 105 of the slice 7 playtest is.
  - **Server clock reset.** A catch-up after a server hitch (the Court skipping ahead past `Simulation.MaxCatchUpSeconds`) replaces no Ball. A request clicked before it is not refused as `StaleContext` for that reason; it is judged no earlier than the reset, as an over-age request is judged at the rewind limit.
  - **Goal save window on the client.** A press later than `Strike.GoalSaveSeconds` after the client's own course reached an open Wall or Goal Area is a whiff (not predicted, not sent; see the whiff rule above), so it never becomes a refused predicted hit. A press inside the window is predicted and sent as before, and the server decides.
  - **Drawing a refused predicted hit.** Never a one-frame jump: the drawn Ball glides back onto the server's course with the blended Redirect the refused capture already uses, with no text or cue. A Ball reset is drawn as the reset it is, since the old Ball no longer exists.
  - **Deferred: the claim allowance.** `Strike.ClaimWalkSeconds` (0.25 s, about 4.4 studs) and the Dash term stay unchanged until the walking `Unreachable` is diagnosed ([issue #9](https://github.com/Shaddoge/roblox-wall-defense/issues/9)); 252 scripted steady-walk Strikes kept the claim gap near 2.7 studs, and widening a tolerance without a cause is ruled out.
  - **Handed to ticket 2.** Its refusal-rate target counts every refused predicted hit except a Ball reset.
- **Proposed, feedback (placeholder visuals, display only):**
  - A ring on the floor under the Player shows the strike range. It is faint, turns yellow while the ball is inside it, and is hidden while the ball waits to relaunch or the Player is dead.
  - An arrow just inside the ring's edge points at the ball. It is white while the ball is outside the range and orange while it is inside, and is hidden while the ball waits to relaunch.
  - The ring flashes white the moment a strike request is sent, whether or not the server accepts it, so the Player sees their swing at once.
  - With the ball in range, a strike turns the ball at once on the Player's screen and the ball pulses larger; the server's answer confirms it, or sends the ball back if the strike was refused. The ball turns faded red while it waits to relaunch after a miss. The ring and arrow colors come from the client's copy of the ball, so at the range edge they can disagree with the server by the distance the ball moves in the time a message takes.
  - Swing animation, the Power Paddle, sounds and hit effects are deferred to 0.8.

- **Experimental (2026-12-05), 1v1 aim cone:** in a Court with exactly two Territories, a strike must keep part of its speed toward the opposing Territory, so a sideways strike cannot bounce between the parallel side walls for ever and a nearly sideways one does not take too long to arrive. The limit is `Strike.DuelAimHalfAngleDegrees` either side of the direction of the opposing Territory (60 gives a 120 degree cone and half the speed, 30 studs per second at 60, toward the opponent; 75 gives about a quarter). Forward comes from the striker's Territory, never from character facing or the camera. A requested direction inside the cone is kept; any other is clamped to the nearest cone edge on its own side; exactly backward goes to the striker's right-hand edge. The speed is unchanged and the walls reflect the ball as usual afterwards, so bank shots stay possible. It is applied once, when a strike is resolved, by the shared `StrikeAim.resolve` on both client (prediction) and server. It is not homing, steering or random, and does not touch movement, the camera, dash direction, the strike radius or the active window. A Court with more than two Territories, and Solo Practice, have no limit; a Match that contracts to two Players gets a new two-Territory Court and so the limit.

## Dash

- **Confirmed:** a cooldown-based directional dash for interception and emergency saves.
- **Proposed:** movement only, with no passive strike.
- **Experimental (directional dash, 0.1 dash experiment, steps 1 and 2 of 5):** the client starts the dash the moment the Player asks; the server checks the request, keeps the cooldown and judges the movement afterwards. The speed starts at `PeakSpeed` and falls to zero over `DurationSeconds` as `(1 - progress) ^ CurveExponent`, so the ideal distance is `PeakSpeed x DurationSeconds / (CurveExponent + 1)` (12 studs with the starting values). The speed follows the elapsed time and the distance actually covered, so the distance does not depend on frame rate.
- **Experimental, handing back to walking:** from `WalkHandoffStart` of the way through, the held move input is blended in, so a Player who keeps holding a direction ends the dash at walking speed instead of stopping first. With no input held the dash eases to a stop. Walls and the Court floor still apply; the character cannot be knocked down in a Court.
- A dash on cooldown, from a non-Participant or while dead is not sent. It is canceled by death, a new character and leaving the Court.
- **Experimental, server checks (step 2):** a dash the server refuses (on cooldown, from a non-Participant, while dead, or with a malformed direction) is stopped on the Player's screen. The server allows a dash once per `CooldownSeconds` on average, forgiving one early arrival by up to `ServerCooldownSlackSeconds`. In a Court, a character that moves further than walking (with `SpeedTolerance`) plus its accepted dashes allow, or leaves the walls by more than `BoundsMarginStuds`, is put back where it last moved legally. Ordinary network delay must not cause this; the limits and what they cannot catch are in [architecture.md](architecture.md#step-2-as-built).
- **Experimental:** automatic interception.

## Walls and elimination

- **Confirmed:** each Player has a defensive territory and spawns inside it facing inward. Own-wall damage is allowed.
- **Confirmed:** ball contact alone never eliminates an avatar. A wall failure eliminates its owner through `ArenaService.eliminate(player, killer, assists)` once integrated (0.7).
- **Confirmed:** an eliminated Player's territory is closed with neutral reflecting walls, and survivors keep their state. There is no global reset.
- **Confirmed (2026-12-05, 0.2, replaces the next line), Goal Area:** each distinct ball hit removes one life, and a hit that takes the last life still reflects. At zero Lives the Wall disappears and the Goal Area behind it is open: the ball reaching it eliminates the owner, so a Player is never eliminated by a bounce they can still see. Classic Defense has one Wall, Breakthrough has three Panels, and in both the ball must reach the Goal Area. Lives and Panels persist for the whole Match. Entry into a Goal Area is held 0.1 s (a save clicked just before it cancels it); a Wall hit stays held 0.2 s. Every mode is last Participant or team standing, and the Arena changes with the remaining count, so 3 or more Players end up as a 1v1.
~~- **Confirmed, Classic Defense:** each distinct ball hit removes one life; zero lives eliminates the owner.~~
- **Confirmed, Breakthrough:** exactly three destructible panels per Player and a Danger Zone behind them.
- **Confirmed (2026-12-05, 0.3), Breakthrough layout:** the three Panels stand side by side across the end wall, each a third of its width. A broken Panel opens a gap at that place; the Panels left standing still reflect. The ball entering the Danger Zone through any gap eliminates the owner, so a Match can end after one broken Panel if the attacker then hits the gap.
- **Proposed:** two lives for Classic Defense. One hit destroys a panel, the breaking hit still reflects, and the ball entering an exposed Danger Zone eliminates the owner. No repair mechanic.
- **Confirmed (2026-12-05, developer), a goal needs the ball behind the wall:** touching the line at a broken Panel, or being inside the wall's thickness, is not a goal. The ball keeps going through the gap in a straight line, and the goal is scored once the whole ball is behind the wall: its center one ball radius past the wall's back face (the end wall part's outer side, 2 studs behind the line in the placeholders, so 3.5 studs past it). That moment starts the 0.1 s save hold. The Danger Zone strip starts at that back face. It applies to Classic Defense's Goal Area and to Breakthrough's Danger Zone, since both are a Miss line. Inside the gap the ball ignores the side walls and stays over the Panel it entered by; a strike that sends it back before the whole ball is through returns it to the Court. A Solo Court's near line is a Miss too, so a Solo ball now also runs behind the near wall before the reset.
- **Proposed (0.3), Breakthrough details:** a Panel hit is held 0.2 s like a Wall hit (a save clicked before it cancels it), and a Danger Zone entry 0.1 s like a Goal Area entry. Which Panel the ball touches is decided by the ball's center X, so a ball whose center is over a standing Panel reflects even if its edge overlaps a gap. A corner hit counts once, on the outer Panel. Credit, self-damage and the Result are as in Classic Defense. The 1v1 aim cone applies.
- **Proposed:** Goal credit goes to the last eligible opposing striker still in the Match; none for a self-hit or an unowned ball. Edge cases and assists are settled at integration.
- **Experimental:** panel durability. From 0.3 it is a config value (hits per Panel), so it can be tried without code changes.
- **Confirmed (2026-12-05, 0.2), damage timing:** a Wall hit is pending for `Strike.MaxRewindSeconds` before it costs a life. A strike clicked before the hit that arrives within that time saves the ball and cancels the hit, as a saved Miss does at 0.1. Lives therefore update about 0.2 s after the ball visibly bounces.
- **Proposed (0.2), Classic Defense details:** the ball reflects off a Wall and play continues; there is no relaunch after a lost life. A hit counts whoever struck last, including the owner (self-damage); a corner touching a Wall counts once. Zero Lives eliminates the owner and stops the ball; in a duel the other Player wins. The character never dies from it.
- **Proposed (0.4), corner of two sides:** a ball that reaches two sides in the same instant (within a microsecond) gives at most one scoring event. If either side is open (a Miss), the ball enters that gap, after bouncing off the other side if that one is solid. If both are Walls, the side the ball struck harder (the larger speed across it; Far or Near on a tie) takes the hit and the other only reflects it.
- **Built (0.2, step 4), strike order:** a strike may not be judged earlier than another accepted strike on the same ball. The later request is refused and its client corrected, so a lagging Player can never erase an opponent's strike. This favors the lower-latency Player in a near tie.
- **Proposed (0.2), Territories:** each Player stays in their own half. A midline blocks characters but not the ball, and the movement check uses the Territory's bounds.
- **Proposed (0.2):** the first launch of each Match goes from the center toward one Territory, alternating between rematches.

## Courts

One shared ball per Court, reflecting off neutral walls. Placeholder Parts only until the presentation milestone. The tags, child names and spawn contract are not yet defined; they follow the inherited Venue contract in [world-models.md](world-models.md) and are recorded there once verified at 0.1.

| Court | Milestone | State |
| --- | --- | --- |
| Rectangular solo court: side walls, far return wall, near defensive wall, player spawn, ball spawn, reset boundary | 0.1 | Proposed |
| Symmetric two-player court, opposite territories | 0.2 | Replaced in 0.4 by the generated 2-Player Layout |
| Breakthrough two-player court: the duel court with three Panels per end wall and a Danger Zone behind each | 0.3 | Replaced in 0.4: any Layout, three Panels per Wall |
| Square four-player arena | 0.4 | Replaced by the generated Layouts (2 to 8 Participants), built since 0.4 step 4 |
| Three-player layout | 0.4 | Experimental |
| Six and eight players, separated goal zones, adjacent-shot fairness, five and seven players | 0.6 | Experimental |

## Tunable values

All are starting guesses. They live in `src/shared/WallDefenseConfig.luau`, never inside services. Lengths are studs and times seconds.

| Value | Starting point | Notes |
| --- | --- | --- |
| Ball radius | 1.5 | Proposed |
| Ball Y-height | 2.5 above the Court floor | Proposed; about waist height |
| Ball speed | 40, base | Proposed; pick during 0.1 playtests. Launch speed and the lowest a bounce slows the ball to |
| Strike speed multiplier | 1.5 (60) | Proposed. Speed of a struck ball, as a multiple of the base speed (was 1.25 in this table, which the code had already left behind) |
| Maximum ball speed | 90 | **Experimental.** Hard limit on any strike |
| Bounce speed loss | 0 | **Experimental.** Speed lost at each bounce while above the base speed; 0 keeps the speed through bounces and corners (the previous value was 5) |
| 1v1 aim cone half angle | 60 degrees | **Experimental.** `Strike.DuelAimHalfAngleDegrees`; 75 is also acceptable; 180 turns the limit off |
| Relaunch delay after a miss | 1 | Proposed |
| Strike radius | 8, horizontal, from the Player to the ball's center | Proposed; omnidirectional baseline |
| Strike cooldown | 0.4 | Proposed. No strike window yet: the server decides the strike when the request arrives |
| Strike rewind limit | 0.2 | Proposed. Longest the server looks back to judge a strike, in seconds; trades fairness against Players with more latency |
| Strike position error limit | 16 | Proposed placeholder. Furthest the reported position may be from the server's copy of the Player, in studs; also the size of the cheating loophole |
| Strike server tolerance | 2 | Proposed. Studs the server allows over the strike radius |
| Strike client tolerance | 1 | Proposed. Studs over the strike radius within which the client predicts a hit; kept a stud below the server's so a predicted hit is never refused |
| Strike server cooldown slack | 0.1 | Proposed. Seconds taken off the cooldown the server enforces, so network jitter cannot refuse a legal swing |
| Dash duration, peak speed, curve exponent | 0.3, 100, 1.5 | **Experimental.** Ideal distance 12 (was 16 at a constant 80) |
| Dash walk handoff start | 0.5 | **Experimental.** Share of the duration at which held move input starts blending in |
| Dash max acceleration | 4000 | **Experimental.** Studs per second squared; the force limit is this times the character's mass. Unlimited force threw the character into the air at walls |
| Dash cooldown | 1.5 | **Experimental** |
| Dash server cooldown slack | 0.1 | **Experimental.** Seconds one dash may arrive early; never adds up over several dashes |
| Movement speed tolerance | 0.1 | **Experimental.** Share over WalkSpeed and over a dash's distance the server allows |
| Movement burst | 0.25 | **Experimental.** Seconds of walking kept in reserve for replication bursts; also the most a client can jump at once. Must keep `WalkSpeed x (1 + tolerance) x (burst + dash duration)` below the dash distance (9.7 < 12) |
| Movement replication grace | 0.5 | **Experimental.** Seconds the server waits for a dash request whose movement arrived first, and that a dash's distance outlives the dash |
| Movement settle | 1 | **Experimental.** Seconds the server ignores positions after moving a character |
| Movement bounds margin | 2 | **Experimental.** Studs past the walls' inner faces the root may be |
| Simulation step | 1/60 | Fixed step of the server's ball simulation |
| Strike trace (`Diagnostics.StrikeTrace`) | false | Studio-only diagnostics, not a gameplay value; see [architecture.md](architecture.md#studio-only-diagnostics-to-add-first) |
| Classic Defense lives | 2 | Proposed. Set by the developer 2026-12-05 (was 3); the pacing notes below still list 3 as the evaluation start |
| Wall damage commit delay | `Strike.MaxRewindSeconds` (0.2) | Confirmed. Not a separate value, so a save can never outlast it |
| Test Match countdown | 3 | Proposed. Studio harness only |
| Test Match result display | 4 | Proposed. Seconds before the rematch |
| Breakthrough panels | 3 | Confirmed. Side by side, from the Court model, not config |
| Breakthrough hits per panel | 1 | Proposed; panel durability is **Experimental** |
| Test Match mode | Classic Defense or Breakthrough | Studio harness only; picks the Court model and the rules (0.3) |
| Test Match Players | 2 (2 to 4) | Studio harness only; 2 plays the mode's own Court, 3 and 4 the FFA Court (0.4) |
| Match length | unset | Must be tuned short; the longest length stays as a safety net |
| Arena size per mode | 2 to 4 Players | Proposed |

## Acceptance tests for 0.1, Solo Rally

Each is run in a single Studio playtest unless it says otherwise. Fun is a human playtest gate, not an automated claim.

- **R-1:** Studio Play offers Solo Practice with no other Player, queue or bot.
- **R-2:** The ball stays at its configured Y-height, reflects predictably from walls, and does not tunnel out or stick at the tested speeds.
- **R-3:** A missed return resets or relaunches the ball promptly.
- **R-4:** A valid nearby strike redirects the ball toward the aim. Test strikes beside and behind the Player.
- **R-5:** An out-of-range strike, a repeat during the cooldown and an invalid or non-finite request leave the ball unchanged.
- **R-6:** The dash is directional, obeys its cooldown and allows an emergency interception without striking.
- **R-7:** On PC and touch, a Player can move, aim, strike and dash comfortably, and the swing and range feedback is readable and consistent.
- **R-8:** After many resets there is no duplicate ball, timer, input or connection.
- **R-9:** Outside the development harness, the inherited Lobby, Free Battle and Arena behave as before.
- **R-10:** The developer can sustain a rally and intentionally bank a shot, with no Rewards and no elaborate assets.

## Acceptance tests for 0.2, Classic Defense 1v1

Run in a two-client Studio playtest unless it says otherwise; C-5 and C-6 also use Studio's network simulation or the repro harness.

- **C-1:** One Player alone gets Solo Practice as before. When a second joins, both are placed in their own Territory on a Duel Court, facing inward.
- **C-2:** After the Countdown the ball launches from the center, and both clients see the same ball and bounces.
- **C-3:** The ball reflects off a Wall and the owner loses exactly one life, shown on that Wall about 0.2 s later. A corner hit counts once.
- **C-4:** Any ball hit on a Wall costs its owner a life, whoever struck last. With the 1v1 aim cone a Player can no longer strike the ball into their own Wall, so self-damage there comes from failing to return the ball. The goal that follows is credited to the opponent in a 1v1 (a "self goal" with no credit only arises with several opponents).
- **C-5:** A save clicked before a Wall hit that reaches the server within 0.2 s of it cancels the hit. A save clicked after the hit cannot cancel it: that strike is an ordinary strike on the rebounding ball, and the hit still costs a life.
- **C-6:** Of two strikes on the same ball, one that would be judged before the other's accepted strike is refused and corrected; the accepted one stands on both clients.
- **C-7:** The hit that takes the last Life still reflects, then the Wall disappears. The ball reaching that Goal Area (held 0.1 s, so a save clicked just before it cancels it) eliminates the owner: the ball stops, the Result names the winner, nobody's character dies, and no Rewards, Stats or Points are granted.
- **C-8:** A rematch starts after the Result with full Lives. After three rematches there is no duplicate ball, Court, timer or connection.
- **C-9:** A Player leaving mid-Match ends it; the remaining Player returns to Solo Practice and the Duel Court and Session are cleaned up.
- **C-10:** Solo Practice still passes R-1 to R-10, and outside Studio the inherited Lobby, Free Battle and Arena are unchanged.
- **C-11 (step 9):** A client reporting a false position cannot strike beyond the radius plus the agreed tolerance, and ordinary dash-and-strike saves at the tested latencies are not refused. Agreed tolerance (2026-12-05): the reach check above, so one false position gains at most the walking allowance (plus an accepted dash in progress), and later false positions gain nothing in that Session.

## Acceptance tests for 0.3, Breakthrough 1v1

Run in a two-client Studio playtest with the Test Match set to Breakthrough unless it says otherwise. The pure ball rule is also checked with a throwaway Lune script.

- **B-1:** Two Players are placed in their own Territory on a Breakthrough Court, facing inward. Each end shows three Panels side by side with a visible Danger Zone behind them.
- **B-2:** A ball hitting a standing Panel reflects, and about 0.2 s later that Panel, and only that one, breaks (with one hit per Panel). The breaking hit still reflects. Both clients show the same Panels broken.
- **B-3:** A save clicked before a Panel hit that reaches the server within 0.2 s of it cancels the hit, and the Panel stays. A corner hit breaks only the outer Panel, once.
- **B-4:** With one Panel broken, a ball whose center reaches the end line over a standing Panel reflects; over the broken Panel it enters the Danger Zone. The client draws the same outcome as the server, including after its own predicted strike.
- **B-5:** A ball that only touches the Danger Zone line is not a goal; once the whole ball is behind the wall, the entry is held 0.1 s and a save clicked just before it (including while the ball is partly in the gap) cancels it. Otherwise it eliminates the owner: the ball stops, the Goal feed and the victim's banner read as in Classic Defense, nobody's character dies, and no Rewards, Stats or Points are granted.
- **B-6:** A Panel breaks whoever struck last, and the goal credit follows C-4.
- **B-7:** A client that syncs after Panels broke (a new Court view, or a Sync retried late) draws them broken and runs the same ball rule.
- **B-8:** A rematch restores all six Panels. After three rematches there is no duplicate ball, Court, timer or connection.
- **B-9:** A Player leaving mid-Match ends it, as C-9.
- **B-10:** With hits per Panel set to 2, a Panel needs two hits and looks damaged after the first. *Experimental durability check.*
- **B-11:** With the Test Match set to Classic Defense, C-1 to C-10 still pass on the generalized rules (one Panel per Wall), and Solo Practice still passes R-1 to R-10.

## Rules and acceptance tests for 0.4, Arenas and Match progression

**Confirmed (developer, 2026-12-06):** the square FFA design below is replaced. Everything numeric here is **Experimental**. Commercial reference: fast, accessible elimination matches with persistent defensive resources and minimal downtime.

**Layouts (Confirmed shape, Experimental dimensions, studs; all configurable per Layout).**

| Participants | Layout | Wall width | Neutral wall width | Territory depth |
| --- | --- | --- | --- | --- |
| 8 | 16-sided polygon | 24 | 24 | 16 |
| 7 | 14-sided polygon | 24 | 24 | 16 |
| 6 | 12-sided polygon | 24 | 24 | 16 |
| 5 | Decagon | 24 | 24 | 16 |
| 4 | Octagon | 24 | 24 | 16 |
| 3 | Hexagon | 24 | 24 | 12 |
| 2 | Rectangle (24 by 48) | 24 | 48 | 16 |

- For 3 to 8 Participants the Layout is a regular polygon of 2N sides alternating N Walls and N neutral walls, rotationally symmetric. Circumradius = SideLength / (2 sin(pi / SideCount)); apothem = circumradius * cos(pi / SideCount). Each Territory is a trapezoid, rear width 24 along its Wall, front width 18, with the Participant's spawn at its center. The 2-Player Layout is a rectangle with opposite Walls, rectangular Territories 16 deep each and a shared middle 16 long.
- The generator builds all seven, **including the 2-Player rectangle** (developer, 2026-12-06), so the authored Duel and Breakthrough Courts are retired when it plays. Ball height is the existing one. **Walls are 6 studs tall and never block the camera** (developer request, 2026-12-06, Experimental): the 12 stud walls hid the Player and made the camera zoom in. Walls are display only, and invisible barriers hold each Player in their Territory.
- The Ball passes through Territory boundaries and the shared middle; a Territory boundary never reflects. Players stay inside their own Territory, a Dash included. There are no gaps in the perimeter, corners included.
- **Dimension notes (computed).** Apothem and distance from a Territory's front edge to the center: 3 Participants 20.8 and 8.8; 4: 29.0 and 13.0; 5: 36.9 and 20.9; 6: 44.8 and 28.8; 7: 52.6 and 36.6; 8: 60.3 and 44.3. Arena width across: 41.6, 57.9, 73.9, 89.6, 105.2, 120.7. The current 1v1 Court is 40 by 80 with 60 stud Walls; the new one is 24 by 48 with 24 stud Walls. The strike radius is 6 and the Dash covers about 12, so one Player can cover most of a 24 stud Wall, and at 120 studs/s the Ball crosses the 2-Player Court in 0.4 s. Whether that is playable is a playtest question, not assumed.

**Progression (Confirmed).** A Match starts at the Layout for its Participant count and goes 8, 7, 6, 5, 4, 3, 2, then a winner. A **Round** (an elimination round) starts with the Ball launched from the middle. After an elimination: the Round ends; the eliminated Participant leaves the Match; the Layout for the actual survivor count is chosen (several eliminations before the transition complete resolve to the real count); survivors get Territories in the new Layout with their relative clockwise order kept where practical and are repositioned; the Speed Tier resets; the Ball relaunches from the middle after a transition of 1 to 2 seconds, with no long Countdown. One Participant left finishes the Match. **Proposed:** the relaunch goes toward the Player credited with the elimination (random survivor if nobody is). **Open:** the arrow and slow first launch of F-11 are not in the new brief; they are kept as proposed until the developer says otherwise.

**Persistent Wall HP (Confirmed).** HP belongs to the Participant's Match state, never to a wall instance or Territory index, and is never restored or recalculated by a Layout change. Breakthrough Panel state follows the same rule later; no new Breakthrough mechanics in this milestone.

**Match limits (Confirmed).** The Match runs through `ArenaService`. There is no Round timer and no timer display during play; only a hard Match time limit (`MatchSeconds`) that ends a too-long Match as a draw.

**Ball speed (Confirmed values, Experimental tuning).** Initial base 40 studs/s, Strike multiplier 1.5 (initial Strike 60), neutral wall bounce decay 0, initial maximum 90, absolute ceiling 120. A Strike's speed comes from the effective base speed, never from the incoming speed. Neutral wall and corner reflections keep the current speed. A future Power Strike (2.25 times the base, milestone 0.5) is specified in [Future: Power Strike and Power Burst](#future-power-strike-and-power-burst-2026-12-06-for-05-the-parry-milestone); it is not built.

| Seconds into the Round | Multiplier | Base | Strike | Maximum |
| --- | --- | --- | --- | --- |
| 0 | 1.0 | 40 | 60 | 90 |
| 10 | 1.1 | 44 | 66 | 99 |
| 20 | 1.2 | 48 | 72 | 108 |
| 30 | 1.3 | 52 | 78 | 117 |
| 40 | 1.4 | 56 | 84 | 120 |

Tiers are additive steps of the multiplier, not compounding. EffectiveMaxSpeed = min(InitialMax * multiplier, 120); EffectiveBaseSpeed = min(InitialBase * multiplier, EffectiveMax); StrikeSpeed = min(EffectiveBase * 1.5, EffectiveMax). **A Tier takes effect at the next launch or Strike (developer decision, 2026-12-06); a Ball in flight keeps its speed and direction until then.** It stops after the last Tier. Damage, Strikes and neutral bounces never reset it; only a new Round does. Tiers are server-authoritative and the client reads the same value. No speed increase depends on the survivor count. The 1v1 aim rule (minimum forward component 0.5, about 60 degrees, relative to the opposing Territory) follows the current Layout, so it applies whenever the Match is down to the 2-Player Layout; FFA aims freely.

**Pacing targets (not enforced).** Eight-Player Match 90 to 150 seconds; first elimination 15 to 30 seconds; transition 1 to 2 seconds; final duel about 10 to 30 seconds. Record in [playtest-log.md](playtest-log.md): Match and Round durations, time between damaging hits, successful Strikes per Player, Speed Tiers reached, and time spent in transitions. If large arenas feel slow, try shorter neutral walls before narrower Walls; if small ones are too hard, try per-Layout speed ceilings. Neither is built yet.

- **L-1:** All seven Layouts generate from config and can be previewed in Studio without the matching number of clients, showing Walls, neutral walls, Territory boundaries, spawns, normals, ids and the center.
- **L-2:** In each polygon Layout Walls and neutral walls alternate, every Participant has an equivalent Territory, and the starts are rotationally symmetric.
- **L-3:** No perimeter gaps (corners included) and no overlapping Territories; spawns clear the walls; the strike radius reaches the whole Wall from the spawn and the Dash stays inside the Territory.
- **L-4:** The Ball reflects correctly off angled walls and polygon corners; the 2-Player rectangle matches the previous simulation; a Territory boundary never changes the Ball's course.
- **L-5:** A Player cannot leave their Territory by walking or Dashing.
- **L-6:** A Match of N starts on the N-Participant Layout, with the Ball launched from the middle.
- **L-7:** An elimination ends the Round; within 1 to 2 seconds the survivors stand in the Layout for their count, in the same clockwise order, and the Ball relaunches.
- **L-8:** Survivors' Wall HP is the same after the Layout change.
- **L-9:** Two eliminations close together resolve to the real survivor count.
- **L-10:** Down to two, the Match is on the rectangle and the 1v1 aim rule applies; in FFA there is none.
- **L-11:** The last Participant wins; a Match past `MatchSeconds` is a draw; no timer shows during play.
- **L-12:** Each Tier arrives once, at 10, 20, 30 and 40 seconds into a Round, and changes only the speed of later launches and Strikes; speeds follow the table; nothing exceeds 120.
- **L-13:** Strikes never compound, neutral bounces keep speed, and damage, Strikes and bounces never reset the Tier; the next Round starts at Tier 0.
- **L-14:** Strike and dash requests, Ball messages and predictions of a previous Round are ignored after a transition; clients hold the new geometry and Tier before the launch.
- **L-15:** After many transitions there are no leftover walls, boundaries, connections or timers, and no stale-prediction errors under simulated latency.
- **L-16:** The Match runs through `ArenaService`: Countdown, Rounds with intermissions, Results and return to the Lobby; eliminated Participants leave to the Lobby; Practice and the other Arena modes still work.

## Rules and acceptance tests for 0.4, FFA (superseded 2026-12-06 by the section above; kept for the history of the square design)

**Confirmed (2026-12-05, 0.4), neutral walls, not contraction:** in a Match of 3 or 4 Players, an eliminated Player's side becomes a neutral reflecting wall in the same Court. Survivors stay where they are and keep their Panels and hits; nothing is restored. This replaces, for 0.4, the Goal Area line's "the Arena changes with the remaining count"; contraction stays an experiment (see pacing above). **Confirmed (developer, 2026-12-05):** one Court for both modes in 0.4; Classic Defense is one Wall with 2 HP per side (the existing `ClassicDefense.Lives`), Breakthrough is three Panels with 1 HP each. **Proposed:** a direction arrow shows the ball's launch direction before each launch and relaunch, and the first launch is slow; the Court is a square of about 60 studs a side; after an elimination with two or more left the ball relaunches from the center after the usual delay; an eliminated Player stays as a spectator who cannot strike; there is no aim cone with more than two Territories. **Experimental:** the three-player layout (first candidate: the square with one neutral side from the start). Credit is as above: the last eligible opposing striker still in the Match.

Run in a Studio playtest with the Test Match Player count set to 4 (F-1 to F-9) and 3 (F-10); the pure ball rule is also checked with a throwaway Lune script.

- **F-1:** Four Players are placed one per side of a square Court, facing inward, each in their own Territory.
- **F-2:** After the Countdown the ball launches from the center and every client sees the same ball and bounces off all four sides.
- **F-3:** A hit on any Player's Wall costs that Player one life, whoever struck last; a corner between two Player sides counts one hit on one side.
- **F-4:** A Player at zero Lives has the Goal Area behind their side open; the ball behind the wall eliminates only that Player. Nobody's character dies, and the Match continues with three.
- **F-5:** The eliminated side becomes a neutral reflecting wall on server and clients; the ball no longer enters it.
- **F-6:** Survivors keep their Lives; nothing is restored between eliminations.
- **F-7:** After an elimination the ball relaunches from the center after the usual delay, toward the Player credited with the goal (a random survivor if nobody is credited); the eliminated Player cannot strike.
- **F-8:** The last Player standing wins; the Result names them, and no Rewards, Stats or Points are granted. A rematch restores everyone to full Lives, and after three rematches there is no duplicate ball, Court, timer or connection.
- **F-9:** A Player leaving mid-Match, eliminated or not, ends it as C-9 for everyone left; the Court and Session are cleaned up. Solo, Classic Defense and Breakthrough 1v1 still pass R-1 to R-10, C-1 to C-10 and B-1 to B-11.
- **F-11:** Both modes play on the same Court model; the arrow points along the actual launch direction before every launch and relaunch, and the first launch of a Match is slower than the base speed so Players are not surprised (**Confirmed**: it is the ball's launch speed, first launch only; the value is a config number still to pick, e.g. `Ball.FirstLaunchSpeed`).
- **F-10 (Experimental):** the three-player layout is playable with fair spawn distances and no side favored by geometry; record the result and the chosen layout in [playtest-log.md](playtest-log.md).

## Directional dash and strike window acceptance tests (experiment, 2026-12-05)

Part of 0.1; see [architecture.md](architecture.md#directional-dash-and-active-strike-window-approved-plan-2026-12-05). They supplement R-4 to R-6. Status after step 2 of 5.

| Test | Step | Status |
| --- | --- | --- |
| **W-1:** a dash alone never redirects the ball | 1, 3 | The dash code has no path to the Court's strike; with the window, checked in step 3 |
| **W-2:** a strike redirects an eligible ball already within range at once | 3, 4 | Not built |
| **W-3:** an early strike connects when the ball enters range before the window ends | 3, 4 | Not built |
| **W-4:** a strike outside the active window misses | 3 | Not built |
| **W-5:** each strike redirects the ball at most once | 3 | Not built |
| **W-6:** holding or repeating Strike cannot bypass the cooldown | 2, 3 | Dash: run, a dash sent 0.35 s after another was rejected and its movement corrected; eight dashes at 1.52 s spacing under the poor profile were all accepted. Strike half waits for step 3 |
| **W-7:** a Player can dash sideways while aiming a strike elsewhere | 1, 4 | Dash direction is independent of the strike aim; the strike half waits for step 4 |
| **W-8:** a successful strike does not interrupt the dash | 3, 4 | Not built |
| **W-9:** diagonal dashes go no farther than cardinal ones | 1 | Run: 12.00 studs in six directions |
| **W-10:** fast ball and character movement cannot miss an overlap | 3, 4 | Not built |
| **W-11:** predicted and authoritative contacts reconcile under latency | 4, 5 | Not built |
| **W-12:** walls and Court boundaries cannot be bypassed | 1, 2 | Run: physical walls hold; a client teleport 60 studs through the wall was put back (0.00 studs off) |
| **W-13:** dash and strike state is cleaned up on death, reset and leaving the Court | 1 to 4 | Dash: run for death and leaving; respawn and reset follow the same cancel path; strike window not built |

## Proposed strike synchronization acceptance tests

Investigation only (2026-12-05), **not implemented or run**. See the [architecture investigation](architecture.md#solo-rally-strike-synchronization-investigation-2026-12-05). Existing strike timing/position descriptions above document the current prototype, not an approved secure competitive contract. Receipt-time character history is not automatically history of the character at input time. These tests supplement R-4/R-5/R-6/R-8; they do not advance the milestone.

- **S-1, geometry and presentation:** stationary character; ball center at 7.9, 8.0, 8.1, 8.9, 9.0 and 9.1 studs, including beside/behind the Player. Client prediction follows 8; server allowance follows 9. Neither adds ball radius. Force a correction with raw distance 10 and drawn distance 7.5; the ready indication must not assert overlap based only on the cosmetic offset. Report both distances and the explicit prediction policy.
- **S-2, times:** sweep input across a fixed step and a ricochet, including corners and several bounces. Verify exact state-time stamps, cursor advancement once, and analytic constant-speed results within an initial 0.1-stud numerical target in the deterministic harness. Input time, sample time and last render time are logged separately. Test frame stalls of 100 and 400 ms on each side; dropped simulation time must be reported and invalidate incompatible requests rather than silently mapping them to another instant.
- **S-3, bounded rewind:** a ball that just left range can be struck on a compatible history within the age cap. Exercise 0.19/0.20/0.21-second receipt ages and future times just inside/outside the explicitly chosen clock uncertainty. Ancient, future, NaN, infinite, missing and wrong-type timestamps cannot choose a substitute time or Rally. A cosmetically blended point cannot expand the allowed historical interval.
- **S-4, movement:** walk toward/away/across the ball, then strike during Dash start/middle/brake, and Dash into a wall. Compare validated character state with controlled harness ground truth, not only the server's delayed root. Legitimate motion inside the chosen observation budget is supported; an unexplained 16-stud claim, teleport, excess speed, wall crossing or epoch mismatch cannot create a hit. Uncorroborated motion times out with a reason and bounded storage. Record residual uncertainty and rejection rate; do not declare exact authority over default client-owned movement.
- **S-5, ordering and acknowledgement:** deliver an old Bounce/Sync/Correct after a local prediction, reject one request while another is pending, and deliver an acknowledgement with an obsolete state snapshot. Only the named request resolves; stale state cannot erase compatible later inputs. Replayed requests have no second effect. New Court/Rally/character clears old dependencies. An old Court request cannot act on the Player's new Court.
- **S-6, commit barriers:** overlap before/after a neutral ricochet, committed Miss and relaunch. Neutral ricochets permit compatible reconstruction; committed terminal events reject stale input without changing history. In a hand-driven Court harness, two test actors strike one ball: a late request cannot erase the accepted strike of the other. This is a mechanics harness, not implementation of milestone 0.2. Future damage/geometry barriers must block replay before those features ship; no wall damage behavior is claimed here.
- **S-7, cooldown/security:** send at 0.4-second intervals with alternating 0.18/0.06-second one-way delay. Within the approved jitter budget, arrival compression alone must not reject a legal swing. Sustained 0.3-second input, duplicate ids, backdating, forged revisions, timestamp bursts and malformed spam cannot exceed the 0.4-second sustained server budget or trigger unbounded history work/responses. Legal misses consume action cooldown.
- **S-8, lifecycle:** repeat at least 100 relaunches/respawns/transfers, leave during pending validation and disconnect during Dash. Check bounded history, pending requests, markers and connections, no duplicate outcomes, and no cross-Court effects.

Use a seeded test trajectory, scripted movement and fixed aim; trigger at known ball distances/times instead of an uncontrolled click macro. Run a short baseline for every profile below, then at least 100 predicted strikes for the profiles that reproduce a failure. Record exact profile settings, measured request ages and observation lag (injected delay is not total latency), client/server FPS, trial counts, acceptance/rejection counts by reason, and p50/p95/max raw/drawn correction and response time.

| Profile | Injected client-to-server / server-to-client minimum delay | Jitter and loss | Client frame rates |
| --- | --- | --- | --- |
| Baseline | 0 / 0 ms | none | 30, 60, 120 FPS |
| Prior reproduction | 60 / 60 ms | none, then 30 ms per direction | 30, 60 FPS |
| Moderate and near cap | 100 / 100, then 150 / 150 ms | none, then 30 ms per direction | 30, 60 FPS |
| Asymmetric | 20 / 150, then 150 / 20 ms | none, then 30 ms per direction | 30, 60 FPS |
| Over budget | 250 / 250 ms | none | 30, 60 FPS |
| Unstable mobile | 60 / 60 ms | 60 ms jitter; 0.5% loss where supported | 15, 30 FPS plus controlled stalls |

Roblox's [Studio Network Simulator](https://create.roblox.com/docs/studio/testing-modes#network-simulation) supports delay, jitter and loss; check available controls in the installed Studio. Its documented [NetworkSettings loss controls](https://create.roblox.com/docs/reference/engine/classes/NetworkSettings) are capped at 0.5%, so do not label an unsupported setting as a tested profile. Script deterministic delay schedules separately when exact cooldown compression is needed. Do not use the physics Pause button as a ball pause: this game's Heartbeat/RenderStepped scripts continue running. Test solo and two isolated practice clients; shared-ball races use only the hand-driven harness at 0.1. Finish with PC/touch/controller human checks. No production publishing is needed.

Within the approved age/position/epoch budget and away from commit barriers, the deterministic harness must have zero unexplained predicted-hit rejections. Every admitted request resolves once, all rejections are classified, and stale/incompatible traffic mutates no authoritative ball or committed outcome. Beyond the budget, expect explicit refusals and bounded reconciliation. Track correction percentiles rather than promising zero visual error under jitter or unknown opposing input.

## Match pacing and arena contraction (experimental targets, recorded 2026-12-05)

**Update 2026-12-06:** contraction and the pacing targets are now milestone 0.4 and are specified in the Arenas and Match progression section above, which wins wherever the two differ (Layout dimensions, transition 1 to 2 seconds, Speed Tiers per Round).

Recorded from the developer's design notes. **Nothing here is built and none of it is in the current milestone** (0.2 is a 1v1 with no contraction); it is for the FFA milestone (0.4) and later. Every number is **Experimental**.

**Structure.** Elimination-based rounds with persistent defensive resources. When a Player is eliminated: change to the Arena layout for the remaining Player count; put each survivor in the equivalent Territory; keep each survivor's remaining Wall HP and, for Breakthrough, their Panel states; restore nothing between rounds; relaunch the ball for the next round; continue until one Player remains. Arena contraction should raise offensive pressure by shortening distances.

**Targets.**

| Target | Value |
| --- | --- |
| Eight-Player average Match duration | 3 to 4 minutes (soft upper limit 5) |
| Arena transition | 2 to 3 seconds |
| Initial Classic Defense Wall HP | 3 for evaluation (the 0.2 duel currently runs at 2, see the lives row above) |
| Average interval between damaging Wall hits | about 6 to 10 seconds |

**Not yet:** no extra ball acceleration per elimination until the pacing of contraction has been tested at the existing base speed and strike boost.

**Design rule for 0.4.** Wall HP belongs to the participant's Match state, not the physical Wall, so it survives replacing the arena geometry. This already holds in 0.2: `DefenseRules` (formerly `ClassicDefense`) keeps hits per Panel per Player and the Panel's height is only a display of them (`Court:SetPanelHeight`). The Test Match builds a fresh Court per round and restores Lives on purpose (C-8), which a contraction round must not do.

**Metrics to record in [playtest-log.md](playtest-log.md) once contraction exists:** total Match duration; time to the first elimination; duration of each elimination round; average interval between damaging Wall hits; successful strikes per damaging Wall hit; remaining Wall HP entering the final duel; time spent transitioning between arenas.

## Acceptance tests for pacing and the 1v1 aim cone (2026-12-05)

Pure pieces are checked with a throwaway Lune script; the rest in a two-client playtest, with Studio network simulation for P-11.

- **P-1:** The launch is at 40 studs/s and a successful strike redirects at 60.
- **P-2:** With `BounceSpeedLoss` 0, wall and corner bounces keep the speed; with a loss set, it behaves as before.
- **P-3:** Repeated strikes never compound the speed.
- **P-4:** No strike, predicted or authoritative, exceeds `Ball.MaxSpeed`.
- **P-5:** In 1v1, a requested direction inside the cone is unchanged.
- **P-6:** Sideways and backward requests resolve to the cone edge, for both Territories; exactly backward goes to the striker's right-hand edge.
- **P-7:** After a 1v1 strike the forward component is at least `cos(half angle)` of the outgoing speed (30 studs/s at 60 with 60 degrees).
- **P-8:** Single and multiple bank shots remain possible.
- **P-9:** A Court with more than two Territories, and Solo Practice, keep unrestricted aiming.
- **P-10:** A Match that contracts to two Players gets the cone when its two-Territory Court is made. *Not testable until contraction exists (0.4).*
- **P-11:** Client predictions and authoritative results agree under simulated latency, and a request from a previous Court cannot strike the new one (it finds no history).
- **P-12:** Dash and the active strike window behave as before.

## Deferred pacing experiment: rally acceleration (2026-12-05)

Not built, and not in 0.2. Raise the base speed by 5 studs/s every 10 seconds without damaging Wall contact, up to a maximum base speed of 60. Strike speed is `min(current base speed x 1.5, maximum projectile speed 90)`. (Superseded by the 0.4 Speed Tiers above: the Tier resets only at a new Round, not on Wall damage.) The tier and timer reset on Wall damage and at elimination-round transitions; ordinary strikes and neutral wall bounces do not reset them. `BallSimulation.strikeSpeed(rules, baseSpeed?)` already takes a base speed for this. Arena contraction and persistent Wall HP stay the main progression; no extra speed per elimination until playtests show a need.

## Future: Power Strike and Power Burst (2026-12-06, for 0.5, the parry milestone)

Power Strike speed, capture/release, Session-owned Energy and the activation HUD/controls are built. Four accepted Normal Strikes fill Energy from 0 to 100. Capture spends the full meter through the authoritative ledger. Press Q, gamepad X or the Burst button when Ready, then use the existing Strike input after confirmation to release. Capture and release remain server-confirmed, with no local Power prediction. Scripted Studio tests verified earning/spend, survivor persistence through contraction, winner retention through Results and the control path. See the [capture record](architecture.md#capture-slice-implementation-record-2026-12-06), [Energy record](architecture.md#power-burst-energy-05-step-4-2026-12-07) and [control results](playtest-log.md#2026-12-07-power-burst-controls-and-hud). Human feel remains untested.

**Power Strike speed (Reserved, Experimental).** `PowerStrikeSpeed = min(EffectiveBase * 2.25, EffectiveMax)`, 50% above a Normal Strike (1.5). Like a Normal Strike it ignores the incoming speed, so it never compounds. It does not raise Wall damage and is never unblockable: an opponent can return it, and a Normal Strike returned onto it drops the Ball to the Normal Strike speed, a Power Strike to the Power Strike speed. Neutral wall reflections keep the current speed. The aim rules (the 1v1 forward constraint) apply unchanged; no friction or angle-based momentum. It scales with the Speed Tier (above) with no second timer or second multiplier. The pure helper beside `BallSimulation.strikeSpeed` is built. The capture prototype releases at the Tier effective on server acceptance, without release rewind or local Power prediction; shared prediction and historical Tier handling remain future work.

| Seconds into the Round | Base | Normal Strike | Power Strike | Maximum |
| --- | --- | --- | --- | --- |
| 0 | 40 | 60 | 90 | 90 |
| 10 | 44 | 66 | 99 | 99 |
| 20 | 48 | 72 | 108 | 108 |
| 30 | 52 | 78 | 117 | 117 |
| 40+ | 56 | 84 | 120 (126 capped) | 120 |

Example at Tier 0: launch 40, Normal 60, Normal 60, Power 90, neutral bounce 90, Normal 60, neutral bounce 60.

**Power Burst (Experimental, tentative name, inspired by Omega Strikers' Core Flip).** Players gain Energy through Normal Strikes; a full meter allows a Power Burst. In range, it stops the Ball and gives that Player a brief exclusive window to aim; their next manual Strike launches it at Power Strike speed, and opponents can intercept and return it. Wall damage is unchanged. The approved prototype below is built; its tuning still needs a human playtest.

### Power Strike clarification (2026-12-07)

Confirmed design correction; documentation only, not a claim of implementation. This supersedes the earlier proposal wherever activation feedback or no-strike expiry differs.

1. Eligible activation immediately plays the Activate character animation and gold/orange VFX regardless of Ball proximity. Existing resource, cooldown, participant and phase requirements remain; proximity determines successful stopping, not whether activation feedback plays.
2. If the Ball is within the configured valid activation radius, stop it temporarily at its current position, preserving its previous travel direction. Orange energizing VFX mark the brief exclusive opportunity; the Ball does not follow the character. Activation never automatically strikes.
3. The owner may choose to use the ordinary Strike input during the opportunity. A valid manual Strike applies the existing Power Strike speed, aim, cooldown and validation rules, with the dedicated Strike animation and release VFX.
4. If the owner does not strike in time, resume the saved direction at the expiry resume speed (see [Expiry resume speed](#expiry-resume-speed-decided-2026-12-11-not-yet-built)), not incoming speed. Clear orange energizing VFX and restore normal moving-ball presentation, without a swing or strike-impact effect.

Use existing configuration for range, opportunity duration, base/empowered speed and cooldowns; do not add hardcoded replacements. The expiry speed no longer follows the effective Speed Tier (superseded 2026-12-11, see below); Tier progression is still preserved during the stop.

#### Expiry resume speed (decided 2026-12-11, not yet built)

Decided by the developer after the slice 7 playtest, where an unreleased hold resumed with a visible jump and too fast for a save. Not implemented; the current code restores incoming velocity.

- When a hold expires without a release, the Ball keeps its saved incoming direction at `min(incoming speed, PowerBurst.ResumeSpeed)`. `ResumeSpeed` is a new config value, starting at 40 (the Tier 0 base, `Ball.Speed`), so the Player can still save the Ball. Expiry never speeds a Ball up.
- The Speed Tier is not reset. The slower speed holds through bounces (L-13) until a Strike, which uses the current Tier's speed as usual.
- Saving after expiry is an ordinary Normal Strike: a capture spends no Strike cooldown, and a press made before the server's expiry is still a refused late release (D2, unchanged).
- Every client blends the `Resume`: the drawn Ball leaves the held spot and catches up with the server course, without a pop. Client-only presentation. Target: excess one-frame move p95 ≤ 2 studs at the 60 ms label, plus a human check at a normal frame rate.
- Unchanged: an unhit Power-released Ball keeps its empowered speed through bounces; Energy cost, cooldowns, D2 and owner-loss cancellation (which still restores saved velocity).

#### Capture pull and release wind-up (decided 2026-12-11, not yet built)

Decided by the developer after scenario D2 of the slice 7 playtest, where a Q pressed with the Ball out of reach was refused and nothing happened, which the developer judged annoying for most Players. These two rules change the Range row above ("no extra capture reach") and the hold ("does not follow the character"); both rows stay as written until this is built.

- **Pull.** When a capture is requested and the Ball is farther than `PowerBurst.PullStopStuds` from the Player (a new config value, starting at 1.5; revised the same day from 4 after the developer asked for the Ball to magnetize toward the Player's centre), the Ball glides toward the Player along the line between them and stops `PullStopStuds` from the Player's position, on the side it came from and at chest height, so the character does not hide it from the third-person camera. A Ball already closer than that does not move. The held Ball does not follow the Player as they walk or dash; a release is still checked against the held Ball, so a Player who walks away during the hold can run out of reach and be refused as before. The final stop distance should not drop below the character's half width, to be checked in the plan. The request is refused as now when the Ball is farther than `PowerBurst.PullMaxStuds` (a new config value, starting at 16), so the pull is never a save from anywhere.
- **Glide.** A short fixed time (`PowerBurst.PullSeconds`, starting at 0.2 s), not a teleport, so opponents see no pop. The 1.0 s hold counts from the glide's end.
- **Interference and cost.** During the glide the Ball is still uncapturable and unstrikable by others, and it still cannot save a goal: a Ball that would reach a Wall or goal during the glide makes the capture refuse, as now. The cost is the full 100 Energy, charged only on acceptance.
- **Wind-up.** Every successful capture, pulled or not, has a wind-up: the earliest release is the later of the glide's end and `PowerBurst.WindupSeconds` (a new config value, starting at 0.3) after acceptance. Opponents get the same warning every time. The existing orange energizing effect marks the held Ball from acceptance and covers the wind-up; no new effect.
- **Press during the wind-up.** The owner's client keeps it and sends it as the release when the wind-up ends, with its click time and position taken then. This extends the D3 queued release from "until confirmed" to "until the wind-up ends"; a refused capture still drops it. **Last aim wins (changed 2026-12-11, developer's playtest verdict):** when several presses are queued, the release uses the aim of the latest press, still sent once. This replaces the D3 rule that kept the first aim only, which PB-3 below still describes until this is built.
- **Open for the plan.** The 4b prediction launches a release on the next frame, so it has to wait for the wind-up end. The server-side release floor, the D3 fixtures and the capture range assertions (the Range row, "no extra capture reach") need updating. Clients draw the pull as a blended glide and the server owns the Ball's position throughout. Resource cost on successful stopping and existing owner-loss/reset policy remain as specified below; the correction does not define a new missed-activation cost or cooldown.

Only two dedicated authored Power Strike animations are required: `wb_anim_power_strike_activate` and `wb_anim_power_strike_strike`. Capture, hold and timeout are gameplay/presentation states, not separate authored animation requirements. See [animation direction](presentation/animation-direction.md) and [VFX direction](presentation/vfx-direction.md).

**Implementation differences (source review, 2026-12-07; no runtime test):** `CourtInputController.canActivateBurst` still requires proximity before sending the request. `Court._ResumeCapture` restores `capture.IncomingVelocity`, retaining incoming speed; the existing reproduction harness also asserts that old behavior. Capture/release remain server-confirmed rather than locally predicted. The two dedicated production animations and specified gold/orange VFX remain presentation work. A separate implementation task must address activation feedback and expiry speed without changing tuning or server authority. `_ReleaseCapture` already uses the current effective Power Strike speed and existing aim rule; it does not strike automatically on activation.

### Power Burst activation proposal (0.5 step 2, 2026-12-06, pending approval)

Approved for implementation on 2026-12-06; values remain experimental. Capture/release, Energy earning and player controls are built with scripted Studio verification. Human feel remains untested. No parry or mobile aiming redesign is included. The section title retains its original anchor for existing links.

| Setting | Proposed starting rule |
| --- | --- |
| Energy | 0 to 100; start a Match at 0; each accepted Normal Strike grants 25, capped at 100. Misses, rejected requests and Power releases grant nothing. No passive gain or gain from damage. |
| Energy lifetime | Confirmed by the developer, 2026-12-07: unspent Energy persists for each survivor for the entire Match until LastStanding decides the winner, including all Round endings, intermissions and Layout contractions. Spending still consumes it. Eliminated/departing Players lose their Energy; the winner retains it through Results until leaving. Starting another Match resets it. Solo Practice uses its own session-local meter. |
| Cost | Spend 100 only when capture succeeds. A refusal costs nothing; an accepted capture is not refunded on expiry or cancellation. |
| Activation | A living, eligible Participant with full Energy requests capture of the moving Ball in their current Court and generation. No capture during launch telegraph, a pending goal/miss, Results or intermission. |
| Range | Same as Normal Strike: 6 studs plus the existing bounded server tolerance (currently 4), against a validated character-position claim. No extra capture reach. Since slice 5 (2026-12-11, decision D1) a capture is judged at its click like a Strike: against the Ball as it was then, with the same 0.2 s rewind limit and floors (generation, Panel change, capture boundary, last accepted Strike). Unlike a Strike it never saves a pending miss or goal. A release is checked against the held Ball, which does not move, so its range needs no history. |
| Hold | Stop the Ball where it was at the capture's click (slice 5) for at most 1.0 s, starting on server acceptance, so latency never shortens the hold. Wall hits on the course after the click are discarded, as for a Strike. It does not follow the character. Only its owner may release it. |
| Release | The owner's next valid manual Strike, naming this capture, releases a Power Strike. It still needs range, finite aim, the existing Strike cooldown and the 1v1 aim cone. An invalid release leaves the capture until expiry. Walking and Dash remain available. Built 2026-12-11 (0.5 step 5, slice 4a): the Power Strike starts at the latest of the click, the moment the Ball was held, the rewind limit (`Strike.MaxRewindSeconds`) and the last Panel change, from the held position, and is carried forward to the server's now, so the Ball is where it would be had it left at the click. A Wall hit on the way is held for the rewind limit and a Miss is handled as for a Strike. |
| Expiry/cancellation | No-strike expiry resumes from the stopped position in the saved incoming direction at the [expiry resume speed](#expiry-resume-speed-decided-2026-12-11-not-yet-built) (`min(incoming, PowerBurst.ResumeSpeed)`, decided 2026-12-11), retaining last-striker credit. No automatic Power Strike. Owner death, character replacement or departure retains the earlier saved-velocity cancellation policy; the clarification changes timeout only. A Round end, Court reset or teardown discards the capture instead of resuming play. Current code still restores saved velocity on timeout; see the clarification above. |
| Cooldown | No separate ability cooldown initially: spending the full meter and needing four more accepted Normal Strikes gates reuse. The normal Strike cooldown remains independent and capture does not reset it. |
| Tier | Sample the current server Tier at accepted release, which is the contact time for a stopped Ball. A Tier change during the opportunity affects release speed; since 2026-12-11 it no longer affects no-strike expiry, which uses the expiry resume speed. Preserve saved direction. |
| Conflicts | First valid capture processed by the server wins. Opponents cannot Strike or capture the held Ball. After release it is immediately returnable with Normal Strike speed and unchanged Wall damage. |

**Timing tradeoff (changed 2026-12-11, slice 5; decision D1 approved).** The first prototype resolved capture on receipt. Under latency a Ball leaving the Player was refused even when pressed 3 to 5 studs away (slice 1 baseline). A capture is now judged at its click, like a Strike (see Range), and still refused while a miss or goal is pending, so it never saves a goal. The owner's client freezes the Ball on the next frame when both the drawn Ball and its course are within the client reach (8 studs) and no Strike of theirs is unanswered. The freeze is provisional: the Burst slot stays Pending and the Ball is not drawn as held until the server confirms. On confirmation the small remaining gap is blended. On refusal the Ball flies on from where it was frozen to rejoin the server's course. Opponents see the Ball pulled back to the capture point by about its speed times the owner's outbound plus their own inbound delay, blended rather than snapped (D4, accepted). Normal Strikes keep their current rewind policy.

**Release timing (changed 2026-12-11, slices 4a and 4b; decisions D2 and D4 approved).** The earlier "release has no rewind" policy no longer applies: a release starts at its click, limited by the same 0.2 s rewind as a Strike, instead of at receipt. Since slice 5 the capture is judged at its click as well (see Timing tradeoff), and the release may start no earlier than the moment the Ball was held. Expiry still wins at receipt, so a release clicked before the deadline that arrives after it is refused (PB-4). Opponents see the Ball leave the held spot and fly along the release line, catching up with its true position; they see it move further than before by about its speed times the owner's outbound delay (D4, accepted). Since slice 4b the owner's client launches its own release on the next frame instead of waiting for the server, and corrects it smoothly when the server answers. The owner does not predict a press made within about one one-way delay of the hold deadline (D2), since the server would likely refuse it; that press is sent normally and the Ball follows the server's answer. If a predicted release is refused anyway (the request was delayed past the deadline), the Ball slides back onto the server's course.

**Controls and feedback, proposed.** Landscape phone first, during active play, for the game's young audience: one Fusion `Burst` action shows the Energy amount and `Ready` at 100. Put it on the right at middle height on phones, above and clear of the existing Dash button and thumb region; move it lower on tablets while retaining clearance. PC uses Q, gamepad uses X (platform glyph), and touch uses one tap. R/LT stay reserved for parry. PC/console use the same compact status in a safe bottom-middle area. Capture confirmation shows `Aim + Strike` and the remaining hold time near the held Ball for everyone, with the owner identified; the owner uses the existing pointer/tap or RT Strike to release. Activation-button taps must never also become world Strikes. Button states are charging, ready, pending, holding and unavailable; press feedback is immediate, readiness has text as well as color, and pending/refusal never spends the displayed Energy locally. No modal or looping flash. Touch target size, text scaling, gamepad glyphs and placement need small-phone, tablet and console emulator inspection before acceptance. VR uses the same button's activation path where supported, but comfort remains unverified.

**Acceptance for the capture slice (Studio fixture).**

- **PB-1:** A valid full-meter request stops the current Ball once, spends the meter once, and publishes the same owner, position and expiry to both clients. A second contender is refused without cost.
- **PB-2:** Insufficient Energy, wrong Session/phase, dead character, stale Court/generation/course, nonfinite input, unreachable claim, out-of-range Ball, telegraph and pending goal requests leave gameplay and Energy unchanged. Duplicate and excessive requests are bounded.
- **PB-3:** Only an in-range owner with the matching capture id may release. Release preserves the 1v1 aim cone and Normal Strike cooldown, gives the Tier's capped Power speed, and changes last-striker credit only on success. A request sent before capture cannot release it. Since D3 the owner's client does not send a Strike pressed while its own capture is pending: it keeps the first such press (its aim) and sends it as the release when the capture is confirmed, with the click time and position taken at sending, or drops it if the capture is refused or times out. A later press while one is queued is ignored. A release clicked before the Ball was held (since slice 5, the capture's judged click, not its receipt) is refused as `StaleCapture`. Since slice 4a the release starts at its click (see Release timing), so its first state is earlier than receipt and `_LastStrikeClock` takes that clock; an ordinary Strike judged earlier than it is refused as `Stale`. Fixture assertions: a release clicked 0.01 s after the capture starts there, and a release older than the rewind limit starts at the limit.
- **PB-4:** No-strike expiry restores the saved direction at `min(incoming speed, PowerBurst.ResumeSpeed)` (decided 2026-12-11, replacing the effective base speed) and preserves credit exactly once, without a swing/contact effect. Owner loss retains the existing saved-velocity cancellation policy. At the exact deadline expiry wins, and since slice 4a this also holds for a release clicked before the deadline that arrives after it (decision D2; judging it at its click is deferred as D2b). An old release arriving after expiry or another capture is refused, rather than becoming a Normal Strike. Repeat with incoming Normal Strike and empowered speeds, a first-launch Ball slower than `ResumeSpeed` (kept at its speed) and across a Tier checkpoint (no effect on the expiry speed); a faster incoming speed is never restored on timeout. This corrected criterion is not yet met by the existing expiry reproduction harness.
- **PB-8:** Eligible activation gives immediate Activate animation and gold/orange attempt feedback both inside and outside stopping range. Only a valid stop creates stationary-ball energy VFX; activation never auto-strikes. Confirmation/reconciliation deduplicates effects, and rejection, release, timeout and teardown remove persistent energy. No directional trail while stopped; timeout resumes normal presentation.
- **PB-5:** Normal Strike requests clicked before the capture's receipt cannot rewind across it, including after release/expiry. Pending Wall damage from before the capture's click still commits once; a Wall hit after the click is discarded (slice 5); holding never pauses damage commitment, Tier progression or the Match timer.
- **PB-6:** Sync during a hold reconstructs the frozen Ball and remaining time. Delayed/reordered messages never reinstate an ended capture. Round changes, clock discontinuities, reset and teardown clear capture without a later resume or leftover task.
- **PB-7:** Repeat capture, release, expiry and simultaneous contenders with two clients at zero latency and at 60 ms each way with 20 ms jitter. Both clients converge and E-1, E-2 and E-4 hold. For E-3, hold across a Tier checkpoint and verify release uses the Tier accepted by the server; do not backdate a release into an earlier Tier.

**Acceptance for later Energy/UI slices.** Four accepted Normal Strikes fill an empty meter; misses, refusals and Power releases do not. Energy survives contraction, resets on leaving/new Match, and never crosses Sessions. Mouse, gamepad and touch each activate once, show pending/denied/holding states, and release through the existing Strike control without a duplicate world tap. Human testing must judge whether four hits and a 1 s hold create useful opportunities, whether receipt-time capture feels reliable, and whether captures slow the rally too much.

**Acceptance tests (when built).**
- **E-1:** A Power Strike leaves at 90 at Tier 0 and scales with the Tier, never above the effective maximum.
- **E-2:** Normal after Power gives the Normal speed; Power after Power gives the Power speed; nothing compounds.
- **E-3:** Predicted and authoritative Power Strikes agree, including a rewind that crosses a Tier checkpoint.
- **E-4:** Wall damage from a Power Strike equals a Normal Strike's.

## Future: Arena spectator view (2026-12-05, for 0.7)

Place the Arena closer to the Lobby so Players in the Lobby can watch from a distance. The neutral walls would be opaque on the lower part and half transparent above, so spectators see in without the ball or Players being hidden from inside. Design only: nothing is built, and the Arena's real layout is not decided until 0.7.

## Open questions

- Exact ball speed, strike radius, windows and cooldowns; whether the strike stays omnidirectional.
- Which mobile aim input to use.
- Match length target, and whether wall health breaks timeout draws.
- How Solo Practice is exposed to real Players while queued, and how shared Free Battle plays.
- Layouts for three, five and seven Players.
- Whether parry, empowered strike or ball speed changes make the game better (0.5).
- Whether Players stay confined to their own half (proposed for 0.2), or may cross and strike near the opponent's Wall.
- Whether the hit flash should wait for the committed life. Step 7 flashes at the bounce, so a late save can cancel a hit already shown.
