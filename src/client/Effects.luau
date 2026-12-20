-- 위험 연출: 화면 가장자리 어두워짐, 심장박동, 경고 플래시, 끌려갈 때 화면 흔들림
-- + 랜턴 빛: 카메라를 따라가는 원뿔 빛(앞쪽 동그라미만 밝음)과 가장자리 비네트
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local WraithAnimator = require(script.Parent.WraithAnimator)

local Effects = {}
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local gui: ScreenGui
local vignette: { Frame } = {}
local redFlash: Frame
local threat = 0
local warning = false
local heartbeat: Sound
local blackout: Frame
local blackoutText: TextLabel
local grabShot = false -- 붙잡힘 장면 카메라
local grabShotStart = 0
local faceLightPart: BasePart
local faceLight: PointLight
local baseFov = 70
local shakeUntil = 0
local shakeStrength = 0
local lanternOn = false
local adminBright = false -- 관리자 모드: 비네트 끔
local lanternAlpha = 0 -- 0~1, 켜고 끌 때 부드럽게
local beamPart: BasePart
local beam: SpotLight
local L = Config.Lantern
local hunted = false -- 귀신이 나를 쫓는 중
local chase = 0 -- 쫓김 연출 세기 0~1 (부드럽게 변함)
local beatClock = 0
local chaseCC: ColorCorrectionEffect
local chaseBlur: BlurEffect
local redEdges: { Frame } = {}
local ghostGlowPart: BasePart
local ghostGlow: PointLight
local fovTouched = false
local killFaceStart = 0
local killFaceUntil = 0
-- 얼굴 장면의 카메라 값 (마지막 순간과 놀래키기가 같은 장면을 다른 값으로 씀)
local faceFrom, faceTo, faceFov, faceBright = 0, 0, 0, 0
-- 놀래키기 장면 (붙잡힘 장면과 같은 구도): 카메라 자리, 귀신에서 나를 향하는 방향
-- 소멸 장면 (봉인 직후): 그 여자를 바라보는 카메라, 몸에서 번지는 빛과 흩날리는 재, 흐려지는 몸
local sealStart = 0
local sealUntil = 0
local sealEmitter: ParticleEmitter? = nil
local sealGlow: PointLight? = nil
local sealSobbed = false
local ghostFaded = false
local prankStart = 0
local prankUntil = 0
local prankCam = Vector3.zero
local prankAway = Vector3.zAxis
local prankGround = Vector3.zero
local introStart = 0
local introUntil = 0

local function edge(parent: Instance, pos: UDim2, size: UDim2, rotation: number, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color or Color3.fromRGB(0, 0, 0)
	f.BorderSizePixel = 0
	f.Position = pos
	f.Size = size
	f.BackgroundTransparency = 1
	f.Parent = parent
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	return f
end

-- 내 귀에만 들리는 효과음 한 번
local function playOnce(id: string, volume: number, pitch: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	sound.Parent = SoundService
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(8, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

-- 소멸 장면 시작 (봉인 직후, 모두에게)
function Effects.sealScene()
	local E = Config.Ending
	local map = workspace:FindFirstChild("DeadLake")
	local ghost = map and map:FindFirstChild("Ghost")
	if not (ghost and ghost:IsA("Model")) or grabShot then
		return
	end
	local root = ghost.PrimaryPart or ghost:FindFirstChildWhichIsA("BasePart", true)
	if root then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Rate = 70
		emitter.Lifetime = NumberRange.new(2, 3.6)
		emitter.Speed = NumberRange.new(1.5, 4.5)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, 2.6, 0)
		emitter.Drag = 0.8
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-60, 60)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0.04) })
		emitter.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.15), NumberSequenceKeypoint.new(1, 1) })
		emitter.Color = ColorSequence.new(Color3.fromRGB(236, 240, 246), Color3.fromRGB(150, 190, 226))
		emitter.LightEmission = 0.8
		emitter.LightInfluence = 0
		emitter.Parent = root
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(170, 210, 255)
		glow.Range = 34
		glow.Brightness = 0
		glow.Shadows = false
		glow.Parent = root
		sealEmitter, sealGlow = emitter, glow
	end
	sealSobbed = false
	sealStart = os.clock()
	sealUntil = sealStart + E.DissolveStart + E.DissolveTime + 1.1
end

