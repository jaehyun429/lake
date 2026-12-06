-- 랜턴: Tool 로 지급(1인칭에서도 보임). F 또는 클릭으로 켜고 끔. 켜면 덫이 보이지만 귀신에게 발각된다.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)

local L = Config.Lantern
local LanternSystem = {}
local stowed: { [Player]: any } = {} -- 상자에 숨느라 내려놓은 랜턴 (도구가 없었으면 true)

-- 낡은 석유 랜턴(허리케인 랜턴): 녹슨 기름통, 놋쇠 심지 받침, 유리 등피와 철사 보호대, 양옆 바람관, 굴뚝 갓, 접어 올린 손잡이
local RUST = Color3.fromRGB(62, 50, 40)
local IRON = Color3.fromRGB(34, 33, 32)
local BRASS = Color3.fromRGB(128, 102, 52)
local FLAME = Color3.fromRGB(255, 190, 110)

local function buildTool(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "랜턴"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.ToolTip = "F: 켜기/끄기"
	tool.Grip = CFrame.new(0, -0.6, 0)

	-- 손에 쥐는 중심(보이지 않음). 나머지 부품은 전부 여기에 용접
	local handle = Util.part({
		Name = "Handle",
		Size = Vector3.new(0.3, 1.2, 0.3),
		Transparency = 1,
		Anchored = false,
		CanCollide = false,
		Massless = true,
		Parent = tool,
	})
	handle.CFrame = CFrame.identity

	local function attach(p: BasePart): BasePart
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.CastShadow = false
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end
	-- 세워 놓은 원통
	local function cyl(name: string, diameter: number, height: number, y: number, color: Color3, material: Enum.Material, transparency: number?): BasePart
		return attach(Util.part({
			Name = name,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(height, diameter, diameter),
			CFrame = CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = color,
			Material = material,
			Transparency = transparency or 0,
			Parent = tool,
		}))
	end
	-- 가는 철사·관
	local function rod(a: Vector3, b: Vector3, thickness: number, color: Color3?)
		attach(Util.segment(a, b, thickness, { Name = "Wire", Color = color or IRON, Material = Enum.Material.Metal, Parent = tool }))
	end

	-- 기름통과 받침
	cyl("Foot", 0.94, 0.07, -0.86, IRON, Enum.Material.Metal)
	cyl("Tank", 0.86, 0.44, -0.62, RUST, Enum.Material.CorrodedMetal)
	cyl("TankRim", 0.92, 0.06, -0.39, IRON, Enum.Material.Metal)
	attach(Util.part({
		Name = "FuelCap",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 0.16, 0.16),
		CFrame = CFrame.new(0.26, -0.34, 0.2) * CFrame.Angles(0, 0, math.rad(90)),
		Color = BRASS,
		Material = Enum.Material.Metal,
		Parent = tool,
	}))
	-- 심지 받침(놋쇠)과 심지 조절 손잡이
	cyl("Burner", 0.44, 0.18, -0.28, BRASS, Enum.Material.Metal)
	rod(Vector3.new(0.2, -0.28, 0), Vector3.new(0.42, -0.28, 0), 0.04, BRASS)
	attach(Util.part({
		Name = "WickKnob",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.05, 0.16, 0.16),
		CFrame = CFrame.new(0.44, -0.28, 0),
		Color = BRASS,
		Material = Enum.Material.Metal,
		Parent = tool,
	}))
	-- 유리 등피: 가운데가 볼록한 통. 안에 불꽃
	cyl("GlassPlateLow", 0.7, 0.05, -0.18, IRON, Enum.Material.Metal)
	cyl("Glass", 0.58, 0.7, 0.18, Color3.fromRGB(150, 150, 140), Enum.Material.Glass, 0.6)
	cyl("GlassBulge", 0.68, 0.34, 0.14, Color3.fromRGB(150, 150, 140), Enum.Material.Glass, 0.7)
	cyl("GlassPlateHigh", 0.7, 0.05, 0.54, IRON, Enum.Material.Metal)
	attach(Util.part({
		Name = "Flame",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.24, 0.24, 0.24),
		CFrame = CFrame.new(0, 0.0, 0),
		Color = FLAME,
		Material = Enum.Material.Neon,
		Transparency = 1,
		Parent = tool,
	}))
	attach(Util.part({
		Name = "FlameTip",
		Size = Vector3.new(0.1, 0.22, 0.1),
		CFrame = CFrame.new(0, 0.16, 0),
		Color = FLAME,
		Material = Enum.Material.Neon,
		Transparency = 1,
		Parent = tool,
	}))
	-- 등피를 감싼 철사 보호대 (네 가닥)
	for i = 1, 4 do
		local a = (i - 0.5) / 4 * math.pi * 2
		local x, z = math.cos(a) * 0.37, math.sin(a) * 0.37
		rod(Vector3.new(x, -0.18, z), Vector3.new(x, 0.54, z), 0.035)
	end
	-- 굴뚝 갓
	cyl("Chimney", 0.5, 0.2, 0.66, RUST, Enum.Material.CorrodedMetal)
	cyl("ChimneyNeck", 0.34, 0.16, 0.84, IRON, Enum.Material.Metal)
	cyl("ChimneyCap", 0.48, 0.05, 0.94, IRON, Enum.Material.Metal)
	-- 양옆 바람관: 기름통에서 올라와 굴뚝으로 꺾여 들어감
	for _, side in { -1, 1 } do
		local x = side * 0.47
		rod(Vector3.new(x, -0.4, 0), Vector3.new(x, 0.6, 0), 0.1, RUST)
		rod(Vector3.new(x, 0.6, 0), Vector3.new(side * 0.2, 0.84, 0), 0.1, RUST)
		-- 접어 올린 손잡이 (철사)
		rod(Vector3.new(x, 0.5, 0), Vector3.new(side * 0.34, 1.2, 0), 0.045)
	end
	rod(Vector3.new(-0.34, 1.2, 0), Vector3.new(0.34, 1.2, 0), 0.045)
	attach(Util.part({
		Name = "BailGrip",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.36, 0.13, 0.13),
		CFrame = CFrame.new(0, 1.2, 0),
		Color = Color3.fromRGB(70, 52, 36),
		Material = Enum.Material.Wood,
		Parent = tool,
	}))

	-- 발밑 약한 빛. 앞쪽 원뿔 빛은 머리(다른 플레이어용)와 카메라(본인용, 클라이언트)에 붙는다
	local light = Instance.new("PointLight")
	light.Name = "Light"
	light.Color = Color3.fromRGB(255, 185, 110)
	light.Range = L.NearRange
	light.Brightness = 0
	light.Shadows = false
	light.Parent = handle
	-- 전체 크기 (Config.Lantern.Size): 1인칭에서 화면을 너무 가리지 않게 줄임. 손잡이(원점)를 기준으로 부품의 크기와 자리를 함께 줄임
	local k = L.Size
	if math.abs(k - 1) > 1e-3 then
		local welds: { WeldConstraint } = {}
		for _, d in tool:GetDescendants() do
			if d:IsA("WeldConstraint") then
				d.Enabled = false
				table.insert(welds, d)
			end
		end
		for _, d in tool:GetDescendants() do
			if d:IsA("BasePart") then
				d.Size *= k
				d.CFrame = d.CFrame.Rotation + d.CFrame.Position * k
			end
		end
		for _, w in welds do
			w.Enabled = true
		end
		tool.Grip = tool.Grip.Rotation + tool.Grip.Position * k
	end
	return tool
