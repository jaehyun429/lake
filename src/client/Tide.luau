-- 탈출 단계의 붉은 안개를 내 화면에 그림: 호수에서 퍼져 나오는 고리 모양 안개 띠, 붙들렸을 때 발밑에서 솟는 원령의 팔, 붉게 물드는 화면.
-- 판정은 서버(TideSystem)가 함. 여기는 그림만
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local TideMath = require(ReplicatedStorage.DeadLake.Shared.TideMath)

local T = Config.Tide
local M = Config.Map
local gs = ReplicatedStorage.DeadLake.GameState
local player = Players.LocalPlayer

local Tide = {}
local folder: Folder? = nil
local rings: { { BasePart } } = {} -- 물결마다 고리를 이루는 조각들
local arms: { { Arm: BasePart, Hand: BasePart, Angle: number, Phase: number } } = {}
local tint: ColorCorrectionEffect? = nil

local function part(size: Vector3, color: Color3, material: Enum.Material, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency
	p.Parent = folder
	return p
end

local function ensure()
	if folder and folder.Parent then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "DeadLakeTide"
	f.Parent = workspace
	folder = f
	rings = {}
	arms = {}
	for i = 1, T.Arms do
		arms[i] = {
			Arm = part(Vector3.new(0.42, 2.6, 0.42), T.ArmColor, Enum.Material.SmoothPlastic, 1),
			Hand = part(Vector3.new(0.75, 0.5, 0.6), T.ArmColor, Enum.Material.SmoothPlastic, 1),
			Angle = (i - 1) / T.Arms * math.pi * 2 + (i % 2) * 0.4,
			Phase = i * 1.7,
		}
	end
end

local function hideRing(ring: { BasePart })
	for _, seg in ring do
		seg.Transparency = 1
	end
end

-- 고리 하나를 조각들로 그림 (안쪽 반지름 ~ 바깥 반지름)
local function drawRing(index: number, inner: number, outer: number, now: number)
	local ring = rings[index]
	if not ring then
		ring = {}
		for i = 1, T.Segments do
			ring[i] = part(Vector3.one, T.Color, Enum.Material.Neon, 1)
		end
		rings[index] = ring
	end
	local mid = (inner + outer) / 2
	local width = math.max(0.5, outer - inner)
	-- 조각 길이는 바깥 둘레에 맞춰 살짝 겹치게
	local length = 2 * outer * math.tan(math.pi / T.Segments) + 0.6
	local c = M.LakeCenter
	for i, seg in ring do
		local a = (i - 0.5) / T.Segments * math.pi * 2
		local pos = Vector3.new(c.X + math.cos(a) * mid, T.BaseY + T.Height / 2, c.Z + math.sin(a) * mid)
		seg.Size = Vector3.new(length, T.Height, width)
		seg.CFrame = CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z))
		-- 숨 쉬듯 일렁임
		seg.Transparency = T.Transparency + 0.06 * math.sin(now * 2.3 + i * 0.9)
	end
end

local function update()
	local start = gs:GetAttribute("TideStart") :: number?
	local g = (player:GetAttribute("TideGrip") :: number?) or 0
	if not T.Enabled or not start then
		if folder then
			folder:Destroy()
			folder = nil
		end
		if tint then
			tint.Enabled = false
		end
		return
	end
	ensure()
	local now = workspace:GetServerTimeNow()
	local waves = TideMath.waves(now - start)
	local used: { [number]: boolean } = {}
	for _, w in waves do
		used[w.Index + 1] = true
		drawRing(w.Index + 1, w.Inner, w.Outer, now)
	end
	for index, ring in rings do
		if not used[index] then
			hideRing(ring)
		end
	end

	-- 붙들린 만큼 발밑에서 팔이 솟아 다리를 움켜쥠
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local shownArms = if root and g > 0.02 and player:GetAttribute("Status") == "Alive" then math.ceil(g * T.Arms) else 0
	for i, arm in arms do
		if root and i <= shownArms then
			local rise = math.clamp(g * T.Arms - (i - 1), 0, 1) -- 이 팔이 솟은 정도
			local sway = math.sin(now * 5 + arm.Phase) * 0.18
			local a = arm.Angle + sway
			local feet = root.Position - Vector3.new(0, 3, 0)
			local base = feet + Vector3.new(math.cos(a) * 1.5, -2.6 + rise * 2.5, math.sin(a) * 1.5)
			local tip = feet + Vector3.new(math.cos(a) * 0.55, rise * 1.5 + 0.2, math.sin(a) * 0.55)
			local dir = tip - base
			if dir.Magnitude < 0.05 then
				dir = Vector3.yAxis
			end
			arm.Arm.Size = Vector3.new(0.42, dir.Magnitude, 0.42)
			arm.Arm.CFrame = CFrame.lookAt((base + tip) / 2, tip) * CFrame.Angles(math.rad(90), 0, 0)
			arm.Arm.Transparency = 0.1
			arm.Hand.CFrame = CFrame.lookAt(tip, tip + dir)
			arm.Hand.Transparency = 0.1
		else
			arm.Arm.Transparency = 1
			arm.Hand.Transparency = 1
		end
	end

	-- 화면이 붉게 물듦
	if not tint then
		local e = Instance.new("ColorCorrectionEffect")
		e.Name = "DeadLakeTideTint"
		e.Enabled = false
		e.Parent = Lighting
		tint = e
	end
	local e = tint :: ColorCorrectionEffect
	e.Enabled = g > 0.02
	e.TintColor = Color3.new(1, 1 - 0.45 * g, 1 - 0.45 * g)
	e.Saturation = -0.25 * g
	e.Contrast = 0.15 * g
end

function Tide.init()
	RunService:BindToRenderStep("DeadLakeTide", Enum.RenderPriority.Camera.Value - 1, update)
end

return Tide
