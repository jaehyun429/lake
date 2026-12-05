-- 덫: 매 라운드 길 위에 랜덤 배치. 밟으면 발이 묶이고 귀신이 그 자리로 달려온다. 황금빛으로 은은하게 빛나고 반짝여서 어두워도 보임.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)

local T = Config.Traps
local M = Config.Map

local TrapSystem = {}
local map: any
local ctx: { onTriggered: (Player, Vector3) -> () }
local folder: Folder?
local traps: { { Model: Model, Position: Vector3, Armed: boolean, Jaws: { BasePart } } } = {}
local rng = Random.new()

local function buildTrap(parent: Instance, pos: Vector3): (Model, { BasePart })
	local m = Instance.new("Model")
	m.Name = "Trap"
	Util.part({
		Name = "Base",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.25, 3.2, 3.2),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(120, 88, 26),
		Material = Enum.Material.Metal,
		Reflectance = 0.15,
		CanCollide = false,
		Parent = m,
	})
	Util.part({
		Name = "Plate",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 1.4, 1.4),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(240, 196, 70),
		Material = Enum.Material.Metal,
		Reflectance = 0.25,
		CanCollide = false,
		Parent = m,
	})
	local plate = m:FindFirstChild("Plate") :: BasePart
	-- LanternOnly: 평소에는 빛나지 않고, 랜턴 빛이 닿는 동안에만 각자의 화면에서 빛남 (Effects 가 켜고 끔)
	local lit = not T.LanternOnly
	plate.Material = if lit then Enum.Material.Neon else Enum.Material.Metal
	-- 황금빛: 은은한 빛과 반짝이는 불티 (어두워도 덫이 있는 줄은 알 수 있게)
	if T.Glow > 0 then
		Util.pointLight(plate, Color3.fromRGB(255, 200, 80), T.GlowRange, T.Glow).Enabled = lit
	end
	if T.Sparkle > 0 then
		local sp = Instance.new("ParticleEmitter")
		sp.Name = "Sparkle"
		sp.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sp.Color = ColorSequence.new(Color3.fromRGB(255, 226, 120), Color3.fromRGB(255, 180, 50))
		sp.LightEmission = 1
		sp.LightInfluence = 0
		sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 0) })
		sp.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
		sp.Lifetime = NumberRange.new(0.6, 1.3)
		sp.Rate = T.Sparkle
		sp.Speed = NumberRange.new(0.6, 1.8)
		sp.SpreadAngle = Vector2.new(180, 180)
		sp.Rotation = NumberRange.new(0, 360)
		sp.RotSpeed = NumberRange.new(-120, 120)
		sp.Acceleration = Vector3.new(0, 1.2, 0)
		sp.Enabled = lit
		sp.Parent = plate
	end
	local jaws = {}
	for _, s in { -1, 1 } do
		local jaw = Util.part({
			Name = "Jaw",
			Size = Vector3.new(3.0, 0.15, 0.6),
			CFrame = CFrame.new(pos + Vector3.new(0, 0.3, s * 1.3)) * CFrame.Angles(math.rad(s * 8), 0, 0),
			Color = Color3.fromRGB(226, 178, 54),
			Material = Enum.Material.Metal,
			Reflectance = 0.3,
			CanCollide = false,
			Parent = m,
		})
		for i = -2, 2 do
			Util.part({
				Name = "Tooth",
				Size = Vector3.new(0.18, 0.5, 0.18),
				CFrame = jaw.CFrame * CFrame.new(i * 0.6, 0.3, 0),
				Color = Color3.fromRGB(255, 222, 110),
				Material = Enum.Material.Metal,
				Reflectance = 0.3,
				CanCollide = false,
				Parent = m,
			}).Parent =
				jaw
		end
		table.insert(jaws, jaw)
	end
	-- 감지 영역
	local sensor = Util.part({
		Name = "Sensor",
		Size = Vector3.new(2.6, 2, 2.6),
		Position = pos + Vector3.new(0, 1, 0),
		Transparency = 1,
		CanCollide = false,
		Parent = m,
	})
	m.PrimaryPart = sensor
	m.Parent = parent
	return m, jaws
end

local function setJaws(trap: any, closed: boolean)
	for _, jaw in trap.Jaws do
		local s = if jaw.Position.Z > trap.Position.Z then 1 else -1
		local goal = if closed
			then CFrame.new(trap.Position + Vector3.new(0, 0.9, s * 0.25)) * CFrame.Angles(math.rad(s * 80), 0, 0)
			else CFrame.new(trap.Position + Vector3.new(0, 0.3, s * 1.3)) * CFrame.Angles(math.rad(s * 8), 0, 0)
		Util.tween(jaw, if closed then 0.08 else 0.6, { CFrame = goal }, if closed then Enum.EasingStyle.Linear else Enum.EasingStyle.Sine)
	end
