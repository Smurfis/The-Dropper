-- FallDamage Client Script
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local Debris = game:GetService("Debris")
local ObbyParts = workspace:WaitForChild("ObbyParts")
local END_GENERATION = ObbyParts:FindFirstChild("END_GENERATION")
local FALL_DAMAGE_EVENT = Remotes:WaitForChild("FallDamageEvent")
local CRATER_EFFECT_EVENT = Remotes:WaitForChild("CraterEffectEvent")
local TELEPORT_EVENT = Remotes:WaitForChild("TeleportToSpawn")
local Modules = ReplicatedStorage.Modules
local CameraShakeModule = require(Modules.CameraShakeModule)
local CraterModule = require(Modules.CraterModule)

local SFXFolder = ReplicatedStorage:WaitForChild("SFX")
local WhooshSoundTemplate = SFXFolder:WaitForChild("Teleport-SFX")

local VFXFolder = ReplicatedStorage:WaitForChild("VFX")
local TeleportVFXTemplate = VFXFolder:WaitForChild("Teleport-VFX")

local player = Players.LocalPlayer

local MIN_SAFE_FALL = 10
local FALL_VOID_Y = -450

--[[ Utility Functions ]]--
local function getStartY()
	local part = workspace:FindFirstChild("Start")
	return part and part.Position.Y or math.huge
end

-- Build dynamic ignore list for raycasts
local function buildIgnoreList(character)
	local ignored = {character}
	if END_GENERATION then
		table.insert(ignored, END_GENERATION)
	end
	local glass = workspace:FindFirstChild("Glass")
	if glass then
		table.insert(ignored, glass)
	end
	-- Ignore all other player characters dynamically
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and plr.Character then
			table.insert(ignored, plr.Character)
		end
	end
	return ignored
end

local function makeRaycastParams(ignoreList)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignoreList
	params.FilterType = Enum.RaycastFilterType.Exclude
	return params
end

local function attachVFXToTorso(character)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso then return nil end

	local vfx = TeleportVFXTemplate:Clone()
	vfx.Name = "AttachedTeleportVFX"
	vfx.Parent = torso

	if vfx:IsA("BasePart") then
		vfx.CFrame = torso.CFrame
	elseif vfx:IsA("Model") and vfx.PrimaryPart then
		vfx:SetPrimaryPartCFrame(torso.CFrame)
	end

	for _, emitter in vfx:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			emitter.Enabled = true
		end
	end
	return vfx
end

--[[ Character Added ]]--
local function onCharacterAdded(character)
	local humanoid = character:WaitForChild("Humanoid")
	local rootPart = character:WaitForChild("HumanoidRootPart")

	local isFalling = false
	local fallStartY = 0
	local hasFallenEnough = false

	local hitFloorSound = Instance.new("Sound")
	hitFloorSound.Parent = rootPart
	hitFloorSound.SoundId = "rbxassetid://106481884595394"

	local attachedVFX = nil

	humanoid.StateChanged:Connect(function(_, state)
		if state == Enum.HumanoidStateType.Freefall then
			isFalling = true
			fallStartY = rootPart.Position.Y
			hasFallenEnough = false
		elseif state == Enum.HumanoidStateType.Landed and isFalling then
			isFalling = false
			local fallEndY = rootPart.Position.Y
			local distanceFallen = fallStartY - fallEndY
			if distanceFallen >= MIN_SAFE_FALL then
				hasFallenEnough = true
			end
		end
	end)

	rootPart.Touched:Connect(function(hit)
		-- Skip if teleporting from void fall
		if rootPart.Position.Y < FALL_VOID_Y then return end

		local ignoredNames = {
			["Point"] = true,
			["END_GENERATION"] = true,
		}
		if ignoredNames[hit.Name] then return end

		local startY = getStartY()
		local belowStart = rootPart.Position.Y < startY
		local isRealFall = hasFallenEnough
		local forceFall = belowStart and isFalling

		if isRealFall or forceFall then
			if not hit:IsDescendantOf(humanoid.Parent) then
				local ignoreList = buildIgnoreList(character)

				-- Water check
				local waterRayParams = makeRaycastParams(ignoreList)
				local waterRay = workspace:Raycast(rootPart.Position + Vector3.new(0,2,0), Vector3.new(0,-10,0), waterRayParams)
				if waterRay and waterRay.Material == Enum.Material.Water then
					return
				end

				local fallDistance = math.max(0, fallStartY - rootPart.Position.Y)
				if fallDistance < MIN_SAFE_FALL then return end

				-- Crater Raycast
				local craterRayParams = makeRaycastParams(ignoreList)
				local craterRay = workspace:Raycast(rootPart.Position + Vector3.new(0,2,0), Vector3.new(0,-10,0), craterRayParams)

				-- Only make craters if BELOW start part
				if rootPart.Position.Y < startY then
					if craterRay then
						CraterModule.CreateCrater(35, 7, craterRay)
						CraterModule.CreateCrater(-35, 6.3, craterRay)
					else
						CraterModule.CreateCrater(35, 7, {
							Position = rootPart.Position - Vector3.new(0,3,0),
							Normal = Vector3.new(0,1,0),
							Instance = nil
						})
					end
				end

				-- Tell server to handle damage and authoritative crater
				FALL_DAMAGE_EVENT:FireServer(fallDistance, rootPart.Position)

				-- Play impact sound locally
				local soundClone = hitFloorSound:Clone()
				soundClone.Parent = rootPart
				soundClone:Play()
				Debris:AddItem(soundClone, 2)

				hasFallenEnough = false
			end
		end
	end)

	humanoid.Died:Connect(function()
		if attachedVFX then
			attachedVFX:Destroy()
			attachedVFX = nil
		end
	end)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end

-- Listen for crater + sound effect broadcast from server
CRATER_EFFECT_EVENT.OnClientEvent:Connect(function(position)
	local sound = WhooshSoundTemplate:Clone()
	sound.Parent = player.Character:WaitForChild("HumanoidRootPart")
	sound:Play()
	Debris:AddItem(sound, 3)

	CameraShakeModule.Shake(0.3, 0.4, true)

	task.delay(0.2, function()
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local vfxPart = Instance.new("Part")
			vfxPart.Anchored = true
			vfxPart.CanCollide = false
			vfxPart.CanTouch = false
			vfxPart.Transparency = 1
			vfxPart.Size = Vector3.new(1,1,1)
			vfxPart.CFrame = hrp.CFrame
			vfxPart.Parent = workspace

			local vfx = TeleportVFXTemplate:Clone()
			vfx.Parent = vfxPart
			if vfx:IsA("ParticleEmitter") then
				vfx.Enabled = true
			end

			Debris:AddItem(vfxPart, 4)
		end
	end)
end)

TELEPORT_EVENT.OnClientEvent:Connect(function(position)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local sound = WhooshSoundTemplate:Clone()
	sound.Parent = hrp
	sound:Play()
	Debris:AddItem(sound, 3)

	local vfx = TeleportVFXTemplate:Clone()
	vfx.Parent = hrp
	if vfx:IsA("ParticleEmitter") then
		vfx.Enabled = true
	end

	Debris:AddItem(vfx, 3)
end)