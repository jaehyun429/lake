-- 배냇저고리: 항아리를 다 채운 뒤의 마지막 단계.
-- 서쪽 돌탑 둘레의 흙무더기를 파서 아이 옷을 찾음 → 든 사람을 귀신이 끝까지 쫓음 → 호수 가운데 버드나무 뿌리에 묶으면 봉인.
-- 든 사람이 끌려가거나 나가면 옷은 마지막으로 서 있던 자리에 떨어지고, 다른 사람이 주울 수 있음.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local Util = require(script.Parent.Util)

local M = Config.Map
local R = Config.Relic
local CLOTH = Color3.fromRGB(214, 206, 188)

local RelicSystem = {}
local ctx: {
	onFound: (Player) -> (), -- 처음 파냈을 때 (한 번만)
	onTied: (Player) -> (), -- 뿌리에 묶었을 때
}
local folder: Folder
local spots: Folder? = nil
local carrier: Player? = nil
local carried: Instance? = nil -- 든 사람 몸에 붙은 옷
local dropped: BasePart? = nil -- 땅에 떨어진 옷
local tiePrompt: ProximityPrompt
local tieSpot: BasePart
local found = false
local tied = false
local lastSafePos: Vector3? = nil -- 든 사람이 마지막으로 멀쩡히 서 있던 자리
local rng = Random.new()

local function groundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -140, 0), params)
	return if hit then hit.Position.Y else 0
end

local function cairnCenter(): Vector3
	for _, def in M.Shrines do
		if def.Kind == "Cairn" then
			return def.Position
		end
	end
	return M.Shrines[1].Position
end

