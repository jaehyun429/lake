-- 살목지 맵 생성기. 서버 시작 시 지형·호수·검은 버드나무·캠프·물가 3곳·항아리 사당 3곳·출구를 코드로 만듭니다.
-- Studio 편집 모드에서 미리 보고 싶으면 명령줄에서:
--   require(game.ServerScriptService.DeadLake.MapBuilder).build()
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local CampBuilder = require(script.Parent.CampBuilder)
local TreeBuilder = require(script.Parent.TreeBuilder)
local Assets = require(script.Parent.Assets)
local Foliage = require(script.Parent.Foliage)
local ShrineBuilder = require(script.Parent.ShrineBuilder)
local HutBuilder = require(script.Parent.HutBuilder)

local M = Config.Map
local MapBuilder = {}

local COL = {
	Bark = Color3.fromRGB(26, 24, 22),
	Leaf = Color3.fromRGB(18, 24, 18),
	Wood = Color3.fromRGB(72, 54, 38),
	OldWood = Color3.fromRGB(56, 48, 40),
	Dirt = Color3.fromRGB(44, 37, 30),
	Rock = Color3.fromRGB(20, 20, 24),
	Canvas = Color3.fromRGB(58, 60, 54),
	Metal = Color3.fromRGB(50, 53, 58),
	Lantern = Color3.fromRGB(255, 170, 95),
	Reed = Color3.fromRGB(74, 78, 46),
	Vine = Color3.fromRGB(14, 14, 16),
}

export type Station = {
	Index: number,
	Name: string,
	Def: any,
	Point: Vector3,
	Prompt: ProximityPrompt,
	Marker: BasePart,
}

export type Shrine = {
	Index: number,
	Name: string,
	Center: Vector3,
	Vessel: BasePart,
	Prompt: ProximityPrompt,
	Label: TextLabel,
	Water: BasePart,
	WaterMinY: number,
	WaterMaxY: number,
	Candles: { PointLight },
}

export type MapInfo = {
	Folder: Folder,
	Stations: { Station },
	Shrines: { Shrine },
	Huts: { HutBuilder.Hut }, -- 숨는 나무 상자
	PathSegments: { { Vector3 } }, -- {a, b} 덫 배치용 길 중심선
	GatePanel: BasePart,
	Gate: any,
	ExitZone: BasePart,
	Spawns: { Vector3 },
	GhostIdleCFrame: CFrame,
}

local rng = Random.new(20251104)

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- 호수 중심에서 r 만큼 떨어진 곳의 지면 높이. 땅은 전부 0 으로 평평하고,
-- 물가만 BeachWidth 폭으로 완만하게 내려가 수면(-2) 아래로 이어짐 (단차 없음).
local function groundAt(r: number): number
	local R = M.LakeRadius
	local W = M.BeachWidth
	if r >= R + W then
		return 0
	elseif r >= R then
		return (M.WaterLevel - 0) * (R + W - r) / W
	elseif r >= R - 16 then
		return M.WaterLevel - (R - r) * 0.2
	else
		return math.max(-13, M.WaterLevel - 3.2 - (R - 16 - r) * 0.35)
	end
end
MapBuilder.groundAt = groundAt

