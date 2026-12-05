-- 식생 배치: ReplicatedStorage.DeadLake.Assets 아래의 Trees / Bushes / Grass / Rocks / Reeds 폴더에 넣은
-- 모델(Toolbox 무료 모델, Meshy 메시 등 무엇이든)을 맵 전체에 자연스럽게 흩뿌린다.
-- 폴더가 비어 있으면 그 종류는 건너뜀(나무는 기존 파트 나무로 대체). 개수·크기는 Config.Foliage
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Assets = require(script.Parent.Assets)
local Util = require(script.Parent.Util)

local M = Config.Map
local F = Config.Foliage

local Foliage = {}

-- 모델 안의 첫 메시 ID (같은 모델인지 가리는 데 씀)
local function meshIdOf(inst: Instance?): string
	if not inst then
		return ""
	end
	local list = inst:GetDescendants()
	table.insert(list, 1, inst)
	for _, d in list do
		if d:IsA("MeshPart") and d.MeshId ~= "" then
			return d.MeshId
		end
	end
	return ""
end

local function sources(category: string): { Instance }
	local dl = ReplicatedStorage:FindFirstChild("DeadLake")
	local assets = dl and dl:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild(category)
	local list = {}
	-- 호수 가운데 고목(DeadTree)은 가운데에만 세움: 같은 메시가 Trees 폴더에 들어 있어도 숲에는 쓰지 않음
	local centerMesh = if category == "Trees" then meshIdOf(Assets.find("DeadTree")) else ""
	if folder then
		for _, child in folder:GetChildren() do
			if child:IsA("Model") or child:IsA("BasePart") then
				if centerMesh ~= "" and meshIdOf(child) == centerMesh then
					continue
				end
				table.insert(list, child)
			end
		end
	end
	return list
end

-- 그 종류로 쓰이는 모델 이름들 (Output 확인용)
local function sourceNames(category: string): string
	local names = {}
	for _, inst in sources(category) do
		table.insert(names, inst.Name)
	end
	return table.concat(names, ", ")
end

function Foliage.has(category: string): boolean
	return #sources(category) > 0
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local terrainOnly = RaycastParams.new()
terrainOnly.FilterType = Enum.RaycastFilterType.Include
terrainOnly.IgnoreWater = true

local function groundAt(x: number, z: number): number?
	terrainOnly.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 80, z), Vector3.new(0, -200, 0), terrainOnly)
	return if hit then hit.Position.Y else nil
end

local function pathDistance(pos: Vector3, segments: { { Vector3 } }): number
	local best = math.huge
	local p = flat(pos)
	for _, seg in segments do
		local a, b = flat(seg[1]), flat(seg[2])
		local ab = b - a
		local len2 = ab:Dot(ab)
		local t = if len2 > 0 then math.clamp((p - a):Dot(ab) / len2, 0, 1) else 0
		best = math.min(best, (p - (a + ab * t)).Magnitude)
	end
	return best
end

-- 이 자리에 심어도 되는지: 캠프·사당·출구 길·길 위는 비워 둠
local function allowed(pos: Vector3, rule: any, segments: { { Vector3 } }): boolean
	if (flat(pos) - flat(M.CampCenter)).Magnitude < (rule.CampClear or 34) then
		return false
	end
	for _, sh in M.Shrines do
		if (flat(pos) - flat(sh.Position)).Magnitude < (rule.ShrineClear or 16) then
			return false
		end
	end
	if pos.Z > M.GatePosition.Z - 10 and math.abs(pos.X - M.GatePosition.X) < 14 then
		return false
	end
	for _, site in Config.Hut.Sites do
		if (flat(pos) - flat(site.Position)).Magnitude < Config.Hut.Clear then
			return false
		end
	end
	return pathDistance(pos, segments) >= rule.PathClear
end