function Effects.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "DeadLakeFX"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ClipToDeviceSafeArea = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	vignette = {
		edge(gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.35), 90), -- top
		edge(gui, UDim2.fromScale(0, 0.65), UDim2.fromScale(1, 0.35), -90), -- bottom
		edge(gui, UDim2.fromScale(0, 0), UDim2.fromScale(0.3, 1), 0), -- left
		edge(gui, UDim2.fromScale(0.7, 0), UDim2.fromScale(0.3, 1), 180), -- right
	}
	-- 쫓길 때: 가장자리 붉은 기운, 색 빠짐·붉은 색조, 박동에 맞춘 흐림, 귀신 얼굴의 붉은 빛 (전부 내 화면에만)
	local blood = Color3.fromRGB(110, 0, 0)
	redEdges = {
		edge(gui, UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.3), 90, blood),
		edge(gui, UDim2.fromScale(0, 0.7), UDim2.fromScale(1, 0.3), -90, blood),
		edge(gui, UDim2.fromScale(0, 0), UDim2.fromScale(0.25, 1), 0, blood),
		edge(gui, UDim2.fromScale(0.75, 0), UDim2.fromScale(0.25, 1), 180, blood),
	}

	-- 기기 화면 전체를 덮고, 네 변의 두께는 화면의 짧은 변을 기준으로 맞춤.
	local function fitEdges()
		local size = gui.AbsoluteSize
		local short = math.min(size.X, size.Y)
		local function layout(edges: { Frame }, ratio: number)
			local depth = math.max(1, math.floor(short * ratio))
			edges[1].Position = UDim2.fromScale(0, 0)
			edges[1].Size = UDim2.new(1, 0, 0, depth)
			edges[2].Position = UDim2.new(0, 0, 1, -depth)
			edges[2].Size = UDim2.new(1, 0, 0, depth)
			edges[3].Position = UDim2.fromScale(0, 0)
			edges[3].Size = UDim2.new(0, depth, 1, 0)
			edges[4].Position = UDim2.new(1, -depth, 0, 0)
			edges[4].Size = UDim2.new(0, depth, 1, 0)
		end
		layout(vignette, 0.32)
		layout(redEdges, 0.24)
	end
	fitEdges()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitEdges)

	chaseCC = Instance.new("ColorCorrectionEffect")
	chaseCC.Name = "ChaseColor"
	chaseCC.Enabled = false
	chaseCC.Parent = Lighting
	chaseBlur = Instance.new("BlurEffect")
	chaseBlur.Name = "ChaseBlur"
	chaseBlur.Size = 0
	chaseBlur.Enabled = false
	chaseBlur.Parent = Lighting
	ghostGlowPart = Instance.new("Part")
	ghostGlowPart.Name = "GhostChaseGlow"
	ghostGlowPart.Size = Vector3.new(0.2, 0.2, 0.2)
	ghostGlowPart.Transparency = 1
	ghostGlowPart.Anchored = true
	ghostGlowPart.CanCollide = false
	ghostGlowPart.CanQuery = false
	ghostGlowPart.CanTouch = false
	ghostGlow = Instance.new("PointLight")
	ghostGlow.Color = Color3.fromRGB(255, 60, 45)
	ghostGlow.Range = 16
	ghostGlow.Brightness = 0
	ghostGlow.Shadows = false
	ghostGlow.Enabled = false
	ghostGlow.Parent = ghostGlowPart
	ghostGlowPart.Parent = workspace

	redFlash = Instance.new("Frame")
	redFlash.BackgroundColor3 = Color3.fromRGB(120, 0, 0)
	redFlash.BackgroundTransparency = 1
	redFlash.BorderSizePixel = 0
	redFlash.Size = UDim2.fromScale(1, 1)
	redFlash.Parent = gui

	-- 끌려갈 때 암전
	blackout = Instance.new("Frame")
	blackout.BackgroundColor3 = Color3.fromRGB(2, 6, 10)
	blackout.BackgroundTransparency = 1
	blackout.BorderSizePixel = 0
	blackout.Size = UDim2.fromScale(1, 1)
	blackout.ZIndex = 5
	blackout.Parent = gui
	blackoutText = Instance.new("TextLabel")
	blackoutText.BackgroundTransparency = 1
	blackoutText.Size = UDim2.fromScale(1, 1)
	blackoutText.Font = Enum.Font.GothamMedium
	blackoutText.TextSize = 30
	blackoutText.TextColor3 = Color3.fromRGB(190, 200, 210)
	blackoutText.TextTransparency = 1
	blackoutText.Text = ""
	blackoutText.ZIndex = 6
	blackoutText.Parent = blackout
	baseFov = (workspace.CurrentCamera or camera).FieldOfView

	-- 붙잡힘 장면에서 귀신 얼굴을 비추는 빛 (내 화면에만)
	faceLightPart = Instance.new("Part")
	faceLightPart.Name = "GhostFaceLight"
	faceLightPart.Size = Vector3.new(0.2, 0.2, 0.2)
	faceLightPart.Transparency = 1
	faceLightPart.Anchored = true
	faceLightPart.CanCollide = false
	faceLightPart.CanQuery = false
	faceLightPart.CanTouch = false
	faceLight = Instance.new("PointLight")
	faceLight.Color = Color3.fromRGB(150, 185, 215)
	faceLight.Range = 14
	faceLight.Brightness = 0
	faceLight.Shadows = false
	faceLight.Enabled = false
	faceLight.Parent = faceLightPart
	faceLightPart.Parent = workspace

	-- 심장박동 루프 (위협이 높을수록 빠르고 큼)
	heartbeat = Instance.new("Sound")
	heartbeat.Name = "Heartbeat"
	heartbeat.SoundId = Config.Sounds.Heartbeat
	heartbeat.Volume = 0
	heartbeat.Looped = true
	heartbeat.Parent = SoundService
	heartbeat:Play()

	-- 본인 화면용 원뿔 빛: 카메라 아래의 파트는 복제되지 않음(다른 사람은 머리의 빛을 봄)
	beamPart = Instance.new("Part")
	beamPart.Name = "LanternBeamCarrier"
	beamPart.Size = Vector3.new(0.2, 0.2, 0.2)
	beamPart.Transparency = 1
	beamPart.Anchored = true
	beamPart.CanCollide = false
	beamPart.CanQuery = false
	beamPart.CanTouch = false
	beamPart.CastShadow = false
	beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Color = Color3.fromRGB(255, 190, 120)
	beam.Angle = L.Angle
	beam.Range = L.Range
	beam.Brightness = 0
	beam.Shadows = true
	beam.Parent = beamPart
	beamPart.Parent = workspace -- 클라이언트가 만든 파트는 서버로 복제되지 않음

	-- 내 머리에 붙은(다른 사람용) 빛은 내 화면에서는 끈다. 카메라 빛과 겹치면 두 배로 밝아짐
	local function hideOwnHeadBeam(char: Model)
		local head = char:WaitForChild("Head", 10)
		if not head then
			return
		end
		local function hide(inst: Instance)
			if inst.Name == "LanternBeam" and inst:IsA("SpotLight") then
				inst.Enabled = false
			end
		end
		for _, c in head:GetChildren() do
			hide(c)
		end
		head.ChildAdded:Connect(hide)
	end
	player.CharacterAdded:Connect(hideOwnHeadBeam)
	if player.Character then
		task.spawn(hideOwnHeadBeam, player.Character)
	end

	RunService:BindToRenderStep("DeadLakeFX", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
		-- 랜턴 빛은 카메라를 따라감 (살짝 오른쪽 아래, 손에 든 느낌)
		local cam = workspace.CurrentCamera or camera
		local target = if lanternOn then 1 else 0
		lanternAlpha += math.clamp(target - lanternAlpha, -dt * 8, dt * 8)
		beamPart.CFrame = cam.CFrame * CFrame.new(0.35, -0.4, 0.2)
		-- 귀신이 가까우면 랜턴이 깜빡임
		local flickerAmount = math.clamp((threat - Config.Scare.FlickerThreat) / (1 - Config.Scare.FlickerThreat), 0, 1)
		local flicker = 1
		if flickerAmount > 0 and not adminBright then
			local n = math.noise(os.clock() * 9, 3.7) + math.noise(os.clock() * 31, 9.1) * 0.6
			flicker = 1 - flickerAmount * math.clamp(n * 1.6 + 0.35, 0, 0.92)
		end
		beam.Brightness = L.Brightness * lanternAlpha * flicker
		beam.Enabled = lanternAlpha > 0.01

		local level = math.max(threat, if warning then 1 else 0)
		local alpha = math.clamp((level - 0.2) / 0.8, 0, 1)
		local beat = math.clamp((level - 0.25) / 0.75, 0, 1)
		heartbeat.Volume += (beat * Config.Audio.HeartbeatVolume - heartbeat.Volume) * math.min(1, dt * 3)
		heartbeat.PlaybackSpeed = 0.85 + beat * 0.6
		local pulse = if level > 0.6 then (math.sin(os.clock() * 6) * 0.5 + 0.5) * 0.15 else 0
		local dark = math.min(1, alpha * 0.75 + pulse + L.ScreenVignette * lanternAlpha)
		if adminBright then
			dark = 0
		end
		for _, f in vignette do
			f.BackgroundTransparency = 1 - dark
		end
		-- 붙잡힘 장면: 누운 내 머리맡에서 발치를 봄. 내 다리 너머로 발목을 잡은 귀신 얼굴
		if grabShot then
			local S = Config.Scare
			local t = os.clock() - grabShotStart
			local map = workspace:FindFirstChild("DeadLake")
			local ghost = map and map:FindFirstChild("Ghost")
			local pivot = ghost and ghost:IsA("Model") and ghost.PrimaryPart
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if t > 0.6 and player:GetAttribute("Status") ~= "Grabbed" then
				Effects.setGrabShot(false)
			elseif pivot and char and hrp and hrp:IsA("BasePart") then
				local away = hrp.Position - pivot.Position
				away = Vector3.new(away.X, 0, away.Z)
				away = if away.Magnitude > 0.1 then away.Unit else -pivot.CFrame.LookVector
				local side = away:Cross(Vector3.yAxis)
				local face = WraithAnimator.facePosition() or (pivot.Position + Vector3.new(0, S.GrabFaceHeight, 0))
				local push = math.min(1, t / 4) * S.ShotPushIn
				local camPos = hrp.Position + away * (S.ShotBack - push) + side * S.ShotSide + Vector3.new(0, S.ShotUp, 0)
				cam.CFrame = CFrame.lookAt(camPos, face)
				cam.FieldOfView = baseFov - S.GrabZoom * math.min(1, t / 0.15)
				faceLightPart.Position = face + away * 2 + Vector3.new(0, 1.5, 0)
				faceLight.Brightness = S.FaceLight
				faceLight.Enabled = S.FaceLight > 0
				-- 1인칭에서는 내 몸이 투명하므로 이 장면 동안만 보이게
				for _, d in char:GetDescendants() do
					if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
						d.LocalTransparencyModifier = 0
					end
				end
			end
		end
		-- 소멸 장면: 그 여자가 호수 가운데로 끌려가며 빛 속에서 재처럼 흩어져 사라짐
		if sealUntil > 0 then
			local E = Config.Ending
			local map = workspace:FindFirstChild("DeadLake")
			local ghost = map and map:FindFirstChild("Ghost")
			if os.clock() < sealUntil and ghost and ghost:IsA("Model") then
				local t = os.clock() - sealStart
				local pivot = ghost:GetPivot()
				local face = WraithAnimator.facePosition() or (pivot.Position + Vector3.new(0, 4, 0))
				local look = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
				look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
				-- 정면 조금 옆에서 바라보며 아주 천천히 돌고 물러남
				local dir = (CFrame.Angles(0, -0.45 + t * 0.09, 0) * look) :: Vector3
				cam.CFrame = CFrame.lookAt(face + dir * (E.CamDistance + t * 0.7) + Vector3.new(0, 1.2 + t * 0.45, 0), face + Vector3.new(0, -1.2, 0))
				cam.FieldOfView = E.CamFov
				-- 몸이 서서히 흐려짐
				local fade = math.clamp((t - E.DissolveStart) / E.DissolveTime, 0, 1)
				for _, d in ghost:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = fade
					end
				end
				ghostFaded = true
				-- 빛: 차올랐다가 몸과 함께 잦아듦
				local span = E.DissolveStart + E.DissolveTime
				if sealGlow then
					sealGlow.Brightness = E.Light * math.sin(math.pi * math.clamp(t / span, 0, 1))
				end
				if sealEmitter then
					sealEmitter.Enabled = t > 0.6 and t < span
				end
				-- 흐려지기 시작할 때 흐느끼는 소리 한 번
				if not sealSobbed and t >= E.DissolveStart then
					sealSobbed = true
					playOnce(Config.Sounds.Stinger, 0.9, 0.75)
				end
				local char = player.Character
				if char then
					for _, d in char:GetDescendants() do
						if d:IsA("BasePart") then
							d.LocalTransparencyModifier = 1
						end
					end
				end
			else
				sealUntil = 0
				cam.FieldOfView = baseFov
				local emitter, glow = sealEmitter, sealGlow
				sealEmitter, sealGlow = nil, nil
				if emitter then
					emitter.Enabled = false
					task.delay(5, function()
						emitter:Destroy()
					end)
				end
				if glow then
					glow:Destroy()
				end
			end
		end
		-- 놀래키기 장면: 붙잡혔을 때와 같은 구도로, 내 발치에서 손을 뻗은 귀신 얼굴을 봄
		if prankUntil > 0 then
			if os.clock() < prankUntil and not grabShot then
				local S, P = Config.Scare, Config.Prank
				local t = os.clock() - prankStart
				local face = WraithAnimator.facePosition() or (prankGround + Vector3.new(0, S.GrabFaceHeight, 0))
				local push = math.min(1, t / math.max(0.1, prankUntil - prankStart)) * P.PushIn
				cam.CFrame = CFrame.lookAt(prankCam - prankAway * push, face)
				cam.FieldOfView = baseFov - S.GrabZoom * math.min(1, t / 0.12)
				faceLightPart.Position = face + prankAway * 2 + Vector3.new(0, 1.5, 0)
				faceLight.Brightness = P.Light
				faceLight.Enabled = true
				local char = player.Character
				if char then
					for _, d in char:GetDescendants() do
						if d:IsA("BasePart") then
							d.LocalTransparencyModifier = 1
						end
					end
				end
			else
				prankUntil = 0
				if not grabShot then
					faceLight.Enabled = false
					cam.FieldOfView = baseFov
				end
			end
		end
		-- 첫 화면: 물가 위에서 호수 가운데 버드나무 쪽을 보며 옆으로 천천히 흐름
		if introUntil > 0 then
			if os.clock() < introUntil then
				local M = Config.Map
				local t = os.clock() - introStart
				local dir = (M.Stations[1].Direction :: Vector3).Unit
				local side = dir:Cross(Vector3.yAxis)
				local from = M.LakeCenter + dir * (M.LakeRadius + 6) + side * (-14 + t * 2.2) + Vector3.new(0, 5.5 + t * 0.15, 0)
				cam.CameraType = Enum.CameraType.Scriptable
				cam.CFrame = CFrame.lookAt(from, M.LakeCenter + Vector3.new(0, 9, 0))
				cam.FieldOfView = 55
			else
				introUntil = 0
				cam.CameraType = Enum.CameraType.Custom
				cam.FieldOfView = baseFov
			end
		end
		-- 마지막 순간: 일어선 귀신이 나를 들어 올려 마주 보고 지긋이 쳐다봄
		local killing = os.clock() < killFaceUntil
		if killing then
			local S = Config.Scare
			local map = workspace:FindFirstChild("DeadLake")
			local ghost = map and map:FindFirstChild("Ghost")
			if ghost and ghost:IsA("Model") then
				local pivot = ghost:GetPivot()
				local face = WraithAnimator.facePosition() or (pivot.Position + Vector3.new(0, S.GrabFaceHeight, 0))
				local look = Vector3.new(pivot.LookVector.X, 0, pivot.LookVector.Z)
				look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
				-- 흔들림 없이 지긋이, 아주 천천히 다가옴
				local t = math.clamp((os.clock() - killFaceStart) / math.max(0.1, killFaceUntil - killFaceStart), 0, 1)
				local dist = faceFrom + (faceTo - faceFrom) * t
				cam.CFrame = CFrame.lookAt(face + look * dist, face)
				cam.FieldOfView = faceFov
				faceLightPart.Position = face + look * 1.5 + Vector3.new(0, 0.8, 0)
				faceLight.Brightness = faceBright
				faceLight.Enabled = true
				-- 내 몸이 얼굴을 가리지 않게
				local char = player.Character
				if char then
					for _, d in char:GetDescendants() do
						if d:IsA("BasePart") then
							d.LocalTransparencyModifier = 1
						end
					end
				end
			end
		elseif killFaceUntil > 0 then
			killFaceUntil = 0
			faceLight.Enabled = false
			cam.FieldOfView = baseFov
		end
		-- 쫓김 연출: 귀신이 나를 쫓는 동안, 가까울수록 세게
		do
			local K = Config.Chase
			local map = workspace:FindFirstChild("DeadLake")
			local ghost = map and map:FindFirstChild("Ghost")
			local goal = 0
			local face: Vector3? = nil
			if ghost and ghost:IsA("Model") and not adminBright and player:GetAttribute("Status") == "Alive" then
				local gp = ghost:GetPivot().Position
				local d = (Vector3.new(gp.X, 0, gp.Z) - Vector3.new(cam.CFrame.X, 0, cam.CFrame.Z)).Magnitude
				local state = ghost:GetAttribute("State")
				if hunted then
					goal = 0.4 + 0.6 * math.clamp(1 - (d - 8) / K.FarDistance, 0, 1)
					face = WraithAnimator.facePosition() or (gp + Vector3.new(0, 2, 0))
				elseif state == "Hunting" or state == "Searching" then
					goal = K.NearbyAmount * math.clamp(1 - d / 45, 0, 1)
				end
			end
			chase += math.clamp(goal - chase, -dt * 0.6, dt * 2)
			local on = chase > 0.005
			-- 심장박동 모양(쿵-쿵)으로 뛰는 값 0~1
			beatClock += dt * (1.3 + chase * 1.4)
			local p = beatClock % 1
			local thump = math.exp(-p * 11) + (if p > 0.27 then 0.65 * math.exp(-(p - 0.27) * 13) else 0)
			chaseCC.Enabled = on
			chaseCC.Saturation = -K.Desaturate * chase
			chaseCC.Contrast = K.Contrast * chase
			chaseCC.TintColor = Color3.new(1, 1 - K.Tint * chase, 1 - K.Tint * chase)
			chaseBlur.Enabled = on and K.Blur > 0
			chaseBlur.Size = K.Blur * chase * thump
			local red = K.RedEdge * chase * (0.35 + 0.65 * thump)
			for _, f in redEdges do
				f.BackgroundTransparency = 1 - red
			end
			ghostGlow.Enabled = face ~= nil and K.GhostGlow > 0 and not grabShot
			if face then
				ghostGlowPart.Position = face
				ghostGlow.Brightness = K.GhostGlow * chase * (0.6 + 0.4 * thump)
			end
			if not grabShot and not killing then
				if on then
					cam.FieldOfView = baseFov + K.Fov * chase
					fovTouched = true
					-- 미묘한 떨림: 흔들리는 방향이 계속 돌아서 상하·좌우·대각선 어느 쪽으로도 고르게 흔들림
					local t = os.clock()
					local dir = t * K.SwaySpeed + math.noise(t * 0.6, 2.9) * 4
					local a = math.rad(K.Sway) * chase * (0.7 + 0.3 * math.noise(t * 1.3, 8.2))
					cam.CFrame = cam.CFrame * CFrame.Angles(math.cos(dir) * a, math.sin(dir) * a, math.sin(dir * 0.5 + 1) * a * 0.5)
				elseif fovTouched then
					fovTouched = false
					cam.FieldOfView = baseFov
				end
			end
		end
		if os.clock() < shakeUntil then
			local s = shakeStrength
			camera.CFrame = camera.CFrame
				* CFrame.Angles(math.rad((math.random() - 0.5) * s), math.rad((math.random() - 0.5) * s), math.rad((math.random() - 0.5) * s * 0.5))
		end
	end)
