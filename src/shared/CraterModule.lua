local CraterModule = {}

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local CRATER_PIECES = 16

local StartPart = game.workspace.Start

-- Creates crater pieces around the impact position and normal
function CraterModule.CreateCrater(rotation, radius, hitResult)
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = workspace.VFX:GetChildren()

	-- Pre-check if ground exists below impact
	local groundCheck = workspace:Raycast(hitResult.Position + hitResult.Normal * 4, hitResult.Normal * -10, rayParams)
	if not groundCheck then
		return -- no suitable ground, skip crater
	end

	for i = 0, CRATER_PIECES - 1 do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanQuery = false
		part.CanCollide = false
		part.CanTouch = false
		part.Parent = workspace.VFX
		part.Name = "CraterPart"
		part.Size = Vector3.new(
			(2 * math.pi * radius) / CRATER_PIECES,
			math.random(radius * 0.1 * 10, radius * 0.3 * 10) / 10,
			math.random(radius * 0.1 * 10, radius * 0.3 * 10) / 10
		)

		part.CFrame = CFrame.new(hitResult.Position, hitResult.Position + hitResult.Normal)
			* CFrame.Angles(math.rad(90), math.rad((i - 1) * 360 / CRATER_PIECES), 0)
			* CFrame.new(0, 0, -radius)
			* CFrame.Angles(math.rad(rotation), 0, 0)

		local detect = workspace:Raycast(part.Position + hitResult.Normal * 4, hitResult.Normal * -5, rayParams)
		if detect then
			part.Position = detect.Position + hitResult.Normal * -4
			part.Material = detect.Material
			part.Color = detect.Instance.Color

			TweenService:Create(part, TweenInfo.new(0.2, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
				Position = part.Position + hitResult.Normal * 4
			}):Play()

			task.spawn(function()
				Debris:AddItem(part, 4)
				task.wait(2)
				TweenService:Create(part, TweenInfo.new(1, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), {
					Position = part.Position + hitResult.Normal * -8
				}):Play()
			end)
		else
			part:Destroy()
		end
	end
end


return CraterModule
