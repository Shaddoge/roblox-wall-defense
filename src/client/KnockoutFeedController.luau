--!strict

--[[
	Draws the KO feed in the top right, Counter-Strike style: one row per
	elimination that slides in, stays a few seconds and slides out. A row
	outlines in red when the local Player credited the KO.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local PlayerListController = require(script.Parent.PlayerListController)

local Children = Fusion.Children
local peek = Fusion.peek

local EDGE_OFFSET = 12
-- Space between the player list above and the first row
local LIST_GAP = 6
local MAX_ROWS = 5
local ROW_HEIGHT = 30
local ROW_SHOW_SECONDS = 5
local ROW_ANIMATION_SECONDS = 0.15
local TEXT_SIZE = 18
local ROW_COLOR = Color3.fromRGB(0, 0, 0)
local VICTIM_COLOR = Color3.fromRGB(255, 152, 154)
local OWN_KO_COLOR = Color3.fromRGB(255, 4, 4)

type Row = {
	KillerName: string?,
	VictimName: string,
	KillerKos: number,
	IsOwnKo: boolean,
	IsShown: Fusion.Value<boolean>,
}

local Module = {}

local player = Players.LocalPlayer

local function createLabel(scope: Fusion.Scope<typeof(Fusion)>, text: string, color: Color3, order: number)
	return scope:New("TextLabel")({
		LayoutOrder = order,
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Text = text,
		TextSize = TEXT_SIZE,
		TextColor3 = color,
		TextStrokeTransparency = 0.4,
		FontFace = Font.fromEnum(Enum.Font.GothamBold),
	})
end

local function createRow(_use: Fusion.Use, scope: Fusion.Scope<typeof(Fusion)>, row: Row)
	-- Opens from nothing and closes back to it, so the list below slides with it
	local height = scope:Tween(
		scope:Computed(function(use)
			return if use(row.IsShown) then ROW_HEIGHT else 0
		end),
		TweenInfo.new(ROW_ANIMATION_SECONDS, Enum.EasingStyle.Sine)
	)

	local labels = {}
	local killerName = row.KillerName
	if killerName ~= nil then
		table.insert(labels, createLabel(scope, killerName, Color3.new(1, 1, 1), 1))
		table.insert(labels, createLabel(scope, "KO", OWN_KO_COLOR, 2))
		table.insert(labels, createLabel(scope, row.VictimName, VICTIM_COLOR, 3))
		if row.KillerKos > 1 then
			table.insert(labels, createLabel(scope, `{row.KillerKos}x`, Color3.new(1, 1, 1), 4))
		end
	else
		table.insert(labels, createLabel(scope, row.VictimName, VICTIM_COLOR, 1))
		table.insert(labels, createLabel(scope, "is out", Color3.new(1, 1, 1), 2))
	end

	return scope:New("Frame")({
		AutomaticSize = Enum.AutomaticSize.X,
		Size = scope:Computed(function(use)
			return UDim2.fromOffset(0, use(height))
		end),
		BackgroundColor3 = ROW_COLOR,
		BackgroundTransparency = 0.5,
		ClipsDescendants = true,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			scope:New("UIPadding")({
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			}),
			scope:New("UIStroke")({
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = OWN_KO_COLOR,
				Thickness = 2,
				Enabled = row.IsOwnKo,
			}),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			}),
			labels,
		},
	})
end

local function buildFeedAsync()
	local knockoutFeed = ReplicatedStorage.Shared:WaitForChild("Remotes"):WaitForChild("KnockoutFeed") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")

	local scope = Fusion.scoped(Fusion)
	local rows: Fusion.Value<{ Row }> = scope:Value({})
	local listHeight: Fusion.Value<number> = scope:Value(PlayerListController.getHeight())
	local heightConnection = PlayerListController.HeightChanged:Connect(function(newHeight: number)
		listHeight:set(newHeight)
	end)
	-- Wrapped: Fusion probes scope entries for cleanup methods, and a Signal
	-- connection errors on any key it does not define
	table.insert(scope, function()
		heightConnection:Disconnect()
	end)

	local function removeRow(row: Row)
		local remaining = {}
		for _, other in peek(rows) do
			if other ~= row then
				table.insert(remaining, other)
			end
		end
		rows:set(remaining)
	end

	local function addRow(row: Row)
		local updated = table.clone(peek(rows))
		table.insert(updated, row)
		-- The oldest rows make room for the newest
		while #updated > MAX_ROWS do
			table.remove(updated, 1)
		end
		rows:set(updated)

		task.delay(ROW_SHOW_SECONDS, function()
			row.IsShown:set(false)
			task.wait(ROW_ANIMATION_SECONDS)
			removeRow(row)
		end)
	end

	table.insert(
		scope,
		knockoutFeed.OnClientEvent:Connect(
			function(victimName: unknown, killerName: unknown, killerUserId: unknown, killerKos: unknown)
				if typeof(victimName) ~= "string" then
					return
				end

				local row: Row = {
					KillerName = if typeof(killerName) == "string" then killerName else nil,
					VictimName = victimName,
					KillerKos = if typeof(killerKos) == "number" then killerKos else 0,
					IsOwnKo = typeof(killerUserId) == "number" and killerUserId == player.UserId,
					IsShown = scope:Value(true),
				}
				addRow(row)
			end
		)
	)

	scope:New("ScreenGui")({
		Name = "KnockoutFeed",
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		Parent = playerGui,

		[Children] = {
			scope:New("Frame")({
				Name = "Rows",
				AnchorPoint = Vector2.new(1, 0),
				-- Directly below the player list, or in the corner while it is
				-- hidden
				Position = scope:Computed(function(use)
					local height = use(listHeight)
					local listSpace = if height > 0 then height + LIST_GAP else 0
					return UDim2.new(1, -EDGE_OFFSET, 0, EDGE_OFFSET + listSpace)
				end),
				Size = UDim2.fromOffset(300, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,

				[Children] = {
					scope:New("UIListLayout")({
						FillDirection = Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 4),
					}),
					scope:ForValues(rows, createRow),
				},
			}),
		},
	})
end

function Module.init() end

function Module.start()
	task.spawn(buildFeedAsync)
end

return Module
