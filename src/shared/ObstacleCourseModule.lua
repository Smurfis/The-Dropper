-- ObstacleCourseModule.lua
local ObstacleCourseModule = {}

local workspace = game.Workspace
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local END_GENERATION = workspace.ObbyParts:WaitForChild("END_GENERATION")
local GLASS_TEMPLATE = ReplicatedStorage:WaitForChild("Glass")
local SeedValue = ReplicatedStorage:WaitForChild("Seed") -- <- Your Seed object

local random
local isGenerating = false
local glassBarrierInstance = nil

-- Reinitialize RNG using the current seed
function ObstacleCourseModule:updateRandom()
	random = Random.new(SeedValue.Value)
end

ObstacleCourseModule:updateRandom()

-- Listen for seed changes (if you ever want to regenerate with a new seed)
SeedValue.Changed:Connect(function()
	ObstacleCourseModule:updateRandom()
end)

function ObstacleCourseModule.generateObstacleCourse(startPart)
	if isGenerating then return end
	isGenerating = true

	local models = {}
	local children = ReplicatedStorage.Models:GetChildren()
	table.sort(children, function(a, b) return a.Name < b.Name end)

	for _, child in ipairs(children) do
		local chance = child:GetAttribute("Chance") or 1
		for i = 1, chance do
			table.insert(models, child)
		end
	end

	local maxSegments = 40
	local maxDistance = 5000
	local distanceTraveled = 0

	for i = 1, maxSegments do
		local model = models[random:NextInteger(1, #models)]:Clone()
		model:PivotTo(startPart.CFrame)
		model.Parent = workspace.ObbyParts

		if (model.End.Position - END_GENERATION.Position).Magnitude < 10 then
			print("Reached END_GENERATION. Stopping generation.")
			break
		end

		local segmentSize = (model.End.Position - startPart.Position).Magnitude
		distanceTraveled += segmentSize
		if distanceTraveled >= maxDistance then
			print("Reached max distance. Stopping generation.")
			break
		end

		startPart = model.End
		model.End.Transparency = 1
		model.End.CanCollide = false
		model.Start.Transparency = 1
		model.Start.CanCollide = false
	end

	workspace.Start.Transparency = 1
	workspace.Start.CanCollide = false
	isGenerating = false
end

function ObstacleCourseModule.removeExistingModels()
	for _, part in pairs(workspace.ObbyParts:GetDescendants()) do
		if part:IsA("Model") then
			part:Destroy()
		end
	end
end

function ObstacleCourseModule.placeGlassBarrier()
	if glassBarrierInstance then glassBarrierInstance:Destroy() end
	glassBarrierInstance = GLASS_TEMPLATE:Clone()
	glassBarrierInstance.Transparency = 0.4
	glassBarrierInstance.CanCollide = true
	glassBarrierInstance.Parent = workspace
	return glassBarrierInstance
end

function ObstacleCourseModule.setGlassBarrier(instance)
	glassBarrierInstance = instance
end

function ObstacleCourseModule.setGlassY()
	if glassBarrierInstance and glassBarrierInstance:IsA("BasePart") then
		return glassBarrierInstance.Position.Y
	else
		return 0
	end
end

function ObstacleCourseModule.getGlassBarrierInstance()
	return glassBarrierInstance
end

function ObstacleCourseModule.removeGlassBarrier()
	if not glassBarrierInstance then return end

	local TweenService = game:GetService("TweenService")
	local tweenInfo = TweenInfo.new(1, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
	local tween = TweenService:Create(glassBarrierInstance, tweenInfo, {Transparency = 1})
	tween:Play()
	tween.Completed:Connect(function()
		glassBarrierInstance.CanCollide = false
		glassBarrierInstance:Destroy()
		glassBarrierInstance = nil
	end)
end

return ObstacleCourseModule
