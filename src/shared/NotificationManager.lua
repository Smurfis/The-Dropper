local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Images = ReplicatedStorage:WaitForChild("Images")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local countdownActive = false

local NotificationManager = {}

local countdownDebounce = false
local countdownDebounceTime = 0.5 -- debounce time in seconds (adjust as needed)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "ToastGui"
ScreenGui.ResetOnSpawn = false
ScreenGui.Parent = player:WaitForChild("PlayerGui")

local ToastContainer = Instance.new("Frame")
ToastContainer.Name = "ToastContainer"
ToastContainer.Size = UDim2.new(0.26, 0, 0, 44)
ToastContainer.Position = UDim2.new(0.56, 0, 0.5, 0) -- center vertically
ToastContainer.BackgroundTransparency = 1
ToastContainer.Parent = ScreenGui
ToastContainer.Active = false
ToastContainer.ClipsDescendants = false
ToastContainer.AnchorPoint = Vector2.new(0.5, 0.5)

local NotificationTypes = table.freeze({
	Success = "Success",
	Warning = "Warning",
	Error = "Error",
	Info = "Info",
	Countdown = "Countdown", -- NEW
})

local NotificationSettings = {
	Success = {
		Color = Color3.fromRGB(79, 158, 55),
		StartSound = "rbxassetid://118120251384642",
		EndSound = "rbxassetid://131961910490661",
	},
	Warning = {
		Color = Color3.fromRGB(255, 157, 81),
		StartSound = "rbxassetid://118120251384642",
		EndSound = "rbxassetid://131961910490661",
	},
	Error = {
		Color = Color3.fromRGB(210, 48, 30),
		StartSound = "rbxassetid://118120251384642",
		EndSound = "rbxassetid://131961910490661",
	},
	Info = {
		Color = Color3.fromRGB(52, 152, 219),
		StartSound = "rbxassetid://118120251384642",
		EndSound = "rbxassetid://131961910490661",
	},
	Countdown = {
		Color = Color3.fromRGB(255, 255, 199), -- gold/yellow
		StartSound = "rbxassetid://118120251384642",
		EndSound = "rbxassetid://131961910490661",
	},
}

local fallbackURL = {
	Success = "http://www.roblox.com/asset/?id=117488854277624",
	Error = "http://www.roblox.com/asset/?id=73229709477896",
	Warning = "http://www.roblox.com/asset/?id=81965621257450",
	Info = "http://www.roblox.com/asset/?id=94551162689582",
}

local iconAssets = {}
for typeName, _ in pairs(NotificationTypes) do
	local imageObj = Images:FindFirstChild(typeName)
	if imageObj and (imageObj:IsA("Decal") or imageObj:IsA("ImageLabel") or imageObj:IsA("ImageButton")) then
		iconAssets[typeName] = imageObj.Texture or imageObj.Image
	else
		iconAssets[typeName] = fallbackURL[typeName]
	end
end

local function splitText(text, chunkSize)
	chunkSize = chunkSize or 70
	local chunks = {}
	local startPos = 1
	local textLen = #text
	while startPos <= textLen do
		local endPos = math.min(startPos + chunkSize - 1, textLen)
		local sub = text:sub(startPos, endPos)
		local lastSpace = sub:match(".*() ")
		if lastSpace and lastSpace < chunkSize then
			endPos = startPos + lastSpace - 1
		end
		table.insert(chunks, text:sub(startPos, endPos))
		startPos = endPos + 1
	end
	return chunks
end


local function smartSplit(text, maxCharacters)
	local results = {}
	while #text > maxCharacters do
		local cut = text:sub(1, maxCharacters)
		local splitAt = cut:match(".*()%s") or maxCharacters
		table.insert(results, text:sub(1, splitAt))
		text = text:sub(splitAt + 1)
	end
	if #text > 0 then
		table.insert(results, text)
	end
	return results
end