end

function Effects.setThreat(value: number)
	threat = value
end

-- 귀신이 나를 쫓기 시작/그만둠
function Effects.setHunted(on: boolean)
	hunted = on
end

function Effects.setLantern(on: boolean)
	lanternOn = on
end

-- 덫은 내 랜턴 빛이 닿는 동안에만 황금빛으로 빛남 (Config.Traps.LanternOnly). 빛을 치우면 다시 어두워짐.
-- 랜턴은 카메라가 보는 쪽으로 원뿔 모양으로 비추므로, 그 원뿔 안에 든 덫만 켬
local function setTrapLit(trap: Instance, lit: boolean)
	local plate = trap:FindFirstChild("Plate")
	if not plate or not plate:IsA("BasePart") or plate:GetAttribute("Lit") == lit then
		return
	end
	plate:SetAttribute("Lit", lit)
	plate.Material = if lit then Enum.Material.Neon else Enum.Material.Metal
	local light = plate:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = lit
	end
	local sparkle = plate:FindFirstChild("Sparkle")
	if sparkle and sparkle:IsA("ParticleEmitter") then
		sparkle.Enabled = lit
	end
end
local function updateTrapGlow()
	local map = workspace:FindFirstChild("DeadLake")
	local traps = map and map:FindFirstChild("Traps")
	local cam = workspace.CurrentCamera
	if not traps or not cam then
		return
	end
	local L = Config.Lantern
	local on = player:GetAttribute("LanternOn") == true
	local from, look = cam.CFrame.Position, cam.CFrame.LookVector
	local cone = math.cos(math.rad(L.Angle / 2 + 4))
	for _, trap in traps:GetChildren() do
		local lit = false
		if on and trap:IsA("Model") then
			local to = trap:GetPivot().Position - from
			local d = to.Magnitude
			-- 발밑 약한 빛(NearRange) 안이거나, 앞쪽 원뿔 안
			lit = d < L.NearRange or (d < L.Range and to.Unit:Dot(look) > cone)
		end
		setTrapLit(trap, lit)
	end
