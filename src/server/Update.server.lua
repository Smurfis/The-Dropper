local ReplicatedStorage = game:GetService("ReplicatedStorage")
local NotifyAllPlayers = ReplicatedStorage.Remotes:WaitForChild("NotifyAllPlayers")

-- Function to notify everyone
local function notifyAll(text, toastType, duration)
	NotifyAllPlayers:FireAllClients(text, toastType, duration)
end

-- Example usage:
notifyAll("Server is restarting soon!", "Warning", 5)
