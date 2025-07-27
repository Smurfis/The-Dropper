local sound = game.SoundService.SoundGroup.Collect:Clone()
sound.Parent = script.Parent.HumanoidRootPart

script.Parent.HumanoidRootPart.Touched:Connect(function(part)
	if part.Name ~= "Point" then return end
	sound:Play()
	part:Destroy()
	game.ReplicatedStorage.Remotes.Point:FireServer()
end)
