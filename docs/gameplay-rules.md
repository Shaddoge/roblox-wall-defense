# Gameplay Rules

Mechanics for Wall Defense. Nothing here is implemented yet; every value is a starting point to tune by playtesting, not final balance. The vision, modes and rewards are in [game-design.md](game-design.md), terms in [GLOSSARY.md](../GLOSSARY.md), and ownership and the integration boundary in [architecture.md](architecture.md).

Marks: **Confirmed** is a design decision, **Proposed** is a value or rule to test, **Experimental** needs investigation, **Deferred** is outside the current milestones.

## Authority

The server owns the ball's trajectory, wall damage and elimination. A client only requests actions: strike, dash, reset. The server checks the Participant, Session, phase, range, finite aim input, cooldown and request rate. The bat mesh and any client-reported contact are never authoritative. Each Court owns its own ball; there is no global ball state shared between Courts.

## Characters and controls

- **Confirmed:** third-person R15 with standardized competitive dimensions, and identical gameplay ranges and movement rules for every Player.
- **Confirmed:** mobile-first. PC and touch must both be comfortable to move, aim, strike and dash.
- **Proposed:** Speed-up checkpoints inherited from the template raise WalkSpeed (see [architecture.md](architecture.md)). That conflicts with identical movement rules, so a Wall Defense mode must not use that reaction; ball speed is the candidate.
- **Experimental:** avatar jump restrictions.

## Ball

- **Confirmed:** one simple, non-homing ball per Court.
- **Confirmed:** constant Y-height, movement in X and Z only, ricochets off walls, no vertical bounce.
- **Confirmed:** constant speed to start.
- **Proposed:** waist height as the Y-height.
- A Court that has no ball in play resets or relaunches it promptly after a missed or stalled return.
- **Experimental:** acceleration, speed caps, aim assistance.
- **Deferred:** multiple balls, ball types.

## Strike

- **Confirmed:** a forgiving, player-centered area strike. The outgoing direction is the aimed direction, independent of physical bat contact.
- **Confirmed:** default baseball bat as the visual identity, with a placeholder tool and a readable swing effect first.
- **Proposed:** omnidirectional detection as the testable baseline, so a ball beside or behind the Player can be struck. Aim input, radius, strike window and cooldown stay tunable.
- A strike that is out of range, on cooldown, from a non-Participant or in the wrong phase changes nothing.

## Dash

- **Confirmed:** a cooldown-based directional dash for interception and emergency saves.
- **Proposed:** movement only, with no passive strike.
- **Experimental:** automatic interception.

## Walls and elimination

- **Confirmed:** each Player has a defensive territory and spawns inside it facing inward. Own-wall damage is allowed.
- **Confirmed:** ball contact alone never eliminates an avatar. A wall failure eliminates its owner through `ArenaService.eliminate(player, killer, assists)` once integrated (0.7).
- **Confirmed:** an eliminated Player's territory is closed with neutral reflecting walls, and survivors keep their state. There is no global reset.
- **Confirmed, Classic Defense:** each distinct ball hit removes one life; zero lives eliminates the owner.
- **Confirmed, Breakthrough:** exactly three destructible panels per Player and a Danger Zone behind them.
- **Proposed:** three lives for Classic Defense. One hit destroys a panel, the breaking hit still reflects, and the ball entering an exposed Danger Zone eliminates the owner. No repair mechanic.
- **Proposed:** KO credit goes to the last eligible opposing striker still in the Match; none for a self-hit or an unowned ball. Edge cases and assists are settled at integration.
- **Experimental:** panel durability.

## Courts

One shared ball per Court, reflecting off neutral walls. Placeholder Parts only until the presentation milestone. The tags, child names and spawn contract are not yet defined; they follow the inherited Venue contract in [world-models.md](world-models.md) and are recorded there once verified at 0.1.

| Court | Milestone | State |
| --- | --- | --- |
| Rectangular solo court: side walls, far return wall, near defensive wall, player spawn, ball spawn, reset boundary | 0.1 | Proposed |
| Symmetric two-player court, opposite territories | 0.2 | Proposed |
| Square four-player arena | 0.4 | Proposed |
| Three-player layout | 0.4 | Experimental |
| Six and eight players, separated goal zones, adjacent-shot fairness, five and seven players | 0.6 | Experimental |

## Tunable values

All are starting guesses. They live in one shared config module, added at 0.1, never inside services.

| Value | Starting point | Notes |
| --- | --- | --- |
| Ball Y-height | about waist height | Tuning choice |
| Ball speed | constant, unset | Pick during 0.1 playtests |
| Strike radius | unset | Omnidirectional baseline |
| Strike cooldown and window | unset | |
| Dash distance, speed, cooldown | unset | |
| Classic Defense lives | 3 | Proposed |
| Breakthrough panels | 3 | Confirmed |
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

## Open questions

- Exact ball speed, strike radius, windows and cooldowns; whether the strike stays omnidirectional.
- Which mobile aim input to use.
- Match length target, and whether wall health breaks timeout draws.
- How Solo Practice is exposed to real Players while queued, and how shared Free Battle plays.
- Layouts for three, five and seven Players.
- Whether parry, empowered strike or ball speed changes make the game better (0.5).
