-- RagdollServiceModule.lua
local RagdollData = require(script.Parent.RagdollData) -- Assuming RagdollData is a module script with necessary data

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RagdollServiceModule = {}

function RagdollServiceModule:BuildCollisionParts(char: Model)
    for _, v in pairs(char:GetChildren()) do
        if v:IsA("BasePart") and v.Name ~= "HumanoidRootPart" then
            local p = v:Clone()
            p.Parent = v
            p.CanCollide = false
            p.Massless = true
            p.Size = Vector3.one
            p.Name = "Collide"
            p.Transparency = 1
            p:ClearAllChildren()

            -- Set collision properties for the part
            local weld = Instance.new("Weld")
            weld.Parent = p
            weld.Part0 = v
            weld.Part1 = p
        end
    end
end

function RagdollServiceModule:EnableCollisionParts(char: Model, enabled: boolean)
    for _, v in pairs(char:GetChildren()) do
        if v:IsA("BasePart") and v.Name ~= "HumanoidRootPart" then
            v.CanCollide = not enabled
            v.Collide.CanCollide = enabled
        end
    end
end

function RagdollServiceModule:BuildJoints(char: Model)
    local hrp = char:FindFirstChild("HumanoidRootPart")

    for _, v in pairs(char:GetDescendants()) do
        if not v:IsA("BasePart") or v:FindFirstAncestorOfClass("Accessory") or v.Name == "Handle" or v.Name == "Torso" or v.Name == "HumanoidRootPart" then continue end

        local a0: Attachment, a1: Attachment = Instance.new("Attachment"), Instance.new("Attachment")
        local joint: Constraint = ReplicatedStorage.RagdollJoints:FindFirstChild(RagdollData[v.Name].Joint):Clone()

        a0.Name = "RAGDOLL_ATTACHMENT"
        a0.Parent = v
        a0.CFrame = RagdollData[v.Name].CFrame[2]

        a1.Name = "RAGDOLL_ATTACHMENT"
        a1.Parent = hrp -- MAKE SURE THIS ISNT TORSO IT LOOKS WEIRD, CAUSES LAG, HRP IS BEST NO LAG SPOT!!
        a1.CFrame = RagdollData[v.Name].CFrame[1]

        joint.Name = "RAGDOLL_CONSTRAINT"
        joint.Parent = v
        joint.Attachment0 = a0
        joint.Attachment1 = a1

        v.Massless = true
    end
end

function RagdollServiceModule:DestroyJoints(char: Model)
    char.HumanoidRootPart.Massless = false
    for _, v in pairs(char:GetDescendants()) do
        if v.Name == "RAGDOLL_ATTACHMENT" or v.Name == "RAGDOLL_CONSTRAINT" then v:Destroy() end
        if not v:IsA("BasePart") or v:FindFirstAncestorOfClass("Accessory") or v.Name == "Torso" or v.Name == "Head" then continue end
    end
end

function RagdollServiceModule:EnableMotor6D(char: Model, enabled: boolean)
    for _, v in pairs(char:GetDescendants()) do
        if v.Name == "Handle" or v.Name == "RootJoint" or v.Name == "Neck" then continue end
        if v:IsA("Motor6D") then v.Enabled = enabled end
        if v:IsA("BasePart") then v.CollisionGroup = if enabled then "Character" else "Ragdoll" end
    end
end

function RagdollServiceModule:RagdollCharacter(char: Model, duration: number?)
    local plr = Players:GetPlayerFromCharacter(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end

    RagdollServiceModule:EnableMotor6D(char, false)
    RagdollServiceModule:BuildJoints(char)
    RagdollServiceModule:EnableCollisionParts(char, true)

    if plr then
        self.Client.Ragdoll:Fire(plr)
    else
        hrp:SetNetworkOwner(nil) -- Ensure the ragdoll is not owned by any player
        hum.AutoRotate = false -- Disable auto-rotation (even in tab)
        hum.PlatformStand = true -- Puts player into physics mode, prevents movement.
    end

    if not duration then return end
    if self._RagdollTimers[char] then coroutine.close(self._RagdollTimers[char]) end
    self._RagdollTimers[char] = coroutine.create(function()
        task.wait(duration)
        self:UnragdollCharacter(char)
    end)
    coroutine.resume(self._RagdollTimers[char])
end

function RagdollServiceModule:UnragdollCharacter(char: Model, getUpState: number?)
    local plr = Players:GetPlayerFromCharacter(char)
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")

    if plr then
        self.Client.Unragdoll:Fire(plr, getUpState)
    else
        hrp:SetNetworkOwner(nil) -- Reset network ownership to the player
        if hum:GetState() == Enum.HumanoidStateType.Dead then return end -- prevents error where state is set on non existent humanoid
        hum.PlatformStand = false -- Allow movement again
        hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
    end

    RagdollServiceModule:DestroyJoints(char)
    RagdollServiceModule:EnableMotor6D(char, true)
    RagdollServiceModule:EnableCollisionParts(char, false)

    hum.AutoRotate = true -- Re-enable auto-rotation
end

function RagdollServiceModule.Client:RagdollSelf(plr: Player, duration: number?)
    self.Server:RagdollCharacter(plr.Character, duration)
end

function RagdollServiceModule.Client:UnragdollSelf(plr: Player)
    self.Server:UnragdollCharacter(plr.Character)
end

function RagdollServiceModule:SetUpHumanoid(hum: Humanoid)
    -- Ensure the humanoid is valid
    if not hum or not hum:IsA("Humanoid") then
        error("RagdollServiceModule:SetupHumanoid(): Invalid Humanoid provided")
    end

    hum.BreakJointsOnDeath = false  
    hum.RequiresNeck = false            
end

function RagdollServiceModule:Init()
    for _, v in pairs(workspace:GetDescendants()) do
        if v:IsA("Humanoid") then
            self:SetUpHumanoid(v)
            self:BuildJoints(v)
        end
    end

--[[ NPC SUPPORT // Note you'll need to build a NPC Service for this
    NPCService.NPCAdded:Connect(function(npc)
        local char = npc:GetCharacter()
        self:SetupHumanoid(char:WaitForChild("Humanoid"))
        self:BuildCollisionParts(char)
    end)
--]]

    Players.PlayerAdded:Connect(function(plr)
        plr.CharacterAdded:Connect(function(char)
            local hum = char:WaitForChild("Humanoid")
            if hum then
                self:SetUpHumanoid(char:WaitForChild("Humanoid"))
                self:BuildCollisionParts(char)
            end
        end)
    end)
end

return RagdollServiceModule
