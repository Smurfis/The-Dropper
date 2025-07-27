local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RotateEvent = ReplicatedStorage.Remotes:WaitForChild("Rotate")

-- This script allows you to determine the rotation of a part by naming
-- it Rotate and giving it the RotateDirection or RotateSpeed attribute
-- directions [Left], [Right], [Up], [Down]

local ObbyParts = game.Workspace.ObbyParts

function rotateModel(model)
	while true do
		wait(0.01)
		for _, rotatePart in ipairs(model:GetDescendants()) do
			if rotatePart.Name == "Rotate" then
				local rotateDirection = rotatePart:GetAttribute("RotateDirection")
				if not rotateDirection then
					rotateDirection = "Left"
				end
				local rotateSpeed = rotatePart:GetAttribute("RotateSpeed") or 2

				if rotateDirection == "Left" then
					rotatePart.CFrame = rotatePart.CFrame * CFrame.fromAxisAngle(Vector3.new(0,1,0), math.rad(rotateSpeed))
				elseif rotateDirection == "Right" then
					rotatePart.CFrame = rotatePart.CFrame * CFrame.fromAxisAngle(Vector3.new(0,1,0), math.rad(-rotateSpeed))
				elseif rotateDirection == "Up" then
					rotatePart.CFrame = rotatePart.CFrame * CFrame.fromAxisAngle(Vector3.new(1,0,0), math.rad(-rotateSpeed))
				elseif rotateDirection == "Down" then
					rotatePart.CFrame = rotatePart.CFrame * CFrame.fromAxisAngle(Vector3.new(1,0,0), math.rad(rotateSpeed))
				end
			end
		end
	end

end

for _, model in ipairs(ObbyParts:GetChildren()) do
	if model:IsA("Model") then
		coroutine.wrap(rotateModel)(model)
	end
end

ObbyParts.ChildAdded:Connect(function(model)
	if model:IsA("Model") then
		coroutine.wrap(rotateModel)(model)
	end
end)

RotateEvent.OnClientEvent:Connect(function()
	for _, model in ipairs(ObbyParts:GetChildren()) do
		if model:IsA("Model") then
			coroutine.wrap(rotateModel)(model)
		end
	end
end)