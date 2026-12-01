-- 날씨·공기 연출 (내 화면에서만): 비, 랜턴 불빛 속 물안개, 호숫가에 깔린 안개. 수치는 Config.Weather
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local W = Config.Weather
local M = Config.Map

local Weather = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function carrier(name: string, size: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace
	return p
end

local enabled = true
function Weather.setEnabled(on: boolean)
	enabled = on
end

function Weather.init()
	local wind = workspace.GlobalWind

	-- 비: 머리 위 넓은 판에서 떨어지는 가는 빗줄기. 빛을 받으므로 랜턴 불빛 속에서 또렷이 보임
	local rainPart: Part? = nil
	if W.Rain > 0 then
		rainPart = carrier("Rain", Vector3.new(90, 1, 90))
		local e = Instance.new("ParticleEmitter")
		e.Rate = W.Rain
		e.Lifetime = NumberRange.new(0.55, 0.7)
		e.Speed = NumberRange.new(W.RainSpeed * 0.9, W.RainSpeed * 1.1)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Acceleration = Vector3.new(wind.X, 0, wind.Z) * 2
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Size = NumberSequence.new(0.07)
		e.Squash = NumberSequence.new(4)
		e.Color = ColorSequence.new(Color3.fromRGB(170, 185, 205))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.55), NumberSequenceKeypoint.new(1, 0.7) })
		e.LightEmission = 0.05
		e.LightInfluence = 1
		e.Parent = rainPart
	end

	-- 랜턴 불빛 속에 떠다니는 물안개: 빛을 받아야만 보여서 원뿔 빛이 공기 중에 드러남
	local dustPart: Part? = nil
	if W.Dust > 0 then
		dustPart = carrier("LanternHaze", Vector3.new(26, 10, 26))
		local e = Instance.new("ParticleEmitter")
		e.Texture = SMOKE
		e.Rate = W.Dust
		e.Lifetime = NumberRange.new(5, 8)
		e.Speed = NumberRange.new(0.3, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(wind.X, 0, wind.Z) * 0.08
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-8, 8)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 7) })
		e.Color = ColorSequence.new(Color3.fromRGB(200, 205, 215))
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1) })
		e.LightEmission = 0
		e.LightInfluence = 1
		e.Parent = dustPart
	end

	-- 호숫가 안개: 물가 둘레에 낮게 깔려 천천히 흐름
	for i = 1, W.LakeMist do
		local a = i / W.LakeMist * math.pi * 2
		local r = M.LakeRadius + 2
		local p = carrier("LakeMist", Vector3.new(34, 1, 34))
		p.Position = M.LakeCenter + Vector3.new(math.cos(a) * r, M.WaterLevel + 2, math.sin(a) * r)
		local e = Instance.new("ParticleEmitter")
		e.Texture = SMOKE
		e.Rate = 1.2
		e.Lifetime = NumberRange.new(14, 20)
		e.Speed = NumberRange.new(0.2, 0.8)
		e.SpreadAngle = Vector2.new(80, 80)
		e.Acceleration = Vector3.new(wind.X, 0, wind.Z) * 0.03
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-3, 3)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12), NumberSequenceKeypoint.new(1, 24) })
		e.Color = ColorSequence.new(Color3.fromRGB(150, 165, 185))
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.9),
			NumberSequenceKeypoint.new(0.75, 0.9),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.LightEmission = 0.1
		e.LightInfluence = 0.8
		e.Parent = p
	end

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local pos = cam.CFrame.Position
		-- 실내(로비)에서는 비·물안개를 끔
		for _, part in { rainPart, dustPart } do
			local e = part and part:FindFirstChildOfClass("ParticleEmitter")
			if e and e.Enabled ~= enabled then
				e.Enabled = enabled
				if not enabled then
					e:Clear()
				end
			end
		end
		if rainPart then
			rainPart.Position = pos + Vector3.new(0, 34, 0)
		end
		if dustPart then
			local look = cam.CFrame.LookVector
			dustPart.Position = pos + Vector3.new(look.X, 0, look.Z) * 16 + Vector3.new(0, 1, 0)
		end
	end)
end

return Weather
