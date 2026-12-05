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
local rings: { { any } } = {} -- 물결마다 고리를 이루는 조각들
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

type Seg = { Part: BasePart, Mist: ParticleEmitter, Low: ParticleEmitter, Light: PointLight? }

local function hideRing(ring: { Seg })
	for _, seg in ring do
		seg.Mist.Enabled = false
		seg.Low.Enabled = false
		if seg.Light then
			seg.Light.Enabled = false
		end
	end
end

-- 안개 입자: 조각(보이지 않는 얇은 판) 안 아무 데서나 피어올라 제자리에 남음. 판이 바깥으로 나아가므로 뒤에 띠가 남음
local function emitter(parent: BasePart, low: boolean): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(T.Color, T.ColorDark)
	e.LightEmission = if low then 0.25 else 0.5
	e.LightInfluence = 0 -- 밤에도 제 색으로 보임
	e.Size = if low
		then NumberSequence.new({ NumberSequenceKeypoint.new(0, 9), NumberSequenceKeypoint.new(1, 16) })
		else NumberSequence.new({ NumberSequenceKeypoint.new(0, 7), NumberSequenceKeypoint.new(0.4, 15), NumberSequenceKeypoint.new(1, 22) })
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, if low then T.Transparency - 0.15 else T.Transparency),
		NumberSequenceKeypoint.new(0.7, if low then T.Transparency else T.Transparency + 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-25, 25)
	e.Speed = if low then NumberRange.new(0, 0.6) else NumberRange.new(0.5, 2.5)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = if low then Vector3.zero else Vector3.new(0, 0.6, 0)
	e.Drag = 0.4
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Enabled = false
	e.Parent = parent
	return e
end

-- 고리 하나: 물결의 앞머리를 따라 도는 보이지 않는 조각들이 안개를 피워 냄. 띠 두께는 입자가 남아 있는 시간으로 맞춤
local function drawRing(index: number, inner: number, outer: number)
	local ring = rings[index]
	if not ring then
		ring = {}
		for i = 1, T.Segments do
			local p = part(Vector3.one, T.Color, Enum.Material.SmoothPlastic, 1)
			local light: PointLight? = nil
			if i % T.LightEvery == 0 then
				local l = Instance.new("PointLight")
				l.Color = T.LightColor
				l.Range = T.LightRange
				l.Brightness = T.LightBrightness
				l.Shadows = false
				l.Enabled = false
				l.Parent = p
				light = l
			end
			ring[i] = { Part = p, Mist = emitter(p, false), Low = emitter(p, true), Light = light }
		end
		rings[index] = ring
	end
	local i0 = index - 1
	local life = (T.Width + T.WidthGrow * i0) / (T.Speed + T.SpeedGrow * i0) -- 입자가 남는 시간 = 띠 두께 ÷ 퍼지는 속도
	local front = math.max(1, outer - 2)
	local length = 2 * front * math.tan(math.pi / T.Segments) + 1
	local fading = outer >= T.MaxRadius -- 끝까지 퍼졌으면 더 피우지 않고 남은 것만 스러짐
	local c = M.LakeCenter
	for i, seg in ring do
		local a = (i - 0.5) / T.Segments * math.pi * 2
		local pos = Vector3.new(c.X + math.cos(a) * front, T.BaseY + T.Height / 2, c.Z + math.sin(a) * front)
		seg.Part.Size = Vector3.new(length, T.Height, 3)
		seg.Part.CFrame = CFrame.lookAt(pos, Vector3.new(c.X, pos.Y, c.Z))
		seg.Mist.Lifetime = NumberRange.new(life * 0.85, life * 1.1)
		seg.Low.Lifetime = NumberRange.new(life * 0.9, life * 1.1)
		seg.Mist.Rate = length * T.MistPerStud
		seg.Low.Rate = length * T.MistPerStud * 0.6
		seg.Mist.Enabled = not fading
		seg.Low.Enabled = not fading
		if seg.Light then
			seg.Light.Enabled = not fading
		end
	end
	local _ = inner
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
		drawRing(w.Index + 1, w.Inner, w.Outer)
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
