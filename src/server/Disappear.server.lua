local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DisappearEvent = ReplicatedStorage.Remotes.Disappear

local function handleDisappear(part)
	local speed = part:GetAttribute("DisappearSpeed") or 1
	local respawn = part:GetAttribute("Respawn") or 0

	local transparency = part.Transparency or 0
	local canCollide = part.CanCollide or true

	while transparency < 1 do
		wait()

		transparency = transparency + (.1/speed)
		part.Transparency = transparency
	end

	part.CanCollide = false

	if respawn ~= 0 then
		wait(respawn)

		part.Transparency = 0
		part.CanCollide = true
	end
end

local function onPartTouched(part, otherPart)
	if otherPart.Parent:FindFirstChild("Humanoid") then
		local hasDisappearSpeed = part:GetAttribute("DisappearSpeed") ~= nil
		local hasRespawn = part:GetAttribute("Respawn") ~= nil

		if hasDisappearSpeed and hasRespawn then
			handleDisappear(part)
		else
			warn("Part missing DisappearSpeed or Respawn attribute")
		end
	end
end

for _, part in ipairs(game.Workspace:GetDescendants()) do
	if part.Name == "Disappear" then
		part.Touched:Connect(function(otherPart)
			onPartTouched(part, otherPart)
		end)
	end
end

game.Workspace.DescendantAdded:Connect(function(part)
	if part.Name == "Disappear" then
		part.Touched:Connect(function(otherPart)
			onPartTouched(part, otherPart)
		end)
	end
end)
