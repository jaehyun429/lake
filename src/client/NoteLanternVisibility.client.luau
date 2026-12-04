local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local Config = require(game.ReplicatedStorage:WaitForChild("DeadLake"):WaitForChild("Shared"):WaitForChild("Config"))
local tracked = {}
local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	local map = workspace:FindFirstChild("DeadLake")
	local folder = map and map:FindFirstChild("Notes")
	local camera = workspace.CurrentCamera
	for part, item in pairs(tracked) do
		if not folder or not part:IsDescendantOf(folder) then
			item.gui:Destroy()
			tracked[part] = nil
		end
	end
	if not folder or not camera then
		return
	end
	for _, part in ipairs(folder:GetChildren()) do
		if part:IsA("BasePart") then
			local item = tracked[part]
			if not item then
				local gui = Instance.new("BillboardGui")
				gui.Name = "LanternNoteMarker"
				gui.Size = UDim2.fromOffset(16, 20)
				gui.StudsOffsetWorldSpace = Vector3.new(0, 0.5, 0)
				gui.AlwaysOnTop = true
				gui.MaxDistance = 40
				gui.Enabled = false
				gui.Adornee = part
				local square = Instance.new("Frame")
				square.Size = UDim2.fromScale(1, 1)
				square.BackgroundColor3 = Color3.fromRGB(245, 245, 240)
				square.BorderColor3 = Color3.fromRGB(150, 150, 145)
				square.BorderSizePixel = 1
				square.Parent = gui
				gui.Parent = part
				item = { color = part.Color, material = part.Material, gui = gui }
				tracked[part] = item
			end
			local delta = part.Position - camera.CFrame.Position
			local distance = delta.Magnitude
			local lit = player:GetAttribute("LanternOn") == true
				and distance <= math.min(Config.Lantern.Range, 40)
				and (distance < 0.01 or camera.CFrame.LookVector:Dot(delta.Unit) >= math.cos(math.rad(Config.Lantern.Angle / 2)))
			part.Color = if lit then Color3.fromRGB(245, 245, 240) else item.color
			part.Material = if lit then Enum.Material.Neon else item.material
			item.gui.Enabled = lit
		end
	end
end)
