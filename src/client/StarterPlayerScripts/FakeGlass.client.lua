-- Services
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

-- Remotes
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local ROUND_RESET_EVENT = Remotes:WaitForChild("RoundReset")
local STATE_UPDATE_EVENT = Remotes:WaitForChild("PlayerStateUpdate")
local PLACE_LOCAL_BARRIER_EVENT = Remotes:WaitForChild("PlaceLocalBarrier") -- new remote for local glass

-- Assets
local GLASS_TEMPLATE = ReplicatedStorage:WaitForChild("Glass")

-- Server-owned glass (real barrier)
local serverGlass = Workspace:FindFirstChild("Glass") -- use FindFirstChild in case it’s not ready yet
local localGlass -- client-only personal glass
local currentState = nil

--== Helper Functions ==--
local function tweenTransparency(part, targetTransparency, duration, callback)
	if not part or not part:IsDescendantOf(Workspace) then return end
	local tweenInfo = TweenInfo.new(duration or 0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	local tween = TweenService:Create(part, tweenInfo, {Transparency = targetTransparency})
	tween:Play()
	if callback then
		tween.Completed:Connect(callback)
	end
end

local function getEndGeneration()
	local obbyParts = workspace:FindFirstChild("ObbyParts")
	if obbyParts then
		return obbyParts:FindFirstChild("END_GENERATION")
	end
	return nil
end

local function buildIgnoreList(character)
	local ignored = {character}
	local endGen = getEndGeneration()
	if endGen then
		table.insert(ignored, endGen)
	end
	local glass = workspace:FindFirstChild("Glass")
	if glass then
		table.insert(ignored, glass)
	end
	return ignored
end

--== Local barrier management ==--
local function placeLocalBarrier()
    print("[Client] Placing local barrier...")

    if localGlass then
        localGlass:Destroy()
    end

    -- Always clone from ReplicatedStorage (never depends on Workspace glass existing)
    localGlass = GLASS_TEMPLATE:Clone()
    localGlass.Transparency = 1
    localGlass.CanCollide = false
    localGlass.Anchored = true

    -- Position it where the server's barrier is, if it exists
    local serverGlass = Workspace:FindFirstChild("Glass")
    if serverGlass then
        localGlass.CFrame = serverGlass.CFrame
    else
        warn("[Client] Server glass missing, placing local barrier at origin")
        localGlass.CFrame = CFrame.new(10.5, 4660.09, 61.75) -- fallback position
		localGlass.Anchored = true
    end

    localGlass.Parent = Workspace
    localGlass.Name = "localGlass"

    tweenTransparency(localGlass, 0.4, 0.5)
end

local function removeLocalBarrier()
	if localGlass then
		tweenTransparency(localGlass, 1, 0.5, function()
			if localGlass then
				localGlass:Destroy()
				localGlass = nil
			end
		end)
	end
end

--== Update Glass Visibility ==--
local function updateGlassVisibility(state)
	currentState = state
	-- Always refetch server glass dynamically
	serverGlass = Workspace:FindFirstChild("Glass")

	if state == "PLAYING" then
		if serverGlass then
			serverGlass.LocalTransparencyModifier = 1
		end
		if localGlass then
			localGlass.CanCollide = false
		end
		removeLocalBarrier()
	elseif state == "WAITING" then
		if serverGlass then
			serverGlass.LocalTransparencyModifier = 0
		end
		placeLocalBarrier()
		if localGlass then
			localGlass.Transparency = 0.4
			localGlass.CanCollide = true
		end
	end
end

--== Remote Connections ==--
STATE_UPDATE_EVENT.OnClientEvent:Connect(updateGlassVisibility)

ROUND_RESET_EVENT.OnClientEvent:Connect(function()
	removeLocalBarrier()
	updateGlassVisibility("WAITING")
end)

-- Fired by server when a player dies or joins mid-round
PLACE_LOCAL_BARRIER_EVENT.OnClientEvent:Connect(function()
	placeLocalBarrier()
end)