local function scatterCategory(category: string, parent: Instance, segments: { { Vector3 } }, rng: Random): number
	local rule = F[category]
	local list = sources(category)
	if not rule or #list == 0 or rule.Count <= 0 then
		return 0
	end
	local group = Instance.new("Model")
	group.Name = category
	group.Parent = parent
	local c = M.LakeCenter
	local placed, tries = 0, 0
	while placed < rule.Count and tries < rule.Count * 8 do
		tries += 1
		-- 무리 중심을 하나 잡고 그 주변에 몇 개씩 모아 심음 (고르게 뿌리면 인공적으로 보임)
		local angle = rng:NextNumber(0, math.pi * 2)
		local rMin, rMax = rule.Radius[1], rule.Radius[2]
		local r = math.sqrt(rng:NextNumber(rMin * rMin, rMax * rMax))
		local center = c + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		local members = rng:NextInteger(rule.Cluster[1], rule.Cluster[2])
		for _ = 1, members do
			if placed >= rule.Count then
				break
			end
			local off = rng:NextNumber(0, rule.ClusterSpread)
			local oa = rng:NextNumber(0, math.pi * 2)
			local pos = center + Vector3.new(math.cos(oa) * off, 0, math.sin(oa) * off)
			local dist = (flat(pos) - flat(c)).Magnitude
			if dist < rMin or dist > rMax or not allowed(pos, rule, segments) then
				continue
			end
			local y = groundAt(pos.X, pos.Z)
			if not y or (not rule.AllowWater and y < M.WaterLevel - 0.2) then
				continue
			end
			local height = rng:NextNumber(rule.Height[1], rule.Height[2])
			local model = Assets.spawnFrom(list[rng:NextInteger(1, #list)], category, group, { Height = height, CanCollide = false, CanQuery = false })
			if not model then
				continue
			end
			-- 살짝 땅에 묻고(뿌리가 뜨지 않게) 방향·기울기를 제각각으로
			Assets.placeOnGround(model, Vector3.new(pos.X, y - height * (rule.Sink or 0.03), pos.Z), rng:NextNumber(0, math.pi * 2))
			local tilt = rule.Tilt or 0
			if tilt > 0 then
				local pivot = model:GetPivot()
				model:PivotTo(pivot * CFrame.Angles(math.rad(rng:NextNumber(-tilt, tilt)), 0, math.rad(rng:NextNumber(-tilt, tilt))))
			end
			if rule.NoShadow then
				for _, d in model:GetDescendants() do
					if d:IsA("BasePart") then
						d.CastShadow = false
					end
				end
			end
			-- 나무 줄기: 메시 충돌 대신 보이지 않는 기둥 하나 (걸리는 곳 없이 매끈하게)
			if rule.TrunkRadius then
				Util.part({
					Name = "TrunkCollision",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(14, rule.TrunkRadius * 2, rule.TrunkRadius * 2),
					CFrame = CFrame.new(pos.X, y + 7, pos.Z) * CFrame.Angles(0, 0, math.rad(90)),
					Transparency = 1,
					CanQuery = false,
					CastShadow = false,
					Parent = model,
				})
			end
			placed += 1
		end
	end
	return placed
end

-- segments: 길 중심선 {a, b} 목록 (그 위에는 심지 않음)
function Foliage.scatter(parent: Instance, segments: { { Vector3 } })
	local folder = Instance.new("Folder")
	folder.Name = "Foliage"
	folder.Parent = parent
	local rng = Random.new(F.Seed)
	for _, category in { "Trees", "Rocks", "Bushes", "Reeds", "Grass" } do
		local n = scatterCategory(category, folder, segments, rng)
		if n > 0 then
			print(string.format("[DeadLake] 식생 %s: %d개 배치 (모델 %d종: %s)", category, n, #sources(category), sourceNames(category)))
		elseif category == "Trees" then
			warn(
				"[DeadLake] Assets/Trees 폴더에 나무 모델이 없어 기본 파트 나무로 숲을 채웁니다. 나무 모델을 ReplicatedStorage.DeadLake.Assets.Trees 에 넣으세요."
			)
		end
	end
end

return Foliage
