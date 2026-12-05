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
	if kind == "strike" then
		return "input"
	end
	-- Only the requesting client's reply counts toward that request.
	if values.viewer == nil or values.viewer ~= values.player then
		return nil
	end
	if kind == "message" and (values.kind == "Strike" or values.kind == "Correct") then
		return "reply"
	end
	if kind == "settle" and (values.after == "Strike" or values.after == "Correct") then
		return "settle"
	end
	return nil
end

assert(#process.args > 0, "Pass one or more Studio Output captures from the same run")
local requests: { [string]: Records } = {}
local lastSeen: { [string]: number } = {}
local seen: { [string]: boolean } = {}
local droppedLines = 0
local missingIds = 0

local function readRecord(line: string)
	local payload = string.match(line, "%[StrikeTrace%] (.*)")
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
		local viewer = if kind == "strike" then values.player else values.viewer
		local at = tonumber(if kind == "strike" then values.click else values.received)
		if viewer ~= nil and at ~= nil then
			lastSeen[viewer] = math.max(lastSeen[viewer] or at, at)
		end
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

for _, request in requests do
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

print(serde.encode("json", {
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
