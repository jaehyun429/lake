-- 숲 나무 (파트로 만든 것): 소나무·느티나무·버드나무·고사목 네 종류를 크기·굽음·가지 모양을 매번 다르게 세움.
-- Assets/Trees 에 나무 모델이 없을 때 숲을 채우는 기본 나무. 호수 가운데의 삐죽한 고목(DeadTree 메시)과는 별개.
-- 파트로만 만들어 Studio 없이도 미리보기 가능 (tools/preview)
local Util = require(script.Parent.Util)

local TreeBuilder = {}

local BARK = { Color3.fromRGB(44, 34, 27), Color3.fromRGB(36, 30, 26), Color3.fromRGB(52, 38, 28) }
local PINE_BARK = { Color3.fromRGB(70, 42, 31), Color3.fromRGB(60, 39, 30) }
local DEAD_BARK = { Color3.fromRGB(58, 54, 50), Color3.fromRGB(46, 44, 42) }
local PINE_LEAF = { Color3.fromRGB(18, 34, 27), Color3.fromRGB(23, 40, 30), Color3.fromRGB(15, 28, 24), Color3.fromRGB(27, 44, 31) }
local OAK_LEAF = { Color3.fromRGB(24, 38, 22), Color3.fromRGB(31, 44, 25), Color3.fromRGB(19, 30, 20), Color3.fromRGB(36, 43, 23), Color3.fromRGB(27, 35, 19) }
local WILLOW_LEAF = { Color3.fromRGB(34, 46, 30), Color3.fromRGB(28, 40, 28), Color3.fromRGB(40, 50, 31) }

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- 가로 방향 단위 벡터
local function around(angle: number): Vector3
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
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
		CFrame = CFrame.new(at) * CFrame.Angles(math.rad(rng:NextNumber(-14, 14)), rng:NextNumber(0, math.pi), math.rad(rng:NextNumber(-14, 14))),
		Color = color,
		Material = Enum.Material.Grass,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false, -- 잎 뭉치가 많아서 그림자는 줄기와 가지만 드리움 (성능)
		Parent = parent,
	})
end

-- 한 지점을 중심으로 크고 작은 잎 뭉치 여러 개를 겹쳐 덩어리 하나를 만듦 (공 하나짜리보다 훨씬 자연스러움)
local function foliage(parent: Instance, center: Vector3, radius: number, flat: number, count: number, colors: { Color3 }, rng: Random)
	local s = radius * 1.15
	clump(parent, center, Vector3.new(s, s * flat, s), pick(rng, colors), rng)
	for _ = 1, count do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = radius * rng:NextNumber(0.35, 0.8)
		local sz = radius * rng:NextNumber(0.55, 0.95)
		local at = center + around(a) * r + Vector3.new(0, radius * flat * rng:NextNumber(-0.25, 0.35), 0)
		clump(parent, at, Vector3.new(sz, sz * flat * rng:NextNumber(0.85, 1.15), sz * rng:NextNumber(0.8, 1.1)), pick(rng, colors), rng)
	end
end

-- 굽은 줄기: 몇 마디로 나눠 조금씩 휘며 가늘어짐. 마디 끝점들을 돌려줌
local function trunk(
	parent: Instance,
	base: Vector3,
	height: number,
	thick: number,
	taper: number,
	bend: number,
	color: Color3,
	rng: Random,
	segs: number?
): { Vector3 }
	local joints = { base - Vector3.new(0, 1, 0) }
	local n = segs or 5
	local lean = around(rng:NextNumber(0, math.pi * 2)) * bend
	local p = joints[1]
	for i = 1, n do
		local t = i / n
		-- 위로 갈수록 한쪽으로 휘었다가 살짝 되돌아옴
		local sway = lean * math.sin(t * math.pi * 0.9) + around(rng:NextNumber(0, math.pi * 2)) * bend * 0.22
		local nextP = Vector3.new(base.X, base.Y + height * t, base.Z) + sway
		local d = thick * (1 - (1 - taper) * (t - 0.5 / n))
		limb(parent, p, nextP, d, color, i <= 2)
		p = nextP
		table.insert(joints, p)
	end
	-- 밑동이 땅으로 퍼지는 뿌리 몇 가닥
	for _ = 1, rng:NextInteger(3, 4) do
		local a = rng:NextNumber(0, math.pi * 2)
		limb(parent, base + Vector3.new(0, thick * 0.9, 0), base + around(a) * thick * 1.5 - Vector3.new(0, 0.5, 0), thick * 0.5, color, false)
	end
	return joints
end

