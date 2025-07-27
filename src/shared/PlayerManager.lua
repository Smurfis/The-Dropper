-- PlayerManager.lua v1.2.0
-- Public API
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local PlayerManager = {}

-- Define player states
PlayerManager.States = {
	WAITING = "WAITING",
	PLAYING = "PLAYING",
	FINISHED = "FINISHED",
	DEAD = "DEAD",
	SPECTATING = "SPECTATING",
	AFK = "AFK"
}

PlayerManager.NotPlayingStates = {
	WAITING = true,
	FINISHED = true,
	DEAD = true,
	SPECTATING = true,
	AFK = true
}

function PlayerManager:IsNotPlaying(player)
	local state = PlayerManager:GetState(player)
	return PlayerManager.NotPlayingStates[state] == true
end

local playerStates = {}

-- Internal: Create default state
local function initState()
	return {
		state = PlayerManager.States.WAITING,
		inSafeZone = false,
		hasWon = false
	}
end

local function onPlayerAdded(player)
	playerStates[player.UserId] = initState()
end

local function onPlayerRemoving(player)
	playerStates[player.UserId] = nil
end

-- Setup or create Bindables folder
local bindablesFolder = ReplicatedStorage:FindFirstChild("Bindables")
if not bindablesFolder then
	warn("[PlayerManager] 'Bindables' folder not found in ReplicatedStorage. Creating one.")
	bindablesFolder = Instance.new("Folder")
	bindablesFolder.Name = "Bindables"
	bindablesFolder.Parent = ReplicatedStorage
end

-- Try to find the PlayerStateUpdate BindableEvent, create if missing
local stateChangedBindable = bindablesFolder:FindFirstChild("PlayerStateUpdate")
if not stateChangedBindable then
	warn("[PlayerManager] 'PlayerStateUpdate' BindableEvent not found. Creating new one.")
	stateChangedBindable = Instance.new("BindableEvent")
	stateChangedBindable.Name = "PlayerStateUpdate"
	stateChangedBindable.Parent = bindablesFolder
end

PlayerManager.StateChanged = stateChangedBindable

-- Public API functions
function PlayerManager:SetState(player, newState)
	if playerStates[player.UserId] then
		playerStates[player.UserId].state = newState
		if PlayerManager.StateChanged then
			PlayerManager.StateChanged:Fire(player, newState)
		else
			warn("[PlayerManager] StateChanged BindableEvent is missing. State change not fired.")
		end
	end
end

function PlayerManager:GetState(player)
	return playerStates[player.UserId] and playerStates[player.UserId].state or PlayerManager.States.WAITING
end

function PlayerManager:IsState(player, state)
	return PlayerManager:GetState(player) == state
end

function PlayerManager:SetFlag(player, key, value)
	if playerStates[player.UserId] then
		playerStates[player.UserId][key] = value
	end
end

function PlayerManager:GetFlag(player, key)
	return playerStates[player.UserId] and playerStates[player.UserId][key] or false
end

function PlayerManager:ResetPlayer(player)
	playerStates[player.UserId] = initState()
end

function PlayerManager:ResetAll()
	for userId, _ in pairs(playerStates) do
		playerStates[userId] = initState()
	end
end

-- Initialize states for existing players
for _, player in pairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

return PlayerManager
