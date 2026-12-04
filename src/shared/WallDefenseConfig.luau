--!strict

--[[
	Tunable values for Wall Defense. Every value is a starting guess to tune by
	playtesting, not final balance (see docs/gameplay-rules.md). Lengths are in
	studs and times in seconds. Services and controllers read these and never
	hold the numbers themselves.
]]

export type WallDefenseConfig = {
	Ball: {
		Radius: number,
		-- Of the ball's center above the Court floor, constant for the whole rally
		Height: number,
		-- Base speed: of every launch, and the lowest a bounce slows the ball to
		Speed: number,
		-- A strike sends the ball at Speed times this
		StrikeSpeedMultiplier: number,
		-- Speed lost at each bounce while the ball is faster than Speed
		BounceSpeedLoss: number,
		-- Between a missed return and the next launch
		RelaunchDelaySeconds: number,
		-- Largest sideways share of a launch direction; 0 launches straight
		LaunchSpread: number,
	},
	Strike: {
		-- Horizontal distance from the Player to the ball's center
		Radius: number,
		CooldownSeconds: number,
		-- Furthest back the server will judge a strike, so a Player's latency is
		-- made up for without a client being able to pick any moment it likes
		MaxRewindSeconds: number,
		-- How far from the server's copy of the Player a client's reported
		-- position may be. The server's copy trails the client by about 0.35 s
		-- (about 6 studs walking, up to a dash's 16), so a strike would be
		-- refused at ranges the client showed as hits. This is also how far a
		-- cheating client could stretch its reach.
		MaxPositionErrorStuds: number,
		-- Extra reach the server allows over Radius, so a hit at the ring's edge
		-- is not lost to rounding or a few milliseconds of clock error
		ServerToleranceStuds: number,
		-- Taken off the cooldown the server enforces, so network jitter cannot
		-- refuse a swing the client was allowed to send
		ServerCooldownSlackSeconds: number,
	},
	Dash: {
		-- Along the requested direction, if nothing blocks it
		Distance: number,
		-- The dash lasts Distance / Speed seconds
		Speed: number,
		CooldownSeconds: number,
	},
	Simulation: {
		-- Fixed step of the server's ball simulation
		StepSeconds: number,
		-- Longest frame the simulation catches up on, so a stall cannot snowball
		MaxCatchUpSeconds: number,
	},
	Practice: {
		-- Studio-only Solo Practice harness; false keeps the Lobby as the spawn
		Enabled: boolean,
	},
	Diagnostics: {
		-- Studio-only strike trace lines in the Output (see StrikeTrace); a
		-- running playtest can also turn it on with the StrikeTrace attribute
		-- on Workspace
		StrikeTrace: boolean,
	},
}

local Module: WallDefenseConfig = {
	Ball = {
		Radius = 1.5,
		Height = 2.5,
		Speed = 40,
		StrikeSpeedMultiplier = 1.25,
		BounceSpeedLoss = 5,
		RelaunchDelaySeconds = 1,
		LaunchSpread = 0.35,
	},
	Strike = {
		Radius = 8,
		CooldownSeconds = 0.4,
		MaxRewindSeconds = 0.2,
		MaxPositionErrorStuds = 16,
		ServerToleranceStuds = 1,
		ServerCooldownSlackSeconds = 0.1,
	},
	Dash = {
		Distance = 16,
		Speed = 80,
		CooldownSeconds = 1.5,
	},
	Simulation = {
		StepSeconds = 1 / 60,
		MaxCatchUpSeconds = 0.25,
	},
	Practice = {
		Enabled = true,
	},
	Diagnostics = {
		StrikeTrace = false,
	},
}

local function requirePositive(value: number, name: string)
	-- value ~= value catches NaN, which passes every range check
	if value ~= value or value <= 0 or value == math.huge then
		error(`Wall Defense {name} must be a positive finite number, got {value}`)
	end
end

requirePositive(Module.Ball.Radius, "Ball Radius")
requirePositive(Module.Ball.Height, "Ball Height")
requirePositive(Module.Ball.Speed, "Ball Speed")
requirePositive(Module.Ball.BounceSpeedLoss, "Ball BounceSpeedLoss")
-- multiplier ~= multiplier catches NaN, which passes every range check
if Module.Ball.StrikeSpeedMultiplier ~= Module.Ball.StrikeSpeedMultiplier or Module.Ball.StrikeSpeedMultiplier < 1 then
	error(`Wall Defense Ball StrikeSpeedMultiplier must be 1 or more, got {Module.Ball.StrikeSpeedMultiplier}`)
end
if Module.Ball.StrikeSpeedMultiplier == math.huge then
	error("Wall Defense Ball StrikeSpeedMultiplier must be finite")
end
requirePositive(Module.Ball.RelaunchDelaySeconds, "Ball RelaunchDelaySeconds")
requirePositive(Module.Simulation.MaxCatchUpSeconds, "Simulation MaxCatchUpSeconds")
-- spread ~= spread catches NaN, which passes every range check
if Module.Ball.LaunchSpread ~= Module.Ball.LaunchSpread or Module.Ball.LaunchSpread < 0 then
	error(`Wall Defense Ball LaunchSpread must be 0 or more, got {Module.Ball.LaunchSpread}`)
end
requirePositive(Module.Strike.Radius, "Strike Radius")
requirePositive(Module.Strike.CooldownSeconds, "Strike CooldownSeconds")
requirePositive(Module.Strike.MaxRewindSeconds, "Strike MaxRewindSeconds")
requirePositive(Module.Strike.MaxPositionErrorStuds, "Strike MaxPositionErrorStuds")
requirePositive(Module.Strike.ServerToleranceStuds, "Strike ServerToleranceStuds")
requirePositive(Module.Strike.ServerCooldownSlackSeconds, "Strike ServerCooldownSlackSeconds")
-- The slack must leave a cooldown, since a Cooldown cannot last 0 seconds
if Module.Strike.ServerCooldownSlackSeconds >= Module.Strike.CooldownSeconds then
	error("Wall Defense Strike ServerCooldownSlackSeconds must be less than CooldownSeconds")
end
requirePositive(Module.Dash.Distance, "Dash Distance")
requirePositive(Module.Dash.Speed, "Dash Speed")
requirePositive(Module.Dash.CooldownSeconds, "Dash CooldownSeconds")
requirePositive(Module.Simulation.StepSeconds, "Simulation StepSeconds")

return Module