-- 줄기의 t (0 = 밑동, 1 = 꼭대기) 지점
local function along(joints: { Vector3 }, t: number): Vector3
	local f = math.clamp(t, 0, 1) * (#joints - 1)
	local idx = math.clamp(math.floor(f) + 1, 1, #joints - 1)
	return joints[idx]:Lerp(joints[idx + 1], f - (idx - 1))
end

-- 소나무: 붉은 기 도는 굽은 줄기. 가지는 위쪽에만 층층이 나고, 가지 끝마다 납작한 잎 덩어리가 구름처럼 얹힘
local function pine(parent: Instance, base: Vector3, h: number, rng: Random)
	local bark = pick(rng, PINE_BARK)
	local joints = trunk(parent, base, h, h * 0.072, 0.42, h * 0.12, bark, rng)
	local tiers = rng:NextInteger(4, 6)
	local a = rng:NextNumber(0, math.pi * 2)
	for i = 1, tiers do
		local t = 0.5 + (i - 1) / tiers * 0.46
		local from = along(joints, t)
		a += rng:NextNumber(1.7, 2.9)
		local shrink = 1.15 - (i - 1) / tiers * 0.55
		local reach = h * rng:NextNumber(0.17, 0.27) * shrink
		local tip = from + around(a) * reach + Vector3.new(0, h * rng:NextNumber(0.01, 0.06), 0)
		limb(parent, from, tip, h * 0.026, bark, false)
		foliage(parent, tip + Vector3.new(0, h * 0.025, 0), h * rng:NextNumber(0.17, 0.23) * shrink, 0.36, rng:NextInteger(2, 4), PINE_LEAF, rng)
		-- 가지 중간에서 갈라진 작은 가지 하나
		if rng:NextNumber() < 0.6 then
			local mid = from:Lerp(tip, 0.55)
			local tip2 = mid + around(a + rng:NextNumber(-1.2, 1.2)) * reach * 0.55 + Vector3.new(0, h * 0.03, 0)
			limb(parent, mid, tip2, h * 0.016, bark, false)
			foliage(parent, tip2 + Vector3.new(0, h * 0.02, 0), h * 0.1 * shrink, 0.38, 2, PINE_LEAF, rng)
		end
	end
	foliage(parent, joints[#joints] + Vector3.new(0, h * 0.02, 0), h * 0.15, 0.42, 3, PINE_LEAF, rng)
end

-- 느티나무: 굵은 줄기가 서너 갈래로 갈라지고, 가지마다 잎 덩어리가 겹쳐 크고 둥근 수관을 이룸
local function oak(parent: Instance, base: Vector3, h: number, rng: Random)
	local bark = pick(rng, BARK)
	local forkH = h * rng:NextNumber(0.3, 0.42)
	local joints = trunk(parent, base, forkH, h * 0.105, 0.7, h * 0.035, bark, rng, 3)
	local fork = joints[#joints]
	local limbs = rng:NextInteger(3, 4)
	local start = rng:NextNumber(0, math.pi * 2)
	for i = 1, limbs do
		local a = start + (i - 1) / limbs * math.pi * 2 + rng:NextNumber(-0.35, 0.35)
		local reach = h * rng:NextNumber(0.17, 0.27)
		local mid = fork + around(a) * reach * 0.55 + Vector3.new(0, h * 0.15, 0)
		local tip = fork + around(a) * reach + Vector3.new(0, h * rng:NextNumber(0.3, 0.42), 0)
		limb(parent, fork, mid, h * 0.058, bark, false)
		limb(parent, mid, tip, h * 0.036, bark, false)
		foliage(parent, tip, h * rng:NextNumber(0.17, 0.22), 0.78, rng:NextInteger(3, 5), OAK_LEAF, rng)
		-- 옆으로 뻗은 곁가지와 낮게 드리운 잎
		local a2 = a + rng:NextNumber(-0.9, 0.9)
		local side = mid + around(a2) * reach * 0.7 + Vector3.new(0, h * rng:NextNumber(0.04, 0.12), 0)
		limb(parent, mid, side, h * 0.024, bark, false)
		foliage(parent, side, h * rng:NextNumber(0.11, 0.15), 0.72, 2, OAK_LEAF, rng)
	end
	-- 수관 가운데를 메우는 큰 덩어리
	foliage(parent, fork + Vector3.new(0, h * 0.44, 0), h * rng:NextNumber(0.2, 0.25), 0.8, 5, OAK_LEAF, rng)
end

-- 버드나무: 굵고 낮은 줄기에서 가지가 사방으로 벌어지고, 가지 끝에서 긴 잎줄기가 아래로 축축 늘어짐
local function willow(parent: Instance, base: Vector3, h: number, rng: Random)
	local bark = pick(rng, BARK)
	local forkH = h * rng:NextNumber(0.34, 0.44)
	local joints = trunk(parent, base, forkH, h * 0.11, 0.72, h * 0.05, bark, rng, 3)
	local fork = joints[#joints]
	local limbs = rng:NextInteger(5, 7)
	local start = rng:NextNumber(0, math.pi * 2)
	for i = 1, limbs do
		local a = start + (i - 1) / limbs * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local reach = h * rng:NextNumber(0.22, 0.34)
		local rise = h * rng:NextNumber(0.2, 0.34)
		local mid = fork + around(a) * reach * 0.5 + Vector3.new(0, rise, 0)
		local tip = fork + around(a) * reach + Vector3.new(0, rise * 0.82, 0)
		limb(parent, fork, mid, h * 0.045, bark, false)
		limb(parent, mid, tip, h * 0.026, bark, false)
		clump(parent, mid:Lerp(tip, 0.5) + Vector3.new(0, h * 0.02, 0), Vector3.new(h * 0.2, h * 0.09, h * 0.2), pick(rng, WILLOW_LEAF), rng)
		-- 늘어진 잎줄기: 가지를 따라 여러 가닥, 길이는 제각각
		for _ = 1, rng:NextInteger(4, 6) do
			local at = mid:Lerp(tip, rng:NextNumber(0.1, 1.05)) + around(rng:NextNumber(0, math.pi * 2)) * h * rng:NextNumber(0, 0.05)
			local len = math.min(h * rng:NextNumber(0.22, 0.5), at.Y - base.Y - 1.5)
			if len > 2 then
				local w = h * rng:NextNumber(0.018, 0.03)
				Util.part({
					Name = "Strand",
					Size = Vector3.new(w, len, w * 1.6),
					CFrame = CFrame.new(at - Vector3.new(0, len / 2, 0))
						* CFrame.Angles(math.rad(rng:NextNumber(-5, 5)), rng:NextNumber(0, math.pi), math.rad(rng:NextNumber(-5, 5))),
					Color = pick(rng, WILLOW_LEAF),
					Material = Enum.Material.Grass,
					CanCollide = false,
					CanQuery = false,
					CastShadow = false,
					Parent = parent,
				})
			end
		end
	end
	foliage(parent, fork + Vector3.new(0, h * 0.34, 0), h * 0.17, 0.6, 3, WILLOW_LEAF, rng)
end

-- 고사목의 가지: 뻗어 나가다 두세 번 더 갈라지며 가늘어짐
local function bareBranch(parent: Instance, from: Vector3, dir: Vector3, len: number, thick: number, depth: number, bark: Color3, rng: Random)
	local tip = from + dir * len
	limb(parent, from, tip, thick, bark, false)
	if depth <= 0 or len < 1.2 then
		return
	end
	for _ = 1, rng:NextInteger(2, 3) do
		local turn = CFrame.Angles(rng:NextNumber(-0.7, 0.7), rng:NextNumber(-0.9, 0.9), rng:NextNumber(-0.7, 0.7))
		local d = (turn * dir + Vector3.new(0, 0.25, 0)).Unit
		bareBranch(parent, from:Lerp(tip, rng:NextNumber(0.55, 1)), d, len * rng:NextNumber(0.5, 0.7), thick * 0.6, depth - 1, bark, rng)
	end
end

-- 고사목: 잎 없이 가지만 남은 회색 나무
local function dead(parent: Instance, base: Vector3, h: number, rng: Random)
	local bark = pick(rng, DEAD_BARK)
	local joints = trunk(parent, base, h * 0.78, h * 0.07, 0.35, h * 0.09, bark, rng)
	local a = rng:NextNumber(0, math.pi * 2)
	for _ = 1, rng:NextInteger(4, 6) do
		local t = rng:NextNumber(0.42, 0.97)
		a += rng:NextNumber(1.5, 2.8)
		local dir = (around(a) + Vector3.new(0, rng:NextNumber(0.25, 0.8), 0)).Unit
		bareBranch(parent, along(joints, t), dir, h * rng:NextNumber(0.16, 0.26) * (1.2 - t * 0.55), h * 0.028, 2, bark, rng)
	end
	bareBranch(parent, joints[#joints], Vector3.new(rng:NextNumber(-0.3, 0.3), 1, rng:NextNumber(-0.3, 0.3)).Unit, h * 0.16, h * 0.024, 2, bark, rng)
end

-- 나무 한 그루. base = 밑동이 닿는 땅, height = 키. 종류는 무작위 (소나무 38% · 느티나무 30% · 버드나무 14% · 고사목 18%)
function TreeBuilder.build(parent: Instance, base: Vector3, height: number, rng: Random): Model
	local model = Instance.new("Model")
	model.Name = "Tree"
	model.Parent = parent
	local roll = rng:NextNumber()
	if roll < 0.38 then
		pine(model, base, height * 1.1, rng)
	elseif roll < 0.68 then
		oak(model, base, height, rng)
	elseif roll < 0.82 then
		willow(model, base, height * 0.95, rng)
	else
		dead(model, base, height * 0.9, rng)
	end
	return model
end

return TreeBuilder
