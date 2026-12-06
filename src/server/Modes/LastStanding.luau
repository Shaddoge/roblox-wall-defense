--!strict

--[[
	LastStanding rules: a death eliminates the Participant, and the last Team
	with a living member wins. With rounds, an elimination that leaves several
	Teams ends the round instead, which a mode that rebuilds its Arena hears
	again for each Participant who leaves during the intermission.
]]

local ModeTypes = require(script.Parent.ModeTypes)

local Module = {}

function Module.new(context: ModeTypes.MatchContext): ModeTypes.ModeRules
	return {
		OnActiveStart = function() end,

		OnActiveEnd = function() end,

		OnParticipantDied = function(_player: Player)
			return true
		end,

		--[[
			Decides the Match once at most one Team has Participants left.
		]]
		Evaluate = function(leftPlayer: Player?)
			local participants = context.Session:GetParticipants()
			local remainingTeams: { [number]: true? } = {}
			local teamCount = 0
			for _, player in participants do
				local team = context.GetTeam(player)
				if team ~= nil and remainingTeams[team] == nil then
					remainingTeams[team] = true
					teamCount += 1
				end
			end

			if teamCount > 1 then
				if leftPlayer ~= nil and context.Mode.Rounds ~= nil then
					context.EndRound(leftPlayer)
				end
				return
			end

			local winner = participants[1]
			context.FinishMatch(if winner ~= nil then context.GetTeam(winner) else nil)
		end,

		--[[
			With several Teams standing at the longest length, the Team with the
			most living members wins. A tie for the most is a Draw. Elimination
			always beats the clock: a Match already decided never reaches this.
		]]
		OnTimeout = function()
			local livingByTeam: { [number]: number } = {}
			for _, player in context.Session:GetParticipants() do
				local team = context.GetTeam(player)
				if team ~= nil then
					livingByTeam[team] = (livingByTeam[team] or 0) + 1
				end
			end

			local bestCount = 0
			local leaders: { number } = {}
			for team, count in livingByTeam do
				if count > bestCount then
					bestCount = count
					leaders = { team }
				elseif count == bestCount then
					table.insert(leaders, team)
				end
			end

			context.FinishMatch(if #leaders == 1 then leaders[1] else nil)
		end,
	}
end

return Module
