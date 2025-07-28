local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerManager = require(ReplicatedStorage.Modules.PlayerManager)
local damageEvent = game.ReplicatedStorage.Remotes.Damage

-- Function to damage the player to 0 health and set their state to DEAD
local function killPlayer(player)
	if player and player.Character and player.Character:FindFirstChild("Humanoid") then
		local humanoid = player.Character:FindFirstChild("Humanoid")

		-- Set player state to DEAD
		PlayerManager:SetState(player, PlayerManager.States.DEAD)

		-- Use MaxHealth so it's always a kill
		damageEvent:FireServer(player, humanoid.MaxHealth)
	end
end