end
if Config.Traps.LanternOnly then
	task.spawn(function()
		while true do
			task.wait(0.1)
			updateTrapGlow()
		end
	end)
end

-- 관리자 모드: 덫에 빨간 Highlight (클라이언트에서만 만들어 나에게만 보임)
local trapHighlightConn: RBXScriptConnection? = nil
local trapHighlights: { Highlight } = {}
local function highlightTrap(trap: Instance)
	if not trap:IsA("Model") then
		return
	end
	local h = Instance.new("Highlight")
	h.Name = "AdminTrapHighlight"
	h.FillColor = Color3.fromRGB(255, 60, 40)
	h.FillTransparency = 0.5
	h.OutlineColor = Color3.fromRGB(255, 120, 90)
	h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Adornee = trap
	h.Parent = trap
	table.insert(trapHighlights, h)
end
local function setTrapHighlights(on: boolean)
	if trapHighlightConn then
		trapHighlightConn:Disconnect()
		trapHighlightConn = nil
	end
	for _, h in trapHighlights do
		h:Destroy()
	end
	table.clear(trapHighlights)
	if not on then
		return
	end
	task.spawn(function()
		local map = workspace:WaitForChild("DeadLake", 30)
		if not map then
			return
		end
		local traps = map:FindFirstChild("Traps") or map:WaitForChild("Traps", 30)
		if not traps or not adminBright then
			return
		end
		for _, t in traps:GetChildren() do
			highlightTrap(t)
		end
		trapHighlightConn = traps.ChildAdded:Connect(highlightTrap)
		-- 라운드가 새로 시작되면 Traps 폴더가 다시 만들어짐
		map.ChildAdded:Connect(function(child)
			if child.Name == "Traps" and adminBright then
				if trapHighlightConn then
					trapHighlightConn:Disconnect()
				end
				trapHighlightConn = child.ChildAdded:Connect(highlightTrap)
				for _, t in child:GetChildren() do
					highlightTrap(t)
				end
			end
		end)
	end)