end

local function trigger(trap: any, player: Player)
	if not trap.Armed then
		return
	end
	trap.Armed = false
	if player:GetAttribute("ShopTrapWard") == true then
		player:SetAttribute("ShopTrapWard", false)
		Net.notify(player, "액막이 버선이 덫을 막았습니다!", 3)
		task.delay(T.RearmTime, function()
			if trap.Model.Parent then
				trap.Armed = true
				setJaws(trap, false)
			end
		end)
		return
	end
	setJaws(trap, true)
	Util.playAt(trap.Position, Config.Sounds.TrapSnap, 1, 1)
	local _, hum = PlayerState.getRoot(player)
	if hum then
		-- 발이 묶임: 잠시 이동 불가
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		task.delay(Config.Player.TrapSlowTime, function()
			if hum.Parent then
				hum.JumpPower = 50
				PlayerState.applySpeed(player)
			end
		end)
	end
	Net.send(player, "Trapped", { Time = Config.Player.TrapSlowTime })
	Net.notify(player, "덫을 밟았다! 쇳소리가 호수까지 울려 퍼졌다...", 3)
	ctx.onTriggered(player, trap.Position)
	task.delay(T.RearmTime, function()
		if trap.Model.Parent then
			trap.Armed = true
			setJaws(trap, false)
		end
	end)
end

function TrapSystem.clear()
	if folder then
		folder:Destroy()
		folder = nil
	end
	table.clear(traps)
end

-- 길 위에 count 개 배치. 캠프·제단·물가 바로 앞은 비움.
function TrapSystem.spawn(count: number)
	TrapSystem.clear()
	local f = Instance.new("Folder")
	f.Name = "Traps"
	f.Parent = map.Folder
	folder = f

	local segs = map.PathSegments :: { { Vector3 } }
	local totalLen = 0
	for _, seg in segs do
		totalLen += (seg[2] - seg[1]).Magnitude
	end
	-- 시작 지점(호숫가 또는 캠프) 둘레에는 놓지 않음
	local R = Config.Round
	local start = M.CampCenter
	if R.StartAtLake then
		local dir = (M.Stations[1].Direction :: Vector3).Unit
		start = M.LakeCenter + dir * (M.LakeRadius + M.BeachWidth + R.StartDistance)
	end
	local placed: { Vector3 } = {}
	local tries = 0
	while #placed < count and tries < count * 40 do
		tries += 1
		-- 길이에 비례해 세그먼트 선택
		local pick = rng:NextNumber(0, totalLen)
		local seg = segs[#segs]
		for _, sg in segs do
			local l = (sg[2] - sg[1]).Magnitude
			if pick <= l then
				seg = sg
				break
			end
			pick -= l
		end
		local a, b = seg[1], seg[2]
		local dir = (b - a).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local t = rng:NextNumber(0.08, 0.92)
		local pos = a:Lerp(b, t) + side * rng:NextNumber(-T.PathSpread, T.PathSpread)
		local ok = (pos - M.CampCenter * Vector3.new(1, 0, 1)).Magnitude > M.SafeRadius + 6
			and ((pos - M.LakeCenter) * Vector3.new(1, 0, 1)).Magnitude > M.LakeRadius + 6
		if ok and ((pos - start) * Vector3.new(1, 0, 1)).Magnitude < R.StartClearRadius then
			ok = false
		end
		if ok then
			for _, sh in M.Shrines do
				if (pos - sh.Position * Vector3.new(1, 0, 1)).Magnitude < 14 then
					ok = false
				end
			end
		end
		if ok then
			for _, st in map.Stations do
				if ((st.Point - pos) * Vector3.new(1, 0, 1)).Magnitude < 10 then
					ok = false
				end
			end
		end
		if ok then
			for _, q in placed do
				if (q - pos).Magnitude < T.MinSpacing then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(placed, pos)
			local model, jaws = buildTrap(f, pos)
			local trap = { Model = model, Position = pos, Armed = true, Jaws = jaws }
			table.insert(traps, trap)
			local sensor = model.PrimaryPart :: BasePart
			sensor.Touched:Connect(function(hit: BasePart)
				local char = hit.Parent
				local player = char and Players:GetPlayerFromCharacter(char)
				if
					player
					and PlayerState.isAlive(player)
					and not PlayerState.isAdmin(player)
					and (
						hit.Name == "LeftFoot"
						or hit.Name == "RightFoot"
						or hit.Name == "Left Leg"
						or hit.Name == "Right Leg"
						or hit.Name == "HumanoidRootPart"
					)
				then
					trigger(trap, player)
				end
			end)
		end
	end
end

function TrapSystem.init(mapInfo: any, context: typeof(ctx))
	map = mapInfo
	ctx = context
end

return TrapSystem
