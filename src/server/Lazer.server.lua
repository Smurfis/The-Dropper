--== Services ==--
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local PlayerManager = require(ReplicatedStorage.Modules.PlayerManager) -- Adjust the path accordingly

--== Remotes ==--
local Remotes = ReplicatedStorage.Remotes
local LazerDamageEvent = Remotes:WaitForChild("LazerDamage")

-- Debounce table to prevent spamming damage on the same player
local debouncePlayers = {}

local color1 = Color3.fromRGB(100, 0, 0)
local color2 = Color3.fromRGB(255, 80, 80)

-- Creates a small invisible part 2 studs in front of the given position
-- and attaches a PointLight to it
local function createPointLightAtPosition(position, parent)
	local holder = Instance.new("Part")
	holder.Name = "DamageLightHolder"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.CanCollide = false
	holder.Anchored = true
	holder.Massless = true
	holder.CFrame = CFrame.new(position)
	holder.Parent = parent

	local pl = Instance.new("PointLight")
	pl.Name = "DamagePointLight"
	pl.Range = 20
	pl.Brightness = 30
	pl.Color = color1
	pl.Enabled = false
	pl.Shadows = true
	pl.Parent = holder

	return holder, pl
end

-- Flicker the PointLight by tweening brightness to 0 and back repeatedly
local function flickerPointLight(pl)
	if not pl then return end
	pl.Enabled = true
	local tweenInfo = TweenInfo.new(0.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 4, true)
	local tween = TweenService:Create(pl, tweenInfo, {Brightness = 0})
	tween:Play()
	tween.Completed:Wait()
	pl.Enabled = false
	pl.Brightness = 30
end

-- Flicker the Highlight's FillTransparency a few times for effect
local function flickerHighlight(highlight)
	if not highlight then return end
	local tweenInfo = TweenInfo.new(0.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true)
	local tween = TweenService:Create(highlight, tweenInfo, {FillTransparency = 0.5})
	tween:Play()
	tween.Completed:Wait()
	highlight.FillTransparency = 0
end

-- Get average Color3 of all textures on a part, fallback to part.Color
local function getAverageTextureColor(part)
	if not part or not part:IsA("BasePart") then return Color3.new(1, 0, 0) end -- red fallback

	local textures = {}
	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("Texture") then
			table.insert(textures, child)
		end
	end

	if #textures == 0 then
		return part.Color
	end

	local r, g, b = 0, 0, 0
	for _, tex in ipairs(textures) do
		local c = tex.Color3
		r = r + c.R
		g = g + c.G
		b = b + c.B
	end

	local count = #textures
	return Color3.new(r/count, g/count, b/count)
end

local function playLaserDeathEffect(player, fillColor)
	if not player or not player.Character then return end
	local char = player.Character
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local highlight = Instance.new("Highlight")
	highlight.FillColor = fillColor or Color3.fromRGB(255, 0, 0)
	highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Adornee = char
	highlight.Parent = char

	if humanoid then
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
	end

	local anchoredParts = {}
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and not part.Anchored then
			part.Anchored = true
			table.insert(anchoredParts, part)
		end
	end

	-- Position 2 studs in front horizontally (ignoring vertical tilt)
	local hrpPos = hrp.Position
	local lookVector = hrp.CFrame.LookVector
	local horizontalLook = Vector3.new(lookVector.X, 0, lookVector.Z)
	if horizontalLook.Magnitude == 0 then
		horizontalLook = Vector3.new(0, 0, -1) -- fallback forward direction
	else
		horizontalLook = horizontalLook.Unit
	end

	-- Move point light a bit lower (1.5 studs down)
	local frontPosition = hrpPos + horizontalLook * 2 - Vector3.new(0, 1.5, 0)

	local lightHolder, pointLight = createPointLightAtPosition(frontPosition, char)
	pointLight.Enabled = true

	for i = 1, 3 do
		flickerPointLight(pointLight)
		flickerHighlight(highlight)
	end

	local tweenInfo = TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local targetCFrame = char:GetPrimaryPartCFrame() + Vector3.new(0, 3, 0)

	local tween = TweenService:Create(char.PrimaryPart, tweenInfo, {CFrame = targetCFrame})
	tween:Play()


	-- Tween parts transparency out (fade out)
	local fadeOutTweens = {}
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			local tween = TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Transparency = 1})
			tween:Play()
			table.insert(fadeOutTweens, tween)
		end
	end

	-- Wait for fade out to complete
	for _, tween in ipairs(fadeOutTweens) do
		tween.Completed:Wait()
	end
	
	-- Make HumanoidRootPart visible again after fade-in
	if hrp then
		hrp.Transparency = 0
		hrp.CanCollide = true
	end

	-- Wait a short delay while fully faded out (optional, can tweak)
	task.wait(0.5)

	-- Tween parts transparency back to 0 (fade in)
	local fadeInTweens = {}
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") then
			local tween = TweenService:Create(part, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Transparency = 0})
			tween:Play()
			table.insert(fadeInTweens, tween)
		end
	end

	-- Wait for fade in to complete
	for _, tween in ipairs(fadeInTweens) do
		tween.Completed:Wait()
	end

	task.delay(0.6, function()
		if humanoid then
			humanoid.BreakJointsOnDeath = false

			humanoid.PlatformStand = false
			humanoid.AutoRotate = true
		end
		for _, part in ipairs(anchoredParts) do
			if part and part.Parent then
				part.Anchored = false
			end
		end
		highlight:Destroy()
		if pointLight then
			pointLight.Enabled = false
			pointLight:Destroy()
		end
		if lightHolder then
			lightHolder:Destroy()
		end
	end)
