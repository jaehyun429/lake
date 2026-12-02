-- 숲 나무 (파트로 만든 것): 소나무·참나무·고사목 세 종류를 크기·굽음·가지 모양을 매번 다르게 세움.
-- Assets/Trees 에 나무 모델이 없을 때 숲을 채우는 기본 나무. 호수 가운데의 삐죽한 고목(DeadTree 메시)과는 별개.
-- 파트로만 만들어 Studio 없이도 미리보기 가능 (tools/preview)
local Util = require(script.Parent.Util)

local TreeBuilder = {}

local BARK = { Color3.fromRGB(44, 34, 27), Color3.fromRGB(36, 30, 26), Color3.fromRGB(52, 38, 28) }
local PINE_BARK = { Color3.fromRGB(66, 40, 30), Color3.fromRGB(58, 38, 30) }
local DEAD_BARK = { Color3.fromRGB(58, 54, 50), Color3.fromRGB(46, 44, 42) }
local PINE_LEAF = { Color3.fromRGB(18, 32, 26), Color3.fromRGB(22, 38, 28), Color3.fromRGB(16, 28, 24) }
local OAK_LEAF = { Color3.fromRGB(24, 36, 22), Color3.fromRGB(30, 42, 24), Color3.fromRGB(20, 30, 20), Color3.fromRGB(34, 40, 22) }

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- a 에서 b 까지 이어지는 둥근 가지 (원통)
local function limb(parent: Instance, a: Vector3, b: Vector3, diameter: number, color: Color3, collide: boolean): Part
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local up = if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	-- 원통의 긴 축은 X 이므로, 가지 방향을 X 축에 맞춤
	local cf = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	return Util.part({
		Name = "Limb",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(len + diameter * 0.3, diameter, diameter),
		CFrame = cf,
		Color = color,
		Material = Enum.Material.Wood,
		CanCollide = collide,
		CanQuery = collide,
		Parent = parent,
	})
end

-- 잎 뭉치: 눌린 공
local function clump(parent: Instance, at: Vector3, size: Vector3, color: Color3, rng: Random)
	Util.part({
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = size,
		CFrame = CFrame.new(at) * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), rng:NextNumber(0, math.pi), math.rad(rng:NextNumber(-12, 12))),
		Color = color,
		Material = Enum.Material.Grass,
		CanCollide = false,
		CanQuery = false,
		Parent = parent,
	})
end

-- 굽은 줄기: 몇 마디로 나눠 조금씩 휘며 가늘어짐. 마디 끝점들을 돌려줌
local function trunk(parent: Instance, base: Vector3, height: number, thick: number, taper: number, bend: number, color: Color3, rng: Random): { Vector3 }
	local joints = { base - Vector3.new(0, 1, 0) }
	local segs = 4
	local lean = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * bend
	local p = joints[1]
	for i = 1, segs do
		local t = i / segs
		-- 위로 갈수록 한쪽으로 휘었다가 살짝 되돌아옴
		local sway = lean * math.sin(t * math.pi * 0.9) + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * bend * 0.25
		local nextP = Vector3.new(base.X, base.Y + height * t, base.Z) + sway
		local d = thick * (1 - (1 - taper) * (t - 0.5 / segs))
		limb(parent, p, nextP, d, color, i <= 2)
		p = nextP
		table.insert(joints, p)
	end
	return joints
end

