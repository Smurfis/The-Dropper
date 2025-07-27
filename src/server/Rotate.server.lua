-- Wait for the RemoteEvent to be available on the server
local rotateEvent = game.ReplicatedStorage.Remotes.Rotate

-- Listen for when the remote event is fired on the server
rotateEvent.OnServerEvent:Connect(function(player)
	-- Send the event to all the clients in the player's game
	rotateEvent:FireAllClients()
end)
