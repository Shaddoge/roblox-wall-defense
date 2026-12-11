--!strict

-- Run with Lune and pass the server/client Output captures from one Studio run.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

type Fields = { [string]: string }
type Records = { [string]: Fields? }
type Counts = { [string]: number }

local function count(counts: Counts, key: string)
	counts[key] = (counts[key] or 0) + 1
end

local function addSample(samples: { number }, sample: number?)
	if sample ~= nil then
		table.insert(samples, sample)
	end
end

local function measure(samples: { number })
	table.sort(samples)
	local n = #samples
	return {
		Count = n,
		P50 = if n > 0 then math.round(samples[math.ceil(n * 0.50)] * 1000) / 1000 else nil,
		P95 = if n > 0 then math.round(samples[math.ceil(n * 0.95)] * 1000) / 1000 else nil,
		Max = if n > 0 then math.round(samples[n] * 1000) / 1000 else nil,
	}
end

local function sectionOf(side: string, kind: string, values: Fields): string?
	if side == "S" then
		return if kind == "decision" or kind == "sent" then kind else nil
	end
	if kind == "strike" or kind == "burst" then
		return "input"
	end
	-- Only the requesting client's reply counts toward that request.
	if values.viewer == nil or values.viewer ~= values.player then
		return nil
	end
	if kind == "feedback" then
		return "feedback"
	end
	if kind == "message" and (values.kind == "Strike" or values.kind == "Correct" or values.kind == "Capture") then
		return "reply"
	end
	if kind == "settle" and (values.after == "Strike" or values.after == "Correct") then
		return "settle"
	end
	return nil
end

-- Capture, a Power Strike release and the hold ending are applied unblended, so
-- their jump is read from every viewer's own lines, not only the requester's.
local APPLIED_KINDS: { [string]: boolean? } = { Capture = true, PowerStrike = true, Resume = true }

local function appliedLabel(values: Fields): string?
	local label = if values.kind == "Strike" and values.power == "true" then "PowerStrike" else values.kind
	return if label ~= nil and APPLIED_KINDS[label] then label else nil
end

