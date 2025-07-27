local debounce = false

script.Parent.Humanoid.Touched:Connect(function(part, humanoidPart) --If touched by something with a humanoid, connect the function to the damage part and the humanoid
if debounce == true then return end -- (ifCheck)
local number = tonumber(part.Name) -- Convert the part name into a number
if number == nil then return end -- if its not a number do nothing (ifCheck)
debounce = true -- cant enter function again
game.ReplicatedStorage.Remotes.Damage:FireServer(number) -- send remote event of the number
task.wait(1)
debounce = false -- so the touched event can bypass the if check
end)
