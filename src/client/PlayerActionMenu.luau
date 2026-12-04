--!strict

--[[
	The menu that opens beside a selected player list row: the Player's
	headshot and names, then View Profile, Add Friend and Block. Friend and
	block actions use Roblox's own confirmation prompts. The local Player's
	own row offers View Profile only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.fusion)

local PlayerListTheme = require(script.Parent.PlayerListTheme)

local Children = Fusion.Children
local OnEvent = Fusion.OnEvent

export type Action = "ViewProfile" | "Friend" | "Block"

export type Props = {
	Target: Fusion.StateObject<Player?>,
	-- Whether the local Player is already friends with or blocking Target;
	-- the buttons then offer to undo it
	IsFriend: Fusion.StateObject<boolean>,
	IsBlocked: Fusion.StateObject<boolean>,
	-- Pixels from the top of the player list panel to the selected row
	Top: Fusion.StateObject<number>,
	-- The menu's right edge, in pixels from the screen's right edge
	RightOffset: number,
	OnAction: (action: Action) -> (),
}

local Module = {}

local function createActionButton(
	scope: Fusion.Scope<typeof(Fusion)>,
	text: Fusion.UsedAs<string>,
	order: number,
	isVisible: Fusion.UsedAs<boolean>,
	onActivated: () -> ()
)
	return scope:New("TextButton")({
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, PlayerListTheme.MenuButtonHeight),
		BackgroundColor3 = PlayerListTheme.MenuButtonColor,
		Text = text,
		TextSize = PlayerListTheme.TextSize,
		TextColor3 = PlayerListTheme.TextColor,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = PlayerListTheme.HeaderFont,
		AutoButtonColor = true,
		Visible = isVisible,

		[OnEvent("Activated")] = onActivated,

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			scope:New("UIPadding")({ PaddingLeft = UDim.new(0, 12) }),
		},
	})
end

function Module.new(scope: Fusion.Scope<typeof(Fusion)>, props: Props): Frame
	local isOtherPlayer = scope:Computed(function(use)
		local target = use(props.Target)
		return target ~= nil and target ~= Players.LocalPlayer
	end)

	return scope:New("Frame")({
		Name = "PlayerActionMenu",
		AnchorPoint = Vector2.new(1, 0),
		Position = scope:Computed(function(use)
			return UDim2.new(1, -props.RightOffset, 0, use(props.Top))
		end),
		Size = UDim2.fromOffset(PlayerListTheme.MenuWidth, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = PlayerListTheme.PanelColor,
		BackgroundTransparency = 0.1,
		Visible = scope:Computed(function(use)
			return use(props.Target) ~= nil
		end),

		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			scope:New("UIPadding")({
				PaddingTop = UDim.new(0, 8),
				PaddingBottom = UDim.new(0, 8),
				PaddingLeft = UDim.new(0, 8),
				PaddingRight = UDim.new(0, 8),
			}),
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
			scope:New("Frame")({
				Name = "Identity",
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, PlayerListTheme.HeadshotSize),
				BackgroundTransparency = 1,

				[Children] = {
					scope:New("ImageLabel")({
						Name = "Headshot",
						Size = UDim2.fromOffset(PlayerListTheme.HeadshotSize, PlayerListTheme.HeadshotSize),
						BackgroundColor3 = PlayerListTheme.MenuButtonColor,
						Image = scope:Computed(function(use)
							local target = use(props.Target)
							return if target ~= nil
								then `rbxthumb://type=AvatarHeadShot&id={target.UserId}&w=150&h=150`
								else ""
						end),

						[Children] = scope:New("UICorner")({ CornerRadius = UDim.new(1, 0) }),
					}),
					scope:New("TextLabel")({
						Name = "DisplayName",
						Position = UDim2.fromOffset(PlayerListTheme.HeadshotSize + 10, 2),
						Size = UDim2.new(1, -(PlayerListTheme.HeadshotSize + 10), 0.5, 0),
						BackgroundTransparency = 1,
						Text = scope:Computed(function(use)
							local target = use(props.Target)
							return if target ~= nil then target.DisplayName else ""
						end),
						TextSize = PlayerListTheme.TextSize,
						TextColor3 = PlayerListTheme.TextColor,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						FontFace = PlayerListTheme.HeaderFont,
					}),
					scope:New("TextLabel")({
						Name = "Username",
						Position = UDim2.new(0, PlayerListTheme.HeadshotSize + 10, 0.5, 0),
						Size = UDim2.new(1, -(PlayerListTheme.HeadshotSize + 10), 0.5, -2),
						BackgroundTransparency = 1,
						Text = scope:Computed(function(use)
							local target = use(props.Target)
							return if target ~= nil then `@{target.Name}` else ""
						end),
						TextSize = PlayerListTheme.TextSize - 2,
						TextColor3 = PlayerListTheme.MutedTextColor,
						TextXAlignment = Enum.TextXAlignment.Left,
						TextTruncate = Enum.TextTruncate.AtEnd,
						FontFace = PlayerListTheme.Font,
					}),
				},
			}),
			createActionButton(scope, "View Profile", 2, true, function()
				props.OnAction("ViewProfile")
			end),
			createActionButton(
				scope,
				scope:Computed(function(use)
					return if use(props.IsFriend) then "Unfriend" else "Add Friend"
				end),
				3,
				isOtherPlayer,
				function()
					props.OnAction("Friend")
				end
			),
			createActionButton(
				scope,
				scope:Computed(function(use)
					return if use(props.IsBlocked) then "Unblock" else "Block"
				end),
				4,
				isOtherPlayer,
				function()
					props.OnAction("Block")
				end
			),
		},
	}) :: Frame
end

return Module
