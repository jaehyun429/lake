-- 로비의 방: 캠프 양옆에 금줄로 둘러친 네모난 자리 넷. 문기둥의 큰 숫자와 색등으로 몇 번 방인지 바로 보임.
-- 가장 먼저 들어온 사람(방장)이 몇 명이서(1~MaxPlayers) 어떤 난이도로 할지 정하고, 그 인원이 다 모이면 초읽기 뒤 출발.
-- 출발은 ctx.launch(그 방의 사람들) (RoundManager 가 전용 서버로 보내거나 이 서버에서 시작).
-- 클라이언트에는 플레이어 속성으로 알림: Room(방 번호, 없으면 0), RoomLeader(방장인가), RoomSize(정한 인원, 아직이면 0)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local Util = require(script.Parent.Util)

local L = Config.Lobby
local M = Config.Map
local WOOD = Color3.fromRGB(52, 42, 32)
local STRAW = Color3.fromRGB(128, 108, 66)

type Room = {
	Index: number,
	Frame: CFrame, -- 방 중심. -Z 가 입구(모닥불 쪽)
	Label: TextLabel,
	Members: { Player }, -- 들어온 순서. 첫 사람이 방장
	Size: number, -- 방장이 정한 인원. 0 = 아직 안 정함
	Difficulty: string, -- 방장이 정한 난이도 (Config.Difficulty.Levels 의 키)
	Timer: number,
	Counting: boolean,
	LockedUntil: number,
	Lamp: PointLight,
}

local LobbySystem = {}
local ctx: { launch: ({ Player }, string) -> () }
local rooms: { Room } = {}
local folder: Folder
local home: Instance
local visible = true

-- 방 자리 (캠프 중심 기준) 와 방마다의 색
local SPOTS = {
	{ Offset = Vector3.new(-28, 0, -10), Color = Color3.fromRGB(200, 60, 50), Name = "붉은" },
	{ Offset = Vector3.new(-28, 0, 10), Color = Color3.fromRGB(70, 110, 210), Name = "푸른" },
	{ Offset = Vector3.new(28, 0, -10), Color = Color3.fromRGB(215, 175, 60), Name = "누런" },
	{ Offset = Vector3.new(28, 0, 10), Color = Color3.fromRGB(215, 215, 205), Name = "흰" },
}

local function groundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -140, 0), params)
	return if hit then hit.Position.Y else 0
end

-- 판자 양면에 큰 글씨
local function signText(board: BasePart, text: string, color: Color3)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.LightInfluence = 0.4
		sg.Brightness = 2
		sg.PixelsPerStud = 40
		sg.Parent = board
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.3
		t.Parent = sg
	end
end