---------------------------------------------------------------- 지형
local function buildTerrain()
	local terrain = Workspace.Terrain
	local c = M.LakeCenter
	local region = Vector3.new(760, 90, 760)
	-- 작업 영역만 비우고 다시 채움 (다른 지형은 건드리지 않음)
	terrain:FillBlock(CFrame.new(c + Vector3.new(0, 0, 60)), region, Enum.Material.Air)
	-- 땅: 복셀 격자(4)에 맞춘 평평한 블록 (-16 ~ 0). 격자에 맞아야 울퉁불퉁한 단차가 안 생김
	terrain:FillBlock(CFrame.new(c + Vector3.new(0, -8, 60)), Vector3.new(760, 16, 760), Enum.Material.Grass)
	terrain:FillCylinder(CFrame.new(c + Vector3.new(0, -2, 0)), 4, M.LakeRadius + M.BeachWidth + 4, Enum.Material.Sand)
	terrain:FillCylinder(CFrame.new(c + Vector3.new(0, -10, 0)), 12, M.LakeRadius + 4, Enum.Material.Mud)
	-- 물가 경사 + 호수 바닥: 바깥에서 안쪽으로 조금씩 더 깊게 깎아 완만한 그릇 모양을 만듦
	local R = M.LakeRadius
	local r = R + M.BeachWidth
	while r > 2 do
		local h = groundAt(r)
		if h >= M.WaterLevel - 0.01 then
			-- 수면 위 모래 경사: 공기로 깎음
			terrain:FillCylinder(CFrame.new(c + Vector3.new(0, (h + 8) / 2, 0)), 8 - h, r, Enum.Material.Air)
		else
			-- 수면 아래: 물로 깎음 (수면 높이는 그대로)
			terrain:FillCylinder(CFrame.new(c + Vector3.new(0, (h + M.WaterLevel) / 2, 0)), M.WaterLevel - h, r, Enum.Material.Water)
		end
		r -= if r > R then 1 else 2
	end
	-- 가운데 작은 섬 (고목 자리): 안쪽으로 갈수록 높아지는 진흙 더미
	for ir = 10, 2, -2 do
		local h = -6 + (10 - ir) / 8 * 6.8
		terrain:FillCylinder(CFrame.new(c + Vector3.new(0, (h - 16) / 2, 0)), h + 16, ir, Enum.Material.Mud)
	end
	-- 땅 질감: 한 가지 풀밭이면 밋밋하므로 낙엽 풀·진흙·맨땅 얼룩을 섞음 (높이는 그대로, 재질만 바꿈)
	local trng = Random.new(Config.Foliage.Seed + 1)
	for _ = 1, Config.Foliage.GroundPatches do
		local a = trng:NextNumber(0, math.pi * 2)
		local pr = trng:NextNumber(M.LakeRadius + M.BeachWidth + 10, 340)
		local pc = c + Vector3.new(math.cos(a) * pr, -2, math.sin(a) * pr)
		local mat = ({ Enum.Material.LeafyGrass, Enum.Material.LeafyGrass, Enum.Material.Mud, Enum.Material.Ground })[trng:NextInteger(1, 4)]
		-- 작은 상자 여러 개를 겹쳐 얼룩 모양이 네모나지 않게
		for _ = 1, trng:NextInteger(2, 5) do
			local size = Vector3.new(trng:NextNumber(8, 26), 8, trng:NextNumber(8, 26))
			local off = Vector3.new(trng:NextNumber(-12, 12), 0, trng:NextNumber(-12, 12))
			local patch = Region3.new(pc + off - size / 2, pc + off + size / 2):ExpandToGrid(4)
			terrain:ReplaceMaterial(patch, 4, Enum.Material.Grass, mat)
		end
	end
	-- 물가 둘레는 젖은 진흙 띠
	for i = 1, 40 do
		local a = i / 40 * math.pi * 2
		local pr = M.LakeRadius + M.BeachWidth + trng:NextNumber(4, 14)
		local pc = c + Vector3.new(math.cos(a) * pr, -2, math.sin(a) * pr)
		local size = Vector3.new(trng:NextNumber(10, 20), 8, trng:NextNumber(10, 20))
		terrain:ReplaceMaterial(Region3.new(pc - size / 2, pc + size / 2):ExpandToGrid(4), 4, Enum.Material.Grass, Enum.Material.Mud)
	end
	-- 맵 바깥을 두르는 어두운 언덕: 멀리 지평선이 허공으로 끊기지 않게 (걸어갈 수 없는 경계 밖)
	for i = 1, 26 do
		local a = i / 26 * math.pi * 2 + trng:NextNumber(-0.08, 0.08)
		local hr = trng:NextNumber(55, 95)
		local dist = trng:NextNumber(430, 470)
		terrain:FillBall(c + Vector3.new(math.cos(a) * dist, hr * trng:NextNumber(-0.55, -0.25), math.sin(a) * dist + 60), hr, Enum.Material.LeafyGrass)
	end
	-- 바위 절벽: 호수 분지를 빙 둘러쌈. 출구 문 뒤쪽만 트여 있어서 나가는 길은 문 하나뿐 (보이지 않는 벽은 buildForest 에서 같은 반지름으로 세움)
	local ridgeR = M.RidgeRadius
	local steps = math.floor(ridgeR * 2 * math.pi / 13)
	for i = 1, steps do
		local a = i / steps * math.pi * 2
		local br = trng:NextNumber(24, 32)
		local dist = ridgeR + 29 + trng:NextNumber(-3, 5)
		local x, z = math.cos(a) * dist, math.sin(a) * dist
		-- 문 바로 뒤(나가는 길)는 비워 둠
		if not (c.Z + z > M.GatePosition.Z and math.abs(x) < 85) then
			terrain:FillBall(c + Vector3.new(x, trng:NextNumber(0, 12), z), br, Enum.Material.Rock)
			-- 뒤쪽에 한 겹 더: 꼭대기 너머가 비어 보이지 않게
			if i % 2 == 0 then
				local d2 = dist + trng:NextNumber(20, 34)
				terrain:FillBall(c + Vector3.new(math.cos(a) * d2, trng:NextNumber(6, 20), math.sin(a) * d2), br + trng:NextNumber(0, 8), Enum.Material.Rock)
			end
		end
	end
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(44, 45, 49))
	-- 풀·흙 색을 밤 분위기에 맞게 어둡고 차갑게
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(46, 62, 44))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(52, 58, 36))
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(38, 32, 27))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(52, 44, 35))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(96, 90, 76))

	-- 물 외형: 어두운 밤에도 수면이 보이게 밝은 회청색 + 반사
	terrain.WaterColor = Color3.fromRGB(62, 92, 108)
	terrain.WaterReflectance = 1
	terrain.WaterTransparency = 0.7
	terrain.WaterWaveSize = 0.18
	terrain.WaterWaveSpeed = 12
end

-- 물가 경계선: 수면 가장자리를 따라 희미한 물거품 띠 (어디까지가 물인지 보이게)
local function buildShoreline(folder: Folder)
	local m = Instance.new("Model")
	m.Name = "Shoreline"
	m.Parent = folder
	local c = M.LakeCenter
	local n = 64
	local segLen = 2 * math.pi * M.LakeRadius / n + 0.6
	for i = 1, n do
		local a = i / n * math.pi * 2
		local pos = c + Vector3.new(math.cos(a) * M.LakeRadius, M.WaterLevel + 0.08, math.sin(a) * M.LakeRadius)
		local foam = Util.part({
			Name = "Foam",
			Size = Vector3.new(segLen, 0.08, 0.7),
			CFrame = CFrame.new(pos) * CFrame.Angles(0, -a + math.pi / 2, 0),
			Color = Color3.fromRGB(150, 172, 190),
			Material = Enum.Material.Neon,
			Transparency = 0.6,
			CanCollide = false,
			CanQuery = false,
			Parent = m,
		})
		foam.CastShadow = false
	end
end

