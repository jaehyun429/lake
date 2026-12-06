-- 랜턴을 켠 순간 코앞에 나타나 덮쳐 오는 원령 (내 화면에서만 보임, 피해 없음). 언제 나올지는 서버의 LanternScare 가 정함.
-- 생김새는 서버가 ReplicatedStorage.DeadLake 에 만들어 둔 본보기(SpiritFlash)를 복제해 씀. 숫자는 Config.LanternScare
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Effects = require(script.Parent.Effects)

local C = Config.LanternScare
local SpiritFlash = {}
local busy = false

local function sound(id: string, volume: number, pitch: number)
	if volume <= 0 then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.Parent = SoundService
	s:Play()
	task.delay(8, function()
		s:Destroy()
	end)
end

-- test = 방향 확인용 (U 키): Yaw 만큼 더 돌리고, Hold 초 동안 떨림 없이 세워 둠
function SpiritFlash.play(test: { Yaw: number?, Hold: number? }?)
	local extraYaw = math.rad((test and test.Yaw) or 0)
	local hold = (test and test.Hold) or C.Hold
	local still = test ~= nil and test.Hold ~= nil
	local template = ReplicatedStorage.DeadLake:FindFirstChild("SpiritFlash")
	local char = Players.LocalPlayer.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local cam = workspace.CurrentCamera
	if busy or not template or not template:IsA("Model") or not hrp or not hrp:IsA("BasePart") or not cam then
		return
	end
	busy = true
	local model = template:Clone()
	local root = model.PrimaryPart
	if not root then
		model:Destroy()
		busy = false
		return
	end
	local base = (template:GetAttribute("Height") :: number?) or Config.Spirits.Height
	model:ScaleTo(model:GetScale() * C.Height / base)
	local shown: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			if d.Transparency < 1 then
				d.Color = C.Color
				d.Transparency = C.Transparency
				table.insert(shown, d)
			end
		end
	end
	-- 랜턴 불빛이 닿기 전에도 윤곽이 보이게 얼굴 앞에서 비추는 빛
	local light = Instance.new("PointLight")
	light.Color = C.LightColor
	light.Range = 14
	light.Brightness = C.Light
	light.Shadows = false
	-- 발밑이 아니라 가슴 앞(내 쪽)에서 비춤
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(0, C.Height * 0.75, -3)
	at.Parent = root
	light.Parent = at
	model.Parent = workspace

	sound(Config.Sounds.Grab, C.GrowlVolume, 1.2)
	sound(Config.Sounds.Stinger, C.CryVolume, 1.35)
	Effects.shake(C.Time + C.Hold, if still then 0 else C.Shake)
	Effects.flash(0.6, C.Time + C.Hold)

	local start = os.clock()
	local seed = math.random() * 10
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - start
		if t > C.Time + hold + C.Fade or not hrp.Parent then
			conn:Disconnect()
			model:Destroy()
			busy = false
			return
		end
		-- 바라보는 쪽의 조금 떨어진 데서 나타나 얼굴 앞까지 확 덮쳐 옴 (고개를 돌려도 눈앞에 있음)
		local a = math.min(1, t / C.Time)
		a = 1 - (1 - a) ^ 3
		local cf = cam.CFrame
		local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
		local dist = C.Distance + (C.Close - C.Distance) * a
		-- 머리가 내 눈높이쯤에 오게 (덮쳐 오며 조금 솟음)
		local y = cf.Position.Y + C.HeadAbove - C.Height * (1 - 0.04 * a)
		local pos = Vector3.new(cf.Position.X, y, cf.Position.Z) + look * dist
		-- 사라질 때: 좌우로 흔들리며 옅어짐
		local f = math.clamp((t - C.Time - hold) / C.Fade, 0, 1)
		local j = (if still then 0 else C.Jitter) + C.FadeShake * f
		if f > 0 then
			local alpha = C.Transparency + (1 - C.Transparency) * f
			for _, d in shown do
				d.Transparency = alpha
			end
			light.Brightness = C.Light * (1 - f)
			pos += cf.RightVector * math.sin(t * 38) * C.FadeSway * f
		end
		local jitter = CFrame.Angles(
			math.rad(math.noise(t * 14, seed) * j - C.Lean * a),
			math.rad(math.noise(t * 12, seed + 3) * j),
			math.rad(math.noise(t * 15, seed + 7) * j)
		)
		root.CFrame = CFrame.lookAt(pos, pos - look) * CFrame.Angles(0, extraYaw, 0) * jitter
	end)
end

return SpiritFlash
