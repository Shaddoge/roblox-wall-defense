--!strict

--[[
	How far a character may still move, as pure math so it can be checked
	without a running game (see MovementGuard, which feeds it what the server
	sees). The walking budget refills with time up to a cap, and an authorized
	dash adds its distance for a limited time. Movement spends the dash's
	distance first, then the walking budget.

	The budget may go negative for a short time, because a dash's movement can
	reach the server before its request does. Only a dash granted in that time
	pays the overdraft back: if walking did, a dash the server never accepted
	would be forgiven a moment later. An overdraft that lasts too long or grows
	too deep is a violation.
]]

export type Budget = {
	-- Walking distance left; negative while overdrawn
	Studs: number,
	-- Distance left from authorized dashes, usable until DashExpiresAt
	DashStuds: number,
	DashExpiresAt: number,
	OverdrawnSince: number?,
}

export type Rules = {
	-- How long the budget may stay overdrawn
	GraceSeconds: number,
	-- How deep it may go
	MaxOverdraftStuds: number,
}

-- Within: the movement was allowed. Overdrawn: not yet, but a dash request may
-- still arrive to cover it. Exceeded: a violation.
export type Verdict = "Within" | "Overdrawn" | "Exceeded"

local Module = {}

function Module.new(studs: number): Budget
	return {
		Studs = studs,
		DashStuds = 0,
		DashExpiresAt = -math.huge,
		OverdrawnSince = nil,
	}
end

-- Adds walking distance, keeping no more than capStuds in reserve. Does
-- nothing while overdrawn.
function Module.refill(budget: Budget, studs: number, capStuds: number)
	if budget.Studs >= 0 then
		budget.Studs = math.min(budget.Studs + studs, capStuds)
	end
end

-- Adds an authorized dash's distance, usable until expiresAt. It pays back any
-- overdraft first, which is the dash's own movement that arrived early.
function Module.grantDash(budget: Budget, studs: number, expiresAt: number)
	local repaid = math.clamp(-budget.Studs, 0, studs)
	budget.Studs += repaid
	budget.DashStuds += studs - repaid
	budget.DashExpiresAt = expiresAt
	if budget.Studs >= 0 then
		budget.OverdrawnSince = nil
	end
end

function Module.spend(budget: Budget, rules: Rules, now: number, studs: number): Verdict
	if now > budget.DashExpiresAt then
		budget.DashStuds = 0
	end

	local fromDash = math.min(budget.DashStuds, studs)
	budget.DashStuds -= fromDash
	budget.Studs -= studs - fromDash
	if budget.Studs >= 0 then
		budget.OverdrawnSince = nil
		return "Within"
	end

	local overdrawnSince = budget.OverdrawnSince or now
	budget.OverdrawnSince = overdrawnSince
	if -budget.Studs > rules.MaxOverdraftStuds or now - overdrawnSince > rules.GraceSeconds then
		return "Exceeded"
	end
	return "Overdrawn"
end

return Module
