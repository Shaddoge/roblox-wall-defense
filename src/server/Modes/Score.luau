--!strict

--[[
	Score rules: tokens appear when active play begins, deaths respawn on the
	Venue, and the most Points wins at the timeout.
]]

local ModeTypes = require(script.Parent.ModeTypes)
local TokenField = require(script.Parent.Parent.TokenField)

local Module = {}

function Module.new(context: ModeTypes.MatchContext): ModeTypes.ModeRules
	local tokenField: TokenField.TokenField? = nil

	local function stopTokens()
		local field = tokenField
		if field ~= nil then
			field:Destroy()
			tokenField = nil
		end
	end

	return {
		OnActiveStart = function()
			local area = context.TokenArea
			if area ~= nil then
				tokenField = TokenField.new(context.Session, area)
			end
		end,

		OnActiveEnd = stopTokens,

		OnParticipantDied = function(_player: Player)
			return false
		end,

		Evaluate = function(_leftPlayer: Player?) end,

		OnTimeout = function()
			local bestPoints = 0
			local leaders: { Player } = {}
			for _, player in context.Session:GetParticipants() do
				local points = context.Session:GetPoints(player)
				if points > bestPoints then
					bestPoints = points
					leaders = { player }
				elseif points == bestPoints and points > 0 then
					table.insert(leaders, player)
				end
			end

			local winner = leaders[1]
			if #leaders == 1 and winner ~= nil then
				context.FinishMatch(context.GetTeam(winner), `({bestPoints} points)`)
			else
				context.FinishMatch(nil)
			end
		end,
	}
end

return Module
