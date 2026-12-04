--!strict

--[[
	An on/off setting the server owns, mirrored from a Player attribute. A tap
	shows the new value at once and asks the server for it; if the attribute
	has not caught up within RECONCILE_DELAY_SECONDS, the attribute wins.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local Cooldown = require(ReplicatedStorage.Shared.Cooldown)

local peek = Fusion.peek

local RECONCILE_DELAY_SECONDS = 1

export type Options = {
	AttributeName: string,
	Remote: RemoteEvent,
	-- Match the server's cooldown for this remote, so the client never sends
	-- a request the server would drop
	CooldownSeconds: number,
}

export type PredictedToggle = {
	IsEnabled: Fusion.StateObject<boolean>,
	toggle: () -> (),
}

local Module = {}

function Module.new(scope: Fusion.Scope<typeof(Fusion)>, options: Options): PredictedToggle
	local player = Players.LocalPlayer
	local cooldown = Cooldown.new(options.CooldownSeconds)
	local latestRequestId = 0
	local pendingRequestId: number? = nil

	local function readAttribute(): boolean
		return player:GetAttribute(options.AttributeName) == true
	end

	local isEnabled: Fusion.Value<boolean> = scope:Value(readAttribute())

	table.insert(
		scope,
		player:GetAttributeChangedSignal(options.AttributeName):Connect(function()
			-- While a prediction is pending, an older server value could arrive
			-- and flip the button back; the reconcile step settles it instead.
			if pendingRequestId == nil then
				isEnabled:set(readAttribute())
			end
		end)
	)

	local function toggle()
		if not cooldown:TryUse() then
			return
		end

		local predictedValue = not peek(isEnabled)
		isEnabled:set(predictedValue)
		options.Remote:FireServer(predictedValue)

		latestRequestId += 1
		local requestId = latestRequestId
		pendingRequestId = requestId
		task.delay(RECONCILE_DELAY_SECONDS, function()
			if pendingRequestId == requestId then
				pendingRequestId = nil
				isEnabled:set(readAttribute())
			end
		end)
	end

	return {
		IsEnabled = isEnabled,
		toggle = toggle,
	}
end

return Module