local function buildRoom(parent: Instance, index: number, spot: any): Room
	local pos = M.CampCenter + spot.Offset
	local center = Vector3.new(pos.X, groundY(pos.X, pos.Z), pos.Z)
	local camp = Vector3.new(M.CampCenter.X, center.Y, M.CampCenter.Z)
	-- 입구가 모닥불 쪽 옆면(X 방향)을 보게
	local front = Vector3.new(if camp.X > center.X then 1 else -1, 0, 0)
	local frame = CFrame.lookAt(center, center + front)
	local half = L.RoomSize / 2
	local color = spot.Color :: Color3
	local model = Instance.new("Model")
	model.Name = "Room" .. index
	model.Parent = parent

	local function part(props: { [string]: any }): Part
		props.Parent = model
		return Util.part(props)
	end

	-- 바닥: 방 색 테두리 천 위에 멍석 (얇고 충돌 없음)
	part({
		Name = "Border",
		Size = Vector3.new(L.RoomSize, 0.1, L.RoomSize),
		CFrame = frame * CFrame.new(0, 0.06, 0),
		Color = color,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CastShadow = false,
	})
	part({
		Name = "Mat",
		Size = Vector3.new(L.RoomSize - 1.6, 0.1, L.RoomSize - 1.6),
		CFrame = frame * CFrame.new(0, 0.1, 0),
		Color = STRAW,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CastShadow = false,
	})
	-- 네 귀퉁이 말뚝
	for _, x in { -half, half } do
		for _, z in { -half, half } do
			part({ Name = "Post", Size = Vector3.new(0.6, 4.6, 0.6), CFrame = frame * CFrame.new(x, 2.3, z), Color = WOOD, Material = Enum.Material.Wood })
		end
	end
	-- 금줄: 뒤와 양옆을 막음 (입구만 열림). 허리 높이라 넘어갈 수 없고 발에 걸리지도 않음
	local function rope(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		part({
			Name = "Rope",
			Size = Vector3.new(0.22, 0.22, len),
			CFrame = frame * CFrame.lookAt(a, b) * CFrame.new(0, 0, -len / 2),
			Color = STRAW,
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		-- 보이지 않는 벽 (줄 아래로 기어들지 못하게)
		part({
			Name = "RopeBlock",
			Size = Vector3.new(0.4, 5, len),
			CFrame = frame * CFrame.lookAt(a, b) * CFrame.new(0, -0.3, -len / 2),
			Transparency = 1,
			CanQuery = false,
		})
		-- 줄에 매단 방 색 천 조각
		for i = 1, 3 do
			local p = a:Lerp(b, i / 4)
			part({
				Name = "Cloth",
				Size = Vector3.new(0.45, 1.1, 0.05),
				CFrame = frame * CFrame.new(p - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, if math.abs(a.X - b.X) < 0.1 then math.rad(90) else 0, 0),
				Color = if i % 2 == 0 then Color3.fromRGB(214, 206, 188) else color,
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	local h = 2.8
	rope(Vector3.new(-half, h, half), Vector3.new(half, h, half)) -- 뒤
	rope(Vector3.new(-half, h, -half), Vector3.new(-half, h, half)) -- 왼쪽
	rope(Vector3.new(half, h, -half), Vector3.new(half, h, half)) -- 오른쪽
	-- 입구: 높은 문기둥 둘과 가로대, 그 위에 큰 숫자 판자
	for _, x in { -half, half } do
		part({ Name = "GatePost", Size = Vector3.new(0.7, 9, 0.7), CFrame = frame * CFrame.new(x, 4.5, -half), Color = WOOD, Material = Enum.Material.Wood })
	end
	part({
		Name = "GateBeam",
		Size = Vector3.new(L.RoomSize + 1.6, 0.6, 0.6),
		CFrame = frame * CFrame.new(0, 8.4, -half),
		Color = WOOD,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	local board = part({
		Name = "NumberBoard",
		Size = Vector3.new(4.2, 3.2, 0.3),
		CFrame = frame * CFrame.new(0, 10.3, -half),
		Color = Color3.fromRGB(34, 28, 22),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	signText(board, tostring(index), color)
	-- 입구 옆에 매단 방 색 등
	local lamp = part({
		Name = "Lamp",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.3, 1.3, 1.3),
		CFrame = frame * CFrame.new(half - 1.2, 7.4, -half),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		CanQuery = false,
	})
	lamp.CastShadow = false
	local light = Util.pointLight(lamp, color, 20, 1)
	-- 방 한가운데 위에 매단 큰 등: 입구 가로대에서 뒤쪽 기둥까지 걸친 들보에 달려 방 안을 환하게 비춤
	part({ Name = "BackPost", Size = Vector3.new(0.7, 8.7, 0.7), CFrame = frame * CFrame.new(0, 4.35, half), Color = WOOD, Material = Enum.Material.Wood })
	part({
		Name = "Ridge",
		Size = Vector3.new(0.5, 0.5, L.RoomSize + 0.8),
		CFrame = frame * CFrame.new(0, 8.4, 0),
		Color = WOOD,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	part({
		Name = "Cord",
		Size = Vector3.new(0.1, 0.9, 0.1),
		CFrame = frame * CFrame.new(0, 7.7, 0),
		Color = Color3.fromRGB(30, 26, 22),
		CanCollide = false,
		CastShadow = false,
	})
	local ceilingLamp = part({
		Name = "CeilingLamp",
		Size = Vector3.new(1.5, 1.2, 1.5),
		CFrame = frame * CFrame.new(0, 6.7, 0),
		Color = Color3.fromRGB(255, 214, 150),
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
		CanQuery = false,
	})
	ceilingLamp.CastShadow = false
	local down = Instance.new("SpotLight")
	down.Face = Enum.NormalId.Bottom
	down.Angle = 120
	down.Range = L.LampRange
	down.Brightness = L.LampBrightness
	down.Color = Color3.fromRGB(255, 205, 140)
	down.Shadows = true
	down.Parent = ceilingLamp
	Util.pointLight(ceilingLamp, Color3.fromRGB(255, 205, 140), L.LampRange, L.LampBrightness * 0.35)

	-- 방 안쪽 위에 뜨는 상태 글씨
	local anchor =
		part({ Name = "LabelAnchor", Size = Vector3.one, CFrame = frame * CFrame.new(0, 5.5, 0), Transparency = 1, CanCollide = false, CanQuery = false })
	local label = Util.billboard(anchor, "", 0, UDim2.fromOffset(380, 84))

	return {
		Index = index,
		Frame = frame,
		Label = label,
		Members = {},
		Size = 0,
		Difficulty = Config.Difficulty.Default,
		Timer = 0,
		Counting = false,
		LockedUntil = 0,
		Lamp = light,
	}
end

local function inside(room: Room, player: Player): boolean
	if PlayerState.getStatus(player) ~= "Lobby" then
		return false
	end
	local root = PlayerState.getRoot(player)
	if not root then
		return false
	end
	local p = room.Frame:PointToObjectSpace(root.Position)
	local half = L.RoomSize / 2 - 0.3
	return math.abs(p.X) <= half and math.abs(p.Z) <= half and math.abs(p.Y) < 9
end

local function publish(player: Player, room: Room?, leader: boolean)
	player:SetAttribute("Room", if room then room.Index else 0)
	player:SetAttribute("RoomLeader", leader)
	player:SetAttribute("RoomSize", if room then room.Size else 0)
	player:SetAttribute("RoomDifficulty", if room then room.Difficulty else "")
end

local function update(room: Room, dt: number)
	local now = os.clock()
	if now < room.LockedUntil then
		room.Label.Text = string.format("%d번 방\n출발 중...", room.Index)
		return
	end
	-- 나간 사람을 빼고, 새로 들어온 사람을 순서대로 넣음. 정한 인원이 차면 더 못 들어옴
	for i = #room.Members, 1, -1 do
		local p = room.Members[i]
		if not p.Parent or not inside(room, p) then
			table.remove(room.Members, i)
			if p.Parent then
				publish(p, nil, false)
			end
		end
	end
	local capacity = if room.Size > 0 then room.Size else L.MaxPlayers
	for _, p in Players:GetPlayers() do
		if not table.find(room.Members, p) and inside(room, p) then
			if #room.Members < capacity then
				table.insert(room.Members, p)
			elseif p:GetAttribute("RoomFullNotice") ~= room.Index then
				p:SetAttribute("RoomFullNotice", room.Index)
				Net.notify(p, string.format("%d번 방은 인원이 다 찼습니다.", room.Index), 3)
			end
		end
	end
	local n = #room.Members
	room.Lamp.Brightness = if n > 0 then 2.2 else 1
	if n == 0 then
		room.Size = 0
		room.Counting = false
		room.Difficulty = Config.Difficulty.Default
		room.Label.Text = string.format("%d번 방\n비어 있음 · 먼저 들어온 사람이 인원과 난이도를 정합니다", room.Index)
		return
	end
	for i, p in room.Members do
		publish(p, room, i == 1)
	end
	local leader = room.Members[1]
	local levelName = Config.Difficulty.Levels[room.Difficulty].Name
	if room.Size == 0 then
		room.Counting = false
		room.Label.Text = string.format("%d번 방\n%s님이 인원과 난이도를 정하는 중...", room.Index, leader.DisplayName)
		return
	end
	if n < room.Size then
		room.Counting = false
		room.Label.Text = string.format("%d번 방 · %d인 · %s\n%d / %d명 — 모이는 중", room.Index, room.Size, levelName, n, room.Size)
		return
	end
	-- 인원이 다 모임: 초읽기
	if not room.Counting then
		room.Counting = true
		room.Timer = L.Countdown
	end
	room.Timer -= dt
	room.Label.Text = string.format("%d번 방 · %d인 · %s\n%d초 뒤 출발", room.Index, room.Size, levelName, math.max(0, math.ceil(room.Timer)))
	if room.Timer <= 0 then
		local party = table.clone(room.Members)
		local difficulty = room.Difficulty
		for _, p in party do
			publish(p, nil, false)
		end
		table.clear(room.Members)
		room.Size = 0
		room.Counting = false
		room.LockedUntil = now + 6
		task.spawn(ctx.launch, party, difficulty)
	end
end

-- 게임이 이 서버에서 진행되는 동안에는 방·울타리를 통째로 치움 (끝나면 다시 놓음)
-- 캠프의 나무 게시판: 어떤 게임인지 적어 둠. 위에 등을 달아 어두워도 읽힘
local function buildGuideBoard(parent: Instance)
	local g = L.Guide
	local at = M.CampCenter + g.Offset
	local base = Vector3.new(at.X, groundY(at.X, at.Z), at.Z)
	local frame = CFrame.lookAt(base, Vector3.new(M.CampCenter.X, base.Y, M.CampCenter.Z))
	local model = Instance.new("Model")
	model.Name = "GuideBoard"
	model.Parent = parent
	local function part(props: { [string]: any }): Part
		props.Parent = model
		return Util.part(props)
	end
	-- 땅에 박은 기둥 두 개에 큰 판자를 건 표지판. 기둥이 판자 위아래로 조금씩 나와 있음
	for _, x in { -6.9, 6.9 } do
		part({ Name = "Post", Size = Vector3.new(0.7, 12.4, 0.7), CFrame = frame * CFrame.new(x, 6.2, 0.1), Color = WOOD, Material = Enum.Material.Wood })
	end
	local board = part({
		Name = "Board",
		Size = Vector3.new(13, 9, 0.3),
		CFrame = frame * CFrame.new(0, 6.6, -0.2),
		Color = Color3.fromRGB(104, 84, 60),
		Material = Enum.Material.WoodPlanks,
	})
	-- 판자 위로 내민 등 (글씨를 비춤)
	part({ Name = "LampArm", Size = Vector3.new(0.25, 0.25, 2.2), CFrame = frame * CFrame.new(0, 11.9, -1), Color = WOOD, Material = Enum.Material.Wood })
	local lamp = part({
		Name = "Lamp",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.7, 0.7, 0.7),
		CFrame = frame * CFrame.new(0, 11.5, -2),
		Color = Color3.fromRGB(255, 205, 140),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	Util.pointLight(lamp, Color3.fromRGB(255, 200, 135), 22, 1.8)

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.15
	sg.Brightness = 1.8
	sg.Parent = board
	local function text(y: number, height: number, str: string, size: number, color: Color3, font: Enum.Font)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = UDim2.fromOffset(20, y)
		t.Size = UDim2.new(1, -40, 0, height)
		t.Text = str
		t.TextSize = size
		t.TextWrapped = true
		t.Font = font
		t.TextColor3 = color
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextYAlignment = Enum.TextYAlignment.Top
		t.Parent = sg
	end
	local INK = Color3.fromRGB(20, 14, 10)
	text(12, 48, g.Title, 40, INK, Enum.Font.GothamBold)
	local y = 66
	for i, line in g.Lines do
		text(y, 68, string.format("%d.  %s", i, line), 26, INK, Enum.Font.GothamBold)
		y += 68
	end
	text(y + 6, 80, g.Hint, 27, Color3.fromRGB(150, 16, 16), Enum.Font.GothamBold)
end

function LobbySystem.setVisible(on: boolean)
	if visible == on then
		return
	end
	visible = on
	folder.Parent = if on then home else nil
	if not on then
		for _, room in rooms do
			for _, p in room.Members do
				if p.Parent then
					publish(p, nil, false)
				end
			end
			table.clear(room.Members)
			room.Size = 0
			room.Counting = false
		end
	end
end

function LobbySystem.init(map: any, context: typeof(ctx))
	ctx = context
	folder = Instance.new("Folder")
	folder.Name = "LobbyRooms"
	home = map.Folder
	folder.Parent = home
	for i = 1, math.min(L.Rooms, #SPOTS) do
		table.insert(rooms, buildRoom(folder, i, SPOTS[i]))
	end

	buildGuideBoard(folder)

	-- 로비 울타리: 캠프와 방들을 두른 금줄. 로비에서는 이 밖(호수·숲)으로 나갈 수 없음
	local fence = Instance.new("Model")
	fence.Name = "LobbyFence"
	fence.Parent = folder
	local segments = 28
	local radius = L.BoundaryRadius
	local function ringPoint(i: number): Vector3
		local a = i / segments * math.pi * 2
		local x, z = M.CampCenter.X + math.cos(a) * radius, M.CampCenter.Z + math.sin(a) * radius
		return Vector3.new(x, groundY(x, z), z)
	end
	for i = 1, segments do
		local a, b = ringPoint(i), ringPoint(i + 1)
		local len = (b - a).Magnitude
		Util.part({
			Name = "FencePost",
			Size = Vector3.new(0.5, 4.2, 0.5),
			Position = a + Vector3.new(0, 2.1, 0),
			Color = WOOD,
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = fence,
		})
		Util.segment(
			a + Vector3.new(0, 3.2, 0),
			b + Vector3.new(0, 3.2, 0),
			0.2,
			{ Name = "FenceRope", Color = STRAW, Material = Enum.Material.Fabric, CanCollide = false, Parent = fence }
		)
		Util.segment(
			a + Vector3.new(0, 1.7, 0),
			b + Vector3.new(0, 1.7, 0),
			0.2,
			{ Name = "FenceRope", Color = STRAW, Material = Enum.Material.Fabric, CanCollide = false, Parent = fence }
		)
		-- 줄에 매단 흰 종이
		local mid = a:Lerp(b, 0.5)
		Util.part({
			Name = "FencePaper",
			Size = Vector3.new(0.5, 1, 0.05),
			CFrame = CFrame.lookAt(mid + Vector3.new(0, 2.6, 0), Vector3.new(M.CampCenter.X, mid.Y + 2.6, M.CampCenter.Z)),
			Color = Color3.fromRGB(214, 206, 188),
			Material = Enum.Material.Fabric,
			CanCollide = false,
			CastShadow = false,
			Parent = fence,
		})
		-- 보이지 않는 벽: 로비에 있는 사람만 막음 (충돌 그룹)
		local wall = Util.part({
			Name = "FenceWall",
			Size = Vector3.new(1.5, 60, len + 1),
			CFrame = CFrame.lookAt((a + b) / 2 + Vector3.new(0, 20, 0), Vector3.new(b.X, (a.Y + b.Y) / 2 + 20, b.Z)),
			Transparency = 1,
			CanQuery = false,
			CastShadow = false,
			Parent = fence,
		})
		wall.CollisionGroup = "LobbyWall"
	end

	-- 방장이 인원을 정함 (다시 정할 수도 있음). 이미 들어와 있는 사람보다 적게 정하면 늦게 온 사람이 빠짐
	Net.on("RoomSize", function(player: Player, data: any)
		local size = if type(data) == "table" then data.Size else nil
		if type(size) ~= "number" or size ~= math.floor(size) or size < 1 or size > L.MaxPlayers then
			return
		end
		local difficulty = data.Difficulty
		if type(difficulty) ~= "string" or not Config.Difficulty.Levels[difficulty] then
			difficulty = Config.Difficulty.Default
		end
		for _, room in rooms do
			if room.Members[1] == player and os.clock() >= room.LockedUntil then
				room.Size = size
				room.Difficulty = difficulty
				room.Counting = false
				while #room.Members > size do
					local out = table.remove(room.Members) :: Player
					publish(out, nil, false)
					Net.notify(
						out,
						string.format("%d번 방이 %d인 방으로 정해져 자리가 없습니다. 다른 방으로 가세요.", room.Index, size),
						4
					)
				end
				for i, p in room.Members do
					publish(p, room, i == 1)
				end
			end
		end
	end)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.25)
			local now = os.clock()
			if visible then
				for _, room in rooms do
					update(room, now - last)
				end
			end
			last = now
		end
	end)
end

return LobbySystem
