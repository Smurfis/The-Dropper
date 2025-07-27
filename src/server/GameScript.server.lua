--// Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")

local START_Y = workspace.Start.Position.Y

--// Dependencies
local Config = require(ReplicatedStorage.Modules.ConfigModule)
local ObstacleCourseModule = require(ReplicatedStorage.Modules.ObstacleCourseModule)
local PlayerManager = require(ReplicatedStorage.Modules.PlayerManager)

--// Setup
workspace.Start.Transparency = 1
local MAP_FOLDER = workspace:WaitForChild("Map")
local SPAWN_LOCATION = MAP_FOLDER:WaitForChild("Spawn")
local END_GENERATION = workspace.ObbyParts:WaitForChild("END_GENERATION")

--// Remotes
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PLAYER_DIED_EVENT = Remotes:WaitForChild("PlayerDiedForRound")
local ROUND_RESET_EVENT = Remotes:WaitForChild("RoundReset")
local WIN_EVENT = Remotes:WaitForChild("Win")
local TELEPORT_EVENT = Remotes:WaitForChild("TeleportToSpawn")
local STATE_UPDATE_EVENT = Remotes:WaitForChild("PlayerStateUpdate")

--// Constants
local ROUND_WAIT = Config.ROUND_WAIT
local ROUND_DELAY = Config.ROUND_DELAY
local FALL_KILL_Y = Config.FALL_KILL_Y

--// Runtime flags
local loopRunning = false
local roundResetting = false
local roundActive = false

--// Barrier
local glassBarrierInstance = ObstacleCourseModule.placeGlassBarrier()

--== Collision Groups ==--
pcall(function()
	PhysicsService:RegisterCollisionGroup("PlayersPlaying")
	PhysicsService:RegisterCollisionGroup("PlayersWaiting")
	PhysicsService:RegisterCollisionGroup("Glass")
end)

-- Set barrier group
if glassBarrierInstance then
	glassBarrierInstance.CollisionGroup = "Glass"
end

-- Setup rules:
PhysicsService:CollisionGroupSetCollidable("PlayersWaiting", "Glass", true)
PhysicsService:CollisionGroupSetCollidable("PlayersPlaying", "Glass", false)

--== Helpers ==--
local function safeDestroy(obj, delay)
	if obj and obj.Parent then
		Debris:AddItem(obj, delay or 0)
	end
end

local function teleportToSpawn(player)
	local char = player.Character
	if not char then return end

	local hrp = char:FindFirstChild("HumanoidRootPart")
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid then return end

	hrp.CFrame = SPAWN_LOCATION.CFrame * CFrame.new(0, 8, 0)
	hrp.AssemblyLinearVelocity = Vector3.zero
	hrp.AssemblyAngularVelocity = Vector3.zero
	humanoid.Health = humanoid.MaxHealth
	TELEPORT_EVENT:FireClient(player)
end

local function setPlayerCollisionGroup(player, state)
	local char = player.Character
	if not char then return end
	local groupName = (state == "PLAYING") and "PlayersPlaying" or "PlayersWaiting"
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = groupName
		end
	end
end

local function broadcastState(player, newState)
	PlayerManager:SetState(player, newState)
	STATE_UPDATE_EVENT:FireClient(player, newState)
	setPlayerCollisionGroup(player, newState)
end

local function checkAllPlayersFinished()
	for _, player in ipairs(Players:GetPlayers()) do
		if PlayerManager:IsState(player, PlayerManager.States.PLAYING) then
			return false
		end
	end
	return true
end

local function awardWin(player)
	if PlayerManager:IsState(player, PlayerManager.States.FINISHED)
		or PlayerManager:IsState(player, PlayerManager.States.DEAD)
		or not PlayerManager:IsState(player, PlayerManager.States.PLAYING) then
		return
	end
	broadcastState(player, PlayerManager.States.FINISHED)
	teleportToSpawn(player)
	WIN_EVENT:FireClient(player)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		stats.Wins.Value += 1
	end
	if checkAllPlayersFinished() then
		resetGame()
	end
end

