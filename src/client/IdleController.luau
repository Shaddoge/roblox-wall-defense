--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

-- Keep in sync with the idle rule in docs/session-rules.md
local IDLE_SECONDS = 180
local CHECK_INTERVAL_SECONDS = 1
-- Above REQUEST_COOLDOWN_SECONDS (0.25) in QueueService, with room for
-- network jitter to bring two reports closer together on arrival
local SEND_INTERVAL_SECONDS = 0.4

local Module = {}

local lastInputTime = os.clock()
local isReportedIdle = false
local reportIdle: RemoteEvent? = nil
local lastSentTime = -math.huge
local isSendScheduled = false

local function send()
	isSendScheduled = false
	lastSentTime = os.clock()
	local remote = reportIdle
	if remote ~= nil then
		remote:FireServer(isReportedIdle)
	end
end

--[[
	The server drops a report that arrives inside its cooldown, which would
	leave a Player stuck idle after input right after the idle report. A
	report that comes too soon waits out the cooldown and sends the latest
	state then.
]]
local function report(isIdle: boolean)
	isReportedIdle = isIdle
	if isSendScheduled then
		return
	end

	local waitSeconds = lastSentTime + SEND_INTERVAL_SECONDS - os.clock()
	if waitSeconds > 0 then
		isSendScheduled = true
		task.delay(waitSeconds, send)
	else
		send()
	end
end

local function onInput()
	lastInputTime = os.clock()
	if isReportedIdle then
		report(false)
	end
end

local function watchIdleAsync()
	reportIdle = ReplicatedStorage.Shared:WaitForChild("Remotes"):WaitForChild("ReportIdle") :: RemoteEvent
	while true do
		task.wait(CHECK_INTERVAL_SECONDS)
		if not isReportedIdle and os.clock() - lastInputTime >= IDLE_SECONDS then
			report(true)
		end
	end
end

function Module.init() end

function Module.start()
	-- InputChanged covers mouse movement and thumbsticks, which InputBegan misses
	UserInputService.InputBegan:Connect(onInput)
	UserInputService.InputChanged:Connect(onInput)
	task.spawn(watchIdleAsync)
end

return Module