end

-- 다른 플레이어 눈에 보이는 원뿔 빛. 머리 앞면에서 나감 (본인 화면에서는 클라이언트가 끄고 카메라 빛을 씀)
local function headBeam(char: Model?): SpotLight?
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not head then
		return nil
	end
	local beam = head:FindFirstChild("LanternBeam") :: SpotLight?
	if not beam then
		beam = Instance.new("SpotLight")
		beam.Name = "LanternBeam"
		beam.Face = Enum.NormalId.Front
		beam.Color = Color3.fromRGB(255, 190, 120)
		beam.Angle = L.Angle
		beam.Range = L.Range
		beam.Brightness = 0
		beam.Shadows = true
		beam.Parent = head
	end
	return beam
end

local function applyState(player: Player, on: boolean)
	player:SetAttribute("LanternOn", on)
	local char = player.Character
	local beam = headBeam(char)
	if beam then
		beam.Brightness = if on then L.Brightness else L.OffGlow
		beam.Angle = L.Angle
		beam.Range = L.Range
	end
	local tool = char and char:FindFirstChild("랜턴") or player.Backpack:FindFirstChild("랜턴")
	if not tool then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	local light = handle and handle:FindFirstChild("Light") :: PointLight?
	if light then
		light.Brightness = if on then L.NearBrightness else 0
		light.Range = L.NearRange
	end
	-- 켜면 불꽃이 보이고 유리가 따뜻한 색으로 물듦
	for _, name in { "Flame", "FlameTip" } do
		local flame = tool:FindFirstChild(name) :: BasePart?
		if flame then
			flame.Transparency = if on then 0 else 1
		end
	end
	for _, name in { "Glass", "GlassBulge" } do
		local glass = tool:FindFirstChild(name) :: BasePart?
		if glass then
			glass.Color = if on then Color3.fromRGB(255, 205, 140) else Color3.fromRGB(150, 150, 140)
		end
	end