--== Core Round ==--
-- Refactor resetGame to fire countdown on reset (bonus)
function resetGame()
	if roundResetting then return end
	roundResetting = true

	PlayerManager:ResetAll()
	for _, player in ipairs(Players:GetPlayers()) do
		broadcastState(player, PlayerManager.States.WAITING)
	end

	-- Recreate glass
	if glassBarrierInstance then glassBarrierInstance:Destroy() end
	glassBarrierInstance = ObstacleCourseModule.placeGlassBarrier()
	glassBarrierInstance.CollisionGroup = "Glass"
	glassBarrierInstance.Transparency = 0.4
	glassBarrierInstance.CanCollide = true

	-- Cleanup map
	for _, v in ipairs(workspace.ObbyParts:GetChildren()) do
		safeDestroy(v, 0)
	end
	ObstacleCourseModule:updateRandom()
	ObstacleCourseModule.generateObstacleCourse(workspace.Start)

	for _, player in ipairs(Players:GetPlayers()) do
		teleportToSpawn(player)
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
	end

	-- Fire countdown as soon as reset is done (bonus)
	Remotes.ShowCountdown:FireAllClients("Barrier drops in", ROUND_WAIT)

	task.delay(1, function() roundResetting = false end)
	ROUND_RESET_EVENT:FireAllClients()
end

-- Remove countdown firing from startGame
local function startGame()
	for _, player in ipairs(Players:GetPlayers()) do
		if PlayerManager:IsState(player, PlayerManager.States.WAITING) then
			broadcastState(player, PlayerManager.States.PLAYING)
		end
	end
	ObstacleCourseModule.removeGlassBarrier()
	if glassBarrierInstance then
		glassBarrierInstance.CollisionGroup = "Glass"
		glassBarrierInstance.Transparency = 1
	end
end

--== Round Loop ==--
-- Refactored roundLoop
local function roundLoop()
	if loopRunning then return end
	loopRunning = true

	while true do
		resetGame()

		-- Wait while countdown happens (barrier visible)
		for i = ROUND_WAIT, 1, -1 do
			task.wait(1)
		end

		startGame()
		roundActive = true

		local startTime = tick()
		repeat
			task.wait(1)
		until checkAllPlayersFinished() or tick() - startTime >= ROUND_DELAY

		roundActive = false
		task.wait(5)
	end
end
task.spawn(roundLoop)

--== Player Events ==--
Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid")
		broadcastState(player, PlayerManager.States.WAITING)
		teleportToSpawn(player)

		humanoid.StateChanged:Connect(function(_, newState)
			if newState == Enum.HumanoidStateType.Swimming then awardWin(player) end
		end)

		-- Raycast to detect end
		local rayParams = RaycastParams.new()
		rayParams.FilterDescendantsInstances = {character, END_GENERATION}
		rayParams.FilterType = Enum.RaycastFilterType.Exclude

		local hbConn
		hbConn = RunService.Heartbeat:Connect(function()
			if not character.Parent then hbConn:Disconnect() return end
			local hrp = character:FindFirstChild("HumanoidRootPart")
			if not hrp then return end
			local result = workspace:Raycast(hrp.Position, Vector3.new(0, -10, 0), rayParams)
			if result and result.Instance and result.Instance.Name == "END_GENERATION" then
				awardWin(player)
			end
		end)

		character.AncestryChanged:Connect(function(_, parent)
			if not parent and hbConn and hbConn.Connected then hbConn:Disconnect() end
		end)

		humanoid.Died:Connect(function()
			if PlayerManager:IsState(player, PlayerManager.States.PLAYING) then
				broadcastState(player, PlayerManager.States.DEAD)
				PLAYER_DIED_EVENT:FireClient(player)
				Remotes.PlaceLocalBarrier:FireClient(player)
				if checkAllPlayersFinished() then resetGame() end
			end
			if hbConn and hbConn.Connected then hbConn:Disconnect() end
		end)
	end)
	if roundActive then Remotes.PlaceLocalBarrier:FireClient(player) end
end)

Players.PlayerRemoving:Connect(function(player)
	PlayerManager:ResetPlayer(player)
end)

-- Kill plane
RunService.Heartbeat:Connect(function()
	for _, player in ipairs(Players:GetPlayers()) do
		if PlayerManager:IsState(player, PlayerManager.States.FINISHED) then continue end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and humanoid and humanoid.Health > 0 and hrp.Position.Y < FALL_KILL_Y then
			teleportToSpawn(player)
			TELEPORT_EVENT:FireAllClients(hrp.Position)
		end
	end
end)

Remotes.Win.OnServerEvent:Connect(awardWin)

-- Init
ObstacleCourseModule.generateObstacleCourse(workspace.Start)
ObstacleCourseModule.placeGlassBarrier()

-- Detect dropping below start
RunService.Heartbeat:Connect(function()
	for _, player in ipairs(Players:GetPlayers()) do
		if PlayerManager:IsState(player, PlayerManager.States.WAITING) then
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local humanoid = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and humanoid and humanoid.Health > 0 and hrp.Position.Y < START_Y then
				broadcastState(player, PlayerManager.States.PLAYING)
			end
		end
	end
end)
