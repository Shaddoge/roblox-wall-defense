# Playtest log

Newest entry first. Each entry records what was observed, what changed because of it, and the next test. Fun is judged by the developer; record the verdict in their words, not as a claim.

## 2026-12-12: Predicted-hit refusals and Ball snaps for a walking owner, scripted (ticket 5 of the responsiveness map)

Ticket [#5](https://github.com/Shaddoge/roblox-wall-defense/issues/5) of the map [Ball interaction responsiveness spec](https://github.com/Shaddoge/roblox-wall-defense/issues/1). Question: how often is a predicted hit refused, and how often does the striker see a Ball snap, with the owner walking, at the 0, 60 and 100 ms labels and the inherited profile; refusals by reason; and unpredicted-but-accepted Strikes in the band between the client's reach (8 studs) and the server's limit (10). No source change and no human input; measured, not judged.

**Setup.**
- Studio is Wreck Ball, place `130614782331682`, universe `10782084230`. Two-client multiplayer playtest in the Breakthrough FFA preset, already running when the session began (not started or ended by this task). At runtime only, not saved: `Breakthrough.HitsPerPanel` at 60 and the `StrikeTrace` attribute on.
- **Walking owner** (client-1, Player1): a runtime-only Heartbeat loop on the client calls `Humanoid:MoveTo` back and forth along Court x between about -9 and +9 in the owner's Territory (row y = 16), so the owner walks at the full 16 studs/s except for the turn every 1.2 s. Client-2 stood idle (it plays no part here).
- **Trial**, scripted from the server through existing fixture hooks (`StrikeReproHarness.seed`, the `StrikeFixtureSwingAt` attribute the client's input controller already reads), by an eval, not a source change: the server predicts where the owner will be at the click (a triangle-wave model of the walk plus the server copy's lag), seeds the Ball 0.35 s before the click on a straight flight along +y at 40 studs/s, and schedules the client's normal Strike input 0.5 s ahead. Each trial is one Normal Strike pressed by the walking owner, through the real client path (prediction, request, answer). The Ball is reseeded every trial, so each Strike is independent.
- **Distance mix (scripted, so band rates below are properties of this mix, not of play):** 66 planned trials per cell, 22 aimed at 8.3 to 9.7 studs and 44 at 2.5 to 7.6, shuffled with a fixed seed, the same list in every cell. At about 15 fps and a 40 stud/s Ball the click lands within about 1 stud of plan; the distances actually reached are the client's `rawDist` from the trace.
- **Profiles**, set on client-1 only: 0, 60 and 100 ms label (the same in and out, 0 jitter, 0 loss) and the inherited profile (out 55 ms, 30 ms jitter, 0.5% loss; in 60 ms, 20 ms jitter, 0.4% loss), which is the profile left in place at the end. The playtest was at the 60 label when the session began.
- **Capture**: a runtime `LogService.MessageOut` recorder for `[StrikeTrace]` lines on the server and on client-1. The client's own-action rows were sent to the server over a temporary RemoteEvent (in ReplicatedStorage at runtime, destroyed afterwards) and joined to the server's `S decision` lines on player and request there. The recorders dropped 0 lines in every cell, and every request had both a client input and a client answer. Raw captures were not saved, and `tools/summarize-strike-trace.luau` was not run on them; the join and the percentiles are Luau in the eval, with the same field names as the tool.
- **Snap size** is the client's `rawError` for an accepted request: the distance between where the client was drawing the Ball and where the server's answer put it. For a refused request it is the `error` of the `Correct`. The settle's `peakExcessMove` is not used for the counts: after a Strike the Ball reaches the side wall within about 0.2 s, and the wall's own Bounce and WallHit corrections (1 to 5 studs) fall in the same window, so it reads 4 to 5 studs for predicted and unpredicted Strikes alike and cannot isolate the hit.

**Results.** Valid requests only (the excluded trials are listed below the table).

| Cell | Requests | Accepted / refused | Predicted and accepted | Unpredicted and accepted | Client distance of the unpredicted | Snap of the predicted, p50 / max | Snap of the unpredicted, p50 / max | Request age at the server |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 ms label | 66 | 66 / 0 | 50 | 16 | 8.02 to 9.06 | 1.74 / 2.20 studs | 16.9 / 20.3 studs | 0.073 to 0.093 s |
| 60 ms label | 60 | 60 / 0 | 46 | 14 | 8.00 to 8.79 | 1.70 / 3.36 | 26.1 / 36.2 | 0.127 to 0.146 s |
| 100 ms label | 66 | 66 / 0 | 53 | 13 | 8.12 to 8.98 | 1.81 / 1.99 | 32.4 / 44.5 | 0.173 to 0.197 s |
| Inherited profile | 60 | 60 / 0 | 46 | 14 | 8.13 to 9.12 | 1.78 / 2.00 | 28.0 / 37.6 | 0.107 to 0.297 s (2 clamped at the 0.2 s rewind limit) |
| **Total** | **252** | **252 / 0** | **195** | **57** | | | | |

- **Refusals: none, in any reason.** `Unreachable` 0, `StaleContext` 0, `OutOfRange` 0, other 0, out of 252 walking Strikes. By the rule of three, 0 in 252 puts the true rate of this scripted pattern under about 1.2% at 95% confidence; it says nothing about a human's walking.
- **Claim gap** (the server's copy of the walking owner against the position the Strike claimed), against the 4.4-stud allowance: p50 2.68, p95 2.81, max 2.99 at 0; p50 2.68, p95 2.93, max 2.98 at 60; p50 2.66, p95 2.79, max 2.88 at 100; p50 2.68, p95 3.11, max 3.38 on the inherited profile. It does not grow with the label: it is about 0.17 s of walking at 16 studs/s in every cell, which fits the claim and the server's copy both riding the same outbound delay (an explanation I did not test). So the allowance only fails when the server's copy falls further behind than that, which the label, 30 ms of jitter and 0.5% loss did not cause here.
- **Unpredicted-but-accepted Strikes in the 8 to 10 band: 57 of 57 band presses in the valid cells (16, 14, 13, 14).** Every one was accepted by the server, and every one was a Ball snap: 8 to 44 studs between the Ball the client was still drawing (nothing was predicted, so it kept flying) and the server's answer, growing with the delay (p50 16.9, 26.1, 32.4 studs at 0, 60 and 100; 28.0 on the inherited profile). The client reach is 8 and the server's limit 10, so the Ball moved on the answer, about a round trip after the press.
- **Predicted Strikes never snapped:** 195 of 195 accepted, snap at most 3.4 studs, none at 5 or more.
- So in this fixture a striker saw a Ball snap on **57 of 252 presses (23%), and on all of the presses made in the band**; none on a press inside the client's reach. The 23% comes from the mix (about a quarter of the presses were aimed at the band), not from play; the finding is the conditional.
- **The band's upper part was not reached in the valid cells.** The farthest press was 9.12 studs at the client. The discarded first 0 ms run below did reach 9.4 to 9.9.

**Excluded and discarded runs.**
- **Match restarts.** Twice (60 label and inherited) a new Match began just before the cell: the runner skipped 5 trials while the Court clock was under 5 s, and excluded 1 more request judged across the restart (`NotLaunched`, request 374; and a `Struck`, request 545). Included in none of the numbers above.
- **First 0 ms run, planner lead too small (discarded).** The planner did not lead the walking owner for the server copy's 0.17 s lag, so the Ball arrived about 3 studs to the side of the owner. Its 66 requests: 59 accepted, 7 refused, all `OutOfRange`, all in the band: client distance 9.38 to 9.87 studs, the server's 10.00 to 10.47 against the limit of 10, `Correct` of only 0.5 to 2.6 studs, so nothing visible to snap. The valid cells (which reached 9.12 studs) accepted every band press, so the server's edge appears to fall at about 9.4 studs at the client: a press a little beyond it is refused with nothing on screen to snap. That edge is read from two small samples and one fixture geometry, and I did not check whether the discarded run also accepted presses above 9.38.
- **Second 0 ms run, a Match restart (discarded).** The first 5 of its requests fell on a Match restart (the Court clock was reset to 0 and the owner was moved to the spawn): request 237 `StaleContext` (predicted, 3.8 studs, no answer to snap to), 238 `Unreachable` (predicted; claim gap 6.51 studs against 4.4, the server's copy having moved to the spawn; `Correct` of 8.4 studs, rawError 10.7), 239 `NotLaunched`, and 240 and 241 `OutOfRange` (client distance 38.4 and 14.5; the first came with a 33.2-stud `Correct`). The next 61 were clean. This matches the 12-stud `StaleContext` snap of the slice 7 playtest: a Strike pressed across a round or Match change is refused, and a predicted one snaps. Five in a row is one event, not a rate.

**What this does and does not say.**
- The slice 7 human sessions saw an `Unreachable` at the 100 label (claim gap 6.36 studs, a 28-stud snap). It was **not reproduced**: no scripted walking Strike at any label was refused for reach. The walking-allowance hypothesis of that entry stays unconfirmed; what was found is that a steady full-speed walk keeps the claim gap at about 2.7 studs of the 4.4, at every label. What a human adds (real input, direction changes, a stall in the owner's replication) was not scripted.
- In this fixture the striker's snaps come from the 8 to 10 band, which is where the client does not predict and the server accepts. The refusal of a predicted hit appeared only across a Match restart.
- The Ball struck in this fixture flies at 40 studs/s and is hit from the side; head-on Balls, faster Balls, a Ball racing an opponent's Strike, and a Power Burst were not run.

**Not measured.** A human walking owner; the poor profile (150 ms, 100 ms jitter, 0.5% loss); a spike in the owner's replication; the band from 9.2 to 10 studs in the valid cells; Strikes while dashing; an opponent's Strike racing the owner's; the observer's view of these Strikes. The profile and the runtime-only helpers (walker, recorders, RemoteEvent, `_G` tables) were removed or restored; the playtest is still running at the inherited profile.

## 2026-12-11: Slice 7 human feel playtest of the ball interaction review (session script; verdicts pending)

Slice 7 of the [ball interaction review](architecture.md#order-files-and-tiers). The developer plays client 1 (the owner) and gives verdicts in their own words. The agent drives client 2 (the observer), the network profiles and the trace. No source change, no tuning. Verdicts below stay blank until given; nothing here claims the feel is accepted.

**Setup.**
- Studio is Wreck Ball, place `130614782331682`, with Rojo applying (`queuedReleaseAim` and `_GetSampleClock` found in Studio).
- Two-client multiplayer playtest in the Breakthrough FFA preset (2 Players minimum).
- At runtime only, on the playtest server and not saved: `Breakthrough.HitsPerPanel` raised to 60 so a Match lasts the session, and the `StrikeTrace` attribute switched on so each verdict can be matched to numbers.
- Profiles, in order: 0 ms label, 60 ms label, 100 ms label, poor (150 ms, 100 ms jitter, 0.5% loss each way), then the inherited profile (out 55/30/0.5%, in 60/20/0.4%). The profile is restored to the inherited one at the end.
- Scripted runs were at about 15 fps; note the frame rate you actually see.

**Scenarios.** Per scenario, say what you saw: instant or late, smooth or a snap, and whether you would call it a bug. Run each at least 5 times per profile where it makes sense.

| # | Question | Scenario | Look for |
| --- | --- | --- | --- |
| A1 | 1 Owner freeze | Press Q (Power Burst) as the Ball approaches, within about 4 studs | Does the Ball stop at once? Does the move onto the held spot (about 1 stud) read as a snap? |
| A2 | 1 Owner freeze | Press Q as the Ball leaves, 3 to 5 studs behind you | The same, and whether the capture succeeds (the old rule refused these) |
| A3 | 1 Owner freeze | Press Q while the observer's Strike is arriving, and when out of reach | A refused freeze: does the Ball rolling back and flying on read badly? |
| B1 | 2 Owner release | Capture, then Strike after about 0.5 s | Does the Ball leave on the press? Any pop or snap on the server's answer? |
| B2 | 2 Owner release | Capture, wait, Strike at about 0.9 to 1.0 s | The refused release near the expiry: how large and how ugly is the slide back? (Scripted: up to 19 studs in one frame at 15 fps) |
| B3 | 2 Owner release | Capture, then let the hold expire without pressing | Does the expiry `Resume` read as a jump? |
| B4 | 2 Owner release | Release while at the paddle's limit of reach, and while walking or dashing | Walking and dashing were never scripted |
| C1 | 3 Observer pull-back | Client 2 captures; the developer watches from client 1 | Does the Ball's pull back to the held spot (up to about 25 studs) read as a glitch? |
| C2 | 3 Observer release | Client 2 releases straight at, then from the side of, client 1's reach | Straight: the Ball slides. Side: it redirects. Which reads better, and does either feel unfair? |
| C3 | 3 Observer release | A release whose gap exceeds 40 studs (100 label or poor) | Slide frequency and the feel (informs `REDIRECT_MAX_GAP_STUDS`) |
| D1 | 4 Queued release | Press Q and Strike together, within about 0.1 s | One launch, a round trip late: does it feel like your press counted? |
| D2 | 4 Queued release | Same, but make the capture fail (out of reach or a pending miss) | The silent drop: confusing, or fine with the refusal notice? |
| D3 | 4 Queued release | Press Strike three or four times while pending | Only the first aim is sent. Does that feel right? |
| E1 | 5 Open calls | At the 100 label and poor profile, compare A, B and C | Is a gap over 40 studs common enough to raise the limit? Did a late release (D2b) ever feel unfair? Does D4's observer lag matter? |

**Verdicts.** To be filled in by the developer's words, one line per scenario. Traces from `tools/summarize-strike-trace.luau` follow.

| # | Profile | Verdict | Trace numbers |
| --- | --- | --- | --- |
| A1, A2, B1 | 60 ms label (client-1) | "all test passes" (the developer's words, after the capture, leaving capture and release tests) | not extracted |
| B3 | 60 ms label (client-1) | Not accepted. In the developer's words: "if you just don't hit it, it seems like a huge jump from where it should go. it should go back to initial base speed tier (launch speed) if didn't get to hit." Settled in a follow-up interview: the [expiry resume decision](architecture.md#expiry-resume-decision-2026-12-11-decided-in-the-slice-7-playtest-not-yet-built) | not extracted |
| B2 | 60 ms label (client-1) | Accepted. In the developer's words: "the slide back looks fine and acceptable" (the rollback after a refused release near the hold deadline) | not extracted |
| D2 | 60 ms label (client-1) | Not accepted as a design. The press happened out of reach, so the capture was refused and nothing registered. In the developer's words: "I think gameplay wise this would be annoying for most players. My decision would be if power strike is triggered, then it should magnetize towards the player now within a strikeable range, not very close to player center." Settled in a follow-up interview the same day (the developer also asked for a short delay before the release so opponents can anticipate it): the [capture pull and release wind-up decision](architecture.md#expiry-resume-decision-2026-12-11-decided-in-the-slice-7-playtest-not-yet-built), not yet built | not extracted |
| D1 | 60 ms label (client-1) | Accepted. In the developer's words: "works as expected with a little late and click counted" | not extracted |
| D3 | 60 ms label (client-1) | Changed. Several presses while a capture is pending should use "the last direction input", not the first. Recorded in the pull and wind-up rules | not extracted |
| B4 | 60 ms label (client-1) | Not accepted as is: "we should just make the ball magnetize towards the player's center". The pull now ends about 1.5 studs from the Player, replacing the 4-stud stop. Same decision record | not extracted |
| C1, C2 | 60 ms label (client-1 observing), straight and angled | Accepted. In the developer's words: "The pull-back and release looked fine". The agent drove client-2 (the developer cannot test with an opponent) | see below |
| C3 | 100 ms label (client-1 observing), angled | Accepted. In the developer's words: "the 100 ms release looked fine too". The scripted excess numbers below still miss the 2-stud target; the human verdict is that it reads fine | see below |
| Owner click after capture | 100 ms label (client-1 playing) | Bug reported: "the click doesn't work so it's just getting released and the ball still looks like it teleports if left unstriked". Under investigation; the agent's logs held no client-1 own-input lines for that window (the buffer dropped 616 server lines), so it is not yet reproduced or explained. The Ball teleporting at expiry is the already-decided Resume jump, [expiry resume decision](architecture.md#expiry-resume-decision-2026-12-11-decided-in-the-slice-7-playtest-not-yet-built) | not extracted |
| Owner click after capture, follow-up | 100 ms label (client-1 playing) | The click failure could not be reproduced. A different bug was seen: "I catched it, then striked, but suddenly it spawned on the opponent's goal". Not yet explained; a filtered capture of client-1's and the server's own-action trace lines was set up (runtime only) so the next occurrence can be read | pending |
| Owner rubber band after a Strike | 100 ms label (client-1 playing) | Bug reported: "rubber banded after strike and went back towards client 1 direction". The filtered capture (client-1 and server, 22 of the developer's own requests) shows every capture and release clean (capture gap 1.3 to 1.5 studs, release `rawError` 0.000, all accepted). The one odd pattern is a plain Strike pressed with the Ball 10.2 to 10.3 studs from the Player: the client did not predict it (`predict=OutOfRange`, its reach is 8) but the server accepted it (reach 10, judged at the rewound sample), so the Ball answered late; at about 0.17 s per direction. This happened twice (requests 84 and 92, drawn-to-server gaps 10.3 and 30.7 studs, settle excess 0.7 and 3.2 studs). The developer then clarified: it happened after a Power release, the Ball "went back at me, so it felt like it just rejected the whole thing", and the trail curved when it snapped back (so a jump, not a stop). That does not match the odd Strike above, so that pattern is probably not the cause. In the capture window all 4 Power releases were accepted, with no rollback and no refusal. The only refusal was a plain Strike (request 85, `OutOfRange`). Bounce and wall-hit lines were filtered out, so a bounce or wall correction after a release is not ruled out (earlier unfiltered logs show Bounce and WallHit corrections of 4 to 7 studs on the client at the 100 label). The capture now keeps those lines for 3.5 s after each release. Also note that `HitsPerPanel` was raised to 60 at runtime, so an opponent Panel bounces the Ball instead of breaking | pending |
| Owner rubber band on a normal Strike (recorded clip) | 100 ms label (client-1 playing) | The developer recorded a rubber band that "happened upon just striking normally" (a single frame: a trail runs from the owner up and away, then turns sharply back toward the owner). The matching event in the capture is request 105: the client predicted the Strike (drawn Ball 7.9 studs, reach 8) and drew the hit, but the server refused it as `Unreachable`: the claimed position was 6.36 studs from the server's position for the Player (claim (-6.59, 14.07), server (-0.24, 13.87)), over the 4.4-stud allowance. The `Correct` then moved the drawn Ball 27.99 studs in one frame (excess 26.9; drawn-to-server gap 31.6). This is a Strike refusal after movement, not a Power release. The summary line counts `Unreachable=2` for the whole session. The developer confirmed there was no dash: they were walking toward the Ball to strike. The allowance is `WalkSpeed` times the speed tolerance times `Strike.ClaimWalkSeconds` (0.25 s, about 4.4 studs), sized for lower latency; at 100 ms each way the server's copy of a walking Player lags the client's claim by about 0.4 s of walking (6.36 studs here), so a walking owner can be refused as `Unreachable` after the client has already drawn the hit. A hypothesis, consistent with the numbers but not yet confirmed. **60 ms follow-up (same session, walking strikes):** about 13 of the developer's Strikes, 2 refused, none `Unreachable` (claim gaps 1.9 and 2.2 studs against a 4.4 allowance). The snap the developer reported there ("bug") best matches request 132: a predicted Strike refused as `StaleContext` (the Court's generation had changed since the previous Strike), after which the client ignored the answer (`ignored=EarlierGenerationRequest`) and the drawn Ball moved 12.2 studs in one frame. Request 131 was a plain Strike at 8.4 studs that the client did not predict (reach 8) but the server accepted (the drawn-to-server gap was 39.6 studs, blended to an excess of 1.4). The 60 ms sample is too small to say the walking-allowance hypothesis is wrong; it only did not show up. **Second 60 ms walking run (10 Strikes, requests 133 to 142):** all 10 accepted, claim gaps 0 to 2.5 studs (allowance 4.4), 9 predicted with `rawError` 0.55 to 2.97 and excess 0.08 to 0.64 studs. The one snap the developer reported ("bug again snap") matches request 142: the Ball was 8.97 studs from the Player, past the client's 8-stud reach, so the client did not predict it (`predict=OutOfRange`), but the server accepted it (its limit is 10). The drawn Ball was 39.5 studs from the server's when the answer arrived, and the blended correction moved 10.0 studs in one frame (excess 8.6). The same pattern appeared at 100 ms (requests 84 and 92, ball 10.2 to 10.3 studs away) and at 60 ms (request 131, 8.4 studs; excess 1.4). So the recurring snap is a Strike pressed when the Ball is between the client's reach (8) and the server's limit (10): the client shows nothing, then the Ball jumps. This is separate from the `StaleContext` snap (request 132) and the `Unreachable` snap (request 105, 100 ms), which each happened once. See also the three `OutOfRange` refusals (requests 101, 108 and 120): not predicted, so only a late reaction, small corrections | pending |
| A3, E1 | pending | pending | pending |

**Opponent run, 60 ms label, scripted (2026-12-12).** The agent ran 6 captures and releases on client-2 through `PowerBurstReproHarness.runMovingTrialsAsync` (`Action=Release`, `ClickDistance=4`, `FlightSeconds=0.35`, `ReleaseDelaySeconds=0.6`) while client-1 observed. `HitsPerPanel` was raised to 60 at runtime, not saved. Both clients render at about 15 fps. A first run of 6 was lost: a new Match began after the second trial and moved the seat; two trials of it were valid and are not counted below.

- All 6 trials were accepted by the server (`Captured` then `Struck`), with every request about 0.14 s old and no rewind clamp.
- **Observer capture pull-back** (client-1's `Capture` settle): peak one-frame move 2.59 to 3.07 studs, no teleport.
- **Observer view of the Power release** (client-1's `PowerStrike` settle): the gap between the drawn held Ball and the server's Ball was 25.0 to 30.1 studs, under the 40-stud limit, so each was drawn as a blended Redirect, never a slide. Peak one-frame move 10.9 to 13.4 studs; excess beyond the Ball's own travel (`peakSpeedExcess`) 3.8 to 6.3 studs, against the 2-stud target. This matches slice 4a (excess not met at 15 fps) and is not a new regression.
- The release always aimed from client-2's fixed seat toward client-1; a release from the side was not run.
- **Side-angle run (same day).** Client-2 was rotated 40 degrees on its own client (position about (6.9, -9.1) in Court coordinates) and ran 6 more trials: all 6 accepted by the server (`Captured` then `Struck`, every request 0.14 s old, no clamp). The log buffer dropped lines and client-1's trace kept only 2 trials of this run, so the observer numbers are 2 samples, not 6: capture pull-back peak one-frame move 5.06 and 5.48 studs; release gap 28.7 and 17.7 studs (both blended Redirects), peak one-frame move 15.0 and 15.9 studs, excess 7.9 and 7.1 studs. These are larger than the straight run (pull-back 2.6 to 3.1, excess 3.8 to 6.3), but 2 samples cannot separate the angle from the 15 fps frame rate or from the human's own Strikes happening in the same Match.
- **100 ms label, angled (same day).** Client-1 was set to 100 ms each way, no jitter or loss, and client-2 ran 6 more angled trials. Client-1's trace kept all 6 (12 settles). Observer capture pull-back: peak one-frame move 1.45 to 1.79 studs in 5 trials and 4.86 in the first, which started as the profile took effect. Observer Power release: the gap between the drawn held Ball and the server's Ball was 18.7 to 19.0 studs (all blended Redirects, none slid), message age 0.17 s; peak one-frame move 14.4 to 22.1 studs and excess 12.3 to 14.0 studs against the 2-stud target. The release excess is larger than at the 60 ms label (7 to 8 studs on the 2 angled samples, 3.8 to 6.3 straight), as the extra 80 ms of round trip adds about 0.08 s times the 90 stud/s Power speed. The developer's verdict on how it looked is pending. This is a scripted number at about 15 fps; the 100 ms release was not judged for rewind clamping.
- **Not run:** an opponent's Strike racing the capture (needs a second scripted press at a precise moment), the poor profile, and a human verdict on the 100 ms run.

## 2026-12-11: D3 queued release, verified with two scripted clients

D3 of the [ball interaction review](architecture.md#d3-record-2026-12-11-queued-release-built-verified-in-studio-with-scripted-clients): a Strike pressed while the owner's capture is pending is queued once, sent as the release on confirmation, and dropped on refusal. Scripted fixtures only; no human input, no feel verdict.

**Setup.**
- Studio verified as Wreck Ball, place `130614782331682`, universe `10782084230`, with Rojo applying (`queuedReleaseAim` found in Studio).
- Two-client multiplayer playtest in a Breakthrough Match Court, `Breakthrough.HitsPerPanel` raised to 60 at runtime (not saved). Owner (Player1, client-1) walked with a client-side `Humanoid:MoveTo` to about (0, 11.7); a server-side `MoveTo` did not move the client's character.
- The moving fixture used `Action=Release`, `ClickDistance=4`, `FlightSeconds=0.35` and `ReleaseDelaySeconds=0.03`, so the Strike press falls 0.03 s after the Q, inside the capture's round trip.
- 60 label: 60 ms each way, 0 jitter, 0 loss, on client-1. Inherited profile: out 55/30/0.5%, in 60/20/0.4%. Both clients ran at about 15 fps.
- The profile was restored to out 55 ms, 30 ms jitter, 0.5% loss; in 60 ms, 20 ms jitter, 0.4% loss, and the playtest was ended.

**Results.**

| Case | Trials | Queued | Release sent | Normal Strikes sent | Server |
| --- | --- | --- | --- | --- | --- |
| 60 label, owner at (0, 16), warm-up | 4 valid | 4 | 4, each once, predicted | 0 | Captured, Struck ×4 |
| 60 label, owner at (0, 11.7) | 10 | 10 | 10, each once, predicted | 0 | Captured, Struck ×10 |
| 60 label, capture forced to be refused (a pending miss set 0.03 s after the click) | 3 | 3 | 0 | 0 | Missed ×3; client `outcome=Refused` |
| Inherited profile | 5 | 5 | 5, each once | 0 | Captured ×5; Struck ×4, StaleContext ×1 |

Notes:
- The first two warm-up trials were refused as `NotLaunched` (fixture start, nothing queued).
- A queued release was sent about 0.25 to 0.32 s after the press, right after the provisional `outcome=Confirmed` (gap 0.92 to 0.98 studs).
- In the refused trials the server received only the capture, so the queued press was never sent and no Normal Strike followed.
- The inherited-profile `StaleContext` (request 43) was sent once and refused before any range check. The Match changed in the same minute (Match 7 to 10: the repeated releases broke Player2's Panel 2). I took it as the Court being replaced under the request, not as an input fault, but I did not isolate it. The next request was a Normal Strike on a stopped Ball in the new Match.

**Not measured.** A human press; a poor profile; a queued press while walking or dashing; a refusal other than a pending miss (`StrikeResult`, timeout); a second press while one is queued (the code ignores it, not exercised); release accuracy beyond the server's `Struck` answer.

## 2026-12-11: Slice 5 capture judged at its click, verified with two scripted clients

Slice 5 of the [ball interaction review](architecture.md#slice-5-record-2026-12-11-capture-judged-at-its-click-d1-built-verified-in-studio-with-scripted-clients) (decision D1). Scripted fixtures only; no human input, no human feel verdict.

**Setup.**
- Studio verified as Wreck Ball, place `130614782331682`, universe `10782084230`, with Rojo applying (the new `_GetSampleClock` and `predictCapture` were found in Studio).
- Two-client multiplayer playtest in a Breakthrough Match Court, with `Breakthrough.HitsPerPanel` raised to 60 at runtime on the playtest server (not saved).
- The scripted owner (Player1) was walked with `Humanoid:MoveTo` to about (0, 10.7) and later (0, 11.5) in Territory1 (x ±12, y 8 to 24). The observer (Player2) stood at (0, −16).
- The moving fixture used `Action=Capture`, `ClickDistance=4` and `FlightSeconds=0.35` at the labels. The poor profile used Speed 40 and a 0.7 s flight.
- Labels used 0 jitter and 0 loss. The poor profile was 150 ms, 100 ms jitter, 0.5% loss each way.
- Both clients rendered at about 15 fps.
- The profile was restored to out 55 ms, 30 ms jitter, 0.5% loss; in 60 ms, 20 ms jitter, 0.4% loss, and the playtest was ended.

**Runs discarded.** Two 20-trial runs at the 60 label are excluded:
- In the first, the owner stood at (0, 16), and the leaving Ball bounced off the far wall right after the click. At receipt it was only about 5 studs away, so the old receipt-time rule would have accepted it too.
- In the second, a server-side teleport of the client-owned character did not take, and the owner was still at (0, 16).
- One poor-profile run happened after the owner's character was reset to (0, 16). Its rows below are kept only for the freeze measures.

**Rules fixture** (`PowerBurstReproHarness.checkRules`): 56 of 56 checks passed, including the new click-time cases. `checkEnergy`: 24 of 24.

**Leaving captures** (the Ball has passed the owner and is moving away; pressed at 3.3 to 4.9 studs, or 5.8 to 8.5 where the rewind was clamped).

| Label (ms) | Request age (s) | Trials | Server | At the judged click (studs) | At receipt (studs) | Owner freeze | Confirm gap (studs) | Owner confirm excess | Observer peak one-frame move |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | 0.077 to 0.080 | 10 | Captured 10 | 3.5 to 4.6 | 8.0 to 9.0 | 10 frozen, 10 confirmed | 0.94 to 1.03 | 0.58 to 0.63 | 2.3 to 3.0 |
| 60 | 0.128 to 0.148 | 20 | Captured 20 | 3.7 to 4.9 | 11.0 to 12.7 | 20 / 20 | 0.89 to 1.07 | 0.56 to 0.66 | 2.2 to 2.5 |
| 100 | 0.177 to 0.184 | 20 | Captured 20 | 3.3 to 4.7 | 11.4 to 12.0 | 20 / 20 | 0.86 to 1.18 | 0.56 to 0.73 | 2.3 to 4.0 |
| Poor (Speed 40) | 0.238 to 0.307, all clamped | 12 | Captured 12 | 5.8 to 8.5 (sampled at the limit) | 9.5 to 11.0 (7 of 12 over 10) | 12 / 12 | 0.85 to 3.64 | 0.53 to 2.24 | 2.3 to 5.2 |
| Poor, owner at (0, 16), freeze only | 0.271 to 0.313, all clamped | 12 | Captured 12 | 5.7 to 6.9 | 5.6 to 6.8 | 12 / 12 | 1.41 to 2.23 | 0.86 to 1.38 | 6.0 to 7.5 |
| Inherited profile | 0.144 to 0.169 | 8 | Captured 8 | 3.6 to 4.6 | 10.6 to 11.9 | 8 / 8 | 0.87 to 1.05 | 0.54 to 0.69 | 2.1 to 3.9 |

How to read the table:
- "At receipt" is how far the Ball was at the moment the old rule judged the capture. Any value over 10 studs would have been refused before slice 5: 20 of 20 at the 60 and 100 labels, 8 of 8 on the inherited profile and 7 of 12 on the poor profile. The slice 1 baseline refused 3 of 3 and 4 of 4 in those cells.
- The confirm gap is the distance from the frozen `State` to the server's hold.
- Owner confirm excess is the confirmation's settle `peakSpeedExcess`. The owner's drawn Ball no longer jumps; slice 1 measured jumps of 3.0 to 9.3 studs at the labels.
- The observer column is the `Capture` settle's peak one-frame move during the blended pull-back. It is not a teleport, but the drawn-to-held gap itself was not logged.
- Press to the first rendered frame was 1.7 to 53 ms at about 15 fps, which is the next frame.
- In the poor cells every request was older than the 0.2 s limit. The server sampled at the limit, later than the click, so its hold was ahead of the client's freeze by the Ball's speed times the excess age. That is where the 3.64-stud gap comes from, above the 2-stud target.

**Other checks.**
- 60 label, approaching captures: 5 of 5 captured, frozen and confirmed (gap 0.93 to 1.07).
- 60 label, capture then release (4b regression): 5 of 5 captured and released (`Struck`). The release was predicted 5 of 5 with `rawError` 0.000.
- 60 label, forced refusal. The server set a pending miss just after the click, 3 times. All 3 were refused as `Missed`; the client logged `outcome=Refused` and rolled back through the Redirect. The `Correct` settle had a peak one-frame move of 4.8 to 5.5 studs, at most 1.7 beyond the Ball's own travel.
- Inherited profile, Normal Strike smoke: 3 of 3 predicted and struck, `rawError` 2.31 to 2.49 (4b's smoke: 2.16 to 2.34).
- No false freezes: none of the 92 unforced freezes in the recorded cells was refused, superseded or timed out.

**Not measured.**
- A natural refusal (a `StrikeResult` answer, a Superseded freeze, a Timeout).
- An opponent's Strike racing the capture.
- The drawn-to-held gap on the observer.
- A walking or dashing owner, a human press, a normal frame rate, and Free Battle.
- The `Resume` after an unreleased hold still jumps as before (settle excess up to 9.2 studs); slice 5 did not change it.

## 2026-12-11: Slice 4b owner release prediction and the D2 guard, verified with two scripted clients

Slice 4b of the [ball interaction review](architecture.md#slice-4b-record-2026-12-11-owner-release-prediction-and-the-d2-guard-built-verified-in-studio-with-scripted-clients). Scripted fixtures only; no human input, no human feel verdict.

**Setup.** As for slice 4a: Studio verified as Wreck Ball, place `130614782331682`, universe `10782084230`, Rojo applying (the new `predictRelease` code was found in Studio). Two-client multiplayer playtest; the scripted owner (Player1) stood at (0, 16) in a Breakthrough Match Court and aimed straight at the observer (Player2) at (0, −16). `Breakthrough.HitsPerPanel` was raised to 60 at runtime on the playtest server (not saved). The moving fixture captured the Ball and pressed Strike 0.8 s later unless stated. Labels used 0 jitter and 0 loss; the poor profile was 150 ms, 100 ms jitter, 0.5% loss each way with Speed 40 and a 0.7 s flight. Both clients rendered at about 15 fps. The profile was restored to out 55 ms, 30 ms jitter, 0.5% loss; in 60 ms, 20 ms jitter, 0.4% loss, and the playtest was ended.

**Rules fixture** (`PowerBurstReproHarness.checkRules`): 44 of 44 checks passed. The server is unchanged by 4b.

**Owner's view of their own release.** `rawError` is the equal-time distance between the predicted and server Ball on the answer; `peakSpeedExcess` is the largest one-frame drawn move beyond the Ball's own travel, over the prediction and the answer's settle.

| Label (ms) | Answer age (s) | Releases | Predicted | Server | `rawError` (studs) | Owner `peakSpeedExcess` | Peak one-frame move |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | about 0.071 | 5 | 5 | Struck 5 | 0.000 ×5 | 0.004 to 0.058 | 6.1 to 7.5 |
| 60 | about 0.137 | 8 (5 at 0.8 s, 3 at 0.95 s) | 8 | Struck 8 | 0.000 ×8 | 0.01 to 0.19 | not recorded |
| 100 | 0.172 to 0.179 | 5 | 5 | Struck 5 | 0.000 ×5 | 0.02 to 0.08 | not recorded |
| Poor (150, 100 jitter, 0.5% loss, Speed 40) | 0.26 to 0.31 | 5 | 5 | Struck 4, `StaleCapture` 1 | 1.599, 9.378 (3 outside the comparison window) | 0.005 to 0.086 | 2.7 to 7.4 |
| Inherited profile (55/30/0.5 out, 60/20/0.4 in) | 0.129 to 0.154 | 3 | 3 | Struck 3 | 0.000 ×3 | 0.016 to 0.023 | 8.1 |

The Ball now leaves the held spot on the next rendered frame after the press (19 to 34 ms from press to first moved frame in an earlier label-0 run), where before 4b it waited for the round trip and then jumped 15 to 28 studs. With the request younger than the 0.2 s rewind limit, the server's release matched the prediction exactly. On the poor profile two accepted releases were 0.30 to 0.32 s old, so the server started them at the rewind limit (`rewindClamped=true`) about 0.1 s after the predicted click; the 9.4-stud `rawError` is that lead, and the blended answer absorbed it with excess under 0.05 studs.

**D2 guard at the 60 label.**
- Press 1.05 s after capture: 3 of 3 `predict=NearExpiry`, sent unpredicted, refused `StaleCapture` as D2 requires. The expiry `Resume` applied as before (`rollback=false`, jump about 6.1 studs); the refusal's `Correct` settled with excess 0.01 to 5.2.
- Press 1.0 s after capture (the boundary: request age 0.139 s against a 0.137 s margin): 2 predicted and struck, 1 predicted and then refused. That `Resume` arrived as a rollback (`rollback=true`, jump 0); the blended slide back peaked at **19.3 studs in one frame** (excess 15.4) at 15 fps.
- Poor profile: one predicted release reached the server 0.586 s after its click (jitter or a lost packet), longer than any recent inbound age, and was refused `StaleCapture`. The expiry `Resume` rolled the prediction back (`rollback=true`); the `Correct` that followed blended in with 1.05 studs of error (peak one-frame move 2.7, excess 0.005). The slide of the `Resume` itself was not measured separately, since the `Correct` replaced its settle trace 0.17 s later.

**Observer.** At label 0 the observer redirected as in 4a (excess 3.3 to 4.6). At the 60 label it slid (peak 14 to 18 studs, excess 6 to 10): the owner aims straight at the observer, so the server Ball enters the observer's reach at once, `getRedirectDeadline` returns nil and the Ball slides by design. This is the fixture's seat geometry, not a 4b regression; a side angle would exercise the Redirect.

**Normal Strike smoke** (inherited profile): 3 of 3 predicted and struck, `rawError` 2.16 to 2.34. The Normal path changed only by passing the speed key to `redirectState` and refusing to predict during a pending release; no pre-4b figure exists for this fixture, so this is a smoke check, not a comparison.

**Not measured.** A human press, a normal frame rate, walking or dashing owners, a Tier checkpoint during the hold, the HUD `Released` cue on screen (only its code path), Free Battle, and more than 8 samples in any cell. The rollback slide needs a human verdict in slice 7.

## 2026-12-11: Slice 4a release start and observer routing, verified with two scripted clients

Slice 4a of the [ball interaction review](architecture.md#slice-4a-record-2026-12-11-server-release-start-and-observer-routing-built-verified-in-studio-with-scripted-clients). Scripted fixtures only; no human input, no human feel verdict.

**Setup.** Studio verified as Wreck Ball, place `130614782331682`, universe `10782084230`, Rojo 7.7.1 applying (confirmed by finding the new code in Studio). Two-client multiplayer playtest: the scripted owner stood still in a Breakthrough Match Court and the other client was the observer in the same Court. The Match ends after a few idle rounds, so the fixture waited for a Court holding both Players, and the playtest server raised `Breakthrough.HitsPerPanel` to 60 at runtime to keep the Match alive (not saved, no source change). Network profile set per label (jitter 0, loss 0 for 0, 60 and 100), the poor profile at 150 ms, 100 ms jitter, 0.5% loss each way with Speed 40 and a 0.7 s flight (as in slice 1). The profile was restored to out 55 ms, 30 ms jitter, 0.5% loss; in 60 ms, 20 ms jitter, 0.4% loss, and both playtests were ended. Both clients rendered at about 15 fps (0.067 s a frame), so one-frame moves are coarse.

**Rules fixture** (`PowerBurstReproHarness.checkRules`, after a fix to its new release cases that left the Court at Tier 4, whose 24-stud carry hit a wall): 44 of 44 checks passed, including "late release accepted", "release starts at its click, not at receipt", "release is carried forward from the held position to now" and "release start is clamped to the rewind limit". "Expiry restores incoming velocity" still passes, so the slice 3 gap is untouched.

**Observer's view of a release** (the other Player's Power release; `C message kind=Strike power=true`, then the `PowerStrike` settle trace). The gap is the distance from the drawn held Ball to the server's Ball at receipt (`error`). Before 4a the same event was applied unblended, so the Ball popped by about that gap in one frame (computed from the gap, not re-measured).

| Label (ms) | Observed receipt age (s) | Releases seen | Gap (studs) | Drawn how | Peak one-frame move | Peak excess one-frame move |
| --- | --- | --- | --- | --- | --- | --- |
| 0 | 0.077 | 6 settle samples, 7 messages | 13.2 to 16.1 | Within 40: Redirect, 7/7 | 3.2 to 10.0 | 4.75, 4.71, 5.28, 5.23, 1.75, 1.76 |
| 60 | 0.128 to 0.145 | 5 | 32.0 to 34.0 | Within 40: Redirect, 5/5 | 4.6 to 6.8 | 3.5 to 4.2 |
| 100 | 0.177 to 0.180 | 5 | 41.3 to 43.3 | **Over 40: slid, 5/5** | 9.2 to 16.3 | 3.0, 9.4, 9.6, 10.0, 15.1 |
| Poor (150, 100 jitter, 0.5% loss, Speed 40) | 0.228 to 0.321 | 4 of 5 logged | 35.5 to 42.7 | Within 40: 2 (Redirect); over 40: 2 (slid) | 8.6 to 12.4 | 4.3, 7.9, 9.8, 11.3 |
| Inherited profile (55/30/0.5 out, 60/20/0.4 in) | 0.136 to 0.153 | 3 | 26.0 to 27.1 | Within 40: Redirect, 3/3 | 11.9 to 14.7 | 9.3 to 9.7 |

The trace does not say which path drew a release (`blended` is true for both), so "Redirect" and "slid" above follow from the gap against the 40-stud limit, which is the code’s own test, plus the larger peaks of the slid cases.

The observer's Ball now leaves the held spot along the release line with no teleport: the largest one-frame move is 3 to 15 studs where the old unblended apply moved the drawn Ball by the whole gap (13 to 43 studs) in one frame. The target of p95 ≤ 2 studs excess was **not met**: at 15 fps the Redirect's catch-up (up to 2 times the server Ball's speed) alone adds 4 to 6 studs a frame, and excess ranged 1.75 to 15.1. That target needs a run at a normal frame rate, so no pass is claimed. Gaps above `REDIRECT_MAX_GAP_STUDS` (40) slid, as designed: every release at the 100 label (gap 41 to 43) and two of four on the poor profile. D4 predicts a gap of about 90 studs/s times both delays, so the 40-stud limit is crossed at about the 100 label for Power releases. Whether to raise it is a tuning decision, not made here.

**Server side.** Every logged release was accepted at the labels and the poor profile (4/4 at label 0 in the first run, 3/3 on the inherited profile, 4 of 5 on the poor profile). The poor profile's fifth release reached the server 0.604 s after its click (jitter) and was refused as `StaleCapture`: expiry won at receipt, as D2 requires. The poor profile also exercised the rewind clamp: requested 0.307 and 0.322 s, used 0.200 s, `rewindClamped=true`. At label 0 the first trace read `rewindClamped=true` for a 0.070 s request used as 0.053 s, because `UsedRewind` was measured from the heartbeat instead of the request; fixed to use the request's age as `TryStrike` does, confirmed on the inherited profile (`rewind=0.139 rewindClamped=false`). Three Normal Strikes on the same fixture were accepted 3/3; `TryStrike` is untouched, so this is a smoke check, not an acceptance rate.

**A cost the owner now pays until 4b.** The owner's own release is unchanged (unpredicted, capture branch), but the server's release is now earlier than receipt, so the owner's drawn Ball jumps further when it arrives: 25.5 to 28.4 studs on the inherited profile at receipt age 0.14 to 0.16 s, against 15.4 studs at the 60 label in the slice 1 baseline. The extra is about the Ball's speed times the outbound delay (D4). Slice 4b (owner prediction) is what removes it, so 4a alone should not ship to players without 4b.

**Not measured.** Walking or dashing defenders, the owner's prediction (not built), a human press, a normal frame rate, Free Battle, more than 7 samples in any cell, and the Redirect handover to a defender in reach. Trials 3 and 4 of the first label-0 run were in a new Court after the Match ended, so the observer had no view of them and they are excluded.

## 2026-12-11: Slice 1 ball interaction baseline

Approved slice 1 of the [ball interaction review](architecture.md#ball-interaction-review-05-step-5-2026-12-11-investigation-report-awaiting-developer-review) (diagnostics and baseline; implementation record in the [architecture notes](architecture.md#slice-1-record-2026-12-11-diagnostics-and-baseline-implemented)). No behavior changed.

**Setup.** Studio verified as Wreck Ball, place `130614782331682`, universe `10782084230`, Rojo 7.7.1 synced. One-client multiplayer playtest, scripted Player1 standing still in the Practice Court, Ball seeded by the new moving fixture (straight, wall-clear, 0.5 s flight at Speed 60; the poor profile used Speed 40 and 0.7 s because the Court is 40 by 50 studs). Network emulation set per label, then restored to the inherited 55 ms / 30 ms jitter / 0.5% loss out and 60 ms / 20 ms / 0.4% in; playtest ended.

**The label is not the delay.** Label 0 ms observed about 0.075 s each way (receipt ages below), so rows use observed one-way receipt age. The client rendered at about 15 fps (render step about 0.067 s), which sets the 1 to 52 ms first-feedback times below.

| Label (ms) | Observed receipt age (s) | Normal Strike, predicted | Capture, Ball approaching | Capture, Ball leaving | Release (after a capture) |
| --- | --- | --- | --- | --- | --- |
| 0 | 0.075 | 4/4 Struck; raw error 1.80 to 2.04, presented error 4.0 to 4.8 | 3/3 Captured; drawn Ball jumped 3.0 to 4.9 | 3/3 Captured (receipt distance 7 to 8, path folded by a bounce); jump 1.3 to 2.3 | 3/3 Struck; jump 8.5; hold age 0.80 s |
| 30 | 0.109 | 3/3; raw 1.8 to 1.9 | 3/3; jump 3.6 to 6.3 | 3/3 Captured at receipt distance 9 (limit 10) | 3/3 Struck; jump 11.2 |
| 60 | 0.142 | 3/3; raw 1.74 to 1.91 | 3/3; jump 8.3 to 9.3 | **0/3: OutOfRange**; receipt distance 11 to 12, click-time distance 3.5 to 4.5 | 3/3 Struck; jump 15.4 |
| 100 | 0.175 | 3/3; raw 1.98 to 2.01 | 3/3; jump 5.6 to 7.6 | **0/3: OutOfRange**; receipt distance 13, click-time 3.2 to 3.3 | 3/3 Struck; jump 18.3 |
| 150, 100 jitter, 0.5% loss (Speed 40, 0.7 s flight) | 0.225 to 0.326 | 4/4 Struck; presented error 8.3, 6.7, 3.1, 1.3 | 2 Captured (jump 7.6 to 8.3); the harness reported only 2 of 4 trials, and two presses were dropped by local gates (NoBall, NotMoving) without being matched to trials | **0/4: OutOfRange**; receipt distance 11.7 to 13.0, click-time 4.1 to 5.4 | 3 Struck (jump 26.8 to 30.8, hold age 0.73 to 0.85 s); **1 lost: the release click went out before the capture was confirmed and the server answered `BallHeld`** |

Hold expiry (Resume) jumped the drawn Ball 4.8 (0), 6.3 (30), 8.6 to 9.4 (60) and 6.6 to 7.6 (100 label) studs. Every release landed inside the hold with 0.15 to 0.27 s to spare in the poor profile. Cells have 3 or 4 trials: they show what happens, not rates or p95.

**What this establishes.**
- Causes 3 and 4 are observed: a capture of a leaving Ball is refused once the round trip carries it past the 10-stud server reach, although the press was 3 to 5 studs away; and an accepted capture, release or resume pulls the drawn Ball back about its speed times the one-way age (3 to 18 studs here, 27 to 31 on the poor profile).
- Cause 7 is observed: a release clicked before capture confirmation is lost (`BallHeld`).
- Local gates drop presses without any cue (cause 1/8): two presses in the poor-profile run sent nothing (gates NoBall and NotMoving), so two approach trials produced no request.
- The Normal Strike raw error is about 1.8 studs at every label, so it is not delay-driven. Hypothesis, untested: the client's fixed clock mapping differs from the server's by about 30 ms (client sample clock 13.050 against the server's 13.033 in one trial).

**Limits.** A stationary Player only; no walking or dashing defender and no opponent's view. The leave-case path includes one wall bounce. The poor profile used different Ball speed and flight time, so it is not comparable to the labels. Results come from my fixtures (scripted clicks, one client), not a human. The summarizer's new sections were not run on a full capture; numbers were read from Studio logs. Duplicate effects were not instrumented.

**Checks.** Selene (0 errors/warnings), StyLua, a Rojo scratch build and `git diff --check` passed. Summarizer: the legacy keys of the 2026-12-06 capture are unchanged except `PeakExcessMoveStuds` (previously 0 samples through a parser quirk, now 68); the new sections were run against a short hand-written sample only.

**Next.** The refused leaving captures and the lost early release give the data slice 5 and slice 4 were waiting on. Decisions remain with the developer.

## 2026-12-11: FFA preset back to two Players; ball interaction feel scope

**Preset.** Developer decision: FFA is last Player standing, so two Players are a valid Match; `TestMatch.MinPlayers` is 2 again (the 2026-12-09 value of 3 is superseded). Solo Practice is a Studio waiting and debugging court, not a player-facing mode. README and the [architecture record](architecture.md#studio-ffa-test-preset-2026-12-09) updated. Selene (0 errors/warnings), StyLua, a Rojo scratch build and `git diff --check` passed.

**Live verification (scripted, no network emulation, no human input).** Connected Studio verified as Wreck Ball, place `130614782331682`, universe `10782084230`; Studio source showed `MinPlayers = 2` and `StrikeOverlapPractice = false` before testing, served by the already-running Rojo 7.7.1 on port 34872. Clients were idle, so the Ball broke Panels on its own; phase times come from a playtest-only runtime wrapper on `MatchmakingStateStore.set` (no source change). Server clock seconds:

- Two clients: Match of Player1 and Player2 played to Results; Results ended at 79.0, rematch Countdown at 82.1 with both, Active at 85.1. Player1 lost the rematch (Results 99.6); client 2 then left during Results, which ended at 102.2, and Player1 stayed alone in Practice with no Match for more than 8 s.
- Four clients: Studio's staggered client startup let the first gather begin with three Players (Player4 loaded later and stayed in Practice). That Match contracted 3 to 2 (Intermission 42.4, Active 47.4) and ended in Results at 50.5. Player4, the late arrival, joined the rematch: Countdown 63.6 with all four, Active 66.6. Contraction then ran 4 to 3 (Intermission 113.3, Court 8 to 6 sides) and 3 to 2 (Intermission 121.2, 6 to 4 sides), with later eliminations quick because survivors kept their broken Panels. Results at 129.2 (Player3), back to Practice at 139.2, four-Player rematch Countdown at 142.2 on the 8-sided Court.
- No script errors on server or clients; only the existing DataStore/ProfileStore and asset-type warnings. Both playtests ended.

**Limits.** With `MinPlayers = 2` and the 3-second gather, the first Match can start before every Studio client has loaded; later rematches include everyone. Not checked: real strikes, Power Burst, Dash, human readability or feel, latency, Classic Defense, five or more clients.

**Answer to the 2026-12-07 responsiveness question.** Developer, on which Power Burst phase feels delayed: both (Q to freeze and Strike to launch), and "we need to revisit the whole ball interaction to make sure the game feels responsive, readable, and feels nice to players." Recorded as the [scope decision](wreck-ball-prediction-brief.md#scope-decision-2026-12-11-whole-ball-interaction) for the next investigation and a roadmap sub-item under 0.5 step 5. No gameplay code changed.

## 2026-12-09: Studio FFA test preset

Developer requested multi-client FFA testing with a working flow. The existing `TestMatchService` already gathers practicing Players into the Wall Defense `ArenaService` mode and returns Match players to Practice after Results. Changed only the preset: minimum three Players (back to two on 2026-12-11), Breakthrough retained, layout preview disabled, strike-overlap diagnostic fixture disabled. Assumption: this is temporary Studio testing through existing admission, not production queue or Free Battle integration. Startup and expected flow are in the [README](../README.md#current-prototype); decisions are in the [architecture record](architecture.md#studio-ffa-test-preset-2026-12-09).

Selene (zero errors/warnings), StyLua, Rojo scratch build and whitespace checks passed. Rokit shims failed to resolve their tool paths under the sandbox account; checks used the installed pinned executables directly. Selene required network access to fetch the Roblox API dump, then passed.

Connected Studio identity verified: Wreck Ball, place `130614782331682`, universe `10782084230`. Studio readback still showed the previous preset. No Rojo listener was present; started this checkout's pinned Rojo 7.7.1 server on port 34872 and requested the developer connect the Studio plugin. **Live verification pending:** confirm updated source, start four clients, observe a four-Player Countdown/Active Match, eliminate down through three and two, verify Results and automatic four-Player rematch. Also check fewer than three Players stay in Practice and late arrivals enter the next Match. No new multiplayer playtest was run against stale Studio source; existing earlier playtest results do not establish this preset's live verification. No gameplay mechanics, dependencies, publishing or roadmap marker changed.

## 2026-12-07 — Laro Land ability icon uploads and rendering

With explicit developer approval, official Studio MCP uploaded `wb_icon_ability_dash` (Image `122382183638822`) and `wb_icon_ability_power_strike` (Image `85898092760801`). Operation and asset reads verified creator group `967944501`, exact names, Image type and Approved moderation (Power Strike was initially Reviewing). Local PNG bytes were preserved. See the [asset registry](presentation/asset-registry.md).

Only the two `AbilityUiConfig.Icon` strings changed in game source. Rojo readback verified them in place `130614782331682` before a solo playtest. Both real Fusion HUD ImageLabels reported IsLoaded true. Screenshots were visually inspected on iPhone 7, iPad Pro M5 (13in), HD 1080 and Xbox presets: both illustrations fit, transparent backgrounds render, and existing dimming/borders/layout remain. This is an image rendering check, not an ability/input regression or human usability verdict. Full state sweep, Largest text, reduced motion and physical touch/controller input remain pending.

Playtest stopped and device simulation restored to default. Runtime logs showed existing ProfileStore/API-access and unrelated asset `203785492` warnings; no new icon load error was observed. StyLua, Rojo scratch build and whitespace checks passed; Selene could not fetch its Roblox API dump. No gameplay, experience publication, permission, dependency or roadmap changes; no commit or push.

## 2026-12-07: Approved shared ability HUD implemented with placeholders

Replaced the temporary Dash button/Burst card with shared Fusion slots and platform layout. Solo screenshots covered PC, phone, tablet and Xbox presets. Console runtime inspection confirmed 26 px labels and RB/X glyphs; simulated keyboard input can select keyboard layout even under a console preset. Phone circles are 72 px with 88 px targets at Dash (560,166), Power (456,62); tablet targets at (917,559) and (813,455) are also disjoint. Both names fit; touch badges are hidden. No old ability ScreenGuis remained in inspected clients.

E produced one Dash request and zero Strike inputs, with Cooldown then Ready presentation. An isolated final-source two-client Q test accepted Captured then Struck. The owner observed Pending, Active, Released, Charging and exactly one intentional fixture release. The opponent sent zero Strike inputs and never displayed its own Active state. See [retained results](traces/2026-12-07-energy/shared-hud-results.json). A later on-screen check accumulated intervening inputs, so its totals are excluded from click-isolation conclusions. No game-code error was observed; existing ProfileStore/API-access and asset-type warnings remain. Emulation was restored and playtests stopped. Selene, StyLua, Rojo build and diff checks passed.

Assumptions: this is the approved UI-only slice; existing bindings, gameplay, Energy persistence and fixed capture point remain. Native accessibility settings rejected runtime writes, so Largest text and reduced-motion toggles remain manual checks. Physical touch/controller, multi-touch, camera drags, exit transitions and human readability/feel need review on the final HUD. Production artwork, VFX and activation shake are not built. The earlier responsiveness concern remains open.

## 2026-12-07: Human Power Burst feedback, responsiveness unresolved

Developer feedback after trying the prototype: "right now it doesn't feel as responsive". They also noted that the UI needs later improvement, including VFX and camera shake when a Player triggers Burst. This records a responsiveness concern, not acceptance of the feel gate. Activation VFX/shake are future presentation work and are not implemented by this feedback entry.

The user has been asked which phase feels delayed: Q to freeze, Strike during the hold to launch, or both. The existing 60 ms-labelled fixture provides a measured baseline: input to server capture about 150 ms, server capture to client confirmation about 148 ms, total about 299 ms; release input to server decision about 150 ms and to confirmation about 300 ms. Both visual paths intentionally wait for server confirmation in the current prototype. This establishes latency in those paths, but does not yet prove which part explains the human report or whether missing presentation is the main issue. No balance, prediction, VFX or shake code changed. The next diagnostic needs to identify the reported phase before choosing a fix; capture ownership/prediction policy changes require design review.

## 2026-12-07: Activation timing spot check; human playtest opened

Solo Practice was opened for the human timing/aiming gate. Beforehand, an isolated scripted activation at the requested 60 ms each-way/20 ms jitter setting was accepted, followed by a fixture Strike scheduled 0.25 s after capture confirmation. The client recorded activation at 1796579459.125156, capture confirmation at .423813 (about 299 ms later), 0.852 s remaining in the hold, release input at .674545 and release confirmation at .974221. The server accepted Captured then Struck. This is one stationary-Ball fixture result, not a sweep, moving-ball reach test or human response-time measurement.

The zero-labelled setup overlapped ordinary swings and produced no activation; it is excluded. A second successful pair was labelled 150 ms, but the applied network settings were not retained as evidence, so it is excluded from latency conclusions. [Captured timing samples and limitations](traces/2026-12-07-energy/activation-timing.json).

Automatic release/freeze overrides were disabled, the previous network settings restored (55 ms outbound/30 ms jitter/0.5% loss, 60 ms inbound/20 ms jitter/0.4% loss), and ordinary Practice resumed. Solo play is intentionally left running for the developer. They were asked whether the hold gives enough aiming time and whether misses/corrections or controls are unclear, with input device noted. **Human verdict pending.** No balance or gameplay code changed; milestone 0.5 remains open.

## 2026-12-07: Power Burst controls and HUD

**Built and checked.** Fusion Energy/Burst card, Q and gamepad X shortcuts, on-screen activation, pending/refusal feedback and a capture-owner/countdown cue. These tests used the current game place and server-granted fixture Energy, not a human rally. Capture/release remain server-confirmed.

- Final-source two-client trials: Q produced one Captured decision (request 1); an on-screen click under the iPhone preset produced one Captured decision (request 2); gamepad X produced one Captured decision (request 3). `StrikeSent` count stayed 0 across these activation-only trials. Emulated clicks do not establish physical multi-touch behavior.
- The client recorded Waiting followed by Strike 0.9s through 0.0s and then 0/100; each recorded status fit. The owner's world cue was enabled, attached to the Ball and showed Aim + Strike plus time. The earlier transient charge label between confirmation and the hold was removed by applying the matching confirmed capture to the input HUD immediately.
- A deliberately unannounced server course change forced StaleContext (request 4). The HUD showed Try again and the server retained 100 Energy. The fixture resynced before subsequent input.
- A release scheduled too early relative to a separate input tool call was excluded: it was an ordinary Strike before capture. The corrected fixture scheduled release after the HUD confirmed the hold. X then produced Captured (request 6), followed by Struck (request 7) through the existing Strike path. The other client recorded Player1 aiming and 0.9s through 0.3s above the Ball.
- Initial phone placement overlapped Dash by 12 px. After moving it higher, iPhone 7 (665 by 373 viewport) measured Burst at (481, 71.7), size 164 by 96, with a 19.3 px vertical gap to Dash. iPad (1022 by 766) measured a 78.9 px gap. Xbox (1920 by 1077) showed the platform X glyph, a 240 by 96 card and 26 px status text. Measured status text fit on each preset.
- Multiplayer screenshot capture returned only a fallback texture and the matrix tool explicitly does not support temporary multiplayer client textures. A solo run then supplied real screenshots for iPhone 7, iPad, 1080p PC and Xbox. Burst was visually inspected as readable and clear of the movement/Dash controls. Other inherited lobby controls visible in Practice were not changed.
- Leaving the solo Practice Session disabled both PowerBurstHud and PowerBurstHold; exactly one PowerBurstHud instance existed. Emulation settings were restored and all test sessions stopped.

**Remaining.** Human timing and aiming, actual touchscreen/controller input, multi-touch, Largest text, VR and a latency sweep. No balance value changed. Existing ProfileStore/API-access and asset-type warnings appeared; no game-code error was observed in the exercised paths. Fun remains a human review gate.

## 2026-12-07: Energy verified with three Studio clients

Source presence was verified in place 80948354916226 before starting three clients. `PowerBurstReproHarness.checkEnergy()` passed 24 assertions; `checkRules()` passed 37. After an unattended opening Match finished, the fixture stopped the Ball in a fresh active three-Player Match to isolate the scripted checks. Normal Strikes and Power activation/release went through the real client remotes, with the Ball reseeded near the Player before each swing and stopped after accepted Strikes. This checks the server/client path without claiming a human rally.

| Check | Observed result |
| --- | --- |
| Four Normal Strikes from Player1 | Four Struck decisions earned 25, 50, 75, 100. The client observed the same attribute sequence. |
| Capture using earned Energy, manual release | Captured spent the meter to 0. The Power release was Struck at 120 studs/s and left Energy at 0. |
| Three more Normal Strikes | Player1 earned 25, 50, 75 again. Player2/3 were then seeded to 50/25 through the ledger for distinct retention values. |
| Eliminate Player3 through ArenaService | Session 13 remained; Court 17 changed to Court 18 (Arena2) through the real Round/intermission lifecycle. The ledger object was identical and survivors kept 75/50. Player3's entry became 0 and the client observed the attribute being cleared. |
| Eliminate Player2, leave one survivor | Player1 retained 75 with one Participant left and the Court stopped for Results. Player2's entry became 0 and its attribute cleared. |
| Results end and return to Practice | The old ledger was destroyed and returned 0. Fresh Practice Session 14 published 0. |
| Next Test Match | Session 17 used a different ledger and published 0. No Energy carried into the new Match. |

[Captured server decisions and lifetime snapshots](traces/2026-12-07-energy/studio-results.json). The proof of Results retention also came from a live server read immediately after the final elimination: one Participant, winner ledger/attribute 75, loser ledger 0, Ball stopped. Client attribute listeners confirmed survivor values and eliminated-player cleanup.

No gameplay source changed during verification. Runtime logs showed existing asset/ProfileStore warnings and ordinary match output, with no game-code error observed in these paths. The inherited network profile was left unchanged; no Energy latency sweep is claimed. Test clients were closed afterward. Human input/UI, packet-loss stress, real disconnects and an eight-client native lifecycle remain further checks; the separate local mode test covers eight-to-one ledger ownership.

## 2026-12-07: Energy ledger local checks; Studio integration pending

**Full-Match follow-up.** The developer confirmed that unspent Energy lasts through the entire Match until the last survivor wins. A second temporary Lune harness loaded the actual Wall Defense mode, LastStanding and Energy sources, with Session, engine, geometry, Court and other service boundaries simulated. It drove the real mode callbacks through 8-to-2 Court replacement and the final 2-to-1 LastStanding decision. Survivors retained 75 or 50 Energy throughout; only eliminated Participants cleared. The winner retained 75 through Results, cleared it on leaving and started a new Session empty. All 48 additional lifecycle assertions passed (64 including the ledger checks). This establishes the local ownership contract, not live Studio behavior; no gameplay change was necessary.

The actual `PowerBurstEnergy` source passed 16 checks through a temporary Lune harness with engine services, Session events, attributes and Trove mocked at the boundary. It verified 0-to-100 earning in 25-point steps, the cap, spend once, ignoring a forged display attribute, rejecting outsiders, leave/rejoin resets, Studio fixture fill, teardown and protecting a newer Session's display from old cleanup. These are ledger checks, not live multiplayer evidence.

The connected edit place (80948354916226) lacked `PowerBurstEnergy` and the Court award call, so no playtest was started against stale code. Rojo was started for this checkout on localhost:34872; the user was asked to reconnect the plugin. Studio verification remains pending: `PowerBurstReproHarness.checkEnergy()` and `.checkRules()`, real remote earning/spending, client attribute replication, 3-to-2 contraction retention, transfer from Practice to a new Match, and exit/disconnect cleanup. No fun verdict or human input test was made.

## 2026-12-06: Power Burst capture/release slice

**Scope.** Scripted Studio tests only, with two clients in the current game place (80948354916226). Live Energy earning and controls are not built. `PowerBurstReproHarness.checkRules()` runs on an isolated temporary Court; `.prepare(player)` seeds a real network trial. The existing Strike overlap practice config was enabled. Fixture Energy was granted on the server. No human feel verdict is claimed.

**Final-source rule fixture.** All 37 assertions passed (including repeated capture setup assertions): refusal without Energy, range/course checks, spend once, capture snapshot, exclusive ownership, out-of-range/invalid-aim release retaining the hold, stale id and old-input boundaries, Tier 4 release at 120, Normal return at 84, expiry winning at the deadline and restoring incoming velocity/credit once, owner/character loss, pending damage committing once during a hold, a Panel change preserving the hold, Stop/Destroy and clock discontinuity cleanup. Earlier checks exposed a one-tick resume baseline issue; `_Step` now returns after a hold ends there, so motion starts on the next step.

| Network trial | Observed result |
| --- | --- |
| Zero configured delay/jitter/loss; capture, release after 0.45 s | Both clients received capture id 1, owner -1 and the same expiry, then course 5 Power Strike at Tier 0, 90 studs/s. Both sampled the held visual at zero displacement over 0.1 s, opaque gold. |
| 60 ms each way, 20 ms jitter, no loss; simultaneous contenders | Player1 captured; Player2 received BallHeld. Energy became 0 and 100 respectively. Both clients received capture and subsequent Resume at the saved 0.01 studs/s. |
| Same delayed profile; release click held locally for 1.1 s | Capture id 3 expired before the request arrived. Server returned StaleCapture; the client received Capture, Resume, then Correct with StaleCapture on the resumed course. Ball stayed at its incoming 0.01 studs/s; no late Power or Normal Strike occurred. |
| Same delayed profile; Tier 0 capture, server raises Tier to 4 and resyncs owner during hold, release after 0.45 s | Owner reconstructed the hold from Sync; both clients received course 17 at Tier 4, 120 studs/s. A preceding run measured 0.865 s remaining in the held Sync. |
| Malformed requests, duplicate and burst | NaN click time and NaN position each returned Malformed; an obsolete Court context returned StaleContext. Repeating the same request id produced no additional decision. A subsequent burst of 12 unique obsolete-context requests produced exactly 8 decisions, matching the shared per-second admission cap. |

Initial exploratory runs inherited Studio's prior profile (55 ms/30 ms jitter/0.5% loss outbound, 60 ms/20 ms jitter/0.4% loss inbound). They confirmed matching Tier 4 release events but are not labeled zero latency. Later trials explicitly set the profiles above. The playtest windows were closed after verification. Runtime logs contained existing ProfileStore/asset warnings and MCP wait-expression parsing messages; no game-code error was observed in the tested paths.

**Limits and next tests.** These establish state transitions and selected network behavior, not acceptance of mobile controls or human timing. Power release is currently unpredicted. The isolated fixture directly forces deadlines and owner loss; real disconnect/respawn and contraction during capture, all eligibility/refusal variants, historical message reordering and repeated-session resource counts still need broader Studio testing. Compare real damaging hits from Normal and Power releases, and test high latency/packet loss and moving defenders before treating E-1 to E-4 and PB-1 to PB-7 as fully covered. Energy persistence and earning belong to the next slice.

## 2026-12-06: Panel-change timing in paired Studio trials

A Panel break reproduced the same-course predicted refusal. In four trials the client predicted a Strike and the server's Ball was within 1.22 studs of the defender at the requested time. The damage commit put the geometry floor 108–112 ms later. At that floor the outgoing Ball was 10.900 studs away, beyond the 10-stud server limit. Both historical samples used the same validated striker position. The generation and course stayed the same, the rewind was within its cap, and the history sampler added no shift. All four replies were corrections. [Joined inputs, server decisions and replies](traces/2026-12-06-panel-timing/trials.jsonl)

| Seeded trial at 90 studs/s | Requests | Earlier server distance | Live server distance | Outcome |
| --- | --- | --- | --- | --- |
| One hit left, fixed delay | 7, 9 | 1.215, 1.045 | 10.900 both | Both predicted and refused |
| Two hits left, fixed delay | 8, 10 | 0.888, 1.040 | Same as earlier | Both predicted and accepted |
| One hit left, pilot network profile | 13, 15 | 0.941, 0.778 | 10.900 both | Both predicted and refused |
| Two hits left, pilot network profile | 14, 16 | 1.047, 1.045 | Same as earlier | Both predicted and accepted |
| Receipt before commit, fixed delay | 11 | 6.368 | 6.368 | Predicted and accepted |
| Click after break, fixed delay | 12 | Already after break | 17.747 | Client and server both judged out of range |

**Calibration and scope.** Six initial requests at 84 studs/s are included. Both mid-window breaking trials advanced the sample and still accepted at 9.740 studs. Increasing only the seed speed to 90 made the floor cross the range threshold. All 16 requests have one client input, one server decision and one answer to the striker. Each used a fresh two-Player Breakthrough Court and a stationary defender at spawn. Both profiles had 60 ms delay each way. The pilot profile added 20 ms jitter and 0.2% loss each way. These trials establish the mechanism for the seeded trajectory. The archived Player3 request lacks the earlier server distance, and the trials do not measure frequency in normal rallies. [Setup and replay steps](traces/2026-12-06-panel-timing/README.md)

**Implementation and cleanup.** A Studio server probe saved the pre-break Polygon and Ball history at contact, compared the requested and live samples, and forwarded each Strike to the ordinary handler. The two-client overlap fixture was disabled in the running server so Panels could break. Eight relevant edit-place modules matched the checkout. Restored the original network settings on both clients and confirmed Studio teardown. The server Output included the Studio API-access denial for DataStore writes. Selene and StyLua passed for the game source and probe, and the Rojo scratch build passed.

**Next decision.** Review whether the earliest allowable Strike time should move across the entire Court when a Panel breaks. The current rule protects committed damage and evaluates every Strike against one version of the geometry. Milestone 0.4 step 8 stays open for that review and the human rally.

## 2026-12-06: fixes A and B verified with four scripted clients

**Setup and source.** Studio MCP connected to this game's place, `80948354916226`. The edit-place sources of `CourtBallController`, `CourtInputController` and `WallDefenseConfig` exactly matched disk (normalizing CRLF); source hashes are in the [trace summary](traces/2026-12-06-ab/summary.json). Tested the existing uncommitted A/B implementation without changing gameplay code or tuning. Four clients used 60 ms delay and 20 ms jitter each way, 0.2% loss, with `StrikeTrace` and `PacingLog` on. Each stationary defender faced the drawn ball and scheduled a real `StrikeFixtureSwingAt` input every 0.6 s when it was within 6.5 studs. Clients rendered at about 15 fps (`renderDt` about 0.067 s). Matches contracted through the 4-, 3- and 2-Player Layouts and rematched; no Players were deliberately paired in practice Courts this time.

**Capture.** An initial 180 s pilot lost entries from MCP's rolling Output buffer. It is retained as [pilot.jsonl](traces/2026-12-06-ab/pilot.jsonl), with per-batch drop counts; its observations are examples, not complete rates. Repeated each defender for 180 s with a temporary `LogService.MessageOut` recorder on the server and all four clients. The measured run has 112 client inputs, 112 matching server decisions, all 112 answers, no recorder overflow, no StrikeTrace throttle drops, and no runtime errors. Median server receipt age was 0.146 s (p95 0.159, max 0.187); median client message age at input was 0.145 s. [Raw captures and reproduction details](traces/2026-12-06-ab/README.md) are saved, including the exact runtime scripts.

| Client prediction | Server outcome | Count |
| --- | --- | --- |
| Predicted | Struck | 96 |
| CourseOutOfRange | Struck, unpredicted | 9 |
| CourseOutOfRange | OutOfRange, courseRelation=Same | 4 |
| CourseOutOfRange | NoCourt during transition | 1 |
| OutOfRange | Struck, unpredicted | 1 |
| Stopped | NoCourt during transition | 1 |

**B: observed working.** All 96 predicted strikes were accepted. All four same-course range refusals had `predict=CourseOutOfRange`, rather than a false predicted hit. Example Player1 request 30: drawn distance 5.881, raw distance 14.621, Redirect gap 9.874 at age 0.217; server distance 15.218 against limit 10, refused. Conversely, nine guarded swings were still accepted through the server's wider tolerance and small timing differences. No server decision in the measured run had `courseRelation=Behind`; competing-course refusal coverage remains separate and was not established by this run. `wallClamp=0.000` on all 112 inputs.

**A: supported at sampled strike times, not a full handover/feel acceptance.** Four measured inputs had an active Redirect: ages 0.168 to 0.284 s and gaps 9.874 to 20.844 studs, with raw distances 14.621 to 17.775 (all outside the 10-stud safety boundary). No strike-time sample had an active Redirect while raw was within that boundary. The pilot also captured Player3 request 7 at age 0.567 with gap 22.291 and raw distance 25.482; B prevented its prediction. The earlier diagnosis recorded ages 0.90 and 1.13 s and gaps up to 25.4. These are different rallies and only strike-time samples: the run does not measure every Redirect's lifetime or prove a rate reduction. Large gaps remain possible away from the authoritative ball, and post-handover blends can still leave the drawn ball in reach while raw is outside it. Human visual acceptance remains open.

**Separate remaining refusal, preserved from the pilot.** Player3 request 6 predicted with raw distance 4.945 and drawn distance 4.201, no active Redirect; the server refused at distance 10.315 with `courseRelation=Same`. Client sample clock was 2.531 and server sample/evaluation clock was 2.650. The server sent the WallHit 48 ms before the click, and Player3 received it 78 ms after the click with the Strike pending. The answer logged `comparisonSkip=GeometryChanged`. The timing is consistent with a subsequent Panel break advancing `_GeometryClock`. The trace gives neither the exact break clock nor the server distance before the floor. `sampleShift=0` measures from the already-clamped sample.

**Pacing and cleanup.** Complete measured summaries include Match 40 (36.6 s, 30 Strikes), Match 45 (51.0 s, 49 Strikes), and Match 50 (27.4 s, 9 Strikes; defender shutdown overlaps this Match). Each contracted 4, 3, 2; average transition stayed 5.0 s, plus the unchanged 1.5 s launch telegraph. Tier 4 appeared in Match 35's unattended lead-in, which is not strike-at-each-Tier coverage. Restored all clients' original network settings and ended the playtest with teardown confirmed.

**Assumptions and checks.** Verification only, against stationary scripted defenders and the current source/config, with no tuning or new architecture. `selene src` (0 errors/warnings), `stylua --check src`, and a Rojo scratch build passed using the installed user toolchain outside the sandbox after sandbox tool resolution/API-dump access failed. The existing Lune trace summarizer independently agreed on prediction/decision counts; its two apparent missing replies are captured snapshotless StrikeResult answers (see the trace README). It reported accepted raw error p95 2.138 studs and max 23.466 on an unpredicted acceptance, so no general synchronization or visual-quality pass is claimed. Milestone 0.4 step 8 stays open. Still needs Studio/human work: moving and dashing defenders, focused-client handover visuals, poor latency, mobile input, and the Panel-geometry timing case.

**Next test.** Human 3- or 4-Player rally at the recorded profile: check the turn, remaining slide, and whether an unpredicted swing reads as a miss. The separate [Panel-change timing investigation](architecture.md#panel-change-timing-investigation) follows up on the pilot refusal.

## 2026-12-06: fixes A and B verification blocked (no new runtime results)

**Requested check.** Repeat the four-client scripted run after the client Redirect fixes A and B, at 60 ms latency each way with 20 ms jitter and `StrikeTrace` on. Compare `CourseOutOfRange` predictions, server `OutOfRange` refusals with `courseRelation=Same`, and `redirectGap` at strike time against the diagnosis below. Keep `courseRelation=Behind` refusals separate.

**Observed.** This Codex session exposes no Studio MCP tools, including playtest control, `set_network_profile`, script execution or trace capture. The Windows automation skill's required `node_repl` runtime is also unavailable. Studio processes are present, but that does not establish a connection to this project's place or confirm which source they run. No Studio run was started and no new traces or measurements were collected.

**Status and assumptions.** The requested verification is of the existing A and B implementation, with no new design or tuning. Existing uncommitted gameplay changes were preserved. Fixes A and B remain unverified in Studio, and milestone 0.4 step 8 remains open. No lint, formatting or build checks were run for this log-only update; those checks would not verify the runtime behavior.

**Next test.** In a session with Studio MCP connected to this game's place, confirm the synced source contains A and B, repeat the run above through the real input/prediction path (`StrikeFixtureSwingAt`), and record correlated client/server traces and sample counts here. Then obtain a human feel check; a scripted run cannot establish whether the handover looks or feels right.

## 2026-12-06: drawn-versus-simulated gap diagnosed (step 8 finding 2, scripted)

**Setup.** Studio multiplayer playtest through the MCP, 4 clients, every client at 60 ms each way with 20 ms jitter (median message age about 0.15 s), `StrikeTrace` on. Each client ran a scripted defender: it faces the drawn ball and, every 0.6 s while the ball is within 6.5 studs, sets `StrikeFixtureSwingAt`, so `CourtInputController` sends a real `RequestStrike` with prediction. The Players did not move (the defender's `MoveTo` had no effect), and after the first Match they were paired in practice Courts, two Players 2 studs apart per Court. The `C strike` trace line now logs `redirectGap` and `redirectAge`, and `wallClamp` measures only the clamp (see below).

**Cause.** The gap is the **Redirect**, not the wall clamp. When another Player's Strike arrives, `CourtBallController` keeps drawing the ball from where this client drew it and steers it onto the server's course (`view.Redirect`, see `updateRedirect`). The old `wallClamp` field was `raw + Offset - drawn`, but while a Redirect is active `getDrawnBase` returns the Redirect's position, not `State + Offset`, so that field was the Redirect gap. With the field fixed, `wallClamp` was 0.000 on every strike line, and every large gap was a Redirect: 24.3, 22.7 and 25.4 studs at 0.35 s, 17.6 at 0.70 s, 10 to 12 studs at about 0.4 s, and Redirects still running at 0.90 and 1.13 s.

**What the server judged.** The server's ball matches the client's own simulation (`raw`), not the drawn ball. On course-`Same` refusals with both lines captured: request 84 (Player 1) gap 10.6, client `rawDist` 12.9, server `dist` 13.9; request 117 (Player 2) gap 11.4, raw 10.5, server 11.9; request 127 (Player 2) gap 11.6, raw 12.4, server 11.6. All three were refused as `OutOfRange` (limit 10). The drawn ball was 4.2 to 6.5 studs from the Player, so the client predicted a hit and then slid a `Correct` back. A Redirect with `raw` still in reach (Player 2 request 125: gap 10.0, raw 5.8) was accepted.

**A second, separate cause: `courseRelation=Behind`.** About half the refusals (Player 1 requests 82, 89, 97, 99, 100, 133; Player 2 request 128) came after another Player's Strike that had already landed on the server but had not yet reached this client. Example: request 133, client raw 3.2 studs away, no Redirect, server ball 10.2 away on the newer course. This is the first strike winning, which is correct server behavior; here it is inflated by two scripted Players standing 2 studs apart and swinging at the same ball.

**Why the Redirect lasts so long.** Its initial gap is about message age times the sum of the old and new speeds (0.15 s × (84 + 84) ≈ 25 studs for a reversal at Tier speeds). `updateRedirect` re-aims at every bounce (`isBounced`) and moves `JoinAt` again, so in a small Court at 84 studs/s it seldom joins before `REDIRECT_MAX_SECONDS` (1.5 s). The 0.6 to 2× speed clamp cannot close 25 studs while both balls bounce out of phase.

**Not changed:** no tuning or behavior change. Candidate fixes are in [architecture.md](architecture.md#step-8-record-latency-validation-and-pacing-log), open finding 2. **Not run:** a real 3 to 8 Player Match with moving defenders, the poor profile, a human.

## 2026-12-06: 0.4 step 8, latency validation and pacing log (scripted, no human feel check)

**Setup.** Studio multiplayer playtest through the MCP, 4 clients (all unfocused windows on one machine), the Breakthrough Test Match gathering them into a 4-Player Match that contracted 4, 3, 2 and then rematched. `PacingLog` and `StrikeTrace` on. For the strike runs each client ran a scripted defender: it walks at the ball and, every 0.6 s while the drawn ball is within 6.5 studs, sends the real `RequestStrike` and fires `CourtInputController.StrikeSent` (so prediction runs as for a click), aiming at the middle. It is not a human: it also swings at balls that are leaving. Profiles were set on all clients with `set_network_profile`.

**Contraction, L-14 and L-15 (all profiles, about 8 Matches).** Every Match went 4, 3, 2 Players (`players=4`, `3`, `2` in the Round lines) with no new server or client errors (only the inherited DataStore and ContentId warnings). After the Matches the server held one Arena and no ball part, and a client one `CourtVisuals`. Requests made for the Court just replaced were refused as `StaleContext` or `NoCourt` (5 to 15 percent of decisions near transitions), which is the L-14 behavior. Not checked: L-9 (two eliminations close together), 5 to 8 clients.

**Speed Tiers (L-12, L-13).** In an unattended 27.5 s Round the log showed Tier 0 at 8.1 s, Tier 1 at 13.1 and 18.1 s and Tier 2 at 20.6 s; the next Round's first hit logged `tier=0`. Tiers 3 and 4 were never reached (Rounds with defenders ended in 4 to 18 s), and strike speeds on a live ball and prediction through a Tier change were not isolated.

**Pacing (log lines; scripted defenders and Panel breaks, so not human pacing).**

| Match | Players | Seconds | Rounds | First out | Avg Round | Avg hit gap | Highest Tier | Strikes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 11, nobody striking | 4 | 45.3 | 3 | 27.5 s | 11.8 s | 4.0 s | 2 | 1 |
| 16 | 4 | 31.1 | 3 | 11.2 s | 7.0 s | 5.1 s | 1 | 4 |
| 21 | 4 | 35.3 | 3 | 4.2 s | 8.4 s | 4.0 s | 1 | 20 |
| 36 | 4 | 26.6 | 3 | 3.9 s | 5.5 s | 11.6 s | 0 | 13 |
| 41 | 4 | 37.5 | 3 | 3.8 s | 9.2 s | 6.8 s | 2 | 28 |

The transition (a goal to the next Round's start) was 5.0 s every time (`IntermissionSeconds`), and the ball then rests another 1.5 s (`LaunchTelegraphSeconds`), so the ball moves again about 6.5 s after a goal against the 1 to 2 s target in L-7. Round 2 and 3 are short because Wall HP persists (a Wall already broken is a goal on the next hit, `round=3 players=2 seconds=3.1 hits=0`).

**Strike decisions by profile (server `S decision` lines; a rolling log, so counts are from the marked runs).**

| Profile | Median message age | Decisions | Struck | OutOfRange | Other |
| --- | --- | --- | --- | --- | --- |
| great (15 ms each way) | 0.096 s | 92 | 70 | 14 | 4 NotLaunched, 4 StaleContext |
| custom, 60 ms and 20 ms jitter, 0.2% loss | 0.146 s | 96 | 55 | 30 | 7 NotLaunched, 3 NoCourt, 1 StaleContext |
| poor, 150 ms and 100 ms jitter, 0.5% loss | 0.295 s (p90 0.344) | 87 | 45 | 24 | 13 StaleContext, 5 NoCourt; 69 of 87 hit the 0.2 s rewind limit |

**Finding, not diagnosed.** In the client's `[StrikeTrace] C strike` lines, the drawn ball and the client's own simulated ball (`raw`) differed by 12 to 17 studs (`wallClamp`) in runs of consecutive strikes, in more than one Layout: for example `raw=0.45,-16.91 drawn=0.47,-2.56 rawDist=8.4 drawnDist=6.0` (request 1000103). The scripted Player swung at the drawn ball, the server judged the click-time ball 10 to 17 studs away (limit 10) and refused it as `OutOfRange`, and the client slid a `Correct` of 10 to 24 studs (peak one-frame move 11 studs, request 1000070). 0.1's solo measurement was 0.5 studs. Candidate causes, none tested: the drawn position is the raw state pushed back inside the client's polygon; the scripted Player's own unconfirmed predictions overlap (it strikes every 0.6 s); four unfocused clients rendering slowly. The OutOfRange rate rose with message age (15, 31 and 28 percent), which does not separate these. A human playtest at a fixed latency would show whether a Player sees it.

**Changed:** `PacingLog` (Studio-only pacing lines, off by default), `Court:GetLastStriker`, `Diagnostics.PacingLog`. No tuning values changed (see the [step 8 record](architecture.md#step-8-record-latency-validation-and-pacing-log)).

**Next test:** the developer plays a 3 or 4 Player Match with `workspace:SetAttribute("PacingLog", true)` from the server and says whether strikes at the edge of the ring are refused and whether the transition feels too long; record the Round lines here.

## 2026-12-06 — Step 3B.2 geometry identity and course ids

Run by the agent through the Studio MCP, with network emulation on every client: outgoing 55 ms latency, 30 ms jitter, 0.5% loss; incoming 50 ms latency, 20 ms jitter, 0.4% loss. See [architecture.md](architecture.md#step-3b2--geometry-identity-and-course-ids-approved-2026-12-06).

**Solo regression.** The 3B.1 stale-context test passed 4/4 (Relaunch, Respawn, CourtSwitch, SaveBeforeMiss) in one run.

**Closed Territory, two clients.** In a two-Player Test Match the fixture broke and closed Territory2 (side 3) and printed `geometry=5 missPanels=0`. Both clients' Sync lines logged `course=1 geometry=5 missPanels=0`. The server's first contact with side 3 after the launch was a Bounce (PASS). The clients received that Bounce (course 2) 125 and 127 ms after it was sent, and logged errors of 0.59 and 1.86 studs, both blended. The later Bounces of the same idle rally logged 0.01 to 2.66 studs, so the closed side was drawn like any other wall. Stale walls would have put the Ball about 5 studs past the wall at 40 studs/s and that age, roughly 10 studs from the server's. That case was reasoned, not run as a control. No script errors were logged.

Not run: a two-Player rally with strikes checking `courseRelation`, and the outdated-event filter with a prediction pending (both need real input).

## 2026-12-06 — Step 3B.1 stale-context rejection

Ran the solo acceptance test (`workspace:SetAttribute("StrikeFixtureStaleContext", true)`, see [architecture.md](architecture.md#step-3b1--reject-a-strike-made-for-an-earlier-context)) with StrikeTrace off and Studio's network emulation on. Measured `GetNetworkPing` was about 0.12 s. Relaunch, Respawn, CourtSwitch, and SaveBeforeMiss passed, 4/4 on two consecutive runs. In a traced run, the held CourtSwitch request (age 2.65 s) returned StaleContext with only a StrikeResult and no cooldown check. The fresh click 84 ms later was accepted with a 0.145 s rewind.

Two fixture timing issues were fixed while bringing the test up. A swing scheduled only 0.12 s ahead reached the client after its time and was skipped. The save's click time was measured from `now` rather than the seeded Ball's state time, so it could land after the Miss.

A later run by the developer failed Relaunch with "the held request struck the Ball", while the held request itself returned StaleContext. The fixture had read the Strike count and Ball state when its wait loop resumed. With network emulation, the fresh click could be judged in that same gap, so its Strike was counted against the held request. Each decision now records the Strike count, Miss, Ball snapshot, and generation as it fires. After the fix, three consecutive runs passed 4/4, and a fourth passed its first three trials before its log was cut off.

Client handling of a late StaleContext answer was not checked separately in Studio; the client ignores it by RequestId. Two-client behavior was not run.

## 2026-12-06 — Step 3A request identity

**Solo tester setup.** Start a fresh two-client Test Match with network emulation. While both Players are alive and the Ball is moving, run `workspace:SetAttribute("StrikeFixtureOverlap", true)` in the Studio **Server** Command Bar. The fixture places the Players 5 studs apart on opposite sides of midcourt, seeds a nearly still Ball between them, and schedules their normal client Strike sends 80 ms apart. Leave both clients idle, including when their windows are unfocused. Look for `[StrikeFixture] Overlap scheduled`. A client should log the peer's applied Strike with a positive pending count, then clear it on its own answer. Network jitter can change which request reaches the server first. If the trace has no overlap, rerun the command during a live rally.

Two-client Studio Test Matches now start with shared Court bounds, collision disabled on the Territory barriers, and reflecting panels. Both Players can walk through midcourt, and the Ball can keep ricocheting between attempts. Set `TestMatch.StrikeOverlapPractice = false` in WallDefenseConfig to restore standard Test Match rules on restart. The overlap command also prepares its current Court for shared movement and reflection and clears queued Wall damage and goals.

A deterministic Lune run exercised the client message/input/render handlers and the server request handler and reply service with tracing disabled and simulated players and transport. Both players used request 1. Receiving the peer's Strike changed the local course and played feedback once while the local request stayed pending. The local acceptance then retired that request without repeating the predicted effect. Duplicate deliveries had no further effect. A locally out-of-range swing followed by acceptance played the hit once. Snapshotless rejection and timeout each retired the entry and triggered rate-limited Sync recovery.

On the server the two senders' first requests each reached the Court once. A repeated ID produced no additional Court call or reply. Two rapid cooldown rejections produced a private Correct and then a private StrikeResult, each naming its request and reason. A burst through request 50 stopped receiving replies at the admission limit.

**Two-client Studio capture with network emulation.** Both clients received Player1's accepted predicted request 5. Player2's request 1 was locally out of range and accepted by the server. Both clients applied its broadcast. Player2 clicked 13 ms after applying Player1's Strike, so this pair did not overlap. Player1 request 6 and Player2 request 2 each received their own private Correct with reason OutOfRange.

**Scheduled live overlap passed.** Both Players predicted request 1 and the server accepted both. The clicks were 70 ms apart, at 1796538542.138 and 1796538542.208. Player2 applied Player1’s Strike at 1796538542.438 with one local prediction pending. Player2’s own acceptance arrived 48 ms later and cleared the pending count. Both clients then observed repeated Bounce events. This also verified wall reflection. Manual midcourt traversal was not captured.

## 2026-12-06 — Step 2B client cursor checks

A deterministic Lune run drove the client controller's message, render, and strike callbacks with the production Ball simulation and a simulated clock. At 30, 60, and 120 FPS, straight flight and a ricochet stayed within 0.001 stud of the analytic position with tracing both enabled and disabled. A Bounce delivered 125 ms after contact advanced a 40 studs/s Ball by 5 studs. A render, predicted Strike, and second render at that instant added zero travel.

A 1.2 s client stall advanced the cursor by 0.5 s on its first callback. Another callback at the same instant consumed zero time, and two later frames reached the target. Additional checks covered future timestamps, a geometry change, a replayed Miss, Stop, and a Sync clearing pending prediction.

**Two-client Studio check passed with network emulation.** Both client logs show outgoing latency/jitter of 55/30 ms with 0.50% loss and incoming latency/jitter of 45/20 ms with 0.40% loss. Both clients received a Bounce at `StateTime=1796536835.906` in epoch 78, sent at `1796536835.930`. Their cursors matched their respective receipt times at the trace's millisecond precision, 157 and 170 ms after contact.

Player2 predicted requests 11–13 at their recorded click times and the server accepted all three at receipt ages of 152, 136, and 153 ms. The cursor matched receipt time for each authoritative Strike. Player2 measured presentation corrections of 2.347, 1.517, and 2.669 studs. Request 11 had 1.454 studs of equal-time raw error. Requests 12 and 13 reported `GeometryChanged` and omitted raw error. For those two requests, the server sampled 16 and 18 ms earlier on the Court clock despite using the full requested rewind. Player1 measured peer presentation corrections of 15.939, 14.521, and 31.348 studs. This verifies the live cursor targets. The corrections in this sample still vary with the course and the viewer, so it does not establish a change in typical correction size from the earlier 4G capture.

## 2026-12-06 — Step 2A server timestamp checks

A deterministic Lune run exercised the production Court, Ball simulation, and network service with a controlled clock and two in-process recipients. A Ball starting half a stud from contact at 60 studs/s hit at 8.333 ms. Both recipients got the same contact time even though the heartbeat sent the event at 400 ms. The Court advanced 250 ms, dropped 150 ms, and sent one fresh Sync per recipient after the bounce. A later ordinary heartbeat preserved its fractional tick and sent no reset. The run also checked the original-click boundary on either side of processing the stall, a subsequent accepted Strike, a replayed Miss earlier than its Strike endpoint, Correct, Stop, and the geometry-only WallBroken. Timestamps were available with tracing disabled.

**Two-client Studio check passed.** Both clients in epoch 78 received the same contact timestamps to the trace's millisecond precision.

| Event | Court state clock (s) | StateTime | SentTime | Player1 receipt | Player2 receipt |
| --- | ---: | ---: | ---: | ---: | ---: |
| Bounce | 2.779 | 1796501593.521 | 1796501593.542 | 1796501593.668 | 1796501593.681 |
| WallHit | 2.825 | 1796501593.567 | 1796501593.592 | 1796501593.717 | 1796501593.730 |

The server sent the Bounce 21 ms after contact and the WallHit 25 ms after contact. Player2 logged receipt 13 ms later for both events in estimated server time. Both contacts reported zero dropped time. The capped-stall Sync remains covered by the deterministic local run. The earlier nearly still results remain the reach control.

## 2026-12-06: Nearly still Solo Practice Strike

**Verified the server fixture.** Studio printed `[StrikeFixture] Ready` at 7.25 studs. The Ball drifted to 7.406 studs before the input. Client and server both measured 7.406 studs and used the same character position. The sampled Ball velocity was `0.00,-0.01` and there was zero presentation offset. Receipt age was 133 ms, with no rewind clamping. The client reported `OutOfRange` against 7 and the server accepted against 7.5. The response arrived about 248 ms after the click and produced 14.280 studs of presentation error and 14.413 studs of equal-time raw error.

**Reading.** This trial isolates the reach difference at the recorded precision. Both sides agreed on distance before contact and made opposite predictions because they used different thresholds. The nearly still course on the client and the redirected course on the server then diverged before the reply arrived.

**Repeat trials.** Three more seeds at 7.25 studs (requests 8–10) produced client contact distances of 7.274–7.283 studs and server distances of 7.275–7.283 studs. All three were unpredicted and accepted, with 132–134 ms receipt ages and no rewind clamping. Equal-time error was 13.256–14.056 studs and presentation error was 13.127–14.072 studs. Together with the first trial, the repeat establishes the reach-gap behavior in four seeded strikes.

**Outside-gap controls.** The 6.9-stud seed had drifted to 6.975 studs on both sides at request 12. It was predicted and accepted, with 0.057 studs of equal-time error (0.778 studs of presentation error). The 7.6-stud seed produced two inputs with matching client and server distances of 7.627 and 7.647 studs (requests 13–14). Both were unpredicted and rejected as `OutOfRange`, with zero equal-time and presentation error. All three reached the server in 132–133 ms and used their requested rewind. Together, the controls show agreement on both sides of the reach gap and isolate the threshold difference as the reason for the unpredicted acceptances in this fixture.

## 2026-12-06: Solo Practice speed observation

The developer noticed the Ball sometimes speeds up after a Strike. The current rule launches at 40 studs/s, assigns 60 studs/s on each accepted Strike (1.5 times the launch speed), and has no speed loss on ricochet. The Solo trace agrees. Before accepted request 56 the Ball was moving at about 40 studs/s. Before the next accepted request, 57, it was moving at about 60 studs/s. Their presentation errors were 0.406 and 0.405 studs, so this example shows the configured speed boost with little presentation correction. Later hits at 60 change direction while keeping the same assigned speed. Separately, a large visual correction can add several studs of movement in a frame, as seen in the 4G run below.

The captured Solo requests were regular rally strikes. There was no server sample of the nearly still seeded Ball in this capture, so the controlled reach trial remains open.

**Fixture follow-up.** The logs showed the Command Bar call to `edge()` loaded and timed out while ordinary Strikes were reaching the running server. This is consistent with separate ModuleScript state in the Command Bar, as described in the [Roblox ModuleScript reference](https://create.roblox.com/docs/reference/engine/classes/ModuleScript). The Studio server now listens for `StrikeFixtureDistance` on Workspace and runs the fixture against its live Court registry. The handler consumes the attribute so the same distance can be requested again. It waits briefly for a living Player inside their Court, chooses a clear direction, enables the trace, and prints a ready line after seeding and sending a Sync. The live fixture still needs a Studio run after this change.

## 2026-12-06: 4G two-client Strike capture

**Setup.** The developer identified the renewed playtest as Studio's 4G profile. The capture uses Player2 requests 15–19 after the gap in the same Studio windows. Exact profile settings were not recorded. The five correlated Strikes arrived in 154–173 ms and all used their requested rewind. Four were predicted and accepted, and one was accepted without prediction.

**Edge reproduction, Player2 request 19.** The client measured 7.084 studs against its 7-stud prediction reach, with zero offset and wall clamp. The server measured 7.240 against its 7.5-stud reach and accepted. The request arrived in 155 ms, and the contact samples were 4 ms apart on the Court clock. The client's presentation error was 23.052 studs. The equal-time comparison was unavailable (`GeometryChanged`). Both measured distances fall inside the difference between the two reach thresholds, so that difference can account for this result without rewind clamping. This is a second mechanism for a large unpredicted Strike correction, alongside the larger sample-time separation observed in the earlier run.

**Other observations.** Predicted acceptances had presentation errors from 0.214 to 3.501 studs. Three had comparable equal-time raw errors (0.114, 0.393 and 1.696 studs). The other client received the five Strikes 134–143 ms after send and measured 12.340–23.082 studs of presentation error. Those are peer course changes, separate from accuracy on the striking client.

**Next capture.** Seed stationary, nearly still Ball trials at distances just below 7, between 7 and 7.5, and just above 7.5. That will establish the effect of the reach difference in isolation before reviewing any change. Keep the StateTime work and the reach decision as separate steps.

## 2026-12-06: First correlated two-client Strike capture

**Observed in the running Studio server and two local clients.** Player2 request 1 was predicted at 6.294 studs, then rejected as `OutOfRange` at 7.892 studs against the server's 7.5-stud reach. The server chose the reported character position, which matched the client's logged root. The client had zero presentation offset and wall clamp. The request arrived 249 ms after input, used 200 ms of rewind, and received a correlated `Correct` after 481 ms.

**Timing evidence.** The client sampled Court clock 3.313 and the server evaluated 3.365, with no history substitution or dropped server time. The 2.082-stud difference between their sampled Ball positions matches 52 ms of motion at 40 studs/s. This verifies a timing-driven rejection in this trial. The exact simulated network settings were not captured. Presentation correction was 3.609 studs and peak excess frame movement was 1.193 studs. The equal-time comparison was unavailable. The client logged `GeometryChanged`, which can also occur when tracing begins after the client's geometry Sync, so this label alone does not prove a Wall changed.

**Follow-up in the same run.** Seven correlated decisions gave four predicted/accepted, one predicted/rejected, one unpredicted/accepted and one unpredicted/rejected. One additional input had no server decision in the captured window. Receipt ages ranged from 131 to 284 ms, with four rewinds clamped to 200 ms.

| Player / RequestId | Outcome | Receipt age | Contact, client / server | Presentation error / equal-time raw error |
| --- | --- | --- | --- | --- |
| Player2 / 4 | Unpredicted, accepted | 284 ms, clamped | 7.385 / 3.029 studs | 19.898 / 20.587 studs |
| Player1 / 8 | Predicted, accepted | 248 ms, clamped | 1.592 / 0.630 studs | 5.009 / 5.016 studs |
| Player2 / 2 | Predicted, accepted | 131 ms, unclamped | 2.247 / 2.392 studs | 1.360 / 0.356 studs |

Player2 request 4 had no visual offset at input. Its client and server Ball samples were 90 ms apart on the Court clock and about 5.4 studs apart along the incoming 60-stud/s course. The position used for contact was the same on both sides. This reproduces the large local presentation correction after an unpredicted acceptance. Player1 request 8 reproduces a smaller correction after an accepted prediction. The original pattern with an explicitly ignored Bounce and the exact original inputs remain unconfirmed. The non-striking client also saw 10.539–21.892 studs of presentation error on five confirmed peer Strikes, including three that arrived in 123–138 ms. Keep those peer observations separate from local prediction accuracy.

**Continued capture, Player2 requests 5–12.** All eight inputs now have decisions. At 135–184 ms receipt age, three predictions were accepted and two out-of-range inputs were rejected. The client and server Ball sample clocks differed by at most 10 ms. Accepted predictions showed 0.801–1.106 studs of presentation error. One had a comparable equal-time raw sample of 0.142 studs.

At 283–306 ms receipt age, all three requests used the 200 ms rewind cap. Their contact samples differed by 99–113 ms. Two predictions were accepted with presentation errors of 8.603 and 10.416 studs. The other input was unpredicted at 8.826 studs with zero presentation offset and was accepted at 3.999 studs, with 5.557 studs of presentation error. The equal-time metric was unavailable for all three. This is a comparison of observed receipt ages during live play. The network profile settings and trajectories were not held constant.

**Next capture.** Control the stationary edge distances and repeat on documented network profiles. The trace provides evidence for prioritizing the StateTime and cursor work, while the frequency of each outcome and the isolated contribution of message and render timing still need measurement.

## 2026-12-06: Step 1 correlated Strike diagnostics

**Built.** Join input, decision, state sent, client reply and claim verdict by `player` and `request`. The decision records receipt age, exact Court sample and evaluation clocks, rewind clamping, contact and result. The client records presentation error, same-Court-time raw error when comparable, and peak drawn movement above the raw simulation's movement for the same frame. All logging is Studio-only and disabled by default. The server still applies the original contact and time rules. Vary one condition at a time and capture the output from each window.

1. Start a local server and two clients. Enable tracing from the server command bar with `workspace:SetAttribute("StrikeTrace", true)`. Use a fresh Court or seed a trial so the clients get a traced Sync. Start with the baseline profile, then 150 ms latency plus 100 ms jitter each way with 0.5% loss.
2. For stationary reach trials, use a separate one-player Solo Practice playtest. Stand still and run `workspace:SetAttribute("StrikeFixtureDistance", 7.25)` in the server Command Bar. After `[StrikeFixture] Ready` and the Ball appears beside the Player, use the normal Strike input once without moving. Repeat at 6.9 and 7.6 studs. At identical positions the 7.25 case is outside client prediction but within server reach. The 7.6 case is outside both.
3. Seed an in-flight course near a neutral wall and strike before the delayed Bounce arrives. Compare an unpredicted edge strike and an in-range prediction. Capture server and both clients from one run, allowing time for final replies. Run `lune run tools/summarize-strike-trace.luau server.log client1.log client2.log`. Check outcome counts, sample coverage, rewind clamps, and reasons for missing replies or comparisons. The raw metric and presentation error use different definitions. The lettered incidents above require fresh reproduction, since the original capture had only client logs.

**Verification:** repository checks and a synthetic end-to-end summary fixture. The fixture covers all four prediction/decision outcomes, overlapping IDs from two Players, a late reply, a missing decision and duplicate captures. The two-client Studio run and live trace measurements are pending because this session had no connected Studio tool.

## 2026-12-06: Temporal synchronization trace review (no new playtest)

**Developer-supplied client trace:** click `1796495460.536` was OutOfRange at 7.684 studs versus reach 7, with raw/drawn positions equal and zero offset/clamp; a subsequent Strike logged error 21.459 and settle peak 3.063 studs/frame. Click `1796495462.902` was Predicted at 1.306 studs; a Bounce sent 165 ms before the click was ignored as PendingStrike, and a subsequent Strike logged error 2.793 and settle peak 2.088. Apparent click-to-send/response intervals were 251/about 480 ms and 234/about 466 ms.

**Limits:** there is no Correct in this excerpt, no matching server decision, and no request/striker identity on Strike messages. Acceptance of either local request is unproven; do not call them rejected strikes either. Click-to-send is not receipt age. The profile used for this excerpt was not supplied. Logged error mixes drawn position with extrapolated authoritative raw state; peaks include normal flight, so neither is an isolated synchronization metric.

**Source review:** client/server reaches are currently 7/7.5, so A is outside both at the client's sampled positions. The reach gap alone cannot explain it. Rewind is silently capped at 0.2 s; exact collision state times are lost on the wire; client stepping has no cursor. Wall damage waits 0.2 s, Goal Area elimination 0.1 s. MovementGuard/ClaimCheck replaced the old 16-stud claim clamp. These are mechanisms to measure, not measured causes of this excerpt.

**Recorded, awaiting approval:** the [current review and staged plan](architecture.md#temporal-synchronization-review-2026-12-06-proposed). First implement RequestId correlation and bounded diagnostics, preserving gameplay and all tolerances. Reproduce stationary edge/ricochet patterns under baseline and poor network profiles, including 150 ms latency plus 100 ms jitter each way and 0.5% loss; join both clients and server before classifying outcomes. Equal-time raw error needs explicit clock evidence and must be unavailable when that evidence is missing. Later timing, lifecycle, geometry and fairness changes are separate reviews.

**Changed:** documentation only. **Not run:** new Studio reproduction, human feel, multi-client/network checks; no Studio MCP was available. No gameplay behavior or milestone completion is claimed.

**Repository checks:** `selene src` (0 errors/warnings), `stylua --check src`, `rojo build default.project.json -o <scratch path>` and `git diff --check` passed. Used the Rokit-pinned executables directly because the launchers could not resolve their storage path; Selene required an unrestricted retry to obtain the Roblox API dump.

## 2026-12-05: Scripted B-1 to B-11 (0.3 step 7, partial)

**Observed (Studio multiplayer playtest, 2 clients in a Breakthrough Test Match; the server script drove scratch Courts cloned from the `ServerStorage` templates, with both real Players as participants, stepping `_Step` by hand and placing the ball; not a real connection, no human feel check). "Far owner" below is Player1; the Players' UserIds are -1 and -2.**

- **B-1:** both Players stood at Z 15 and -15 from the floor center, facing the center (look dot 1.00), health 100; one Breakthrough Court in the workspace; each client drew 3 markers, 3 Danger Zone segments and a 4-edge outline per end (see architecture.md step 6).
- **B-2, B-6:** a straight ball at Panel 2, the Far owner struck last (self-hit): the hit committed 0.2 s after the impact, only Panel 2 broke (hits left 1/0/1, colliders on/off/on), the ball had already reflected (Z velocity +40), and the striker was named.
- **B-3:** a save judged 0.1 s before a hit that reached the server 0.05 s after it: `Struck`, no commit, hits left 1, collider on. A ball into the left corner committed one hit, on Panel 1; into the right corner, one hit, on Panel 3.
- **B-4 (server rule only):** with Panel 2 broken, a ball over Panel 1 committed a hit and reflected; a ball over Panel 2 stopped at the line.
- **B-5:** the Danger Zone entry committed 0.1 s after the Miss: Eliminated with the opponent credited, round finished, ball velocity zero, `Scorer` attribute set to the opponent's UserId, character health 100. A save judged before the Miss: `Struck`, no goal, no elimination, the ball went back.
- **B-7:** mid-round with four Panels broken, a forced `CourtBallService.resync` gave client-1 one visuals folder whose six segments were lit exactly behind the server's broken Panels (and no duplicate folder).
- **B-8:** three rematches in a row: each began with 6 of 6 Panels standing, one Court in the workspace, and 750 workspace descendants every time; client-1 kept one visuals folder (25 children) and one banner gui.
- **B-9:** `leave_client` on client-2 destroyed the Breakthrough Court; client-1 was back in Solo Practice with a ball and no strip.
- **B-10 (hits per Panel 2):** after the first hit the Panel stood at 6.00 of 12 studs with its bottom on the floor, collider on, 1 hit left; after the second it was broken, collider off, transparent.
- **B-11:** on the Duel Court the Wall is one Panel (1/1), a hit at X 11 committed against it, and with 2 Lives it lowered to 6.00 studs. Solo Court: a ball reflected at the far end, was a Miss at the near end and relaunched after the delay. A real Classic Defense round (Mode flipped) was run in step 5.

**Mistakes made while testing, not bugs:** my first runs stopped before the 0.2 s hold ended (the ball hits at about 0.21 s), and my scratch Courts were first cloned from a tagged earlier clone, which already had a broken Panel. Both were rerun correctly, and the results above are the reruns.

**Not checked (needs real strikes or a human):** a Player's real strike and the strike prediction against the server on the Breakthrough Court (B-4's client half, B-3 with a real click and latency); both clients seeing the same ball and Panels at the same moment on screen; how the strip, outline, flashes and the sinking Panels look (screenshots of a play client were unavailable); touch layout; Free Battle and Arena in the Lobby; Solo Practice R-1 to R-10 by hand; a Player leaving during the Result.

**Next test:** play a Breakthrough duel yourself (two Studio clients or a friend): save a Panel hit, break a Panel and then hit through the gap, and say whether the strip and flashes read clearly.

## 2026-12-05: Unpredicted strike after a backward dash (0.2 step 9 follow-up)

**Developer feedback (their words):** "dashing backwards to hit the ball suddenly got the ball moving quickly". Client trace: `predict=OutOfRange` with the ball 7.80 studs away (reach 7.0), then a `Strike` message with error 38.8 studs, message age 0.226 s.

**Diagnosis (from the client trace and the code; the matching server `S strike` line was not available):** the server accepts up to `Radius + ServerToleranceStuds` (8.0), the client predicts up to `Radius + ClientToleranceStuds` (7.0). A strike between the two is accepted unpredicted, and a `Strike` answer is always slid in, so a 38-stud difference crosses the screen in a few frames. The rewind is capped at 0.2 s while the message age was 0.226 s, which also lets the server judge the ball about 1.5 studs later than the client saw it.

**Changed:** `Strike.ServerToleranceStuds` 2 to 1.5, so the band is 0.5 studs wide instead of 1. Client tolerance (1) is unchanged.

**Cost:** the band is also the margin that keeps a predicted strike from being refused (the config comment asks for about 1 stud). At 0.5 a predicted strike near the edge can now be refused when the client and server disagree about the ball by more than that, which shows as a `Correct` slide. The two failures trade against each other; the gap cannot be small and safe at once.

**Developer verdict (their words):** could not replicate the ball moving too quickly after a dash; "it looks okay now". The server trace was not compared, so the cause stays inferred.


## 2026-12-05: Strike position claims checked (0.2 step 9, C-11)

**Measured before the change (Studio multiplayer playtest, 2 clients in a Test Match; client-1 walked and dashed by script; its root recorded every frame on the client and on the server, times in server time):**

- **60 ms each way:** a dash or strike request arrived about 0.14 s after it was sent. The server's copy passed each point 0.16 to 0.36 s after the client did (walking, growing during the run; dashing 0.16 to 0.27 s). It changed on 27 of 60 frames, and in one dash it sat at 2.2 studs, then jumped to 11.
- **150 ms each way:** requests arrived about 0.225 s after the click. The server's copy reached the clicked position 0.39 to 0.45 s after the click, that is 0.17 to 0.23 s after the request. At arrival it was 2.7 studs short of the claim while walking, and 8.5 to 8.6 studs short 0.12 to 0.2 s into a dash.

**Changed:** the 16-stud clamp is replaced by a reach check on arrival and a later check that the server's copy passes the claim; a Player whose claim fails is judged from the server's copy for the rest of the Session. See [architecture.md](architecture.md#classic-defense-1v1-02-approved-plan-2026-12-05), Step 9, as built.

**Observed after the change (same setup, StrikeTrace on, requests fired as the controller fires them; the ball held still by `StrikeReproHarness.pin`):**

- **60 ms, standing:** an honest strike at a ball 5 studs away was `Struck`, and its claim was confirmed at once. A claim 6 studs off toward a ball 12 away was `Unreachable` (allowance 4.4). A claim 3 studs off toward a ball 10 away was `Struck` (7 from the claim), then failed 0.52 s later with the Studio warning. That Player's next strikes were judged from the server's copy (`distrusted=true`): the ball 10 away was `OutOfRange`, the ball 5 away `Struck`.
- **60 ms, moving (the other Player):** a walking strike used 3.3 of the 4.4 studs; strikes 0.12 and 0.2 s into a dash were 9.1 and 9.4 studs from the server's copy, inside allowances of 17.1 and 15.8. All three were `Struck` and confirmed 0.12 to 0.2 s later.
- **150 ms, moving:** a walking strike used 3.65 of 4.4 studs and dash strikes 9.1 of 16.9 and 9.0 of 15.3; none was `Unreachable`. Claims were confirmed 0.1 and 0.29 s later. One dash strike was `OutOfRange` because I put the ball 8.15 studs from where the client would be, not because of the claim check.
- **Lifecycle:** after the opponent was kicked and the distrusted Player went back to Solo Practice (a new Session), their strike used the claim again (`distrusted=false`). A false claim followed at once by `MovementGuard.rebase` got no verdict.
- A throwaway Lune script on `ClaimCheck` (reach, segment distance across a jump, confirm, deadline, cap) passed, apart from a test value that `Vector2`'s single precision rounds.

**Not checked:** distrust carrying across a round change inside one Match (the code keys it to the Session, which rounds share); a claim pending when the round's Court changes; jitter and packet loss; a real connection, touch and human feel.

**Next test:** play a duel with dash saves on a real connection and say whether any hit you saw was refused; StrikeTrace shows refused claims as `Unreachable`.

## 2026-12-05: Scripted C-5, C-6 and C-8 (0.2 step 8, partial)

**Observed (Studio multiplayer playtest, 2 clients; a script on the server drove scratch Courts built from the `DuelCourt` template, with both real Players as participants, stepping `_Step` by hand; not a real connection, no human feel check):** Near wall hit at clock T, defender P1 striking with `Court:TryStrike`.

- C-5, save judged before the hit (reaches the server 0.1 s after it): `Struck`, Lives stay 2, no `WallHitCommitted`.
- C-5, strike judged just after the hit: `Struck`, hit stands (Lives 1, one commit). A strike 0.25 s after the hit: `Struck` on the rebound, hit already committed, Lives 1. No strike: Lives 1, one commit.
- C-6: P1 `Struck`; P2's strike judged 0.1 s earlier: `Stale`, ball course unchanged, P1 still last striker; P2's strike at the same instant: `Struck`.
- C-8: over a minute the real Match ran 7 or more rounds in one Session; 1 `DuelCourt`, 1 ball part and about 742 workspace descendants at each of two samples, and each round alternated its first launch.

**Not checked:** two real clients striking at the same moment over a real connection (only the server rule), connection and timer leaks beyond instance counts, and the on-screen banner and credit changes noted below. Step 8 stays unticked until the developer replays those.

## 2026-12-05: Two-client Test Match, unattended (0.2 step 8, partial)

**Observed (Studio multiplayer playtest through the MCP, 2 clients, nobody struck the ball; logs and server state only, no screenshots, no human feel check):**

- C-1: both Players were paired into one Test Match on a single `DuelCourt` copy with `InCourt` true.
- C-3 / C-7: unattended, each Wall lost Lives one hit at a time, broke on the last, and the ball then reached a Goal Area; the Result named the other Player ("Player2 wins", "Player1 wins"). No server errors; characters stayed at Health 100.
- C-8: at least 4 rounds ran back to back. After the fourth, the server had 1 `DuelCourt` and 1 ball part.
- C-9: `leave_client` on client-2 destroyed the Court (0 `DuelCourt`), and client-1 stayed in Solo Practice with a ball.

**Not checked (needs real strikes or a human):** C-2 that both clients see the same ball; C-4 self-damage; C-5 save cancelling a hit; C-6 conflicting strikes; C-10 Solo Practice R-1 to R-10 and the non-Studio Lobby; Wall Lives display, camera shake and Result banner on screen; the pacing test above.

**Next test:** two real clients play rallies, with a save before a Wall hit, a late save, and a simultaneous strike.

**Developer result (human playtest, their words):** C-2, C-4, C-5 and C-10 pass; C-6 "can't check"; camera shake passes; the result banner is shown only to the losing Player. Feedback: rename "SELF-DAMAGE" to "Self Goal", but in a 1v1 credit the other Player ("X scored on you"), and credit the last striker when the ball last touched the owner's own Wall; the center text is too large and appears instantly, so ease its scale in and out.

**Changed after it (built, not replayed):**

- `ClassicDefense` credits a goal to the last striker. If that is the victim, or nobody, and there is exactly one opponent, it credits the opponent; with more opponents it stays a self goal. The credit goes to the `Scorer` attribute and the `Eliminated` signal, so the KO feed follows it.
- Banner text is "SELF GOAL" for a self goal. It is smaller (text 40, was 64) and eases in (0.7 to 1 scale with a fade, 0.35 s) and out (0.25 s), also when the round is torn down.
- Assumption: I read "assign the last player the ball hit if their wall was last hit" as the credit rule above; the striker was already tracked whatever the ball touched after. Say if you meant something else, such as crediting the last opponent striker in FFA.

**Still open:** C-6 (needs two clients striking within the same instant; the repro harness is the realistic way); step 8 stays unticked until the banner and credit are replayed.

## 2026-12-05: Pacing changes, zero bounce decay and the 1v1 aim cone (built, not yet played)

**Changed:** `Ball.BounceSpeedLoss` 5 to 0; new `Ball.MaxSpeed` 90; strikes still go out at 60; 1v1 strikes limited to a 60 degree half angle (`Strike.DuelAimHalfAngleDegrees`). Checks so far are scripted (see [architecture.md](architecture.md#projectile-pacing-and-the-1v1-aim-cone-2026-12-05-as-built)); no human feel check.

**Test to run (step 8, two clients, real strikes):**

1. Play a few rallies with the starting values. Note whether a struck ball staying at 60 for the whole rally is too fast to defend, and whether the cone makes returns feel forced or fair.
2. Repeat with `BounceSpeedLoss = 5` (the previous behavior) for the same number of rallies, and with the half angle at 75.
3. For each setting record: seconds from a strike to the next Wall hit; rallies that stall on the side walls; strikes per damaging Wall hit; whether prediction ever visibly snaps back (the cone resolves the same on both sides, so it should not).
4. Run once under Studio's network simulation to check predictions against the server's results (P-11).

**Verdict:** the developer's, once played.


## 2026-12-05: 0.1 acceptance pass (R-1 to R-10)

**Observed (Studio solo playtest through the MCP; scripted checks, no human feel check except where noted):**

- **R-1, pass:** the Player was in a Court with no other Player, queue or bot.
- **R-2, pass in simulation:** 300 random balls at strike speed, with a 0.5 s step every tenth step, made 1,077 bounces. None left the bounds and none fell below base speed. The ball's height is the configured 2.5 and is set by the client's drawing only, so it was not measured on a live ball.
- **R-3, pass:** a miss relaunched 1.02 s later (configured 1.0) and the ball moved at 40.
- **R-4, pass (developer):** after the sync changes the developer said it "feels much better and consistent" and marked the test passed.
- **R-5, pass:** an out-of-range strike, NaN time, NaN aim, infinite position, wrong types and missing arguments all left the ball unchanged (0 strikes counted). Two in-range strikes 0.05 s apart gave 1 strike.
- **R-6, pass (developer):** marked passed by the developer after playing the dash. The cooldown was not re-measured here.
- **R-7, pass (developer):** marked passed by the developer. Which devices they used was not recorded; the agent did not test touch.
- **R-8, pass on the server:** after 40 forced launches and 25 forced misses and relaunches, the Court had the same one Heartbeat connection and one listener on each signal, and the workspace held the same 409 descendants. The client had one `CourtVisuals` and one Court. Client-side timers were not counted.
- **R-9, pass (developer):** with `Practice.Enabled = false` the developer spawned in the normal Lobby, as in the arena template. Only the Lobby spawn was reported; Free Battle and a queued Arena match were not recorded. The agent's code reading, kept for reference: `PracticeService` returns before connecting anything unless `RunService:IsStudio()` and `Practice.Enabled`. `StrikeService`, `DashService`, `MovementGuard` and `CourtBallService` act only for a Player with a Court, and only practice creates one. So with the flag off nothing should reach the inherited Lobby, Free Battle or Arena. - **R-10, pass (developer):** sustaining a rally and intentionally banking a shot, marked passed by the developer.

**Not checked:** Free Battle and a queued Arena match with the flag off, the agent's own touch test for R-7, a real internet connection, and the ball's drawn height on a live client.

**Result:** R-1 to R-10 are all passed. 0.1 is ready for the developer to close.

## 2026-12-05: Edge strikes, late saves and the strike ring

**Developer traces (their sessions, about 100 to 140 ms message age; client lines only):**

1. Click `…565.543`: the client measured 9.089 studs against a reach of 9, so it did not predict. The server accepted, and the `Strike` snapped 22 studs (`blended=false`).
2. Click `…691.890` (radius now 6): the client measured 7.156 against 7 and did not predict. The server accepted. The `Strike` now blended, but the first frames still moved 6.1 studs.
3. Click `…208.188`: the client measured 6.924 against 7 and predicted. The server refused, and the `Correct` slid 25.7 studs. The developer saw it as "a sudden speed launch upon bouncing off from the wall".
4. Click `…501.055`, WiFi simulation: the client measured 4.7 studs and predicted. The server's `Miss` was stamped 0.12 s after the click and the `Correct` 16 ms later. The strike arrived just after the miss was committed and was refused by the committed-Miss barrier. The `Miss` snapped 19.9 studs.

**Reading:** the client's and server's pictures of the ball differ by up to about a stud at strike speed, so a single shared reach can go either way at its edge. Case 4 was a legal save refused by policy, not by range.

**Changed:**
- **Tolerances:** the client predicts up to `Radius + Strike.ClientToleranceStuds` (1). The server accepts up to `Radius + Strike.ServerToleranceStuds`, raised from 1 to 2. A predicted hit should never be refused. A click 1 to 2 studs outside the client's reach can still be accepted unpredicted and slide.
- **Blending:** a `Strike` now always slides, like a `Correct`. An offset above 4 studs decays with a 0.15 s time constant instead of 0.07.
- **Late saves (developer-approved):** see [architecture.md](architecture.md), item 3 of the strike synchronization findings. The client also ignores a `Miss` while a predicted strike is unanswered.
- **Strike ring:** the range indicator is a hollow outline 0.4 studs wide, not a filled disc.
- **Shift lock aims where the avatar faces** (strike, and a dash with no move input).

**Observed (Studio solo playtest through the MCP, `StrikeReproHarness.nearMiss` and `TryStrike` called directly):** a strike rewound 0.15 s, to before a miss committed 0.07 s earlier, was `Struck`. The relaunch was canceled and the ball left at 60. A strike with no rewind after the miss was `Missed`, and the relaunch stayed scheduled.

**Not checked:** the developer's feel for cases 1 to 4 after the changes; how the ring reads on mobile; the server-side `S decision` lines for these traces.

**Next test:** with the trace on and WiFi simulation, dash and strike near the wall and at the ring's edge. A `predict=Predicted` should be followed by a `Strike`, never a `Correct`.

## 2026-12-05: Directional dash, step 2 (validation and corrections)

**Built:** `RequestId` on `RequestDash`, `DashResolved` answers, a bounded server cooldown schedule, and `MovementGuard` (movement budget, Court containment, corrections). See [architecture.md](architecture.md#step-2-as-built).

**Observed (Studio solo playtest through the MCP, scripted client calls plus real keys; no human feel check):**

- **Legal play, Studio's default network (about 50 ms each way):** six scripted dashes at the cooldown in six directions plus two from the E key: all accepted, no answers, no corrections.
- **Legal play, poor profile (150 ms + 100 ms jitter each way, 0.5 percent loss):** walking in circles for 12.3 s with eight dashes at 1.52 s spacing (253 studs in all): no rejection, no correction. Death and respawn: no correction; the next dash was accepted.
- **Dash never sent (modified client):** first version not corrected at all, because walking refill paid the overdraft back during the grace time. Fixed so only a dash pays it back, with the reserve lowered to 0.25 s and the tolerance to 0.1. Then corrected, but only to 8.5 studs from the start (it returned to the last sample within budget); fixed to return to where the reserve was last full: 0.78 studs from the start.
- **Dash 0.35 s after another (cooldown):** `Rejected` arrived 0.28 s later at the default network, the dash was stopped, and the movement it had made was corrected (1.1 studs from its start), answered with `Corrected`.
- **Replayed `RequestId`:** dropped with no answer. **Teleport 60 studs through a wall:** put back (`OutOfBounds`), 0.00 studs off.

**Not checked:** how a correction looks and feels; touch and controller; two clients; a real mobile connection; a long stall while walking; the dash while the ball is in play.

**Next test:** human playtest of dashing and walking on a poor connection, watching the Output for `MovementGuard: put ... back` warnings, which would be false corrections.

## 2026-12-05: Directional dash, step 1 (client-predicted movement)

**Built:** client-run dash from a shared curve, replacing the server-created constant-speed dash (see [architecture.md](architecture.md#directional-dash-and-active-strike-window-approved-plan-2026-12-05)). Starting values: 0.3 s, peak 100, exponent 1.5 (12 studs ideal), walk handoff from 0.5, cooldown 1.5.

**Observed (Studio solo playtest through the MCP, one client at about 60 fps, scripted starts plus the real E and D keys; no human feel check):**

- **Distance:** 12.00 studs in all six directions tested, diagonals included, with a first version that summed commanded speeds reaching only 10.4. With simulated slow frames (up to about 0.1 s) the distance stayed 12.0 to 12.2, and the dash ran 0.33 to 0.44 s.
- **Hand-off to walking:** with D or W held, the ground speed fell from about 96 to 16 and stayed at 16 with no dip below walking speed. With no input it eased to 0.
- **Walls:** into each wall, the corner and diagonally, over 3 runs each: the character stayed in bounds (root overlap with the wall face up to 0.46 stud, pushed out), rose at most 0.07 stud and stayed in the Running state. Two earlier versions failed this: unlimited force threw the character up to 6.7 studs into the air at walls (fixed by the mass-scaled force limit), and the Humanoid fell down (`FallingDown`, fixed by disabling it in a Court).
- **Input:** the E key with no move input went toward the pointer, and with D held went along the move input (and into the wall, as expected). The server created no `LinearVelocity`.
- **Cleanup:** the real dash's constraint was gone 50 ms after death, and after `InCourt` was cleared mid-dash.

**Not checked:** how it feels (the developer's playtest); touch and controller (the touch button and RB fall back to the camera direction, untested); a real or simulated network (the server does not yet look at the dash); server-side cooldown and `RequestDash` behavior under latency; the dash while the ball is in play; whether 12 studs is the right distance.

**Next test:** play movement, dash responsiveness, distance, walls and the return to walking, and say what to change in the curve, distance and hand-off.

## 2026-12-05: 4G trace, a hit the client did not predict

**Developer feedback:** the speed boost is "okay for now".

**Developer trace (Studio's 4G network simulation, message age about 0.134 s):** 8 strikes; 7 were predicted and confirmed with errors of 0.07 to 0.53 studs and peak one-frame moves of 0.81 to 0.91. At click `…014.106` the client measured 9.04 studs to the ball, outside its 8-stud reach, so it did not predict. The server judges up to `Radius + ServerToleranceStuds` (9) at the click, and accepted. The Strike arrived as an unpredicted strike 27.4 studs from the drawn ball and snapped. That message's age was 0.251 s, against the usual 0.134, probably 4G jitter.

**Changed:** the client predicts up to the server's reach (radius plus tolerance, 9). The ring and arrow still show the 8-stud radius, so the last stud is invisible forgiveness. The trace's `radius=` field is now `reach=`.

**Not checked:** a Studio rerun; the developer's next 4G session.

## 2026-12-05: A strike that looked refused, and the strike speed boost

**Developer trace (their session, about 80 ms each way):** at click `…076.626` the ball was 0.4 studs from the right wall. The server had bounced it 19 ms before the click; that Bounce arrived after the click and replaced the prediction (error 4.9 studs). The server's Strike, which was **accepted**, then arrived 12 studs from the drawn ball and snapped (peak one-frame move 12.7 studs). The other five strikes in the trace had errors under 1.2 studs and peaks under 1 stud.

**Changed:**
- **Stale bounces:** the client ignores Bounce messages while a predicted strike is unanswered (forgotten after 1 s).
- **Strike speed boost (the developer's request):** a strike sends the ball at 1.25 × base (50), and each bounce takes 5 off until it is back at 40 (`Ball.StrikeSpeedMultiplier`, `Ball.BounceSpeedLoss`). It lives in `BallSimulation.step`, so server, rewind history and client prediction share it. `step` now takes the ball rules (`WallDefenseConfig.Ball`) in place of the radius.

**Observed (Studio solo playtest through the MCP):**
- **Simulation:** a 50-speed ball bounced at 45 then 40 and then missed. A corner hit slowed it once. A 40-speed ball stayed at 40.
- **Strike just before a wall, 60 ms each way, 9 strikes:** every stale Bounce was ignored, and every confirming Strike blended (errors 2.2 to 3.3 studs) instead of snapping. The peak one-frame move was 4.1 to 4.7 studs. A per-frame sample showed why: the unfocused Studio client only redrew every fourth frame (about 15 fps), so each drawn step was about 3.3 studs at 50 studs/s. The larger errors come from the same low frame rate. Settle peaks from unfocused MCP runs are not comparable with a focused session.

**Not checked:** how the boost feels; whether 50 is readable on mobile; the same strike case at a normal frame rate.

**Next test:** play with the trace on; check that strikes near a wall no longer jump, and say whether the boost feels right.

## 2026-12-05: Strike diagnostics, first measurements (sync task 1)

**Observed (Studio solo playtest through the MCP; scripted input that fires `RequestStrike` and the live `StrikeSent` signal, as a real click does; no human feel check):**

- **Trace off:** no `[StrikeTrace]` lines.
- **Parity with 7c:**
  - A claim 6 studs toward a ball 10 away was `Struck`, and the honest claim was `OutOfRange`.
  - A claim 35 studs toward a ball 30 away was clamped by 19 studs and refused as `OutOfRange` (14 from the clamped point).
  - A NaN position was `Malformed`.
  - Three runs of swings sent 0, 0.35 and 0.55 s gave Struck, Struck, Cooldown. A first run under the default playtest profile (about 50 ms delay, 20 to 30 ms jitter, 0.5% loss) gave Struck, Struck, Struck: the third request's age jumped from 0.13 to 0.28 s, so it arrived 0.35 s after the second.
- **Stationary rally, 60 ms each way:** 18 of 18 struck. Server age about 0.123 s, client message age about 0.142 s. The client's raw ball and the server's sampled ball differed by up to about 0.5 studs, the step-sized phase error expected from send-time stamps. Blend offsets at the click were under 0.41 studs.
- **Moving and dashing, 60 ms each way (9 swings, 14 dashes):** 9 of 9 struck. Twice the client's claim differed from the server's root: by 3.2 studs, and by 8.9 studs right after a dash. In the second case the ball was 14.4 studs from the server's root, so the claim is what made the strike count.
- **Late save (`StrikeReproHarness.nearMiss`, `TryStrike` called directly):** a strike judged 0.15 s back, from 3 studs before the near wall, after the miss was committed, was refused as `Missed`. This confirms the committed-Miss barrier.
- **Cooldown under jitter (30 ms delay and 60 ms jitter each way, 20 swings 0.4 s apart):** 20 of 20 struck. Arrival gaps went down to 0.368 s, and 7 of the 19 gaps were under 0.4 s. A strict 0.4 s server cooldown would have refused those; the 0.1 s slack absorbed them.
- **Simulation clock:** the Court had thrown away 1.77 s of catch-up time by the time of these runs (`dropped=`), probably at playtest start. The Court clock and server time are not a fixed offset apart.

**Not measured:** drawn-versus-simulated overlap during a large `Correct` blend (no refusal happened in the moving run, so there was no correction to swing through); the `settle` line after a `Correct`; a real connection; touch and controller.

**Reading:** with no opponents, the refusals traced so far are the late-save barrier and genuine out-of-range claims. The 16-stud claim and the 0.1 s slack are doing real work for dashes and jitter. Removing them in task 3 needs a replacement measured against these same cases.

**Next test:** the drawn-versus-simulated case (provoke a refusal, then swing during the slide), and a human session with the trace on, to classify any refusal the developer actually feels.

## 2026-12-05: Strike prediction investigation (source review; no new playtest)

**Request:** investigate remaining predicted strikes refused by the server, preserving authority and stopping before architectural implementation.

**Found by reading the current working tree:** timestamps and bounded ball-course rewind already exist. Client overlap uses a smoothed/clamped drawn point; server overlap uses historical ball state and an arrival-time root plus a claim clamped to 16 studs. Course payloads carry send time rather than their exact state time. A committed Miss blocks historical validation, old messages can replace pending predictions without request ids/revisions, and arrival jitter can still defeat the shortened server cooldown. Position allowance plus server strike range permits a historical ball center up to 25 studs from the server-observed root. These mechanisms explain possible failures; the earlier 13/14 run's single refusal remains unclassified.

**Recorded:** implementation evidence, clock/history limitations, fairness costs, native Server Authority review, diagnostics and an incremental proposal in [architecture.md](architecture.md#solo-rally-strike-synchronization-investigation-2026-12-05); reproducible profiles and acceptance cases S-1 to S-8 in [gameplay-rules.md](gameplay-rules.md#proposed-strike-synchronization-acceptance-tests). All proposed behavior remains unimplemented and awaits review. Existing developer/staged changes were preserved.

**Assumptions:** milestone 0.1; current numerical geometry and age cap are the starting point; no controller migration, full-world rollback or production publishing. Server-received root history alone cannot establish exact client character position at click time. A conservative committed-event policy will intentionally reject some late saves.

**Checks:** `selene src` (zero errors/warnings), `stylua --check src`, `rojo build default.project.json` to a temporary scratch place, and `git diff --check` passed. The installed Rokit tools could not resolve their paths inside the sandbox; rerunning the three toolchain checks outside it succeeded.

**Not checked:** no Studio MCP was connected in this session, so no new runtime measurements, profile runs, place settings inspection or human feel assessment were possible. Earlier playtest results are historical evidence, not rerun results.

**Next test, after review:** add Studio-only correlated diagnostics without changing behavior; reproduce moving/Dash strikes, correction-offset overlap, a strike immediately before Miss, and compressed cooldown arrivals. Classify every refusal before approving the temporal and movement-validation changes.

## 2026-12-05: Strikes the server refused (0.1 step 7c)

**Developer feedback (their words):** "there are moments that the client hit it for a bit so it goes toward the location, but it looks like the server rejected it so it looks like it teleported".

**Observed (Studio solo playtest through the MCP, 60 ms injected each way, before the fix):** the server's copy of the Player reached each position 0.35 to 0.38 s after the client did. That is about 6 studs while walking and up to 16 right after a dash. The client predicted a hit from its own position; the server judged the strike from the stale copy, refused it, and the resulting `Correct` was larger than 8 studs, so it skipped the blend and snapped. Two further causes are likely but not measured: the client's cooldown starts at send and the server's at arrival, and both sides decided at exactly the radius.

**Changed:** `RequestStrike` carries the client's position; `StrikeService` uses it within `Strike.MaxPositionErrorStuds` (16) of the server's copy; `Court:TryStrike` accepts `Radius + Strike.ServerToleranceStuds` (1); the server's cooldown is `CooldownSeconds - Strike.ServerCooldownSlackSeconds` (0.1); a `Correct` message always slides the ball instead of jumping. See [architecture.md](architecture.md), Strike timing.

**Decision and cost:** the 16-stud limit is the developer's choice, so a dash then strike save works. It is also how far a cheating client could stretch its reach. That is acceptable with no opponents and is a placeholder: replace it at 0.2 with a server history of each Player's position, judged at the click time.

**Checks:** `selene src`, `stylua --check src` and `rojo build` pass. In a Studio solo playtest, with the ball pinned nearly still and requests sent straight to `RequestStrike`:

- A position claimed 6 studs toward a ball 10 studs from the server's copy was accepted; the honest claim was refused.
- A claim 35 studs toward a ball 30 away was refused, because it is held to 16 studs of the server's copy.
- A NaN, infinite, string or missing position was dropped.
- Swings 0.35 s apart were both accepted; a third 0.2 s later was refused.

With 60 ms injected each way, a script walked the Player at the ball and swung whenever the client's ball was within 7.5 studs: 13 of 14 swings were struck and 1 was refused (cause not investigated).

**Not checked:** the size of the client's jump after that one refusal (the always-slide change is untested in motion); PC, touch and controller feel; a real internet connection; strikes during a real dash; the dash cooldown, which has the same send-versus-arrival difference and is unchanged.

**Next test:** walk and dash into the ball on a real connection, and say whether a hit that looked good on your screen now stays hit.

## 2026-12-05: Strike lag and the ball arrow (0.1 step 7b)

**Developer feedback (their words):** "hitting the ball kinda felt desync/lag because when the trajectory changes, the position jumps"; a strike range "with an arrow pointing at the ball" is also important.

**Observed (Studio solo playtest through the MCP, one client, no human feel check):**

- Before: after a click the client ball kept its old heading for about 0.2 s, then jumped about 9 studs onto the new course when the server's `Strike` message arrived (the harness's own round trip was about 0.18 s).
- After, with prediction, a rewinding server and blended corrections: at the harness's round trip (6 accepted strikes) and at +120 ms (3 accepted strikes), the ball turned within one frame of the click (15 to 17 ms) and the largest one-frame jump around each strike was 0.10 to 0.20 studs.
- With a 0.31 s one-way delay, past the 0.2 s rewind limit, the server refused all 4 strikes and sent `Correct`; the client ball went back. This is the intended limit, not a bug.
- Server logic, checked on a test Court driven by hand (12 cases): rewind 0 matches the old behavior; a ball that just left range is struck when rewound 0.1 s and ends on the analytic course; the rewind limit holds, and NaN or negative values count as no rewind; a ball stopped at the rewound moment is refused; a strike before the launch is taken at the launch; a miss inside the window schedules one relaunch and fires `Strike` then `Miss`; the history stays short and a later rewind follows the new course.
- The arrow was checked in a top-down screenshot: it points at the ball, white outside the range and orange inside. The first version was a speck (scaled text caps at 100 pixels, so the canvas had to shrink) and low-contrast; both were fixed.

**Changed:** `RequestStrike` carries the click's server time; `Court:TryStrike` judges the strike as of then (limit `Strike.MaxRewindSeconds` = 0.2); `Correct` message on a refusal; client prediction and blending in `CourtBallController`; the arrow in `StrikeRangeIndicator`. See [architecture.md](architecture.md), Strike timing.

**Not checked:** PC, touch and controller feel; a real internet connection with jitter and loss; strikes with the Player moving fast; whether 0.2 s of reach is fair once there are two Players.

**Next test:** play on a real connection (or `set_network_profile` yourself) and say whether a hit now reads as immediate, whether the arrow helps, and whether the reach feels too forgiving.

## 2026-12-05: Repository setup baseline (no playtest)

**Observed (command line only, no Studio playtest was run):**

- `pesde install --locked` installs every package from the committed lockfile with no changes.
- `rojo build default.project.json` succeeds.
- `selene src`: 0 errors, 0 warnings.
- `stylua --check src`: one inherited formatting issue, in `src/server/FreeBattleService.luau` (a missing space after `mapCycleTimer =`). Fixed the same day; the check is now clean.
- `luau-lsp analyze` with the Roblox type definitions reports 77 diagnostics in `src` (54 client, 23 server) and 50 in installed packages. They are Fusion type errors in the client UI (under the old solver there are 58 of the same kind) and `Remotes` children from `.model.json` files that the sourcemap does not expose. They are inherited, and not verified against Studio's own analysis.
- The inherited Lobby, Free Battle, queue and Arena flows were not exercised.

**Changed:** project identity (Rojo project name, pesde package, `.gitignore`, loading screen title), documentation, glossary, `servePlaceIds` for the new place, and the one formatting fix.

**Next test:** with Rojo connected to the Wall Defense place, play the inherited Lobby and Free Battle once with one client, to confirm the baseline before milestone 0.1.