local function clothPart(parent: Instance, size: Vector3): Part
	return Util.part({
		Name = "BabyCloth",
		Size = size,
		Color = CLOTH,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
end

local function clearCarried()
	if carried then
		carried:Destroy()
		carried = nil
	end
	if carrier then
		carrier:SetAttribute("Relic", false)
	end
	carrier = nil
	tiePrompt.Enabled = false
end

-- 옷을 가슴에 품게 함
local function give(player: Player)
	if dropped then
		dropped:Destroy()
		dropped = nil
	end
	carrier = player
	player:SetAttribute("Relic", true)
	tiePrompt.Enabled = true
	local root = PlayerState.getRoot(player)
	if root then
		lastSafePos = root.Position
		local cloth = clothPart(player.Character :: Model, Vector3.new(1.3, 1.0, 0.25))
		cloth.Anchored = false
		cloth.Massless = true
		cloth.CFrame = root.CFrame * CFrame.new(0, 0.2, -0.75)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = cloth
		weld.Parent = cloth
		Util.pointLight(cloth, Color3.fromRGB(235, 225, 200), 7, 0.5)
		carried = cloth
	end
end

-- 든 사람이 사라졌을 때: 마지막으로 서 있던 자리에 떨어뜨림 (물 위면 수면에 뜸)
local function drop()
	local pos = lastSafePos or cairnCenter()
	clearCarried()
	if tied then
		return
	end
	local y = math.max(groundY(pos.X, pos.Z), M.WaterLevel) + 0.15
	local cloth = clothPart(folder, Vector3.new(1.6, 0.12, 1.3))
	cloth.CFrame = CFrame.new(pos.X, y, pos.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	Util.pointLight(cloth, Color3.fromRGB(235, 225, 200), 10, 0.8)
	Util.billboard(cloth, "배냇저고리", 2.2)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "줍기"
	prompt.ObjectText = "배냇저고리"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = cloth
	prompt.Triggered:Connect(function(player: Player)
		if dropped == cloth and not carrier and PlayerState.isAlive(player) then
			give(player)
			Net.notifyAll(string.format("%s님이 배냇저고리를 주웠습니다.", player.DisplayName), 4)
		end
	end)
	dropped = cloth
	Net.notifyAll("배냇저고리가 떨어졌다... 누군가 다시 주워야 한다.", 4)
end

local function onDug(player: Player, mound: BasePart, hasRelic: boolean)
	if not PlayerState.isAlive(player) or not mound.Parent then
		return
	end
	mound:Destroy()
	Util.playAt(mound.Position, Config.Sounds.Paper, 0.7, 0.7)
	if not hasRelic or found then
		Net.notify(player, "흙과 돌뿐이다. 다른 곳을 파 보자.", 3)
		return
	end
	found = true
	if spots then
		spots:Destroy()
		spots = nil
	end
	give(player)
	ctx.onFound(player)
end

-- 돌탑 둘레에 흙무더기를 만듦. 그중 하나에 옷이 묻혀 있음
function RelicSystem.startSearch()
	if spots or found then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "DigSpots"
	f.Parent = folder
	spots = f
	local c = cairnCenter()
	local away = (c - M.LakeCenter) * Vector3.new(1, 0, 1)
	local base = if away.Magnitude > 1 then math.atan2(away.Z, away.X) else 0
	local lucky = rng:NextInteger(1, R.DigSpots)
	for i = 1, R.DigSpots do
		-- 호수 반대쪽 반원에 흩어 놓음 (항아리 앞 길은 비움)
		local a = base + ((i - 0.5) / R.DigSpots - 0.5) * math.pi * 1.2 + rng:NextNumber(-0.12, 0.12)
		local r = rng:NextNumber(R.DigRadius[1], R.DigRadius[2])
		local x, z = c.X + math.cos(a) * r, c.Z + math.sin(a) * r
		local mound = Util.part({
			Name = "Mound",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 3.2, 3.2),
			CFrame = CFrame.new(x, groundY(x, z) + 0.1, z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(52, 42, 33),
			Material = Enum.Material.Mud,
			CanCollide = false,
			CastShadow = false,
			Parent = f,
		})
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "파 보기"
		prompt.ObjectText = "흙무더기"
		prompt.HoldDuration = R.DigTime
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = mound
		prompt.Triggered:Connect(function(player: Player)
			onDug(player, mound, i == lucky)
		end)
	end
end

function RelicSystem.isFound(): boolean
	return found
end

function RelicSystem.isTied(): boolean
	return tied
end

function RelicSystem.getCarrier(): Player?
	return carrier
end

function RelicSystem.resetAll()
	clearCarried()
	if spots then
		spots:Destroy()
		spots = nil
	end
	if dropped then
		dropped:Destroy()
		dropped = nil
	end
	local knot = folder:FindFirstChild("TiedCloth")
	if knot then
		knot:Destroy()
	end
	found = false
	tied = false
	lastSafePos = nil
end

function RelicSystem.init(map: any, context: typeof(ctx))
	ctx = context
	folder = Instance.new("Folder")
	folder.Name = "Relic"
	folder.Parent = map.Folder

	-- 버드나무 뿌리: 옷을 든 사람에게만 뜨는 '묶기'
	tieSpot = Util.part({
		Name = "WillowRoot",
		Size = Vector3.one,
		Position = M.LakeCenter + Vector3.new(0, 2.5, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = folder,
	})
	tiePrompt = Instance.new("ProximityPrompt")
	tiePrompt.ActionText = "배냇저고리 묶기"
	tiePrompt.ObjectText = "버드나무 뿌리"
	tiePrompt.HoldDuration = R.TieTime
	tiePrompt.MaxActivationDistance = R.TieRange
	tiePrompt.RequiresLineOfSight = false
	tiePrompt.Enabled = false
	tiePrompt.Parent = tieSpot
	tiePrompt.Triggered:Connect(function(player: Player)
		if player ~= carrier or tied or not PlayerState.isAlive(player) then
			if player ~= carrier then
				Net.notify(player, "묶을 것이 없다.", 2)
			end
			return
		end
		tied = true
		clearCarried()
		local knot = clothPart(folder, Vector3.new(1.4, 1.1, 0.3))
		knot.Name = "TiedCloth"
		knot.Position = tieSpot.Position
		Util.pointLight(knot, Color3.fromRGB(200, 220, 255), 16, 1.5)
		ctx.onTied(player)
	end)

	-- 든 사람을 지켜봄: 멀쩡히 서 있던 자리를 기억해 두고, 죽거나 나가면 떨어뜨림
	task.spawn(function()
		while true do
			task.wait(0.3)
			local p = carrier
			if p then
				local status = PlayerState.getStatus(p)
				local root = PlayerState.getRoot(p)
				if not p.Parent or (status ~= "Alive" and status ~= "Grabbed") then
					drop()
				elseif root and status == "Alive" then
					lastSafePos = root.Position
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if player == carrier then
			drop()
		end
	end)
end

return RelicSystem
