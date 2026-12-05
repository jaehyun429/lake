-- 쪽지: 맵 곳곳에 놓인 옛 기록. 랜턴을 켜야 읽을 수 있고(그동안 발각 게이지가 참), 읽은 개수는 팀이 공유.
-- 문구와 놓이는 곳은 Config.Notes
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local Util = require(script.Parent.Util)

local M = Config.Map
local gs = ReplicatedStorage.DeadLake.GameState

local NoteSystem = {}
local ctx: { isLanternOn: (Player) -> boolean }
local read: { [number]: boolean } = {}
local papers: { [number]: BasePart } = {}
local runToken = 0

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function countRead(): number
	local n = 0
	for _ in read do
		n += 1
	end
	return n
end

-- 사당·물가 옆, 길에서 살짝 비켜난 자리
local function beside(pos: Vector3, sideways: number, towardLake: number): Vector3
	local toLake = flat(M.LakeCenter - pos)
	toLake = if toLake.Magnitude > 1 then toLake.Unit else Vector3.zAxis
	return pos + toLake:Cross(Vector3.yAxis) * sideways + toLake * towardLake
end

local function placeOf(place: string, map: any): Vector3?
	if place == "Camp" then
		-- 첫 쪽지: 호숫가에서 시작할 때는 출발 자리 바로 앞(호수 쪽으로 몇 걸음)에 둠.
		-- 전에는 등 뒤의 모닥불 옆에 있어서, 앞으로만 가는 사람들이 못 보고 지나쳤음
		if Config.Round.StartAtLake then
			local dir = (M.Stations[1].Direction :: Vector3).Unit
			return M.LakeCenter + dir * (M.LakeRadius + M.BeachWidth + Config.Round.StartDistance - Config.Round.FirstNoteAhead)
		end
		return M.CampCenter + Vector3.new(7, 0, -5)
	end
	for _, def in M.Shrines do
		if def.Kind == place then
			return beside(def.Position, 6, 3)
		end
	end
	for _, st in map.Stations do
		if st.Def.Kind == place then
			return beside(st.Point, 4, -5)
		end
	end
	return nil
end

local function groundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -140, 0), params)
	return if hit then hit.Position.Y else 0
end

-- 지금까지 찾은 쪽지 번호를 모두에게 알림 ("1,3" 꼴). 찾은 쪽지는 누구나 [N] 으로 다시 읽을 수 있음
local function publishRead()
	local list = {}
	for i = 1, #Config.Notes do
		if read[i] then
			table.insert(list, tostring(i))
		end
	end
	gs:SetAttribute("NotesRead", table.concat(list, ","))
end

local function onRead(player: Player, index: number)
	if not PlayerState.isAlive(player) then
		return
	end
	if not ctx.isLanternOn(player) then
		Net.notify(player, "어두워서 읽을 수 없다. 랜턴을 켜세요. [F]", 3)
		return
	end
	Net.send(player, "Note", { Index = index })
	if not read[index] then
		read[index] = true
		local n = countRead()
		gs:SetAttribute("Notes", n)
		publishRead()
		Net.notifyAll(string.format("%s님이 쪽지를 찾았습니다. (%d/%d)", player.DisplayName, n, #Config.Notes), 3)
	end
end

-- 팀 중 누군가 그 쪽지를 읽었는지
function NoteSystem.isRead(index: number): boolean
	return read[index] == true
end

-- 땅에 놓인 종이를 보이거나 감춤 (감추면 읽기 단추도 꺼짐)
local function showPaper(index: number, visible: boolean)
	local paper = papers[index]
	if paper then
		paper.Transparency = if visible then 0 else 1
		local prompt = paper:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Enabled = visible
		end
	end
end

function NoteSystem.resetAll()
	runToken += 1
	table.clear(read)
	gs:SetAttribute("Notes", 0)
	publishRead()
	showPaper(1, true)
end

-- 첫 쪽지를 그 사람 화면에 바로 펼침
local function openFirst(player: Player, token: number)
	-- 쪽지를 읽는 동안에는 안내 문구가 뜨지 않게 미리 알림 (닫으면 차례로 뜸. 한도가 지나면 저절로 풀림)
	Net.send(player, "NoteSoon", { Hold = Config.Round.FirstNoteDelay + Config.Round.FirstNoteHold })
	task.delay(Config.Round.FirstNoteDelay, function()
		if token == runToken and player.Parent and PlayerState.isAlive(player) then
			Net.send(player, "Note", { Index = 1, Auto = true })
		end
	end)
end

-- 판이 시작될 때: 첫 쪽지는 찾을 필요 없이 처음부터 가진 것으로 치고(1/5 에서 시작), 시작하자마자 화면에 펼쳐 보여 줌.
-- (출발 자리 앞에 놓아둔 것조차 못 찾고 지나치는 사람이 많았음.) 다시 보려면 [N] 또는 땅의 종이
function NoteSystem.startRun(players: { Player })
	if not Config.Round.FirstNoteAuto then
		return
	end
	read[1] = true
	gs:SetAttribute("Notes", countRead())
	publishRead()
	-- 땅의 종이는 그대로 둠: 랜턴을 비추면 흰 표시가 뜨고, 눌러서 다시 읽을 수 있음 (전에는 감췄는데 표시만 남아 눌러도 안 읽혔음)
	showPaper(1, true)
	for _, player in players do
		openFirst(player, runToken)
	end
end

-- 진행 중인 판에 늦게 들어온 사람에게도 첫 쪽지를 보여 줌
function NoteSystem.joinRun(player: Player)
	if Config.Round.FirstNoteAuto and read[1] then
		openFirst(player, runToken)
	end
end

function NoteSystem.init(map: any, context: typeof(ctx))
	ctx = context
	gs:SetAttribute("Notes", 0)
	gs:SetAttribute("NotesTotal", #Config.Notes)

	local folder = Instance.new("Folder")
	folder.Name = "Notes"
	folder.Parent = map.Folder
	local rng = Random.new(4107)
	for index, def in Config.Notes do
		local pos = placeOf(def.Place, map)
		if not pos then
			warn("[DeadLake] 쪽지 위치를 찾을 수 없음:", def.Place)
			continue
		end
		-- 땅에 놓인 누런 종이. 얇고 충돌 없음(걸려 넘어지지 않게)
		local paper = Util.part({
			Name = "Note" .. index,
			Size = Vector3.new(1.5, 0.08, 2),
			CFrame = CFrame.new(pos.X, groundY(pos.X, pos.Z) + 0.08, pos.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0),
			Color = Color3.fromRGB(150, 138, 108),
			Material = Enum.Material.Fabric,
			CanCollide = false,
			CastShadow = false,
			Parent = folder,
		})
		papers[index] = paper
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "읽기"
		prompt.ObjectText = "낡은 종이"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = paper
		prompt.Triggered:Connect(function(player: Player)
			onRead(player, index)
		end)
	end
end

return NoteSystem