assert(#process.args > 0, "Pass one or more Studio Output captures from the same run")
local requests: { [string]: Records } = {}
local lastSeen: { [string]: number } = {}
local seen: { [string]: boolean } = {}
local droppedLines = 0
local missingIds = 0
-- Presses the client dropped before sending, as "Action/Reason"
local localGates: Counts = {}
-- Per label, then Owner or Observer: the drawn ball's move when it was applied,
-- and the largest excess one-frame move that followed
local appliedJumps: { [string]: { [string]: { number } } } = {}
local appliedExcess: { [string]: { [string]: { number } } } = {}

local function addApplied(into: { [string]: { [string]: { number } } }, label: string, role: string, sample: number?)
	local roles = into[label] or {}
	into[label] = roles
	local samples = roles[role] or {}
	roles[role] = samples
	addSample(samples, sample)
end

local function readRecord(line: string)
	-- Captures are JSONL: stop at the closing quote so the last field stays numeric.
	local payload = string.match(line, '%[StrikeTrace%] ([^"]*)')
	if payload == nil then
		return
	end
	-- Studio may append window-specific source information to the same line.
	payload = string.match(payload, "^(.-)%s+%-%s+") or payload
	if seen[payload] then
		return
	end
	seen[payload] = true
	local side, kind = string.match(payload, "^([SC]) (%w+) ")
	if side == nil or kind == nil then
		return
	end
	local values: Fields = {}
	for key, value in string.gmatch(payload, "(%w+)=(%S+)") do
		values[key] = value
	end
	droppedLines += tonumber(values.dropped) or 0
	if side == "C" then
		local isInput = kind == "strike" or kind == "burst"
		local viewer = if isInput then values.player else values.viewer
		local at = tonumber(if isInput then values.click else values.received)
		if viewer ~= nil and at ~= nil then
			lastSeen[viewer] = math.max(lastSeen[viewer] or at, at)
		end
	end

	if side == "C" and kind == "gate" then
		count(localGates, `{values.action}/{values.reason}`)
		return
	end
	if side == "C" and kind == "message" and values.jump ~= nil then
		local label = appliedLabel(values)
		if label ~= nil then
			addApplied(
				appliedJumps,
				label,
				if values.owner == values.viewer then "Owner" else "Observer",
				tonumber(values.jump)
			)
		end
		-- The hold ending answers no request
		if values.kind == "Resume" then
			return
		end
	end
	if side == "C" and kind == "settle" and values.after ~= nil and APPLIED_KINDS[values.after] then
		local role = if values.player == nil or values.player == "-"
			then "Any"
			elseif values.player == values.viewer then "Owner"
			else "Observer"
		addApplied(appliedExcess, values.after, role, tonumber(values.peakExcessMove))
		return
	end

	local section = sectionOf(side, kind, values)
	if section == nil then
		return
	end
	local player = tonumber(values.player)
	local id = tonumber(values.request)
	if player == nil or id == nil then
		missingIds += 1
		return
	end
	local key = `{player}/{id}`
	local request = requests[key] or {}
	requests[key] = request
	assert(request[section] == nil, `Conflicting {section} records for {key}. Pass logs from one Studio run.`)
	request[section] = values
end

for _, path in process.args do
	for line in string.gmatch(fs.readFile(path), "[^\r\n]+") do
		readRecord(line)
	end
end

local outcomes: Counts = {}
local reasons: Counts = {}
local responses: Counts = {}
local comparisonSkipped: Counts = {}
local receiptAges = {}
local responseTimes = {}
local rawErrors = {}
local presentationErrors = {}
local peakExcessMoves = {}
local rewindClamped = 0
local historyShifted = 0
local sentWithoutReply = 0

-- A request without an action, as in earlier captures, is a Normal Strike
local function actionOf(request: Records): string
	local decision, input = request.decision, request.input
	return (decision and decision.action) or (input and input.action) or "Strike"
end

for _, request in requests do
	if actionOf(request) ~= "Strike" then
		continue
	end
	local input, decision, reply, settle = request.input, request.decision, request.reply, request.settle
	if input and decision then
		local prediction = if input.predict == "Predicted" then "Predicted" else "NotPredicted"
		count(outcomes, `{prediction}/{decision.result}`)
	else
		count(outcomes, "Unmatched")
	end
	if decision then
		if decision.result == "Rejected" then
			count(reasons, decision.reason)
		end
		local age = tonumber(decision.age)
		addSample(receiptAges, if age then age * 1000 else nil)
		rewindClamped += if decision.rewindClamped == "true" then 1 else 0
		historyShifted += if (tonumber(decision.sampleShift) or 0) > 0 then 1 else 0
	end
	local click = if input then tonumber(input.click) else nil
	local received = if reply then tonumber(reply.received) else nil
	if click and received then
		local response = received - click
		count(responses, if response > 1 then "LateReply" else "Replied")
		addSample(responseTimes, response * 1000)
	elseif click and input then
		local observedThrough = lastSeen[input.player] or click
		count(responses, if observedThrough >= click + 1 then "NoReplyWithinCapture" else "CaptureTooShort")
	else
		count(responses, "MissingInput")
	end
	if reply then
		if reply.comparisonSkip and reply.comparisonSkip ~= "-" then
			count(comparisonSkipped, reply.comparisonSkip)
		end
		if decision and decision.result == "Accepted" and reply.kind == "Strike" then
			addSample(rawErrors, tonumber(reply.rawError))
			addSample(presentationErrors, tonumber(reply.error))
		end
	elseif request.sent then
		sentWithoutReply += 1
	end
	if settle then
		addSample(peakExcessMoves, tonumber(settle.peakExcessMove))
	end
end

--[[
	The same joins for one action. Distances compare where the server judged the
	ball when the request arrived with where a strike would have judged it as of
	the click, against the same limit, so a capture's receipt-time check can be
	weighed against a click-time one.
]]
local function summarizeAction(action: string)
	local outcomeCounts: Counts = {}
	local reasonCounts: Counts = {}
	local responseCounts: Counts = {}
	local floors: Counts = {}
	local reachByMoment: Counts = {}
	local samples: { [string]: { number } } = {}
	local total = 0

	local function sample(name: string, value: number?)
		local list = samples[name] or {}
		samples[name] = list
		addSample(list, value)
	end

	for _, request in requests do
		if actionOf(request) ~= action then
			continue
		end
		total += 1
		local input, decision, reply, feedback, settle =
			request.input, request.decision, request.reply, request.feedback, request.settle
		if input and decision then
			count(
				outcomeCounts,
				`{if input.predict == "Predicted" then "Predicted" else "NotPredicted"}/{decision.result}`
			)
		else
			count(outcomeCounts, "Unmatched")
		end
		if input then
			sample("ClientRawDistanceStuds", tonumber(input.rawDist))
			sample("ClientDrawnDistanceStuds", tonumber(input.drawnDist))
		end
		if decision then
			if decision.result == "Rejected" then
				count(reasonCounts, decision.reason)
			end
			local age = tonumber(decision.age)
			sample("ReceiptAgeMs", if age then age * 1000 else nil)
			local receiptDistance, clickDistance, limit =
				tonumber(decision.receiptDist), tonumber(decision.dist), tonumber(decision.limit)
			sample("ServerReceiptDistanceStuds", receiptDistance)
			sample("ServerClickDistanceStuds", clickDistance)
			if receiptDistance and clickDistance and limit then
				local atReceipt, atClick = receiptDistance <= limit, clickDistance <= limit
				count(
					reachByMoment,
					if atReceipt and atClick
						then "InReachBoth"
						elseif atReceipt then "InReachAtReceiptOnly"
						elseif atClick then "InReachAtClickOnly"
						else "InReachNeither"
				)
			end
			if decision.sampleFloor and decision.sampleFloor ~= "-" then
				count(floors, decision.sampleFloor)
			end
			local holdLeft = tonumber(decision.holdLeft)
			sample(
				"HoldAgeMs",
				if tonumber(decision.holdAge) then (tonumber(decision.holdAge) :: number) * 1000 else nil
			)
			sample("HoldRemainingMs", if holdLeft then holdLeft * 1000 else nil)
			local afterCapture = tonumber(decision.clickAfterCapture)
			sample("ClickAfterCaptureMs", if afterCapture then afterCapture * 1000 else nil)
		end
		local click = if input then tonumber(input.click) else nil
		local received = if reply then tonumber(reply.received) else nil
		if click and received then
			local response = received - click
			count(responseCounts, if response > 1 then "LateReply" else "Replied")
			sample("ResponseMs", response * 1000)
		else
			count(responseCounts, if input then "NoReply" else "MissingInput")
		end
		if feedback then
			sample("FeedbackFrameMs", tonumber(feedback.frameMs))
		end
		if reply and decision and decision.result == "Accepted" then
			sample("AcceptedRawErrorStuds", tonumber(reply.rawError))
			sample("AcceptedPresentationErrorStuds", tonumber(reply.error))
			sample("AcceptedAppliedJumpStuds", tonumber(reply.jump))
		end
		if settle then
			sample("PeakExcessMoveStuds", tonumber(settle.peakExcessMove))
		end
	end

	local result: { [string]: any } = {
		Requests = total,
		Outcomes = outcomeCounts,
		RejectionReasons = reasonCounts,
		Responses = responseCounts,
		ReachByMoment = reachByMoment,
		SampleFloors = floors,
	}
	for name, list in samples do
		result[name] = measure(list)
	end
	return result
end

local function measureRoles(groups: { [string]: { [string]: { number } } })
	local result = {}
	for label, roles in groups do
		local measured = {}
		for role, list in roles do
			measured[role] = measure(list)
		end
		result[label] = measured
	end
	return result
end

print(serde.encode("json", {
	Actions = {
		Strike = summarizeAction("Strike"),
		Capture = summarizeAction("Capture"),
		Release = summarizeAction("Release"),
	},
	LocalGates = localGates,
	AppliedJumpStuds = measureRoles(appliedJumps),
	AppliedExcessMoveStuds = measureRoles(appliedExcess),
	Outcomes = outcomes,
	RejectionReasons = reasons,
	Responses = responses,
	ComparisonSkipped = comparisonSkipped,
	SentWithoutReply = sentWithoutReply,
	RewindClamped = rewindClamped,
	HistoryShifted = historyShifted,
	ReportedDroppedLines = droppedLines,
	RecordsWithoutIds = missingIds,
	ReceiptAgeMs = measure(receiptAges),
	ResponseMs = measure(responseTimes),
	AcceptedRawErrorStuds = measure(rawErrors),
	AcceptedPresentationErrorStuds = measure(presentationErrors),
	PeakExcessMoveStuds = measure(peakExcessMoves),
}, true))
