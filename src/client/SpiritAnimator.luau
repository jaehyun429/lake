-- 원령(탈출 단계)의 팔 동작: 메시가 몸통과 두 팔로 나뉘어 있으면, 어깨를 축으로 두 팔을 번갈아 뻗었다 당겨 기어오는 것처럼 보이게 함.
-- 위치와 몸의 꿈틀거림은 서버(SpiritSystem)가 움직임. 여기서는 내 화면에서 팔만 돌림 (서버와 같은 박자를 씀)
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)

local S = Config.Spirits
local SpiritAnimator = {}
local motors: { [Model]: { L: Motor6D?, R: Motor6D? } } = setmetatable({}, { __mode = "k" }) :: any

local function find(model: Model)
	local entry = motors[model]
	if entry and (entry.L or entry.R) then
		return entry
	end
	entry = {
		L = model:FindFirstChild("ShoulderL", true) :: Motor6D?,
		R = model:FindFirstChild("ShoulderR", true) :: Motor6D?,
	}
	motors[model] = entry
	return entry
end

local function step()
	local folder = workspace:FindFirstChild("Spirits")
	if not folder then
		return
	end
	local now = workspace:GetServerTimeNow()
	for _, model in folder:GetChildren() do
		if not model:IsA("Model") then
			continue
		end
		local entry = find(model)
		if not entry.L and not entry.R then
			continue
		end
		local seed = (model:GetAttribute("Seed") :: number?) or 0
		local cling = model:GetAttribute("Cling") == true
		-- 두 박자에 한 번씩 번갈아: 한 팔이 앞으로 뻗어 올라가는 동안 다른 팔은 땅을 긁으며 당김
		local cyc = (now / S.CrawlBeat + seed) * (if cling then 1.7 else 1)
		local swing = math.cos(cyc * math.pi) * (if cling then S.ArmSwing * 0.6 else S.ArmSwing)
		local spread = math.sin(cyc * math.pi) * S.ArmSpread
		if entry.L then
			entry.L.Transform = CFrame.Angles(math.rad(swing), math.rad(spread), 0)
		end
		if entry.R then
			entry.R.Transform = CFrame.Angles(math.rad(-swing), math.rad(spread), 0)
		end
	end
end

function SpiritAnimator.init()
	RunService.Stepped:Connect(step)
end

return SpiritAnimator
