--!strict

--[[
	Checks the position a client reports with a strike, as pure math in Court
	space so it can be checked without a running game (see StrikeService and
	MovementGuard, which feed it what the server sees).

	The server's copy of a character trails the client, so a strike is judged
	from the reported position. On arrival the claim must be reachable from the
	server's copy; afterwards the server's copy must pass near it before a
	deadline, or the claim was false.
]]

export type Verdict = "Confirmed" | "Failed"

export type PendingClaim = {
	RequestId: number?,
	Position: Vector2,
	ReceivedAt: number,
	Deadline: number,
}

-- Oldest first
export type Claims = { PendingClaim }

local Module = {}

function Module.isReachable(claim: Vector2, anchor: Vector2, allowanceStuds: number): boolean
	-- A NaN distance fails <=, so it is unreachable
	return (claim - anchor).Magnitude <= allowanceStuds
end

-- The server's copy moves in jumps of several studs during a dash, so the
-- claim is compared with the path between two samples, not the samples
function Module.distanceToSegment(point: Vector2, from: Vector2, to: Vector2): number
	local segment = to - from
	local lengthSquared = segment:Dot(segment)
	if lengthSquared == 0 then
		return (point - from).Magnitude
	end
	local fraction = math.clamp((point - from):Dot(segment) / lengthSquared, 0, 1)
	return (point - (from + segment * fraction)).Magnitude
end

function Module.new(): Claims
	return {}
end

-- Drops the oldest claim once maxCount are pending
function Module.add(claims: Claims, claim: PendingClaim, maxCount: number)
	if #claims >= maxCount then
		table.remove(claims, 1)
	end
	table.insert(claims, claim)
end

--[[
	Judges every pending claim against the server's copy moving from previous
	to current, and removes the ones it decides: Confirmed when that path
	passes within matchStuds, Failed once now is past the deadline.
]]
function Module.observe(
	claims: Claims,
	previous: Vector2,
	current: Vector2,
	now: number,
	matchStuds: number,
	onVerdict: (PendingClaim, Verdict) -> ()
)
	for index = #claims, 1, -1 do
		local claim = claims[index]
		local verdict: Verdict? = nil
		if Module.distanceToSegment(claim.Position, previous, current) <= matchStuds then
			verdict = "Confirmed"
		elseif now > claim.Deadline then
			verdict = "Failed"
		end
		if verdict ~= nil then
			table.remove(claims, index)
			onVerdict(claim, verdict)
		end
	end
end

function Module.clear(claims: Claims)
	table.clear(claims)
end

return Module