local notificationQueue = {}
local isShowingNotification = false

local function showSingleToast(text, toastType, duration)
	toastType = toastType or NotificationTypes.Info
	duration = duration or 3
	local settings = NotificationSettings[toastType] or NotificationSettings.Info

	local minWidth = 180
	local maxWidth = 400
	local baseHeight = 44
	local paddingHeight = 14

	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(0, minWidth, 0, baseHeight)
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(1.5, 0, 0, 0)
	toast.BackgroundColor3 = Color3.new(0.0862745, 0.101961, 0.117647)
	toast.BackgroundTransparency = 0.7
	toast.BorderSizePixel = 0
	toast.Parent = ToastContainer
	toast.ZIndex = 1
	toast.Active = false

	toast.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Debris:AddItem(toast, -1)
		end
	end)

	local whiteBox = Instance.new("Frame")
	whiteBox.BackgroundColor3 = Color3.new(0.0862745, 0.101961, 0.117647)
	whiteBox.Size = toast.Size
	whiteBox.Position = UDim2.new(0, 0, 0, 0)
	whiteBox.BorderSizePixel = 0
	whiteBox.BackgroundTransparency = 0
	whiteBox.Parent = toast
	whiteBox.ZIndex = 1
	whiteBox.ClipsDescendants = true
	whiteBox.Active = false

	local icon = Instance.new("ImageLabel")
	icon.Size = UDim2.new(0, 20, 0, 20)
	icon.Position = UDim2.new(0, 10, 0.5, -10)
	icon.BackgroundTransparency = 1
	icon.ImageTransparency = 1
	icon.Image = iconAssets[toastType] or iconAssets.Info
	icon.Parent = whiteBox

	local message = Instance.new("TextLabel")
	message.BackgroundTransparency = 1
	message.TextTransparency = 0
	message.TextWrapped = true
	message.RichText = true
	message.Size = UDim2.new(1, -45, 1, 0)
	message.Position = UDim2.new(0, 40, 0, 4)
	message.Text = text
	message.TextColor3 = Color3.new(1, 1, 1)
	message.TextSize = 12
	message.Font = Enum.Font.Gotham
	message.TextXAlignment = Enum.TextXAlignment.Left
	message.TextYAlignment = Enum.TextYAlignment.Center
	message.ClipsDescendants = true	
	message.Parent = whiteBox
	message.ZIndex = 2

	local textConstraint = Instance.new("UITextSizeConstraint")
	textConstraint.MaxTextSize = 15
	textConstraint.MinTextSize = 10
	textConstraint.Parent = message

	task.wait()

	local extraHorizontalPadding = 10
	local extraVerticalPadding = 6

	message.Visible = true
	task.wait()

	local textWidth = message.TextBounds.X + extraHorizontalPadding
	local textHeight = message.TextBounds.Y + paddingHeight + extraVerticalPadding

	local finalWidth = math.clamp(textWidth + 45, minWidth, maxWidth)
	local finalHeight = math.max(baseHeight, textHeight)

	toast.Size = UDim2.new(0, finalWidth, 0, finalHeight)
	whiteBox.Size = toast.Size

	local shrinkFactor = 1
	local messageShrinkFactor = 1
	if finalHeight > baseHeight + 20 then
		shrinkFactor = 0.65
		messageShrinkFactor = 0.65
	end

	message.Size = UDim2.new(messageShrinkFactor, -45, 1, -6)
	message.Position = UDim2.new((1 - messageShrinkFactor) / 2, 40, 0, 4)
	message.TextYAlignment = Enum.TextYAlignment.Center

	local barHeight = 2.2
	local sidePadding = 17
	local effectiveWidth = (finalWidth - (sidePadding * 2)) * shrinkFactor

	local timerBar = Instance.new("Frame")
	timerBar.Size = UDim2.new(0, effectiveWidth, 0, barHeight)
	timerBar.Position = UDim2.new(0, sidePadding, 1, 0)
	timerBar.BackgroundColor3 = settings.Color
	timerBar.BackgroundTransparency = 0.3
	timerBar.BorderSizePixel = 0
	timerBar.Parent = toast
	timerBar.ZIndex = 2

	local function applyRounding(instance, radius)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, radius)
		corner.Parent = instance
	end

	applyRounding(toast, 360)
	applyRounding(whiteBox, 360)
	applyRounding(timerBar, 360)

	if settings.StartSound then
		local startSound = Instance.new("Sound")
		startSound.SoundId = settings.StartSound
		startSound.Volume = 0.75
		startSound.PlayOnRemove = false
		startSound.Parent = toast
		startSound:Play()
		Debris:AddItem(startSound, 5)
	end

	local countdownLabel

	if toastType == NotificationTypes.Countdown then
		if countdownActive then
			return -- debounce
		end
		countdownActive = true
		countdownLabel = Instance.new("TextLabel")
		countdownLabel.Name = "CountdownLabel"
		countdownLabel.BackgroundTransparency = 1
		countdownLabel.TextColor3 = settings.Color
		countdownLabel.Font = Enum.Font.GothamBold
		countdownLabel.TextSize = 16
		countdownLabel.Text = tostring(math.ceil(duration))
		countdownLabel.Size = UDim2.new(0, 40, 0, 20)
		countdownLabel.Position = UDim2.new(1, -51, 0.5, -10)
		countdownLabel.TextXAlignment = Enum.TextXAlignment.Center
		countdownLabel.TextYAlignment = Enum.TextYAlignment.Center
		countdownLabel.Parent = whiteBox

		timerBar.Visible = false
	else
		timerBar.Visible = true
	end

	-- Start position (above screen)
	toast.Position = UDim2.new(0.5, 0, -1, 0)

	-- Tween toast in
	local enterTween = TweenService:Create(toast, TweenInfo.new(0.5), {
		Position = UDim2.new(0.5, 0, 0, 1),
		BackgroundTransparency = 0.2,
	})
	enterTween:Play()

	local whiteBoxTween = TweenService:Create(whiteBox, TweenInfo.new(0.3), {
		BackgroundTransparency = 0.2,
	})
	whiteBoxTween:Play()

	local iconFadeTween = TweenService:Create(icon, TweenInfo.new(0.3), {
		ImageTransparency = 0,
		BackgroundTransparency = 1,
	})
	iconFadeTween:Play()

	local messageFadeTween = TweenService:Create(message, TweenInfo.new(0.3), {
		TextTransparency = 0,
	})
	messageFadeTween:Play()

	-- Tween timer bar for non-countdown toasts
	if toastType ~= NotificationTypes.Countdown then
		local timerTween = TweenService:Create(timerBar, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
			Size = UDim2.new(0, 0, 0, timerBar.Size.Y.Offset),
		})
		timerTween:Play()
	end

	-- Now handle countdown updates or wait for duration in a coroutine
	coroutine.wrap(function()
		if toastType == NotificationTypes.Countdown and countdownLabel then
			for remaining = math.ceil(duration), 1, -1 do
				countdownLabel.Text = tostring(remaining)
				local percent = remaining / duration
				if percent > 0.66 then
					countdownLabel.TextColor3 = Color3.fromRGB(79, 158, 55)
				elseif percent > 0.33 then
					countdownLabel.TextColor3 = Color3.fromRGB(255, 215, 0)
				else
					countdownLabel.TextColor3 = Color3.fromRGB(210, 48, 30)
				end
				task.wait(1)
			end
		else
			task.wait(duration)
		end

		-- Play end sound
		if settings.EndSound then
			local endSound = Instance.new("Sound")
			endSound.SoundId = settings.EndSound
			endSound.Volume = 0.75
			endSound.PlayOnRemove = false
			endSound.Parent = toast
			endSound:Play()
			Debris:AddItem(endSound, 5)
		end

		-- Tween toast out
		local exitTween = TweenService:Create(toast, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, 0, -1, 0),
			BackgroundTransparency = 1,
		})
		exitTween:Play()

		-- Fade out all children
		for _, child in ipairs(toast:GetChildren()) do
			if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
				TweenService:Create(child, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 1,
					TextTransparency = 1,
				}):Play()
			elseif child:IsA("ImageLabel") or child:IsA("ImageButton") then
				TweenService:Create(child, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					ImageTransparency = 1,
					BackgroundTransparency = 1,
				}):Play()
			elseif child:IsA("GuiObject") then
				TweenService:Create(child, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					BackgroundTransparency = 1,
				}):Play()
			end
		end

		exitTween.Completed:Wait()
		Debris:AddItem(toast, 0)

		if toastType == NotificationTypes.Countdown then
			countdownActive = false
		end
	end)()
