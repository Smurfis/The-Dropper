--// ServerScriptService/AdminCommandHandler.lua
local TextService = game:GetService("TextService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local DataStoreService = game:GetService("DataStoreService")

local AdminUtils = require(ReplicatedStorage.Modules.AdminUtils)

-- Remotes
local AdminCommandEvent = ReplicatedStorage.Remotes:WaitForChild("AdminCommandEvent")
local NotifyAllPlayers = ReplicatedStorage.Remotes:WaitForChild("NotifyAllPlayers")
local NotifyClient = ReplicatedStorage.Remotes:WaitForChild("NotifyClient")

local BanDataStore = DataStoreService:GetDataStore("BanDataStore")
local BanLogDataStore = DataStoreService:GetDataStore("BanLogDataStore")

-- Filters a string for a specific player
local function filterTextForPlayer(text, player)
	if not player or not player.UserId then
		-- No player to filter for, return original text (or blank?)
		return text
	end

	local success, filterResult = pcall(function()
		return TextService:FilterStringAsync(text, player.UserId)
	end)
	if success then
		-- NonChatString is usually better for UI elements outside chat
		return filterResult:GetNonChatStringForBroadcastAsync()
	else
		-- In case of error, fallback to original text or empty string
		warn("TextService filter error:", filterResult)
		return text
	end
end

-- Send error notification only to admin
local function sendErrorToAdmin(adminPlayer, message)
	warn(message)
	NotifyClient:FireClient(adminPlayer, message, "Error", 5)
end

-- Send info notification only to admin
local function sendInfoToAdmin(adminPlayer, message)
	NotifyClient:FireClient(adminPlayer, message, "Info", 4)
end

-- Notify all players — filter per player if message contains user-generated text
local function notifyAll(message, toastType, duration)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			local filteredMessage = filterTextForPlayer(message, player)
			NotifyClient:FireClient(player, filteredMessage, toastType, duration)
		end)
	end
end

-- Ban player helper: filter ban reason before kicking player
local function banPlayer(userId, reason, lengthSeconds, adminPlayer)
	local banData = {
		Reason = reason ~= "" and reason or nil,
		ExpiresAt = lengthSeconds and (os.time() + lengthSeconds) or nil,
	}

	local success, err = pcall(function()
		BanDataStore:SetAsync(tostring(userId), banData)
	end)
	if not success then
		sendErrorToAdmin(adminPlayer, "Failed to ban userId " .. userId .. ": " .. err)
		return false
	end

	-- Kick if online
	local targetPlayer = Players:GetPlayerByUserId(userId)
	if targetPlayer then
		local kickMessage = "You have been banned from the game."
		if banData.Reason then
			kickMessage = kickMessage .. "\nReason: " .. banData.Reason
		end
		if banData.ExpiresAt then
			local formattedLength = AdminUtils.FormatBanLength(lengthSeconds)
			kickMessage = kickMessage .. "\nDuration: " .. formattedLength
		end
		targetPlayer:Kick(kickMessage)
	end

	return true
end

-- Unban helper
local function unbanPlayer(userId, adminPlayer)
	local success, err = pcall(function()
		BanDataStore:RemoveAsync(tostring(userId))
	end)

	if not success then
		sendErrorToAdmin(adminPlayer, "Failed to unban userId " .. userId .. ": " .. err)
		return false
	end

	return true
end

-- Check if a ban is active (returns boolean, ban data)
local function isBanActive(banData)
	if not banData then
		return false
	end
	if banData.ExpiresAt == nil then
		return true -- Permanent ban
	end
	return os.time() < banData.ExpiresAt
end

-- Kick banned players when they join
Players.PlayerAdded:Connect(function(player)
	local success, banData = pcall(function()
		return BanDataStore:GetAsync(tostring(player.UserId))
	end)

	if not success then
		local adminPlayer = Players:GetPlayerByUserId(AdminUtils.Config.AdminUserId)
		if adminPlayer then
			sendErrorToAdmin(adminPlayer, "Error loading ban status for " .. player.Name .. ": " .. tostring(banData))
		end
		return
	end

	if isBanActive(banData) then
		local kickMsg = "You are banned from this game."
		if banData.Reason then
			kickMsg = kickMsg .. "\nReason: " .. banData.Reason
		end
		if banData.ExpiresAt then
			local remaining = banData.ExpiresAt - os.time()
			if remaining > 0 then
				kickMsg = kickMsg .. "\nTime left: " .. AdminUtils.FormatBanLength(remaining)
			end
		end
		player:Kick(kickMsg)
	end
end)

