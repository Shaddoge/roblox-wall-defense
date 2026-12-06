# Fixes A/B, Studio verification, 2026-12-06

Results and interpretation: [playtest log](../../playtest-log.md#2026-12-06-fixes-a-and-b-verified-with-four-scripted-clients).

- `server.jsonl` and `client-1.jsonl` through `client-4.jsonl`: complete measured Output captures. First line is capture metadata; each following line has synchronized server time, severity and the original message. Recorders started before defenders and stopped after every defender finished, so pacing lines also include an unattended lead-in and tail.
- `summary.json`: counts joined on `(player, request)`, every refusal with its client input, active Redirect input samples, pacing lines, drop counts and normalized source SHA-256 hashes. All 112 inputs have matching server decisions. Times/distances in trace messages are rounded to three decimals by the existing logger.
- `pilot.jsonl`: exploratory Output captures with incomplete rolling-buffer coverage. `captureBatch` records identify cumulative MCP drops. Retained to preserve the geometry-change refusal (Player3 request 6) and a longer Redirect (Player3 request 7); do not combine its request IDs or rates with the measured run.
- `setup.json`: place, checkout baseline, network settings and exact temporary defender/recorder scripts. `HEAD` alone does not identify the tested implementation: A/B and pacing changes were already uncommitted. Compare the summary's source hashes, normalizing CRLF to LF.

Reproduce in this project's dev place only:

1. Sync the recorded source/config through Rojo and confirm the place id is `80948354916226`. Start four Studio clients with practice/Test Match enabled. Keep normal Breakthrough rules and automatic contraction/rematch; this run did not seed a Ball, move Players, prepare reflecting Courts or create practice pairs.
2. Apply custom network emulation on every client: incoming/outgoing delay 60 ms, jitter 20 ms, loss 0.2%. Enable `StrikeTrace` and `PacingLog` on the server Workspace.
3. Evaluate `setup.json`'s `recorder` script on the server and each client. It captures only StrikeTrace, pacing, verification markers and errors into a bounded runtime `_G.CodexABTrace` table; it does not alter game handlers.
4. Evaluate `setup.json`'s `defender` script on each client once. It schedules the normal input path, including cooldown and prediction, and disconnects itself after 180 seconds. These defenders stand still, face the drawn Ball and swing when it comes near. Four unfocused clients rendered at about 15 fps on this machine.
5. After every `defender finished` marker, disconnect each recorder's `Connection`, retrieve its `Entries`, `Dropped`, `Started` and current server time, and save them. Join `C strike` and `S decision` on player plus request; `C message` answers must also have viewer equal to player. Keep `courseRelation=Behind` separate. Check unmatched requests and both recorder/StrikeTrace drop counts before quoting rates.
6. Restore the previous network profile and end the playtest. Temporary state and connections disappear with the runtimes. No production scripts were edited for these captures.

The historical pre-fix run had different rallies, including Players sharing practice Courts. This is a regression sample, not a controlled A-only/B-only comparison or a human feel verdict. No video or full Redirect lifetime trace was collected.

The existing `tools/summarize-strike-trace.luau` was also run against the extracted measured messages. It independently reported 96 predicted acceptances, 10 unpredicted acceptances and 6 unpredicted refusals, with no dropped records. Its reply parser only counts `Strike` and `Correct`, so it reports two missing replies: both actually arrived as `StrikeResult` with `ignored=NoView` after Court exit (Player1 requests 24 and 48). The capture has 106 Strike, 4 Correct and 2 StrikeResult answers, all matched. The tool also reports accepted raw error p95 2.138 studs and max 23.466 (Player4 request 39, an unpredicted accepted swing), and peak excess movement max 6.680; these are not a visual-quality pass. The summarizer was not changed for this verification task.