end

local function processQueue()
	if isShowingNotification then return end
	isShowingNotification = true

	coroutine.wrap(function()
		while #notificationQueue > 0 do
			local nextNotification = table.remove(notificationQueue, 1)
			showSingleToast(nextNotification.text, nextNotification.type, nextNotification.duration)
			task.wait(nextNotification.duration + 0.5)
		end
		isShowingNotification = false
	end)()
end

function NotificationManager:ShowToast(text, toastType, duration, useOldSplitter)
	toastType = toastType or NotificationTypes.Info
	duration = duration or 3

	local chunks
	if useOldSplitter then
		-- Use smartSplit first, then splitText to avoid tiny chunks
		local smartChunks = smartSplit(text, 200)
		chunks = {}
		for _, smartChunk in ipairs(smartChunks) do
			local oldChunks = splitText(smartChunk, 70)
			for _, c in ipairs(oldChunks) do
				table.insert(chunks, c)
			end
		end
	else
		local maxCharacters = 200
		if #text > maxCharacters then
			chunks = smartSplit(text, maxCharacters)
		else
			chunks = { text }
		end
	end

	for _, chunk in ipairs(chunks) do
		table.insert(notificationQueue, {
			text = chunk,
			type = toastType,
			duration = duration,
		})
	end

	processQueue()
