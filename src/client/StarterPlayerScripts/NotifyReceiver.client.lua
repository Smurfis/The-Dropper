-- StarterPlayer/NotifyReceiver.client.lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local NotificationManager = require(ReplicatedStorage.Modules:WaitForChild("NotificationManager")) -- adjust path

Remotes.NotifyAllPlayers.OnClientEvent:Connect(function(text, toastType, duration)
	NotificationManager:ShowToast(text, toastType, duration)
end)

Remotes.NotifyClient.OnClientEvent:Connect(function(message, toastType, duration)
	NotificationManager:ShowToast(message, toastType, duration)
end)

Remotes.NotifyAllClients.OnClientEvent:Connect(function(message, toastType, duration)
	NotificationManager:ShowToast(message, toastType, duration)
end)

local lastCountdownTime = 0
local countdownCooldown = 10 -- seconds

Remotes.ShowCountdown.OnClientEvent:Connect(function(text, duration)
	local currentTime = os.time()
	if currentTime - lastCountdownTime < countdownCooldown then
		return -- ignore if countdown was recently shown
	end
	lastCountdownTime = currentTime
	NotificationManager:ShowToast(text, "Countdown", duration)
end)