-- 소나무: 붉은 기 도는 굽은 줄기, 위쪽에만 가지, 납작하게 층진 잎
local function pine(parent: Instance, base: Vector3, h: number, rng: Random)
	local bark = pick(rng, PINE_BARK)
	local joints = trunk(parent, base, h, h * 0.075, 0.45, h * 0.11, bark, rng)
	local top = joints[#joints]
	local layers = rng:NextInteger(3, 4)
	for i = 1, layers do
		local t = 0.58 + (i - 1) / layers * 0.42
		local idx = math.clamp(math.floor(t * (#joints - 1)) + 1, 1, #joints - 1)
		local from = joints[idx]:Lerp(joints[idx + 1], t * (#joints - 1) - (idx - 1))
		local a = rng:NextNumber(0, math.pi * 2)
		local reach = h * rng:NextNumber(0.16, 0.26) * (1.15 - (i - 1) / layers * 0.5)
		local tip = from + Vector3.new(math.cos(a) * reach, h * 0.03, math.sin(a) * reach)
		limb(parent, from, tip, h * 0.024, bark, false)
		local w = h * rng:NextNumber(0.3, 0.42) * (1.1 - (i - 1) / layers * 0.45)
		clump(parent, tip + Vector3.new(0, h * 0.03, 0), Vector3.new(w, w * 0.38, w * 0.85), pick(rng, PINE_LEAF), rng)
	end
	local w = h * 0.3
	clump(parent, top + Vector3.new(0, h * 0.02, 0), Vector3.new(w, w * 0.5, w), pick(rng, PINE_LEAF), rng)
end

-- 참나무: 굵은 줄기가 두세 갈래로 갈라지고, 크고 작은 잎 뭉치가 겹쳐 둥근 수관을 이룸
local function oak(parent: Instance, base: Vector3, h: number, rng: Random)
	local bark = pick(rng, BARK)
	local forkH = h * rng:NextNumber(0.34, 0.46)
	local joints = trunk(parent, base, forkH, h * 0.1, 0.7, h * 0.04, bark, rng)
	local fork = joints[#joints]
	local limbs = rng:NextInteger(2, 3)
	local start = rng:NextNumber(0, math.pi * 2)
	local crown = {}
	for i = 1, limbs do
		local a = start + (i - 1) / limbs * math.pi * 2 + rng:NextNumber(-0.4, 0.4)
		local reach = h * rng:NextNumber(0.16, 0.26)
		local mid = fork + Vector3.new(math.cos(a) * reach * 0.6, h * 0.16, math.sin(a) * reach * 0.6)
		local tip = fork + Vector3.new(math.cos(a) * reach, h * rng:NextNumber(0.32, 0.42), math.sin(a) * reach)
		limb(parent, fork, mid, h * 0.055, bark, false)
		limb(parent, mid, tip, h * 0.036, bark, false)
		table.insert(crown, tip)
	end
	-- 수관: 가지 끝마다 큰 뭉치, 가운데 위에 하나 더, 사이사이 작은 뭉치
	local leafA = pick(rng, OAK_LEAF)
	for _, tip in crown do
		local s = h * rng:NextNumber(0.3, 0.4)
		clump(parent, tip, Vector3.new(s, s * 0.8, s), leafA, rng)
		local s2 = s * rng:NextNumber(0.5, 0.7)
		clump(
			parent,
			tip + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.3, 0.5), rng:NextNumber(-1, 1)) * s * 0.45,
			Vector3.new(s2, s2 * 0.85, s2),
			pick(rng, OAK_LEAF),
			rng
		)
	end
	local s = h * rng:NextNumber(0.34, 0.44)
	clump(parent, fork + Vector3.new(0, h * 0.46, 0), Vector3.new(s, s * 0.8, s), pick(rng, OAK_LEAF), rng)
end

-- 고사목: 잎 없이 가지만 남은 회색 나무. 가지가 한두 번 더 갈라짐
local function dead(parent: Instance, base: Vector3, h: number, rng: Random)
	local bark = pick(rng, DEAD_BARK)
	local joints = trunk(parent, base, h * 0.8, h * 0.07, 0.35, h * 0.08, bark, rng)
	local branches = rng:NextInteger(4, 6)
	for i = 1, branches do
		local t = rng:NextNumber(0.4, 0.98)
		local idx = math.clamp(math.floor(t * (#joints - 1)) + 1, 1, #joints - 1)
		local from = joints[idx]:Lerp(joints[idx + 1], t * (#joints - 1) - (idx - 1))
		local a = rng:NextNumber(0, math.pi * 2)
		local reach = h * rng:NextNumber(0.14, 0.28) * (1.2 - t * 0.6)
		local tip = from + Vector3.new(math.cos(a) * reach, h * rng:NextNumber(0.05, 0.2), math.sin(a) * reach)
		limb(parent, from, tip, h * 0.026, bark, false)
		-- 잔가지
		for _ = 1, rng:NextInteger(1, 2) do
			local a2 = a + rng:NextNumber(-1.1, 1.1)
			local twig = tip + Vector3.new(math.cos(a2) * reach * 0.5, h * rng:NextNumber(0.02, 0.14), math.sin(a2) * reach * 0.5)
			limb(parent, from:Lerp(tip, rng:NextNumber(0.5, 0.95)), twig, h * 0.014, bark, false)
		end
	end
end

-- 나무 한 그루. base = 밑동이 닿는 땅, height = 키. 종류는 무작위 (소나무 45% · 참나무 37% · 고사목 18%)
function TreeBuilder.build(parent: Instance, base: Vector3, height: number, rng: Random): Model
	local model = Instance.new("Model")
	model.Name = "Tree"
	model.Parent = parent
	local roll = rng:NextNumber()
	if roll < 0.45 then
		pine(model, base, height * 1.1, rng)
	elseif roll < 0.82 then
		oak(model, base, height, rng)
	else
		dead(model, base, height * 0.9, rng)
	end
	return model
end

return TreeBuilder
