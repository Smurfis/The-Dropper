local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local STATE_UPDATE_EVENT = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("StateUpdateEvent")

local lastState = "Unknown"

-- Create the debug GUI once (or recreate on respawn)
local function createDebugGui()
	local screenGui = player:WaitForChild("PlayerGui"):FindFirstChild("DebugStateGui")
	if screenGui then
		screenGui:Destroy()  -- Clean up any old one
	end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "DebugStateGui"
	screenGui.Parent = player:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0, 200, 0, 50)
	label.Position = UDim2.new(0, 10, 0, 10)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Text = "State: Unknown"
	label.Parent = screenGui

	return label
end

local stateLabel = createDebugGui()

local function onStateUpdate(newState)
	lastState = tostring(newState)  -- update lastState here
	if stateLabel then
		stateLabel.Text = "State: " .. lastState
	end
end

STATE_UPDATE_EVENT.OnClientEvent:Connect(onStateUpdate)

-- On character respawn, recreate the GUI and update the reference
player.CharacterAdded:Connect(function()
	stateLabel = createDebugGui()


	onStateUpdate(lastState)
end)