---------------------------------------------------------------- 검은 버드나무
local function buildWillow(folder: Folder)
	local c = M.LakeCenter
	local g = Instance.new("Model")
	g.Name = "BlackWillow"
	g.Parent = folder

	-- 희미한 달빛 반사 (나무 아래가 완전히 안 보이지 않게)
	local glow = Util.part({
		Name = "WillowGlow",
		Size = Vector3.one,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Position = c + Vector3.new(0, 6, 0),
		Parent = g,
	})
	Util.pointLight(glow, Color3.fromRGB(120, 150, 200), 40, 0.35)

	-- 메시 고목이 있으면 그것으로 대체
	-- 이 메시는 앞에서 본 모양만 풍성하고 옆에서는 납작하므로, 같은 나무를 돌려 가며 겹쳐 세워 어느 쪽에서 봐도 가지가 뻗어 보이게 함
	local A = Config.Assets
	local copies = math.max(1, A.TreeCopies)
	local first: Model? = nil
	for i = 1, copies do
		local scale = 1 - (i - 1) * A.TreeCopyShrink
		local mesh = Assets.spawn("DeadTree", g, { Height = A.TreeHeight * scale, CanCollide = false, CanQuery = false })
		if not mesh then
			break
		end
		first = first or mesh
		Assets.placeOnGround(mesh, c + Vector3.new(0, -0.6, 0), math.rad(A.TreeYaw) + (i - 1) * math.pi / copies)
	end
	if first then
		return
	end

	local top = c + Vector3.new(0, 24, 0)
	Util.part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(26, 5.5, 5.5),
		CFrame = CFrame.new(c + Vector3.new(0, 12, 0)) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(0, 0, math.rad(3)),
		Color = COL.Bark,
		Material = Enum.Material.Wood,
		Parent = g,
	})
	-- 뿌리
	for i = 1, 7 do
		local a = i / 7 * math.pi * 2
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		Util.segment(c + Vector3.new(0, 2.5, 0), c + d * 6 + Vector3.new(0, 0.3, 0), 1.4, { Color = COL.Bark, Material = Enum.Material.Wood, Parent = g })
	end
	-- 가지 + 늘어진 덩굴
	local branchCount = 14
	for i = 1, branchCount do
		local a = i / branchCount * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local d = Vector3.new(math.cos(a), 0, math.sin(a))
		local p1 = top + d * rng:NextNumber(7, 10) + Vector3.new(0, rng:NextNumber(2, 4), 0)
		local p2 = p1 + d * rng:NextNumber(6, 9) - Vector3.new(0, rng:NextNumber(5, 8), 0)
		Util.segment(top - Vector3.new(0, 1, 0), p1, 1.3, { Color = COL.Bark, Material = Enum.Material.Wood, Parent = g })
		Util.segment(p1, p2, 0.8, { Color = COL.Bark, Material = Enum.Material.Wood, Parent = g })
		for v = 1, 4 do
			local t = rng:NextNumber(0.15, 1)
			local start = p1:Lerp(p2, t) + Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
			local len = rng:NextNumber(9, 19)
			local sway = Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
			local finish = start - Vector3.new(0, len, 0) + sway
			if finish.Y < M.WaterLevel - 0.5 then
				finish = Vector3.new(finish.X, M.WaterLevel - 0.5, finish.Z)
			end
			Util.segment(start, finish, 0.25, { Color = COL.Vine, Material = Enum.Material.Fabric, CanCollide = false, Parent = g })
		end
	end
end

---------------------------------------------------------------- 등불 기둥
local function lanternPost(folder: Instance, pos: Vector3, bright: number?)
	local post = Util.part({
		Name = "LanternPost",
		Size = Vector3.new(0.5, 7, 0.5),
		Position = pos + Vector3.new(0, 3.5, 0),
		Color = COL.Bark,
		Material = Enum.Material.Wood,
		Parent = folder,
	})
	Util.part({
		Name = "Arm",
		Size = Vector3.new(0.3, 0.3, 1.6),
		CFrame = CFrame.new(pos + Vector3.new(0, 6.7, 0.7)),
		Color = COL.Bark,
		Material = Enum.Material.Wood,
		Parent = folder,
	})
	local lamp = Util.part({
		Name = "Lamp",
		Size = Vector3.new(0.8, 1.1, 0.8),
		Position = pos + Vector3.new(0, 5.9, 1.4),
		Color = COL.Lantern,
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = folder,
	})
	Util.pointLight(lamp, COL.Lantern, 22, bright or 0.9)
	return post
end

---------------------------------------------------------------- 길
local pathSegments: { { Vector3 } } = {}
local function buildPath(folder: Instance, from: Vector3, to: Vector3, record: boolean)
	local a, b = flat(from), flat(to)
	local len = (b - a).Magnitude
	local p = Util.part({
		Name = "Path",
		Size = Vector3.new(7, 0.2, len),
		CFrame = CFrame.lookAt((a + b) / 2 + Vector3.new(0, 0.02, 0), b + Vector3.new(0, 0.02, 0)),
		Color = COL.Dirt,
		Material = Enum.Material.Ground,
		CanCollide = false,
		Parent = folder,
	})
	p.CastShadow = false
	if record then
		table.insert(pathSegments, { a, b })
	end
end

---------------------------------------------------------------- 캠프 (안전지대 / 납품)
local function buildCamp(folder: Folder, info: MapInfo)
	local c = M.CampCenter
	local camp = Instance.new("Model")
	camp.Name = "Camp"
	camp.Parent = folder

	-- 모닥불: 크기가 제각각인 둥근 돌을 둘러 놓음
	local fireRng = Random.new(31)
	for i = 1, 11 do
		local a = i / 11 * math.pi * 2 + fireRng:NextNumber(-0.12, 0.12)
		local w = fireRng:NextNumber(0.9, 1.5)
		local h = fireRng:NextNumber(0.6, 0.95)
		local shade = fireRng:NextInteger(30, 46)
		Util.part({
			Name = "Stone",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(w, w, w),
			CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 2.7, h * 0.3, math.sin(a) * 2.7)),
			Color = Color3.fromRGB(shade, shade, shade + 3),
			Material = Enum.Material.Slate,
			Parent = camp,
		})
	end
	for i = 1, 3 do
		local a = i / 3 * math.pi
		Util.part({
			Name = "Log",
			Size = Vector3.new(0.7, 0.7, 3.4),
			CFrame = CFrame.new(c + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, a, math.rad(20)),
			Color = COL.Wood,
			Material = Enum.Material.Wood,
			Parent = camp,
		})
	end
	local fireCore = Util.part({
		Name = "FireCore",
		Size = Vector3.new(1.5, 0.5, 1.5),
		Position = c + Vector3.new(0, 1, 0),
		Transparency = 1,
		CanCollide = false,
		Parent = camp,
	})
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 12
	fire.Color = Color3.fromRGB(255, 150, 70)
	fire.SecondaryColor = Color3.fromRGB(180, 60, 20)
	fire.Parent = fireCore
	Util.pointLight(fireCore, Color3.fromRGB(255, 160, 90), 34, 1.2)

	-- 통나무 의자 (눕힌 통나무)
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		Util.part({
			Name = "Seat",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(4.6, 1.3, 1.3),
			CFrame = CFrame.new(c + Vector3.new(math.cos(a) * 6, 0.55, math.sin(a) * 6))
				* CFrame.Angles(0, -a + math.pi / 2, 0)
				* CFrame.Angles(0, math.rad(90), 0),
			Color = COL.Wood,
			Material = Enum.Material.Wood,
			Parent = camp,
		})
	end

	lanternPost(camp, c + Vector3.new(-12, 0, -10), 0.6)

	-- 스폰 지점 (모닥불 주변)
	info.Spawns = {}
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		table.insert(info.Spawns, c + Vector3.new(math.cos(a) * 11, 3, math.sin(a) * 11))
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.Position = c + Vector3.new(0, -0.6, 10)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = camp

	-- 안전지대 표식: 땅에 희미한 돌 원
	for i = 1, 24 do
		local a = i / 24 * math.pi * 2
		Util.part({
			Name = "SafeStone",
			Size = Vector3.new(1.6, 0.3, 0.9),
			CFrame = CFrame.new(c + Vector3.new(math.cos(a) * M.SafeRadius, 0.08, math.sin(a) * M.SafeRadius)) * CFrame.Angles(0, -a, 0),
			Color = Color3.fromRGB(70, 70, 72),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = camp,
		})
	end