end

-- 누군가 랜턴을 켰을 때 불리는 것 (LanternScare 가 넣음)
LanternSystem.onLit = nil :: ((Player) -> ())?

function LanternSystem.isOn(player: Player): boolean
	return player:GetAttribute("LanternOn") == true
end

function LanternSystem.set(player: Player, on: boolean)
	if LanternSystem.isOn(player) == on then
		return
	end
	-- 나무 상자에 숨어 있는 동안에는 랜턴을 켤 수 없음 (랜턴은 내려놓은 상태)
	if on and stowed[player] then
		Net.notify(player, "상자 안에서는 랜턴을 켤 수 없다.", 2)
		return
	end
	applyState(player, on)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		Util.playAt(root.Position, Config.Sounds.Click, 0.5, if on then 1.1 else 0.95)
	end
	Net.send(player, "Lantern", { On = on })
	if on and LanternSystem.onLit then
		LanternSystem.onLit(player)
	end
end

-- 나무 상자에 숨을 때 랜턴을 끄고 손에서 내려놓음(on = true), 나오면 다시 듦(on = false)
function LanternSystem.stow(player: Player, on: boolean)
	if on then
		if stowed[player] then
			return
		end
		LanternSystem.set(player, false)
		local char = player.Character
		local tool = char and char:FindFirstChild("랜턴") or player.Backpack:FindFirstChild("랜턴")
		stowed[player] = tool or true
		if tool then
			tool.Parent = nil
		end
	else
		local tool = stowed[player]
		stowed[player] = nil
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		-- 그사이 다시 태어나 새 랜턴을 받았으면 옛 것은 버림
		if typeof(tool) == "Instance" then
			if player.Backpack:FindFirstChild("랜턴") or (char and char:FindFirstChild("랜턴")) or not hum or hum.Health <= 0 then
				tool:Destroy()
			else
				tool.Parent = player.Backpack
				hum:EquipTool(tool)
			end
		end
	end
end

function LanternSystem.toggle(player: Player)
	LanternSystem.set(player, not LanternSystem.isOn(player))
end

-- 캐릭터 스폰 시 지급
function LanternSystem.give(player: Player, char: Model)
	local old = player.Backpack:FindFirstChild("랜턴")
	if old then
		old:Destroy()
	end
	local kept = stowed[player]
	stowed[player] = nil
	if typeof(kept) == "Instance" then
		kept:Destroy()
	end
	local tool = buildTool()
	tool.Activated:Connect(function()
		LanternSystem.toggle(player)
	end)
	tool.Parent = player.Backpack
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		task.defer(function()
			hum:EquipTool(tool)
		end)
	end
	applyState(player, L.StartOn)
	Net.send(player, "Lantern", { On = L.StartOn })
end

function LanternSystem.init()
	Net.on("Lantern", function(player, data)
		-- 로비에서는 랜턴이 없음
		if player:GetAttribute("Status") == "Lobby" then
			return
		end
		if type(data) == "table" and type(data.On) == "boolean" then
			LanternSystem.set(player, data.On)
		else
			LanternSystem.toggle(player)
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("LanternOn", false)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local tool = stowed[player]
		stowed[player] = nil
		if typeof(tool) == "Instance" then
			tool:Destroy()
		end
	end)
end

return LanternSystem