end

function NotificationManager:ShowVerticalToast(text, toastType, duration)
	toastType = toastType or NotificationTypes.Info
	duration = duration or 3

	table.insert(notificationQueue, {
		text = text,
		type = toastType,
		duration = duration,
	})

	coroutine.wrap(processQueue)()
end

-- Handle Mobile Exception

if UserInputService.TouchEnabled and UserInputService.KeyboardEnabled == false then
	-- Mobile-specific layout
	print("Mobile Detected, changed notification lay-out.")
	ToastContainer.AnchorPoint = Vector2.new(0, 0.5)
	ToastContainer.Position = UDim2.new(0.02, 0, 0.5, 0)
else
	-- Desktop layout
	ToastContainer.AnchorPoint = Vector2.new(0.5, 0)
	ToastContainer.Position = UDim2.new(0.5, 0, 0, -46) -- for example, 100 pixels from top, adjust as needed
end

function NotificationManager:NotifyPermissionCheck(isAllowed, displayName)
	if isAllowed then
		self:ShowVerticalToast("🛠️ Access Granted: " .. displayName .. " has console permission.", "Info", 2)
	else
--[[		self:ShowVerticalToast("🛠️ Access Denied: " .. displayName .. " does not have permission.", "Error", 2)
	end
]]
		return end		
end

NotificationManager.Types = NotificationTypes

function NotificationManager:TestNotify()
	local veryLongText = "ABSOLUTELY HUGE HORROR MESSAGE AHH, ABSOLUTELY HUGE HORROR MESSAGE AHH. Then he continued on calmly."
	NotificationManager:ShowToast(veryLongText, "Warning", 5, true)
end				

return NotificationManager