-- Main command executor
local function executeCommand(player, command)
	if not command then return end
	command = command:match("^%s*(.-)%s*$") -- trim whitespace

	-- Ignore if it's just a single name (not a real command)
	local firstWord = string.split(command, " ")[1]:lower()
	local validCommands = {
		shutdown = true,
		viewbans = true,
		kick = true,
		broadcast = true,
		ban = true,
		unban = true,
		setstat = true,
	}

	if not validCommands[firstWord] then
		return -- silently ignore non-commands (like just typing a name)
	end

	if not AdminUtils:HasPermission(player.UserId, firstWord) then
		warn(player.Name .. " tried to run admin command: " .. command)
		NotifyClient(player, "Warning you do not have access to this command" .. command, "Error", 5)
		local AttemptLogStore = DataStoreService:GetDataStore("AdminAttemptLogs") -- 1337 PWNED When did you do it?
		local logEntry = {
			UserId = player.UserId,
			PlayerName = player.Name,
			Command = command,
			Timestamp = os.time()
		}
		pcall(function()
			local formattedTime = AdminUtils.FormatDateTime(os.time())
			local safeName = string.gsub(player.Name, "%W", "_") -- sanitize for datastore keys
			local key = AdminUtils.GenerateLogKey("Attempt", player, os.time())
			AttemptLogStore:SetAsync(key, logEntry)
		end)
		return
	end


	local args = string.split(command, " ")
	local cmd = string.lower(args[1])
	
	local validCommands = {
		shutdown = true,
		viewbans = true,
		kick = true,
		broadcast = true,
		ban = true,
		unban = true,
		setstat = true,
	}

	if not validCommands[cmd] then
		sendErrorToAdmin(player, "Unknown command: " .. cmd)
		return
	end


	if cmd == "shutdown" then
		notifyAll("Server shut-down, you will be teleported to the reserved server!", "Warning", 3)
		task.wait(2)
		AdminUtils.TeleportAllPlayersToReservedServer()
		
	elseif cmd == "viewbans" then
		-- Get all bans from DataStore
		local pages
		local success, err = pcall(function()
			pages = BanDataStore:ListKeysAsync(Enum.DataStoreRequestType.GetSorted, 50) -- first 50 bans
		end)

		if not success then
			sendErrorToAdmin(player, "Failed to fetch ban list: " .. tostring(err))
			return
		end

		local bans = {}
		while true do
			for _, key in ipairs(pages:GetCurrentPage()) do
				local userId = key.KeyName
				local banSuccess, banData = pcall(function()
					return BanDataStore:GetAsync(userId)
				end)
				if banSuccess and banData then
					local status = isBanActive(banData) and "ACTIVE" or "EXPIRED"
					local reason = banData.Reason or "No reason"
					local expires = banData.ExpiresAt and os.date("%c", banData.ExpiresAt) or "Permanent"
					table.insert(bans, "UserId: " .. userId .. " | " .. status .. " | Reason: " .. reason .. " | Expires: " .. expires)
				end
			end
			if pages.IsFinished then break end
			pages:AdvanceToNextPageAsync()
		end

		-- Send results back to admin
		if #bans == 0 then
			NotifyClient:FireClient(player, "No bans found.", "Info", 5)
		else
			local message = "Ban List:\n" .. table.concat(bans, "\n")
			NotifyClient:FireClient(player, message, "Info", 10)
		end

		-- When kicking with reason (kick command)
	elseif cmd == "kick" then
		local targetName = args[2]
		local reason = table.concat(args, " ", 3)
		if not targetName then
			sendErrorToAdmin(player, "Usage: kick <playerName> [reason]")
			return
		end

		local target = Players:FindFirstChild(targetName)
		if target then
			task.spawn(function()
				local filteredReason = reason ~= "" and filterTextForPlayer(reason, target) or "Kicked by admin."
				target:Kick(filteredReason)
			end)

			NotifyClient:FireClient(player, "Kicked " .. targetName, "Success", 3)

			task.spawn(function()
				local notifyMsg = "You have been kicked. Reason: "
					.. (reason ~= "" and filterTextForPlayer(reason, target) or "Kicked by admin.")
				NotifyClient:FireClient(target, notifyMsg, "Error", 5)
			end)
		else
			sendErrorToAdmin(player, "Player not found: " .. targetName)
		end

		-- Broadcast command: filter per player
	elseif cmd == "broadcast" then
		-- broadcast [mode] [message]
		local mode = string.lower(args[2] or "")
		local messageStartIndex = 2

		-- Check if mode is valid
		if mode == "self" or mode == "anon" then
			messageStartIndex = 3
		else
			mode = "anon"
		end

		local message = table.concat(args, " ", messageStartIndex)
		if message == "" then
			message = "No message provided."
		end

		message = filterTextForPlayer(message, player)

		local prefix
		if mode == "self" then
			prefix = "🛠️ " .. player.DisplayName .. ": "
		else
			prefix = "📢 Announcement: "
		end

		notifyAll(prefix .. message, "Info", 5)
	elseif cmd == "ban" then
		local target = args[2]
		local reason = ""
		local lengthStr = nil

		if not target then
			sendErrorToAdmin(player, "Usage: ban <playerName|userId> [reason] [length]")
			return
		end

		-- Parse ban command arguments:
		-- Format: ban target [reason...] [length]
		-- We'll try to detect if last arg looks like a length specifier like '1d', '2w', etc.
		if #args >= 4 then
			local possibleLength = args[#args]
			local parsedLength = AdminUtils.ParseBanLength(possibleLength)
			if parsedLength then
				lengthStr = possibleLength
				reason = table.concat(args, " ", 3, #args - 1)
			else
				reason = table.concat(args, " ", 3)
			end
		elseif #args == 3 then
			reason = args[3]
		end

		local userId, errMsg = AdminUtils.GetUserIdFromInput(target)
		if not userId then
			sendErrorToAdmin(player, errMsg)
			return
		end

		local lengthSeconds = lengthStr and AdminUtils.ParseBanLength(lengthStr) or nil

		-- Now filter the reason for the target player, if they are online
		local targetPlayer = Players:GetPlayerByUserId(userId)
		if targetPlayer and reason ~= "" then
			-- Run filtering asynchronously, but keep reason filtered for kick and notify
			local filteredReason = filterTextForPlayer(reason, targetPlayer)
			reason = filteredReason or reason -- fallback if filter fails
		end

		local success = banPlayer(userId, reason, lengthSeconds, player)
		if success then
			local msg = "Banned userId " .. userId
			if reason ~= "" then
				msg = msg .. " with reason: " .. reason
			end
			if lengthSeconds then
				msg = msg .. " for " .. AdminUtils.FormatBanLength(lengthSeconds)
			else
				msg = msg .. " permanently"
			end
			NotifyClient:FireClient(player, msg, "Success", 5)

			if targetPlayer then
				local kickMsg = "You have been banned from the game."
				if reason ~= "" then
					kickMsg = kickMsg .. "\nReason: " .. reason
				end
				if lengthSeconds then
					kickMsg = kickMsg .. "\nDuration: " .. AdminUtils.FormatBanLength(lengthSeconds)
				end
				NotifyClient:FireClient(targetPlayer, kickMsg, "Error", 6)
			end
		end
	elseif cmd == "unban" then
		local target = args[2]
		if not target then
			sendErrorToAdmin(player, "Usage: unban <playerName|userId>")
			return
		end

		local userId, errMsg = AdminUtils.GetUserIdFromInput(target)
		if not userId then
			sendErrorToAdmin(player, errMsg)
			return
		end

		local success = unbanPlayer(userId, player)
		if success then
			NotifyClient:FireClient(player, "Unbanned userId " .. userId .. " successfully.", "Success", 3)
		end
	elseif cmd == "setstat" then
		local targetName = args[2]
		local statName = args[3]
		local value = tonumber(args[4])

		if not (targetName and statName and value) then
			sendErrorToAdmin(player, "Usage: setstat <playerName> <statName> <value>")
			return
		end

		local target = Players:FindFirstChild(targetName)
		if target and target:FindFirstChild("leaderstats") then
			local stat = target.leaderstats:FindFirstChild(statName)
			if stat then
				stat.Value = value
				NotifyClient:FireClient(
					player,
					"Set " .. targetName .. "'s " .. statName .. " to " .. value,
					"Success",
					3
				)
				NotifyClient:FireClient(
					target,
					"Your " .. statName .. " has been set to " .. value .. " by admin.",
					"Info",
					3
				)
			else
				sendErrorToAdmin(player, "Stat not found: " .. statName)
			end
		else
			sendErrorToAdmin(player, "Player not found: " .. targetName)
		end
	else
		sendErrorToAdmin(player, "Unknown command: " .. cmd)
	end
end

AdminCommandEvent.OnServerEvent:Connect(executeCommand)
