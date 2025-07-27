-- ServerScriptService/CraterListener.lua
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CraterModule = require(ReplicatedStorage.Modules.CraterModule)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local FALL_DAMAGE_EVENT = Remotes:WaitForChild("FallDamageEvent")
local CRATER_EFFECT_EVENT = Remotes:WaitForChild("CraterEffectEvent")
local ObbyParts = game.workspace:WaitForChild("ObbyParts")
local END_GENERATION = ObbyParts:FindFirstChild("END_GENERATION")
local MIN_SAFE_FALL = 0
local DAMAGE_PER_STUD = 50

local ignoredNames = {
	["Point"] = true,
	["END_GENERATION"] = true,
}

local function buildIgnoreList(character)
	local ignored = {character}

	-- Add END_GENERATION
	if END_GENERATION then
		table.insert(ignored, END_GENERATION)
	end

	-- Add Glass if it exists
	local glass = workspace:FindFirstChild("Glass")
	if glass then
		table.insert(ignored, glass)
	end

	return ignored
end


local function getStartY()
	local startPart = workspace:FindFirstChild("Start")
	if startPart then
		return startPart.Position.Y
	end
	return 4660 -- fallback default
end

local function getEndY()
	local endPart = workspace:FindFirstChild("END_GENERATION")
	if endPart then
		return endPart.Position.Y
	end
	return -500 -- fallback default
end

local function getCharacterLowestPoint(character)
	local lowest = math.huge
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			local bottom = part.Position.Y - (part.Size.Y / 2)
			if bottom < lowest then
				lowest = bottom
			end
		end
	end
	return lowest
end

-- Broadcast crater and sound effects to players near the position
local function broadcastCraterEffect(position)
	-- Create the crater on the server (everyone can see it)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = {END_GENERATION}

	local rayResult = workspace:Raycast(position + Vector3.new(0, 2, 0), Vector3.new(0, -5, 0), rayParams)
	if rayResult then
		local craterSize = 20  -- or customize based on fall distance if you want
		CraterModule.CreateCrater(craterSize, 7, rayResult)
		CraterModule.CreateCrater(-craterSize, 6.3, rayResult)

		-- Notify clients nearby to play the sound and maybe client-only VFX (optional)
		CRATER_EFFECT_EVENT:FireAllClients(rayResult.Position)
	end
end

FALL_DAMAGE_EVENT.OnServerEvent:Connect(function(player, fallDistance, position)
	local character = player.Character
	if not character then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then return end
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart then return end

	local startY = getStartY()
	local endY = getEndY()
	local characterLowest = getCharacterLowestPoint(character)

	-- Build ignore list to exclude players, glass, END_GENERATION etc
	local ignoreList = buildIgnoreList(character)

	-- Raycast straight down to check material under player (water check)
	local rayParams = RaycastParams.new()
	rayParams.FilterDescendantsInstances = ignoreList
	rayParams.FilterType = Enum.RaycastFilterType.Exclude

	local rayOrigin = rootPart.Position + Vector3.new(0, 2, 0)
	local rayDirection = Vector3.new(0, -20, 0)
	local rayResult = workspace:Raycast(rayOrigin, rayDirection, rayParams)

	if rayResult and rayResult.Material == Enum.Material.Water then
		-- Landed in water - do NOT apply fall damage
		return
	end

	-- Respawn safely if very low below map
	if characterLowest < endY - 50 then
		task.defer(function()
			wait(1)
			local spawnPos = workspace.Map.Spawn.CFrame * CFrame.new(0, 8, 0)
			rootPart.CFrame = spawnPos
			rootPart.Velocity = Vector3.zero
			rootPart.AssemblyLinearVelocity = Vector3.zero
			rootPart.AssemblyAngularVelocity = Vector3.zero
			humanoid.Health = humanoid.MaxHealth
			Remotes.TeleportToSpawn:FireClient(player)
		end)
		return
	end

	-- Apply fall damage normally if inside map bounds
	if characterLowest >= endY and characterLowest < startY then
		if fallDistance >= MIN_SAFE_FALL then
			local damage = (fallDistance - MIN_SAFE_FALL) * DAMAGE_PER_STUD
			damage = math.clamp(damage, 0, humanoid.MaxHealth)
			humanoid:TakeDamage(damage)

			local craterRayParams = RaycastParams.new()
			craterRayParams.FilterDescendantsInstances = ignoreList
			craterRayParams.FilterType = Enum.RaycastFilterType.Exclude

			local craterRay = workspace:Raycast(rootPart.Position + Vector3.new(0, 2, 0), Vector3.new(0, -10, 0), craterRayParams)

			if craterRay then
				CraterModule.CreateCrater(35, 7, craterRay)
				CraterModule.CreateCrater(-35, 6.3, craterRay)
			else
				CraterModule.CreateCrater(35, 7, {
					Position = rootPart.Position - Vector3.new(0, 3, 0),
					Normal = Vector3.new(0, 1, 0),
					Instance = nil,
				})
			end

			CRATER_EFFECT_EVENT:FireAllClients(rootPart.Position)
		end
	end
end)