end

---------------------------------------------------------------- 제단 (납품·봉인 지점)
local function buildShrine(folder: Folder, index: number, def: any): Shrine
	local c = def.Position :: Vector3
	local altar = Instance.new("Model")
	altar.Name = "Shrine" .. index
	altar.Parent = folder

	-- 바닥 (단차 없이 땅과 거의 같은 높이). 종류별로 다름
	local top = 0.25 -- 바닥 윗면 높이
	local kind = (def.Kind :: string?) or "Altar"
	if kind == "Cairn" then
		Util.part({
			Name = "Gravel",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.25, 26, 26),
			CFrame = CFrame.new(c + Vector3.new(0, top - 0.125, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(62, 60, 58),
			Material = Enum.Material.Pebble,
			CanCollide = false,
			Parent = altar,
		})
	elseif kind == "Ruin" then
		Util.part({
			Name = "StoneFloor",
			Size = Vector3.new(16, 0.25, 15),
			Position = c + Vector3.new(0, top - 0.125, 0),
			Color = Color3.fromRGB(50, 48, 50),
			Material = Enum.Material.Cobblestone,
			CanCollide = false,
			Parent = altar,
		})
	else
		Util.part({
			Name = "Base1",
			Size = Vector3.new(22, 0.25, 22),
			Position = c + Vector3.new(0, top - 0.125, 0),
			Color = Color3.fromRGB(48, 48, 52),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = altar,
		})
		Util.part({
			Name = "Base2",
			Size = Vector3.new(14, 0.25, 14),
			Position = c + Vector3.new(0, top - 0.105, 0),
			Color = Color3.fromRGB(42, 42, 46),
			Material = Enum.Material.Slate,
			CanCollide = false,
			Parent = altar,
		})
	end
	-- 물그릇: Jar 메시가 있으면 항아리, 없으면 돌 수반
	local vessel: BasePart
	local waterMinY: number
	local waterMaxY: number
	local waterDiameter: number
	-- 제단(Altar)은 돌 수반 메시가 있으면 항아리 대신 그것을 씀
	local basin = if kind == "Altar" then Assets.spawn("Basin", altar, { Height = Config.Assets.BasinHeight, CanCollide = false }) else nil
	local jar = if basin then nil else Assets.spawn("Jar", altar, { Height = Config.Assets.JarHeight, CanCollide = false })
	if basin then
		Assets.placeOnGround(basin, c + Vector3.new(0, top, 0))
		local _, size = basin:GetBoundingBox()
		vessel = basin.PrimaryPart :: BasePart
		-- 수반 안쪽 바닥이 높이의 86% 쯤이라 물은 그 위에서 테두리 바로 아래까지만 오름
		waterMinY = c.Y + top + size.Y * 0.88
		waterMaxY = c.Y + top + size.Y * 0.97
		waterDiameter = math.max(1, math.min(size.X, size.Z) * 0.42)
	elseif jar then
		Assets.placeOnGround(jar, c + Vector3.new(0, top, 0))
		local _, size = jar:GetBoundingBox()
		vessel = jar.PrimaryPart :: BasePart
		waterMinY = c.Y + top + size.Y * 0.3
		waterMaxY = c.Y + top + size.Y + 0.05
		waterDiameter = math.max(1, math.min(size.X, size.Z) * 0.5)
	else
		vessel = Util.part({
			Name = "Basin",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3, 7, 7),
			CFrame = CFrame.new(c + Vector3.new(0, top + 1.5, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(30, 30, 34),
			Material = Enum.Material.Slate,
			Parent = altar,
		})
		waterMinY = c.Y + top + 0.2
		waterMaxY = c.Y + top + 2.4
		waterDiameter = 6
	end
	local water = Util.part({
		Name = "JarWater",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, waterDiameter, waterDiameter),
		CFrame = CFrame.new(Vector3.new(c.X, waterMinY, c.Z)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(40, 90, 120),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		Reflectance = 0.35,
		CanCollide = false,
		Parent = altar,
	})
	-- 종류별 장식 (제단상·돌탑·무너진 사당). 길이 들어오는 방향(물가·다른 사당 쪽)엔 장애물을 안 세움
	local approach: { Vector3 } = {}
	for _, st in M.Stations do
		local shore = M.LakeCenter + (st.Direction :: Vector3).Unit * (M.LakeRadius + M.BeachWidth + 1)
		local d = flat(shore - c)
		if d.Magnitude > 1 then
			table.insert(approach, d.Unit)
		end
	end
	for j, other in M.Shrines do
		if j ~= index then
			local d = flat(other.Position - c)
			if d.Magnitude > 1 then
				table.insert(approach, d.Unit)
			end
		end
	end
	local candles = ShrineBuilder.decorate(kind, altar, c, top, approach, 7000 + index)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "물 붓기"
	prompt.ObjectText = def.Name
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = vessel
	local label = Util.billboard(vessel, "", 5, UDim2.fromOffset(120, 40))
	label.TextColor3 = Color3.fromRGB(150, 185, 230)

	return {
		Index = index,
		Name = def.Name,
		Center = c,
		Vessel = vessel,
		Prompt = prompt,
		Label = label,
		Water = water,
		WaterMinY = waterMinY,
		WaterMaxY = waterMaxY,
		Candles = candles,
	}
end

local function buildShrines(folder: Folder, info: MapInfo)
	info.Shrines = {}
	for i, def in M.Shrines do
		table.insert(info.Shrines, buildShrine(folder, i, def))
	end
end

---------------------------------------------------------------- 출구 문 + 울타리
local function buildGate(folder: Folder, info: MapInfo)
	local g = M.GatePosition
	local gate = Instance.new("Model")
	gate.Name = "Gate"
	gate.Parent = folder

	-- 문·돌담·장승 (CampBuilder). 문짝은 봉인 뒤에 열림
	-- 스캔한 대문 메시(Assets 의 "Gate")가 있으면 그것을 세우고, 없으면 파트로 지은 문
	local A = Config.Assets
	local scan = Assets.spawn("Gate", gate, { Height = A.GateHeight, CanCollide = false, CanQuery = false })
	local built
	if scan then
		-- 기단 윗면이 땅 높이에 오게 (메시 아래쪽 일부는 땅에 묻힘)
		local center = g + Vector3.new(0, A.GateHeight * (0.5 - A.GateSink), 0)
		Assets.placeCenter(scan, CFrame.new(center) * CFrame.Angles(0, math.rad(A.GateYaw), 0))
		-- 낮에 찍은 스캔이라 밤 풍경에서 혼자 허옇게 떠 보이므로 어둡게 물들임
		for _, d in scan:GetDescendants() do
			if d:IsA("BasePart") then
				d.Color = A.GateTint
				d.Material = Enum.Material.Slate
				-- 스캔 메시는 면이 한쪽만 그려져 옆·안쪽에서 보면 뚫려 보임 → 양면으로 그리게 함 (스크립트로 못 바꾸는 환경이면 조용히 넘어감)
				pcall(function()
					(d :: any).DoubleSided = true
				end)
			end
		end
		built = CampBuilder.gateForMesh(gate, g, A.GateHeight)
	else
		built = CampBuilder.gate(gate, g)
	end
	-- 보이지 않는 벽 (돌담 너머 못 가게)
	for _, sideSign in { -1, 1 } do
		Util.part({ Name = "Wall", Size = Vector3.new(84, 60, 1), Position = g + Vector3.new(sideSign * 48, 30, 0), Transparency = 1, Parent = gate })
	end
	local exitZone = Util.part({
		Name = "ExitZone",
		Size = Vector3.new(14, 14, 10),
		Position = g + Vector3.new(0, 7, 9),
		Transparency = 1,
		CanCollide = false,
		Parent = gate,
	})
	-- 문 너머 길
	buildPath(gate, g + Vector3.new(0, 0, 1), g + Vector3.new(0, 0, 60), false)

	info.Gate = built
	info.GatePanel = built.Blocker
	info.ExitZone = exitZone
end

---------------------------------------------------------------- 물가 5곳
local function buildStations(folder: Folder, info: MapInfo)
	local c = M.LakeCenter
	local R = M.LakeRadius
	info.Stations = {}
	for i, def in M.Stations do
		local dir = (def.Direction :: Vector3).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local m = Instance.new("Model")
		m.Name = "Station_" .. def.Kind
		m.Parent = folder
		local point: Vector3
		local markerPos: Vector3

		if def.Kind == "Pier" then
			-- 평지(물가 경사 시작점)에서 바로 이어지는 낮은 데크 (턱 0.3)
			local startP = c + dir * (R + M.BeachWidth + 2)
			local endP = c + dir * 66
			Util.part({
				Name = "Deck",
				Size = Vector3.new(6, 0.6, (endP - startP).Magnitude),
				CFrame = CFrame.lookAt((startP + endP) / 2 - Vector3.new(0, 0.15, 0), endP - Vector3.new(0, 0.15, 0)),
				Color = COL.OldWood,
				Material = Enum.Material.WoodPlanks,
				Parent = m,
			})
			local len = (endP - startP).Magnitude
			local d = 4
			while d <= len do
				for _, s in { -1, 1 } do
					local base = startP + dir * d + side * 2.6
					Util.part({
						Name = "Post",
						Size = Vector3.new(0.7, 14, 0.7),
						Position = base * Vector3.new(1, 0, 1) + Vector3.new(0, -6, 0) + side * (s - 1) * 2.6,
						Color = COL.Bark,
						Material = Enum.Material.Wood,
						Parent = m,
					})
				end
				d += 8
			end
			-- 끝 난간 & 희미한 등
			Util.segment(
				endP + side * 3 + Vector3.new(0, 1.5, 0),
				endP + side * 3 + Vector3.new(0, 4, 0),
				0.4,
				{ Color = COL.Bark, Material = Enum.Material.Wood, Parent = m }
			)
			local lamp = Util.part({
				Name = "PierLamp",
				Size = Vector3.new(0.7, 0.9, 0.7),
				Position = endP + side * 3 + Vector3.new(0, 4.4, 0),
				Color = Color3.fromRGB(200, 150, 90),
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = m,
			})
			Util.pointLight(lamp, Color3.fromRGB(220, 160, 90), 12, 0.3)
			point = endP + Vector3.new(0, 0.45, 0)
			markerPos = endP - dir * 1 + Vector3.new(0, 0.45, 0)
		elseif def.Kind == "Reeds" then
			for _ = 1, 70 do
				local a = math.atan2(dir.Z, dir.X) + rng:NextNumber(-0.32, 0.32)
				local r = rng:NextNumber(R - 3, R + 10)
				local pos = c + Vector3.new(math.cos(a) * r, groundAt(r), math.sin(a) * r)
				local h = rng:NextNumber(4, 7.5)
				local reed = Util.part({
					Name = "Reed",
					Size = Vector3.new(0.25, h, 0.25),
					CFrame = CFrame.new(pos + Vector3.new(0, h / 2 - 0.5, 0))
						* CFrame.Angles(math.rad(rng:NextNumber(-10, 10)), rng:NextNumber(0, 6.28), math.rad(rng:NextNumber(-10, 10))),
					Color = COL.Reed,
					Material = Enum.Material.Grass,
					CanCollide = false,
					Parent = m,
				})
				reed.CastShadow = false
			end
			-- 물가의 낡은 널빤지
			point = c + dir * (R + 1.5) + Vector3.new(0, groundAt(R + 1.5) + 0.45, 0)
			Util.part({
				Name = "Plank",
				Size = Vector3.new(4, 0.4, 6),
				CFrame = CFrame.lookAt(point - Vector3.new(0, 0.25, 0) - dir * 1, point - Vector3.new(0, 0.25, 0) + dir),
				Color = COL.OldWood,
				Material = Enum.Material.WoodPlanks,
				Parent = m,
			})
			markerPos = point
		elseif def.Kind == "Boat" then
			-- 물가에 반쯤 가라앉은 나룻배: 뱃전이 물가와 나란하고, 호수 쪽으로 기울어 한쪽이 잠김
			local br = R - 2.5
			local bpos = c + dir * br + Vector3.new(0, M.WaterLevel + 0.15, 0)
			local bf = CFrame.lookAt(bpos, bpos + side) * CFrame.Angles(math.rad(5), 0, 0) * CFrame.Angles(0, 0, math.rad(-13))
			local function plank(name: string, size: Vector3, offset: CFrame, color: Color3)
				Util.part({ Name = name, Size = size, CFrame = bf * offset, Color = color, Material = Enum.Material.WoodPlanks, Parent = m })
			end
			plank("Hull", Vector3.new(3.4, 0.3, 10), CFrame.new(0, 0, 0), COL.OldWood)
			for _, s in { -1, 1 } do
				plank("Gunwale", Vector3.new(0.3, 1.5, 10), CFrame.new(s * 1.85, 0.6, 0) * CFrame.Angles(0, 0, math.rad(-s * 14)), COL.Wood)
				plank("Bow", Vector3.new(3.6, 1.4, 0.3), CFrame.new(0, 0.6, s * 5) * CFrame.Angles(math.rad(s * 16), 0, 0), COL.OldWood)
			end
			plank("Seat", Vector3.new(3.6, 0.2, 1), CFrame.new(0, 0.85, -1.5), COL.Wood)
			-- 물가의 말뚝과 배를 맨 밧줄
			local stakeR = R + 4
			local stake = c + dir * stakeR + side * 3.5 + Vector3.new(0, groundAt(stakeR), 0)
			Util.segment(
				stake - Vector3.new(0, 1, 0),
				stake + Vector3.new(0, 2.6, 0),
				0.6,
				{ Name = "Stake", Color = COL.Bark, Material = Enum.Material.Wood, Parent = m }
			)
			Util.segment(stake + Vector3.new(0, 2.1, 0), bf:PointToWorldSpace(Vector3.new(0, 1, -4.8)), 0.14, {
				Name = "Rope",
				Color = Color3.fromRGB(92, 80, 58),
				Material = Enum.Material.Fabric,
				CanCollide = false,
				Parent = m,
			})
			point = c + dir * (R + 1.5) + Vector3.new(0, groundAt(R + 1.5) + 0.45, 0)
			markerPos = point
		elseif def.Kind == "Log" then
			-- 물로 쓰러진 고목: 뿌리는 뭍에, 줄기는 물속으로 비스듬히 잠김. 그 옆 물가에서 뜸
			local off = side * 4.2
			local rootP = c + dir * (R + 11) + off + Vector3.new(0, 1.3, 0)
			local tipP = c + dir * (R - 13) + off + Vector3.new(0, M.WaterLevel - 0.6, 0)
			local trunk = Util.segment(rootP, tipP, 2.6, { Name = "Trunk", Color = COL.Bark, Material = Enum.Material.Wood, Parent = m })
			local tf = trunk.CFrame
			-- 뽑혀 나온 뿌리
			for k = 1, 7 do
				local a = k / 7 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				local from = tf:PointToWorldSpace(Vector3.new(0, 0, trunk.Size.Z / 2 - 0.4))
				local to = tf:PointToWorldSpace(
					Vector3.new(math.cos(a) * rng:NextNumber(2, 3.4), math.sin(a) * rng:NextNumber(2, 3.4), trunk.Size.Z / 2 + rng:NextNumber(0.4, 1.6))
				)
				Util.segment(
					from,
					to,
					rng:NextNumber(0.35, 0.7),
					{ Name = "Root", Color = COL.Bark, Material = Enum.Material.Wood, CanCollide = false, Parent = m }
				)
			end
			-- 물 위로 뻗은 마른 가지
			for k = 1, 4 do
				local z = -trunk.Size.Z / 2 + 2 + k * 3.2
				local from = tf:PointToWorldSpace(Vector3.new(0, 0.8, z))
				local to = tf:PointToWorldSpace(Vector3.new(rng:NextNumber(-2.5, 2.5), rng:NextNumber(3, 5.5), z - rng:NextNumber(0.5, 2.5)))
				Util.segment(
					from,
					to,
					rng:NextNumber(0.25, 0.45),
					{ Name = "Branch", Color = COL.Bark, Material = Enum.Material.Wood, CanCollide = false, Parent = m }
				)
			end
			point = c + dir * (R + 1.5) + Vector3.new(0, groundAt(R + 1.5) + 0.45, 0)
			markerPos = point
		else -- Rocks
			local slabPos = c + dir * (R + 2) + Vector3.new(0, groundAt(R + 2), 0)
			Util.part({
				Name = "Slab",
				Size = Vector3.new(10, 1.0, 12),
				CFrame = CFrame.lookAt(slabPos + Vector3.new(0, 0.1, 0), slabPos + dir + Vector3.new(0, 0.1, 0)) * CFrame.Angles(math.rad(-4), 0, 0),
				Color = COL.Rock,
				Material = Enum.Material.Slate,
				Parent = m,
			})
			for _ = 1, 14 do
				local a = math.atan2(dir.Z, dir.X) + rng:NextNumber(-0.3, 0.3)
				local r = rng:NextNumber(R - 2, R + 14)
				local pos = c + Vector3.new(math.cos(a) * r, groundAt(r), math.sin(a) * r)
				local s = rng:NextNumber(2, 6)
				Util.part({
					Name = "Rock",
					Size = Vector3.new(s, s * rng:NextNumber(0.6, 1.2), s * rng:NextNumber(0.7, 1.3)),
					CFrame = CFrame.new(pos + Vector3.new(0, s * 0.25, 0))
						* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 6.28), rng:NextNumber(-0.4, 0.4)),
					Color = COL.Rock,
					Material = Enum.Material.Slate,
					Parent = m,
				})
			end
			point = c + dir * (R + 1) + Vector3.new(0, groundAt(R + 1) + 0.85, 0)
			markerPos = point
		end

		-- 상호작용 마커 + 프롬프트 + 이름표
		-- 물 긷는 자리: 둥글고 얇은 물웅덩이. 다른 물보다 밝게 빛나고, 그 위로 물결이 둥글게 퍼져 나감
		local marker = Util.part({
			Name = "Marker",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.14, Config.Fill.SpotSize, Config.Fill.SpotSize),
			CFrame = CFrame.new(markerPos) * CFrame.Angles(0, 0, math.rad(90)), -- 원통을 눕혀 둥근 면이 위를 봄
			Color = Color3.fromRGB(150, 212, 240),
			Material = Enum.Material.Neon,
			Transparency = 0.45,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = m,
		})
		-- 물결: 둥근 면에 고리 셋. 퍼져 나가는 움직임은 각자의 화면에서 돌림 (Effects 의 물결)
		local ripple = Instance.new("SurfaceGui")
		ripple.Name = "Ripple"
		ripple.Face = Enum.NormalId.Right
		ripple.CanvasSize = Vector2.new(256, 256)
		ripple.LightInfluence = 0
		ripple.Brightness = 1.6
		ripple.Parent = marker
		for i = 1, 3 do
			local ring = Instance.new("Frame")
			ring.Name = "Ring" .. i
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = UDim2.fromScale(0.5, 0.5)
			ring.Size = UDim2.fromScale(i / 3 * 0.9, i / 3 * 0.9)
			ring.BackgroundTransparency = 1
			ring.Parent = ripple
			Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
			local edge = Instance.new("UIStroke")
			edge.Color = Color3.fromRGB(235, 248, 255)
			edge.Thickness = 5
			edge.Transparency = 0.2 + i * 0.2
			edge.Parent = ring
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "물 긷기 / 중단"
		prompt.ObjectText = def.Name
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Config.Fill.Range
		prompt.RequiresLineOfSight = false
		prompt.Parent = marker
		-- 이름표는 띄우지 않음. 푸른 빛으로만 물 긷는 곳을 알림 (가까이 가면 E 안내에 이름이 나옴)
		Util.pointLight(marker, Color3.fromRGB(150, 205, 240), Config.Fill.SpotRange, Config.Fill.SpotLight)
		-- 물가에 놓인 낡은 양동이 (Bucket 메시가 있을 때만)
		local prop = Assets.spawn("Bucket", m, { Height = Config.Assets.BucketHeight, CanCollide = false })
		if prop then
			Assets.placeOnGround(prop, markerPos + side * 1.8 - Vector3.new(0, 0.15, 0), rng:NextNumber(0, math.pi * 2))
		end

		table.insert(info.Stations, {
			Index = i,
			Name = def.Name,
			Def = def,
			Point = point,
			Prompt = prompt,
			Marker = marker,
		})
	end
