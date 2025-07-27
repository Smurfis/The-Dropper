game.ReplicatedStorage.Remotes.Damage.OnServerEvent:Connect(function(player, damage)
	player.Character.Humanoid:TakeDamage(damage)
end)