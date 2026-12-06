--!strict

--[[
	Draws the Arena matchmaking phases the server publishes in the
	MatchmakingState Replica: the top-strip announcements and, while voting,
	the Mode Vote panel for queued Players.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Fusion = require(ReplicatedStorage.Packages.fusion)
local ReplicaClient = require(ReplicatedStorage.ReplicaClient)

local ArenaModes = require(ReplicatedStorage.Shared.ArenaModes)
local Cooldown = require(ReplicatedStorage.Shared.Cooldown)
local MatchmakingState = require(ReplicatedStorage.Shared.MatchmakingState)
local PlayerAttributes = require(ReplicatedStorage.Shared.PlayerAttributes)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

-- Keep in sync with REQUEST_COOLDOWN_SECONDS in MatchmakingService
local REQUEST_COOLDOWN_SECONDS = 0.25
local SPEED_UP_ANNOUNCE_SECONDS = 3
local STRIP_TEXT_SIZE = 30
local TITLE_TEXT_SIZE = 24
local BUTTON_SIZE = UDim2.fromOffset(190, 56)
local BUTTON_TEXT_SIZE = 22
local LOCKED_TEXT_SIZE = 15
local PANEL_COLOR = Color3.fromRGB(20, 20, 24)
local LOCKED_COLOR = Color3.fromRGB(70, 60, 90)
local MODE_COLORS = {
	Color3.fromRGB(40, 120, 220),
	Color3.fromRGB(225, 150, 20),
	Color3.fromRGB(130, 70, 200),
}

type ModeView = {
	Text: Fusion.Value<string>,
	TextSize: Fusion.Value<number>,
	Color: Fusion.Value<Color3>,
	OutlineTransparency: Fusion.Value<number>,
}

local Module = {}

local player = Players.LocalPlayer

local function getStripText(phase: unknown, endsAt: unknown): string?
	if phase == "Canceled" then
		return "Game cancelled"
	end
	if typeof(endsAt) ~= "number" then
		return nil
	end

	local secondsLeft = math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
	if phase == "Voting" then
		return `Voting ends in {secondsLeft}s`
	elseif phase == "Starting" then
		return `Arena starting in {secondsLeft}s`
	end
	return nil
end

local function formatClock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Match announcements show for every Player, not only Participants
local function getMatchStripText(data: MatchmakingState.Data): string?
	local matchPhase = data.MatchPhase
	if matchPhase == "Results" then
		local result = data.MatchResult
		return if typeof(result) == "string" then result else nil
	end

	local endsAt = data.MatchPhaseEndsAt
	local secondsLeft = if typeof(endsAt) == "number"
		then math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))
		else nil
	if matchPhase == "Countdown" and secondsLeft ~= nil then
		return `Game starts in {secondsLeft}s`
	elseif matchPhase == "Active" then
		local speedUpAt = data.SpeedUpAt
		if typeof(speedUpAt) == "number" and workspace:GetServerTimeNow() - speedUpAt < SPEED_UP_ANNOUNCE_SECONDS then
			return "Speed up!"
		end
		local round = data.Round
		local roundText = if typeof(round) == "number" then `Round {round}` else nil
		-- A rounds Match with no round timer has no clock to show
		if secondsLeft == nil then
			return roundText
		end
		return if roundText ~= nil then `{roundText}  {formatClock(secondsLeft)}` else formatClock(secondsLeft)
	elseif matchPhase == "Intermission" and secondsLeft ~= nil then
		local round = data.Round
		local result = data.RoundResult
		local nextRound = if typeof(round) == "number" then round + 1 else 1
		local resultText = if typeof(result) == "string" then `{result}  ` else ""
		return `{resultText}Round {nextRound} starts in {secondsLeft}s`
	end
	return nil
end

