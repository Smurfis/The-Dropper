-- AdminUtils.lua
local AdminUtils = {}

local TeleportService = game:GetService("TeleportService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AdminCommandEvent = Remotes:WaitForChild("AdminCommandEvent")
local Debris = game:GetService("Debris")
local UserInputService = game:GetService("UserInputService")
local LeaderboardGetPlayerData = ReplicatedStorage.Remotes:WaitForChild("LeaderboardGetPlayerData")

local NORMAL_TEXT_SIZE = 38
local SHRUNK_TEXT_SIZE = 30
local CLEAN_SIZE = UDim2.new(1.2, 0, 0, 60)
local CAROUSEL_SIZE = UDim2.new(1, 0, 0, 50)

--== CONFIG / CONSTANTS ==--
AdminUtils.Config = {
	Name = "neepstars2833",
	AdminUserId = 3791340,
	FriendId = 6096534757
}

--== IS Admin / Friend ==--
function AdminUtils:IsAdmin(userId)
	return userId == self.Config.AdminUserId or userId == self.Config.FriendId
end

--== PERMISSIONS ==--
function AdminUtils:HasPermission(userId, command)
	if userId == self.Config.AdminUserId then
		return true
	end
	if userId == self.Config.FriendId then
		local friendAllowedCommands = {
			["kick"] = true,
			["broadcast"] = true,
		}
		return friendAllowedCommands[command] == true
	end
	return false
end

--== CAROUSEL SUGGESTIONS ==--
local function getCarouselExample(cmd)
	if cmd.cmd == "ban" then
		return "ban <PlayerName/UserId> [reason] [length]"
	elseif cmd.cmd == "kick" then
		return "kick <PlayerName> [reason]"
	else
		return cmd.cmd
	end
end

--== POPUP CREATION ==--
function AdminUtils.CreateAdminPopup(parent, placeholderText)
	local RunService = game:GetService("RunService")
	local popupFrame = Instance.new("Frame")
	popupFrame.Size = CLEAN_SIZE
	popupFrame.Position = UDim2.new(0, 0, .93, 0)
	popupFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
	popupFrame.BorderSizePixel = 0
	popupFrame.Parent = parent
	popupFrame.ZIndex = 1

	local descLabel = Instance.new("TextLabel")
	descLabel.TextYAlignment = Enum.TextYAlignment.Top
	descLabel.Size = UDim2.new(1, -10, 0, 40) -- increase height so multiline fits comfortably
	descLabel.Position = UDim2.new(0, 0, .90, -20)
	descLabel.BackgroundTransparency = 1
	descLabel.TextColor3 = Color3.fromRGB(95, 180, 180)
	descLabel.Font = Enum.Font.Gotham
	descLabel.TextSize = SHRUNK_TEXT_SIZE
	descLabel.TextXAlignment = Enum.TextXAlignment.Center
	descLabel.Text = ""
	descLabel.Parent = popupFrame
	descLabel.ZIndex = 5
	
	local popup = Instance.new("TextBox")
	popup.Size = UDim2.new(1, -10, 1, -10)
	popup.Position = UDim2.new(0, 20, 0, 5)
	popup.Text = tostring(placeholderText)
	popup.PlaceholderText = "."
	popup.PlaceholderColor3 = Color3.fromRGB(95, 180, 180)
	popup.Parent = popupFrame
	popup.Font = Enum.Font.Gotham
	popup.ClearTextOnFocus = false
	popup.TextEditable = true
	popup.BackgroundTransparency = 1
	popup.TextColor3 = Color3.new(1, 1, 1)
	popup.TextXAlignment = Enum.TextXAlignment.Left
	popup.ZIndex = 7
	popup.TextSize = NORMAL_TEXT_SIZE

	local autocompleteLabel = Instance.new("TextLabel")
	autocompleteLabel.Size = popup.Size
	autocompleteLabel.Position = popup.Position
	autocompleteLabel.BackgroundTransparency = 1
	autocompleteLabel.TextColor3 = Color3.fromRGB(95, 180, 180)
	autocompleteLabel.Font = popup.Font
	autocompleteLabel.TextSize = popup.TextSize
	autocompleteLabel.TextXAlignment = Enum.TextXAlignment.Left
	autocompleteLabel.Text = ""
	autocompleteLabel.Parent = popupFrame
	autocompleteLabel.ZIndex = 6
	autocompleteLabel.TextSize = NORMAL_TEXT_SIZE
	
	popup:CaptureFocus()
	popup.SelectionStart = 1
	popup.CursorPosition = 1

	-- Close when focus is lost
	popup.FocusLost:Connect(function(enterPressed)
		if enterPressed and popup.Text ~= "" then
			AdminCommandEvent:FireServer(popup.Text)
		end
		Debris:AddItem(popupFrame, -1)
	end)

	--== Fetch & cache player list ==--
	local cachedPlayers = {}
	if RunService:IsClient() then
		local success, data = pcall(function()
			return LeaderboardGetPlayerData:InvokeServer()
		end)
		if success and data then
			cachedPlayers = data
		end
	end

	--== Commands ==--
	local commands = {
		{cmd = "shutdown", desc = "Shuts down this server and moves all players to a reserved server.", usage = "shutdown"},
		{cmd = "kick", desc = "Kick a player.", usage = "kick <playerName> [reason]"},
		{cmd = "broadcast", desc = "Send a message to all players.", usage = "broadcast [anon|self] <message>"},
		{cmd = "ban", desc = "Ban a player.", usage = "ban <playerName|userId> [reason] [length (1m,1hr,1d,1w,1mo,1y)]"},
		{cmd = "unban", desc = "Unban a player.", usage = "unban <playerName|userId>"},
		{cmd = "setstat", desc = "Set a player's stat.", usage = "setstat <playerName> <statName> <value>"},
	}
	
	-- Dynamically validate based on commands table
	local function isValidCommand(text)
		local firstWord = text:match("^(%S+)")
		if not firstWord then return false end
		firstWord = firstWord:lower()
		for _, cmd in ipairs(commands) do
			if cmd.cmd == firstWord then
				return true
			end
		end
		return false
	end

	--== Autocomplete logic ==--
	local function getBestCompletion(text)
		if text == placeholderText then return nil end
		local args = text:split(" ")
		local lowerCmd = args[1]:lower()

		-- Helper to check if a string matches a player's name or userId in cachedPlayers
		local function matchesPlayerInput(input)
			input = input:lower()
			for _, p in ipairs(cachedPlayers) do
				if tostring(p.UserId) == input or p.Name:lower() == input then
					return p -- return the matching player data
				end
			end
			return nil
		end

		-- First arg is the command
		if #args == 1 then
			for _, cmdData in ipairs(commands) do
				if cmdData.cmd:sub(1, #lowerCmd) == lowerCmd then
					return { text = cmdData.cmd, desc = cmdData.desc .. "\nUsage: " .. (cmdData.usage or "") }
				end
			end
			return nil
		end

		-- If second argument matches a player name or userId
		if #args >= 2 then
			local playerArg = args[2]
			local matchedPlayer = matchesPlayerInput(playerArg)
			if matchedPlayer then
				-- Suggest commands or options that apply to this player
				if #args == 2 then
					-- Just completed player name or userId, maybe suggest next parameters or flags
					if lowerCmd == "ban" then
						local banOptions = {"1m", "1hr", "1d", "1w", "1mo", "1y"}
						return {
							text = args[1] .. " " .. matchedPlayer.Name .. " ",
							desc = "Ban durations: " .. table.concat(banOptions, ", ")
						}
					elseif lowerCmd == "kick" then
						return {
							text = args[1] .. " " .. matchedPlayer.Name .. " ",
							desc = "Kick reason (optional)"
						}
					else
						-- For other commands, just show basic info on player
						return {
							text = args[1] .. " " .. matchedPlayer.Name,
							desc = "Target: " .. matchedPlayer.DisplayName .. " (" .. matchedPlayer.UserId .. ")"
						}
					end
				elseif lowerCmd == "ban" and #args >= 3 then
					-- Ban duration completion when banning a player
					local last = args[#args]:lower()
					local options = {"1m", "1hr", "1d", "1w", "1mo", "1y"}
					for _, opt in ipairs(options) do
						if opt:sub(1, #last) == last then
							return {
								text = table.concat(args, " ", 1, #args - 1) .. " " .. opt,
								desc = "Ban duration: " .. table.concat(options, ", ") .. " | Selected: " .. opt
							}
						end
					end
				end
			else
				-- No matching player found: suggest players that match fragment
				if #args == 2 then
					local frag = playerArg:lower()
					for _, p in ipairs(cachedPlayers) do
						if tostring(p.UserId):sub(1, #frag) == frag or p.Name:lower():sub(1, #frag) == frag then
							return {
								text = args[1] .. " " .. p.Name,
								desc = "Target: " .. p.DisplayName .. " (" .. p.UserId .. ")"
							}
						end
					end
				end
			end
		end

		if lowerCmd == "ban" and #args >= 3 then
			local last = args[#args]:lower()
			local options = {"1m", "1hr", "1d", "1w", "1mo", "1y"}
			for _, opt in ipairs(options) do
				if opt:sub(1, #last) == last then
					return { text = table.concat(args, " ", 1, #args - 1) .. " " .. opt, desc = "Ban duration: " .. table.concat(options, ", ") .. " | Selected: " .. opt }
				end
			end
		end

		return nil
	end

	local function isIdleForCarousel(text)
		local args = text:split(" ")
		local first = args[1]:lower()
		for _, cmd in ipairs(commands) do
			if cmd.cmd:sub(1, #first) == first then
				return false
			end
		end
		return true
	end

	--== Carousel when idle ==--
	local lastInput = tick()
	local carouselActive = false
	
	local function regularText()
		popup.TextSize = NORMAL_TEXT_SIZE
	end
	
	local function shrinkText()
		autocompleteLabel.TextSize = SHRUNK_TEXT_SIZE
		popup.TextSize = SHRUNK_TEXT_SIZE
	end

	local function runCarousel()
		if carouselActive then return end
		carouselActive = true
		local idx = 1
		while popupFrame.Parent do
			if isIdleForCarousel(popup.Text) and tick() - lastInput > 5 then
				local cmd = commands[idx]
				autocompleteLabel.Text = getCarouselExample(cmd)
				descLabel.Text = cmd.desc .. "\nUsage: " .. (cmd.usage or "")
				shrinkText()
				popup.TextXAlignment = Enum.TextXAlignment.Right

				idx = (idx % #commands) + 1
				task.wait(2)
			else
				regularText()
				popup.TextTransparency = 0
				popup.TextXAlignment = Enum.TextXAlignment.Left
				task.wait(0.5)
			end
		end
		carouselActive = false
	end
	task.spawn(runCarousel)

	--== Update suggestions ==--
	popup:GetPropertyChangedSignal("Text"):Connect(function()
		lastInput = tick()
		local currentText = popup.Text
		local completion = getBestCompletion(currentText)

		if completion and completion.text and completion.text ~= currentText:lower() then
			local typed = currentText
			local rest = completion.text:sub(#typed + 1)
			autocompleteLabel.Text = typed .. rest
			descLabel.Text = completion.desc
			autocompleteLabel.TextSize = NORMAL_TEXT_SIZE
			descLabel.TextSize = SHRUNK_TEXT_SIZE
		else
			autocompleteLabel.Text = ""
			descLabel.Text = ""
		end
	end)


	-- Tab to accept autocomplete
	popup.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Up then
			popup.Text = autocompleteLabel.Text
			popup.CursorPosition = #popup.Text + 1
			autocompleteLabel.Text = ""
			popup:CaptureFocus()
		end
	end)

	-- Close on inactivity
	local INACTIVITY_TIMEOUT = 30
	
	task.spawn(function()
		while popupFrame.Parent do
			if tick() - lastInput > INACTIVITY_TIMEOUT then
				Debris:AddItem(popupFrame, -1)
				break
			end
			task.wait(1)
		end
	end)

	return popup
end

--== TELEPORT ALL PLAYERS TO RESERVED SERVER ==--
function AdminUtils.TeleportAllPlayersToReservedServer()
	if #Players:GetPlayers() > 0 then
		local reservedServerCode = TeleportService:ReserveServer(game.PlaceId)
		for _, player in pairs(Players:GetPlayers()) do
			TeleportService:TeleportToPrivateServer(game.PlaceId, reservedServerCode, {player})
		end
	end
end

-- Helper: get userId from input (userId number or player name string)
function AdminUtils.GetUserIdFromInput(input)
	local userId = tonumber(input)
	if userId then
		return userId
	else
		local success, id = pcall(function()
			return Players:GetUserIdFromNameAsync(input)
		end)
		if success then
			return id
		else
			return nil, "Player name not found: " .. input
		end
	end
end

-- Parse human-readable ban length strings to seconds
function AdminUtils.ParseBanLength(lengthStr)
	if not lengthStr then return nil end
	local num = tonumber(lengthStr:match("%d+"))
	if not num then return nil end
	if lengthStr:find("m") and not lengthStr:find("mo") then
		return num * 60
	elseif lengthStr:find("hr") then
		return num * 60 * 60
	elseif lengthStr:find("d") then
		return num * 60 * 60 * 24
	elseif lengthStr:find("w") then
		return num * 60 * 60 * 24 * 7
	elseif lengthStr:find("mo") then
		return num * 60 * 60 * 24 * 30
	elseif lengthStr:find("y") then
		return num * 60 * 60 * 24 * 365
	else
		return nil
	end
end

-- Returns formatted date for keys or display: "26-07-2025_18-47-02"
function AdminUtils.FormatDateTime(timestamp)
	return os.date("%d-%m-%Y_%H-%M-%S", timestamp)
end

-- Returns a compact sortable date for OrderedDataStore: "20250726_184702"
function AdminUtils.FormatSortableDateTime(timestamp)
	return os.date("%Y%m%d_%H%M%S", timestamp)
end

-- Generates a standardized key for logs, bans, etc.
function AdminUtils.GenerateLogKey(prefix, player, timestamp)
	local safeName = string.gsub(player.Name, "%W", "_")
	return string.format("%s:%s_%d_%s", prefix, safeName, player.UserId, AdminUtils.FormatDateTime(timestamp))
end

-- Format seconds to a readable string
function AdminUtils.FormatBanLength(seconds)
	if not seconds then return "Permanent" end
	if seconds < 60 then
		return seconds .. " seconds"
	elseif seconds < 3600 then
		return math.floor(seconds / 60) .. " minutes"
	elseif seconds < 86400 then
		return math.floor(seconds / 3600) .. " hours"
	elseif seconds < 604800 then
		return math.floor(seconds / 86400) .. " days"
	elseif seconds < 2592000 then
		return math.floor(seconds / 604800) .. " weeks"
	elseif seconds < 31536000 then
		return math.floor(seconds / 2592000) .. " months"
	else
		return math.floor(seconds / 31536000) .. " years"
	end
end

function AdminUtils.GenerateLogKeyFromUserId(prefix, userId, playerName, timestamp)
	local safeName = playerName and string.gsub(playerName, "%W", "_") or "User"
	return string.format("%s:%s_%d_%s", prefix, safeName, userId, AdminUtils.FormatDateTime(timestamp))
end

--== OPEN POPUP ON BACKTICK ==--

return AdminUtils
