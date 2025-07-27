-- PlayerManager ModuleScript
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

-- Public API

function PlayerManager:SetState(player, newState)
	if playerStates[player.UserId] then
		playerStates[player.UserId].state = newState
		-- Optionally: Fire an event here if you want to notify UIs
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

-- Initialize
for _, player in pairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

return PlayerManager