end

-- Kill player, prevent repeated hits by debouncing, play laser effect and fire damage event
local function killPlayer(player, laserPart)
	if not player or not player.Character then return end
	if debouncePlayers[player] then return end
	debouncePlayers[player] = true

	local fillColor = getAverageTextureColor(laserPart)
	task.spawn(function()
		playLaserDeathEffect(player, fillColor)
		task.wait(0.4)

		if player and player.Character and player.Character:FindFirstChild("Humanoid") then
			-- Set player state to DEAD
			PlayerManager:SetState(player, PlayerManager.States.DEAD)

			LazerDamageEvent:FireServer(player, player.Character.Humanoid.MaxHealth)
		end

		task.wait(2)
		debouncePlayers[player] = nil
	end)
end

-- Animate laser part color and texture scrolling
local function animateLaser(part)
	if not part:IsA("BasePart") then return end

	local textures = {}
	for _, child in ipairs(part:GetChildren()) do
		if child:IsA("Texture") then
			table.insert(textures, child)
		end
	end

	task.spawn(function()
		while part.Parent do
			local tweenInfo = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

			local tweenTo = TweenService:Create(part, tweenInfo, {Color = color2})
			tweenTo:Play()
			tweenTo.Completed:Wait()

			local tweenBack = TweenService:Create(part, tweenInfo, {Color = color1})
			tweenBack:Play()
			tweenBack.Completed:Wait()
		end
	end)

	local scrollDuration = 3
	local scrollSpeed = 1 / scrollDuration
	local offsetV = 0

	local conn
	conn = RunService.Heartbeat:Connect(function(dt)
		if not part.Parent then
			conn:Disconnect()
			return
		end

		offsetV = (offsetV + scrollSpeed * dt) % 1
		for _, tex in ipairs(textures) do
			tex.StudsPerTileU = 15
			tex.StudsPerTileV = 15
			tex.OffsetStudsV = offsetV
		end
	end)
end

local function connectLaser(part)
	if not part:IsA("BasePart") then return end

	part.Touched:Connect(function(hit)
		local player = game.Players:GetPlayerFromCharacter(hit.Parent)
		if player and player.Character then
			local hum = player.Character:FindFirstChild("Humanoid")
			if hum then
				hum.Health = 0 -- Instantly kill the player
				killPlayer(player, part)
			end
		end
	end)

	task.spawn(animateLaser, part)
end

-- Connect all existing lasers on startup
for _, part in ipairs(workspace:GetDescendants()) do
	if part:IsA("BasePart") and part.Name:lower() == "lazer" then
		connectLaser(part)
	end
end

-- Connect lasers added dynamically
workspace.DescendantAdded:Connect(function(obj)
	if obj:IsA("BasePart") and obj.Name:lower() == "lazer" then
		connectLaser(obj)
	end
end)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function(character)
		-- Clear debounce so player can be damaged again
		debouncePlayers[player] = nil

		-- Hide HumanoidRootPart initially
		local hrp = character:WaitForChild("HumanoidRootPart", 5)
		if hrp then
			hrp.Transparency = 1
			hrp.CanCollide = false
		end

		-- Reset anchored parts and transparency to avoid stuck states, but skip HumanoidRootPart
		for _, part in ipairs(character:GetDescendants()) do
			if part:IsA("BasePart") then
				if part.Name ~= "HumanoidRootPart" then
					part.Anchored = false
					part.Transparency = 0
				end
			end
			if part.Name == "DamageLightHolder" then
				part:Destroy()
			end
		end

		-- Remove any leftover Highlight instances
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Highlight") then
				child:Destroy()
			end
		end

		-- Reset humanoid state if present
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.AutoRotate = true
			humanoid.BreakJointsOnDeath = true
		end
	end)
end)
