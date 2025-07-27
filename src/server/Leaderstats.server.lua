local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local Remotes = game.ReplicatedStorage:WaitForChild("Remotes")
local END_GENERATION = game.Workspace.ObbyParts:WaitForChild("END_GENERATION")

-- Constants
local SPAWN_Y = 4670
local END_Y = END_GENERATION.Position.Y + 2 -- +2 studs for slight buffer
local MAX_DROP_DISTANCE = SPAWN_Y - END_Y
local FALL_LIMIT = -500

-- Data keys
local DATA_KEYS = {
	Points = "PlayerPoints",
	PointHighScore = "PlayerPointHighScore",
	Wins = "PlayerWins",
	Level = "PlayerLevel",
	LevelHighScore = "PlayerLevelHighScore",
	BankedPoints = "PlayerBankedPoints",
	Rating = "PlayerRating",
	RatingHighScore = "PlayerRatingHighScore"
}

-- Data helpers
local function getDataStore(key)
	return DataStoreService:GetDataStore(key)
end

local function safeGet(ds, userId)
	local success, data = pcall(function()
		return ds:GetAsync(userId)
	end)
	return success and data or 0
end

local function safeSet(ds, userId, value)
	pcall(function()
		ds:SetAsync(userId, value)
	end)
end

local function savePlayerData(player)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	for name, key in pairs(DATA_KEYS) do
		local stat = stats:FindFirstChild(name)
		if stat then
			safeSet(getDataStore(key), player.UserId, stat.Value)
		end
	end
end

local function loadPlayerData(player)
	local data = {}
	for name, key in pairs(DATA_KEYS) do
		data[name] = safeGet(getDataStore(key), player.UserId)
	end
	return data
end

-- Bank partial points based on progress
local function bankPartialPoints(player, hrp)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end

	local points = stats:FindFirstChild("Points")
	local bankedPoints = stats:FindFirstChild("BankedPoints")
	if not points or not bankedPoints then return end

	-- Progress down the course
	local distanceFallen = math.clamp(SPAWN_Y - hrp.Position.Y, 0, MAX_DROP_DISTANCE)
	local progress = distanceFallen / MAX_DROP_DISTANCE

	-- Fraction of points to bank (20% min → 100% at end)
	local bankFraction = 0.2 + (0.8 * progress)
	local pointsToBank = math.floor(points.Value * bankFraction)

	-- Bank them
	bankedPoints.Value += pointsToBank
	points.Value = 0

	savePlayerData(player)
end

-- Bank all points for winners
local function awardWin(player, runDistance)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end

	stats.Wins.Value += 1
	stats.Level.Value += 1
	stats.Rating.Value += runDistance

	if runDistance > stats.RatingHighScore.Value then
		stats.RatingHighScore.Value = runDistance
	end
	if stats.Level.Value > stats.LevelHighScore.Value then
		stats.LevelHighScore.Value = stats.Level.Value
	end

	stats.BankedPoints.Value += stats.Points.Value
	stats.Points.Value = 0
	local TeleportToSpawn = Remotes.TeleportToSpawn
	TeleportToSpawn:FireServer()
	savePlayerData(player)
end

-- Player setup
local function onPlayerAdded(player)
	local data = loadPlayerData(player)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local function makeStat(name, value)
		local stat = Instance.new("IntValue")
		stat.Name = name
		stat.Value = value
		stat.Parent = leaderstats
		return stat
	end

	local points = makeStat("Points", 0)
	local pointHighScore = makeStat("PointHighScore", data.PointHighScore)
	local bankedPoints = makeStat("BankedPoints", data.BankedPoints)
	local wins = makeStat("Wins", data.Wins)
	local level = makeStat("Level", data.Level)
	local levelHighScore = makeStat("LevelHighScore", data.LevelHighScore)
	local rating = makeStat("Rating", data.Rating)
	local ratingHighScore = makeStat("RatingHighScore", data.RatingHighScore)

	local startY = Instance.new("NumberValue")
	startY.Name = "StartY"
	startY.Value = SPAWN_Y
	startY.Parent = player

	-- Auto-update highscores
	points:GetPropertyChangedSignal("Value"):Connect(function()
		if points.Value > pointHighScore.Value then
			pointHighScore.Value = points.Value
		end
	end)
	level:GetPropertyChangedSignal("Value"):Connect(function()
		if level.Value > levelHighScore.Value then
			levelHighScore.Value = level.Value
		end
	end)

	-- Handle death (bank partial points)
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid")
		local hrp = character:WaitForChild("HumanoidRootPart")
		player.StartY.Value = hrp.Position.Y

		humanoid.Died:Connect(function()
			bankPartialPoints(player, hrp)
		end)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(savePlayerData)

-- Remote for awarding points
Remotes.Point.OnServerEvent:Connect(function(player, amount)
	local points = player.leaderstats:FindFirstChild("Points")
	if points then
		points.Value += (amount or 1)
	end
end)

-- Handle falling out of bounds (partial bank)
RunService.Heartbeat:Connect(function()
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character and player.Character:FindFirstChild("HumanoidRootPart") then
			local hrp = player.Character.HumanoidRootPart
			if hrp.Position.Y <= FALL_LIMIT then
				bankPartialPoints(player, hrp)
				-- Reset position
				hrp.CFrame = CFrame.new(0, SPAWN_Y - 10, 0)
				player.StartY.Value = hrp.Position.Y
			end
		end
	end
end)

-- Remote for winning
Remotes.Win.OnServerEvent:Connect(function(player, runDistance)
	awardWin(player, runDistance or 500)
end)