end

---------------------------------------------------------------- 숲
local function buildForest(folder: Folder)
	local forest = Instance.new("Model")
	forest.Name = "Forest"
	forest.Parent = folder
	local c = M.LakeCenter
	local camp = M.CampCenter
	local placed = 0
	local tries = 0
	local useMesh = Assets.has("DeadTree")
	-- Assets/Trees 에 나무 모델이 있으면 파트 나무는 세우지 않음 (Foliage 가 그 모델로 숲을 채움)
	local treeCount = if Foliage.has("Trees") then 0 else 150
	while placed < treeCount and tries < 1000 do
		tries += 1
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(M.LakeRadius + 28, M.RidgeRadius - 3)
		local pos = c + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local ok = (flat(pos) - flat(camp)).Magnitude > 48
		for _, sh in M.Shrines do
			if (flat(pos) - flat(sh.Position)).Magnitude < 34 then
				ok = false
			end
		end
		if ok and pos.Z > M.GatePosition.Z - 8 and math.abs(pos.X) < 14 then
			ok = false -- 문 뒤의 길 비워둠
		end
		for _, site in Config.Hut.Sites do
			if (flat(pos) - flat(site.Position)).Magnitude < Config.Hut.Clear then
				ok = false
			end
		end
		if ok then
			for _, seg in pathSegments do
				local a2, b2 = seg[1], seg[2]
				local ab = b2 - a2
				local t = math.clamp((flat(pos) - a2):Dot(ab) / ab:Dot(ab), 0, 1)
				if (flat(pos) - (a2 + ab * t)).Magnitude < 10 then
					ok = false
				end
			end
		end
		if ok and useMesh and rng:NextNumber() < Config.Assets.ForestMeshRatio then
			placed += 1
			local fh = rng:NextNumber(Config.Assets.ForestTreeHeight[1], Config.Assets.ForestTreeHeight[2])
			local tree = Assets.spawn("DeadTree", forest, { Height = fh, CanCollide = false, CanQuery = false })
			if tree then
				Assets.placeOnGround(tree, pos - Vector3.new(0, 0.8, 0), rng:NextNumber(0, math.pi * 2))
			end
		elseif ok then
			placed += 1
			-- 소나무·참나무·고사목 중 하나를 매번 다른 모양으로 (TreeBuilder)
			TreeBuilder.build(forest, pos, rng:NextNumber(16, 28), rng)
		end
	end
	-- 절벽 안쪽 면을 따라 두른 보이지 않는 벽 (절벽을 기어오르지 못하게). 문 쪽은 돌담 줄이 대신 막음
	local ringR = M.RidgeRadius
	local segs = 64
	for i = 1, segs do
		local a1, a2 = (i - 1) / segs * math.pi * 2, i / segs * math.pi * 2
		local p1 = c + Vector3.new(math.cos(a1) * ringR, 30, math.sin(a1) * ringR)
		local p2 = c + Vector3.new(math.cos(a2) * ringR, 30, math.sin(a2) * ringR)
		if math.min(p1.Z, p2.Z) < M.GatePosition.Z then
			Util.part({
				Name = "RidgeWall",
				Size = Vector3.new(2, 80, (p2 - p1).Magnitude + 1),
				CFrame = CFrame.lookAt((p1 + p2) / 2, p2),
				Transparency = 1,
				CanQuery = false,
				Parent = forest,
			})
		end
	end
	-- 외곽 경계벽
	for _, w in
		{
			{ Vector3.new(0, 20, 360), Vector3.new(760, 40, 2) },
			{ Vector3.new(0, 20, -340), Vector3.new(760, 40, 2) },
			{ Vector3.new(360, 20, 0), Vector3.new(2, 40, 760) },
			{ Vector3.new(-360, 20, 0), Vector3.new(2, 40, 760) },
		}
	do
		Util.part({ Name = "Boundary", Position = c + w[1], Size = w[2], Transparency = 1, Parent = forest })
	end