end

-- 관리자 모드: 내 화면의 Lighting 만 대낮처럼. 끌 때 원래 값으로 복원 (서버 값은 건드리지 않음)
local savedLighting: { [string]: any }? = nil
function Effects.setAdminBright(on: boolean)
	adminBright = on
	setTrapHighlights(on)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if on then
		if not savedLighting then
			savedLighting = {
				Brightness = Lighting.Brightness,
				Ambient = Lighting.Ambient,
				OutdoorAmbient = Lighting.OutdoorAmbient,
				ClockTime = Lighting.ClockTime,
				FogStart = Lighting.FogStart,
				FogEnd = Lighting.FogEnd,
				ExposureCompensation = Lighting.ExposureCompensation,
				AtmoDensity = if atmo then atmo.Density else nil,
				CcEnabled = if cc then cc.Enabled else nil,
			}
		end
		Lighting.Brightness = 2.5
		Lighting.Ambient = Color3.fromRGB(170, 170, 175)
		Lighting.OutdoorAmbient = Color3.fromRGB(190, 190, 200)
		Lighting.ClockTime = 14
		Lighting.FogStart = 100000
		Lighting.FogEnd = 200000
		Lighting.ExposureCompensation = 0.4
		if atmo then
			atmo.Density = 0
		end
		if cc then
			cc.Enabled = false
		end
	elseif savedLighting then
		local s = savedLighting
		Lighting.Brightness = s.Brightness
		Lighting.Ambient = s.Ambient
		Lighting.OutdoorAmbient = s.OutdoorAmbient
		Lighting.ClockTime = s.ClockTime
		Lighting.FogStart = s.FogStart
		Lighting.FogEnd = s.FogEnd
		Lighting.ExposureCompensation = s.ExposureCompensation
		if atmo and s.AtmoDensity ~= nil then
			atmo.Density = s.AtmoDensity
		end
		if cc and s.CcEnabled ~= nil then
			cc.Enabled = s.CcEnabled
		end
		savedLighting = nil
	end