local function buildHudAsync(replica: ReplicaClient.Replica)
	-- Replica updates this table in place, so the HUD reads it fresh each time
	local data = replica.Data :: MatchmakingState.Data
	local castModeVote = ReplicatedStorage.Shared:WaitForChild("Remotes"):WaitForChild("CastModeVote") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local stripText: Fusion.Value<string> = scope:Value("")
	local isStripVisible: Fusion.Value<boolean> = scope:Value(false)
	local isPanelVisible: Fusion.Value<boolean> = scope:Value(false)
	local voteCooldown = Cooldown.new(REQUEST_COOLDOWN_SECONDS)
	local selectedModeId: string? = nil

	local modeViews: { [string]: ModeView } = {}
	for _, mode in ArenaModes.Modes do
		modeViews[mode.Id] = {
			Text = scope:Value(""),
			TextSize = scope:Value(BUTTON_TEXT_SIZE),
			Color = scope:Value(LOCKED_COLOR),
			OutlineTransparency = scope:Value(1),
		}
	end

	local function isLocked(mode: ArenaModes.ArenaMode): boolean
		return data.Locked[mode.Id] == true
	end

	local function refreshModes()
		for index, mode in ArenaModes.Modes do
			local view = modeViews[mode.Id]
			local votes = data.Votes[mode.Id] or 0
			if isLocked(mode) then
				view.Text:set(`{mode.MinPlayers} PLAYERS REQUIRED`)
				view.TextSize:set(LOCKED_TEXT_SIZE)
				view.Color:set(LOCKED_COLOR)
			else
				view.Text:set(`{mode.DisplayName} ({votes})`)
				view.TextSize:set(BUTTON_TEXT_SIZE)
				view.Color:set(MODE_COLORS[(index - 1) % #MODE_COLORS + 1])
			end
			view.OutlineTransparency:set(if selectedModeId == mode.Id then 0 else 1)
		end
	end

	local function refreshPanel()
		local isVoting = data.Phase == "Voting"
		isPanelVisible:set(isVoting and player:GetAttribute(PlayerAttributes.Queued) == true)
	end

	local function onStateChanged(_action: string, path: { any })
		if path[1] == "Phase" and data.Phase ~= "Voting" then
			selectedModeId = nil
		end
		refreshPanel()
		refreshModes()
	end

	local function vote(mode: ArenaModes.ArenaMode)
		if isLocked(mode) or not voteCooldown:TryUse() then
			return
		end
		-- Outlined at once; the counts follow when the server publishes them
		selectedModeId = mode.Id
		refreshModes()
		castModeVote:FireServer(mode.Id)
	end

	-- Fusion only disconnects RBXScriptConnections, not Replica's own
	local stateConnection = replica:OnChange(onStateChanged)
	table.insert(scope, function()
		stateConnection:Disconnect()
	end)
	table.insert(scope, player:GetAttributeChangedSignal(PlayerAttributes.Queued):Connect(refreshPanel))

	-- The countdown runs locally against the synced server clock, so the
	-- server only sends one end time per phase.
	local lastText: string? = nil
	table.insert(
		scope,
		RunService.Heartbeat:Connect(function()
			local text = getMatchStripText(data) or getStripText(data.Phase, data.PhaseEndsAt)
			if text ~= lastText then
				lastText = text
				stripText:set(text or "")
				isStripVisible:set(text ~= nil)
			end
		end)
	)

	local modeButtons = {}
	for index, mode in ArenaModes.Modes do
		local view = modeViews[mode.Id]
		table.insert(
			modeButtons,
			scope:New("TextButton")({
				Name = mode.Id,
				Size = BUTTON_SIZE,
				BackgroundColor3 = view.Color,
				Text = view.Text,
				TextSize = view.TextSize,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.5,
				FontFace = Font.fromEnum(Enum.Font.GothamBlack),
				AutoButtonColor = true,
				LayoutOrder = index,

				[OnEvent("Activated")] = function()
					vote(mode)
				end,

				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0, 10) }),
					scope:New("UIStroke")({
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = Color3.new(1, 1, 1),
						Thickness = 3,
						Transparency = view.OutlineTransparency,
					}),
				},
			})
		)
	end

	scope:New("ScreenGui")({
		Name = "MatchmakingHud",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = playerGui,

		[Children] = {
			scope:New("TextLabel")({
				Name = "TopStrip",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 4),
				Size = UDim2.new(0.8, 0, 0, 40),
				BackgroundTransparency = 1,
				Text = stripText,
				TextSize = STRIP_TEXT_SIZE,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0,
				FontFace = Font.fromEnum(Enum.Font.GothamBlack),
				-- The server colors a Player's name in a round result
				RichText = true,
				Visible = isStripVisible,
			}),
			scope:New("Frame")({
				Name = "VotePanel",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 52),
				AutomaticSize = Enum.AutomaticSize.XY,
				BackgroundColor3 = PANEL_COLOR,
				BackgroundTransparency = 0.25,
				Visible = isPanelVisible,

				[Children] = {
					scope:New("UICorner")({ CornerRadius = UDim.new(0, 12) }),
					scope:New("UIPadding")({
						PaddingTop = UDim.new(0, 10),
						PaddingBottom = UDim.new(0, 12),
						PaddingLeft = UDim.new(0, 12),
						PaddingRight = UDim.new(0, 12),
					}),
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 8),
					}),
					scope:New("TextLabel")({
						Name = "Title",
						LayoutOrder = 1,
						AutomaticSize = Enum.AutomaticSize.XY,
						BackgroundTransparency = 1,
						Text = "Choose Gamemode",
						TextSize = TITLE_TEXT_SIZE,
						TextColor3 = Color3.new(1, 1, 1),
						FontFace = Font.fromEnum(Enum.Font.GothamBold),
					}),
					scope:New("Frame")({
						Name = "Modes",
						LayoutOrder = 2,
						AutomaticSize = Enum.AutomaticSize.XY,
						BackgroundTransparency = 1,

						[Children] = {
							scope:New("UIListLayout")({
								FillDirection = Enum.FillDirection.Horizontal,
								SortOrder = Enum.SortOrder.LayoutOrder,
								Padding = UDim.new(0, 10),
							}),
							modeButtons,
						},
					}),
				},
			}),
		},
	})

	refreshPanel()
	refreshModes()
end

function Module.init() end

function Module.start()
	-- Fires once for the server's single MatchmakingState Replica, after the
	-- initial data arrives
	ReplicaClient.OnNew(MatchmakingState.Token, function(replica)
		task.spawn(buildHudAsync, replica)
	end)
end

return Module