end

-- a→b 직선이 (출발점 근처를 제외하고) 호수 모래 경사 안쪽으로 들어가지 않는지
local function clearOfLake(a: Vector3, b: Vector3): boolean
	local limit = M.LakeRadius + M.BeachWidth + 2
	for i = 3, 20 do
		local pnt = a:Lerp(b, i / 20)
		if (pnt - flat(M.LakeCenter)).Magnitude < limit then
			return false
		end
	end
	return true
end

---------------------------------------------------------------- 빌드
function MapBuilder.build(): MapInfo
	local old = Workspace:FindFirstChild("DeadLake")
	if old then
		old:Destroy()
	end
	for _, name in { "Baseplate", "SpawnLocation" } do
		local inst = Workspace:FindFirstChild(name)
		if inst then
			inst:Destroy()
		end
	end

	local folder = Instance.new("Folder")
	folder.Name = "DeadLake"

	local info = {} :: MapInfo
	info.Folder = folder

	buildTerrain()
	buildShoreline(folder)
	buildWillow(folder)
	buildCamp(folder, info)
	buildShrines(folder, info)
	buildGate(folder, info)
	buildStations(folder, info)
	info.Huts = {}
	local hutFolder = Instance.new("Folder")
	hutFolder.Name = "Huts"
	hutFolder.Parent = folder
	for i, site in Config.Hut.Sites do
		table.insert(info.Huts, HutBuilder.build(hutFolder, i, site.Position, site.Face))
	end

	-- 길: 캠프 → 각 물가, 각 물가 → 가장 가까운 사당, 사당끼리 호수를 도는 고리, 캠프 → 출구.
	-- (숲보다 먼저 만들어 나무가 길을 피하게)
	table.clear(pathSegments)
	local pathFolder = Instance.new("Folder")
	pathFolder.Name = "Paths"
	pathFolder.Parent = folder
	local shrinePos: { Vector3 } = {}
	for _, sh in M.Shrines do
		table.insert(shrinePos, flat(sh.Position))
	end
	for _, st in info.Stations do
		local dir = (st.Def.Direction :: Vector3).Unit
		local shore = M.LakeCenter + dir * (M.LakeRadius + M.BeachWidth + 1)
		-- 호수 건너편 물가는 캠프에서 곧장 가는 길이 호수를 가로지르므로 내지 않음 (가까운 사당과 사당 고리로 이어짐)
		if clearOfLake(flat(M.CampCenter), flat(shore)) then
			buildPath(pathFolder, M.CampCenter, shore, true)
		end
		local nearest, best = nil, math.huge
		for _, sp in shrinePos do
			local d = (sp - flat(shore)).Magnitude
			if d < best then
				nearest, best = sp, d
			end
		end
		-- 길이 호수·모래 경사를 가로지르면(물가 바로 옆 선착장 등) 만들지 않음. 다른 물가의 길과 사당 고리로 이어짐
		if nearest and clearOfLake(flat(shore), nearest) then
			buildPath(pathFolder, shore, nearest, true)
		end
	end
	-- 사당 고리: 호수 중심 기준 각도 순으로 이웃을 이음
	table.sort(shrinePos, function(p, q)
		return math.atan2(p.Z - M.LakeCenter.Z, p.X - M.LakeCenter.X) < math.atan2(q.Z - M.LakeCenter.Z, q.X - M.LakeCenter.X)
	end)
	for i = 1, #shrinePos - 1 do
		buildPath(pathFolder, shrinePos[i], shrinePos[i + 1], true)
	end
	buildPath(pathFolder, M.CampCenter, M.GatePosition, false)
	info.PathSegments = pathSegments
	buildForest(folder)
	Foliage.scatter(folder, pathSegments)

	-- 귀신 본체 대기 위치: 버드나무 옆 물속, 캠프 쪽을 바라봄 (머리·곧은 목·어깨만 수면 위)
	local idlePos = M.LakeCenter + Vector3.new(2, -4.2, 11)
	info.GhostIdleCFrame = CFrame.lookAt(idlePos, Vector3.new(M.CampCenter.X, idlePos.Y, M.CampCenter.Z))

	folder.Parent = Workspace
	return info
end

return MapBuilder
