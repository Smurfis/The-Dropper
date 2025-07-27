local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local CameraShakeModule = {}

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function easeOut(t)
	return 1 - (1 - t) * (1 - t)
end

function CameraShakeModule.Shake(duration, intensity, useSine)
	local character = player.Character or player.CharacterAdded:Wait()
	local humanoid = character:WaitForChild("Humanoid")

	duration = duration or 0.5
	intensity = math.clamp(intensity or 2, 0, 10)

	local originalOffset = humanoid.CameraOffset
	local elapsed = 0
	local currentOffset = Vector3.zero
	local targetOffset = Vector3.zero
	local targetTimer = 0
	local timeToNextTarget = 0.075
	local lerpSpeed = 15
	local sineFrequency = 10

	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		targetTimer += dt

		if elapsed >= duration then
			-- Smoothly return to original position
			humanoid.CameraOffset = lerp(humanoid.CameraOffset, originalOffset, dt * lerpSpeed)
			if (humanoid.CameraOffset - originalOffset).Magnitude < 0.01 then
				humanoid.CameraOffset = originalOffset
				connection:Disconnect()
			end
			return
		end

		local fade = 1 - easeOut(elapsed / duration)

		-- Stop updating targets if we're in the last 0.15s
		if duration - elapsed > 0.15 and not useSine and targetTimer >= timeToNextTarget then
			targetOffset = Vector3.new(
				(math.random() - 0.5) * 2 * intensity,
				(math.random() - 0.5) * 2 * intensity,
				0
			)
			targetTimer = 0
		end

		if useSine then
			local t = elapsed * sineFrequency
			currentOffset = Vector3.new(
				math.sin(t) * intensity * fade,
				math.cos(t * 1.3) * intensity * fade,
				0
			)
		else
			currentOffset = Vector3.new(
				lerp(currentOffset.X, targetOffset.X, lerpSpeed * dt),
				lerp(currentOffset.Y, targetOffset.Y, lerpSpeed * dt),
				0
			) * fade
		end

		humanoid.CameraOffset = originalOffset + currentOffset
	end)
end

return CameraShakeModule