end

function Effects.setWarning(on: boolean)
	warning = on
	if on then
		redFlash.BackgroundTransparency = 0.55
		TweenService:Create(redFlash, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	end
end

-- 붙잡힌 동안: 발치를 보는 카메라로 전환 / 풀리면 1인칭으로 복귀
function Effects.setGrabShot(on: boolean)
	if on == grabShot then
		return
	end
	grabShot = on
	grabShotStart = os.clock()
	if not on then
		faceLight.Enabled = false
		local cam = workspace.CurrentCamera or camera
		cam.FieldOfView = baseFov
	end
end

-- 끌려가기 직전 귀신 얼굴을 화면 가득 보여줌
function Effects.killFace(seconds: number)
	local S = Config.Scare
	faceFrom, faceTo, faceFov, faceBright = S.KillFaceDistance, S.KillFaceClose, S.KillFaceFov, S.KillFaceLight
	killFaceStart = os.clock()
	killFaceUntil = killFaceStart + seconds
end

-- 놀래키기: 팀원이 건 장난. 귀신 얼굴이 화면 가득 확 다가왔다 사라짐 (같은 얼굴 장면을 더 가깝고 짧게)
-- 물 긷는 자리의 물결: 고리 셋이 가운데서 가장자리로 번갈아 퍼지며 옅어짐 (서버가 만든 고리를 내 화면에서 움직임)
-- 숨은 상자의 뚜껑이 뜯긴 직후: 덮쳐 오는 귀신 얼굴이 화면 가득 확 다가옴
function Effects.hutFace(seconds: number)
	local S = Config.Scare
	faceFrom, faceTo, faceFov, faceBright = S.HutFaceDistance, S.HutFaceClose, S.HutFaceFov, S.KillFaceLight
	killFaceStart = os.clock()
	killFaceUntil = killFaceStart + seconds
end

local function animateRipples()
	local T = Config.Fill.RippleTime
	while true do
		local map = workspace:FindFirstChild("DeadLake")
		if map then
			for _, gui in map:GetDescendants() do
				if gui:IsA("SurfaceGui") and gui.Name == "Ripple" and not gui:GetAttribute("Moving") then
					gui:SetAttribute("Moving", true)
					for i = 1, 3 do
						local ring = gui:FindFirstChild("Ring" .. i)
						local edge = ring and ring:FindFirstChildOfClass("UIStroke")
						if ring and ring:IsA("Frame") and edge then
							task.delay((i - 1) * T / 3, function()
								local info = TweenInfo.new(T, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, -1)
								ring.Size = UDim2.fromScale(0.08, 0.08)
								edge.Transparency = 0.1
								TweenService:Create(ring, info, { Size = UDim2.fromScale(0.96, 0.96) }):Play()
								TweenService:Create(edge, info, { Transparency = 1 }):Play()
							end)
						end
					end
				end
			end
		end
		task.wait(3)
	end
end
task.spawn(animateRipples)

-- 새 판이 시작되면 사라졌던 그 여자를 다시 보이게 함 (흐려짐은 내 화면에서만 건 것이라 직접 되돌려야 함)
function Effects.restoreGhost()
	if not ghostFaded or sealUntil > 0 then
		return
	end
	ghostFaded = false
	local map = workspace:FindFirstChild("DeadLake")
	local ghost = map and map:FindFirstChild("Ghost")
	if ghost then
		for _, d in ghost:GetDescendants() do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
	end
end

-- 항아리가 가득 찼을 때: 쿵 하는 큰 소리와 낮은 울림, 화면 흔들림
-- sound = 다른 소리로 들어 볼 때 (관리자 미리 듣기)
function Effects.jarHit(sound: string?)
	local S = Config.Scare
	if S.JarHitShake <= 0 then
		return
	end
	playOnce(sound or Config.Sounds.JarHit, S.JarHitVolume, 1)
	playOnce(Config.Sounds.Rumble, S.JarHitVolume * 0.7, 1.1)
	Effects.shake(S.JarHitTime, S.JarHitShake)
	Effects.flash(0.55, S.JarHitTime)
end

function Effects.prankFace(seconds: number, feet: number?)
	-- 진짜로 붙잡혀 있거나 마지막 장면 중이면 건드리지 않음
	if grabShot or os.clock() < killFaceUntil then
		return
	end
	local P = Config.Prank
	-- 소리: 붙잡힐 때와 같은 으르렁 + 비명 (당한 사람에게만 들림)
	playOnce(Config.Sounds.Grab, P.GrabVolume, 1)
	playOnce(Config.Sounds.Scream, P.ScreamVolume, 1.05)
	-- 릴스에 나온 그 장면: 귀신을 내 발치에 엎드려 세우고(내 화면에서만) 붙잡힘 장면과 같은 자리에서 봄
	local S = Config.Scare
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera or camera
	if hrp and hrp:IsA("BasePart") then
		local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
		local away = -look -- 귀신에서 나를 향하는 방향
		local ground = hrp.Position - Vector3.new(0, 3, 0)
		local dist = S.HoldForward + S.ShotBack
		local gPos = ground + look * dist
		local torso = gPos + Vector3.new(0, feet or 3, 0)
		local pivot = CFrame.lookAt(torso, Vector3.new(ground.X, torso.Y, ground.Z))
		local ankles = gPos + away * (S.HoldForward - 2.7) + Vector3.new(0, S.HoldHeight, 0)
		if WraithAnimator.prank(pivot, ankles, seconds) then
			prankGround = gPos
			prankAway = away
			prankCam = gPos + away * dist + away:Cross(Vector3.yAxis) * S.ShotSide + Vector3.new(0, S.HoldHeight + S.ShotUp, 0)
			prankStart = os.clock()
			prankUntil = prankStart + seconds
			Effects.shake(seconds, P.Shake)
			Effects.flash(0.35, seconds)
			return
		end
	end
	-- 리그 귀신이 없으면: 귀신이 있는 자리로 가서 얼굴을 가까이 보는 장면으로 대신함
	faceFrom, faceTo, faceFov, faceBright = P.Distance, P.Close, P.Fov, P.Light
	killFaceStart = os.clock()
	killFaceUntil = killFaceStart + seconds
	Effects.shake(seconds, P.Shake)
	Effects.flash(0.35, seconds)
end

-- 처음 들어왔을 때: 밤 호수를 천천히 훑는 화면 위에 제목을 띄웠다가, 암전을 거쳐 내 시점으로 넘어감.
-- (접속 직후 몇 초는 엔진이 조명을 계산하는 중이라 로비 불빛이 꺼져 보이는데, 그동안을 이 장면이 채움)
function Effects.intro(seconds: number, text: string)
	if seconds <= 0 then
		return
	end
	local fade = TweenService
	blackout.BackgroundTransparency = 0
	blackoutText.Text = text
	blackoutText.TextSize = 72
	blackoutText.TextTransparency = 1
	introStart = os.clock()
	introUntil = introStart + seconds
	-- 검은 화면이 걷히며 호수가 드러나고 제목이 떠오름
	task.delay(0.4, function()
		fade:Create(blackout, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()
		fade:Create(blackoutText, TweenInfo.new(1.6), { TextTransparency = 0 }):Play()
	end)
	-- 끝나기 직전 다시 암전 → 내 시점으로 바뀐 뒤 걷힘
	task.delay(math.max(0.5, seconds - 1), function()
		fade:Create(blackoutText, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
		fade:Create(blackout, TweenInfo.new(0.9), { BackgroundTransparency = 0 }):Play()
	end)
	task.delay(seconds + 0.2, function()
		blackoutText.TextSize = 30
		fade:Create(blackout, TweenInfo.new(1.4), { BackgroundTransparency = 1 }):Play()
	end)
end

-- 호수로 끌려감: fadeIn 초 동안 어두워지고, 글씨가 떴다가 걷힘
function Effects.dragBlackout(fadeIn: number)
	blackout.BackgroundTransparency = 1
	blackoutText.TextTransparency = 1
	blackoutText.Text = Config.Scare.DeathText
	TweenService:Create(blackout, TweenInfo.new(fadeIn, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { BackgroundTransparency = 0 }):Play()
	task.delay(fadeIn, function()
		TweenService:Create(blackoutText, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
		task.wait(Config.Scare.DeathHold)
		TweenService:Create(blackoutText, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
		TweenService:Create(blackout, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
	end)
end

function Effects.shake(seconds: number, strength: number)
	shakeUntil = os.clock() + seconds
	shakeStrength = strength
end

function Effects.flash(transparency: number, seconds: number)
	redFlash.BackgroundTransparency = transparency
	TweenService:Create(redFlash, TweenInfo.new(seconds), { BackgroundTransparency = 1 }):Play()
end

function Effects.setResultActive(active: boolean)
	if blackoutText then
		blackoutText.Visible = not active
	end
end
return Effects
