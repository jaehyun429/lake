-- 로비의 방(멍석): 캠프 모닥불 둘레에 깔린 자리. 같은 자리에 올라선 사람들이 한 팀이 되어 함께 출발.
-- 초읽기가 끝나면 ctx.launch(그 자리의 사람들) 을 부름 (RoundManager 가 전용 서버로 보내거나 이 서버에서 시작).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local PlayerState = require(script.Parent.PlayerState)
local Util = require(script.Parent.Util)

local L = Config.Lobby
local M = Config.Map

type Room = {
	Index: number,
	Center: Vector3,
	Label: TextLabel,
	Members: { Player },
	Timer: number,
	LockedUntil: number,
	Lights: { PointLight },
}

local LobbySystem = {}
local ctx: { launch: ({ Player }) -> () }
local rooms: { Room } = {}

-- 모닥불 둘레 자리 (길이 지나는 앞뒤는 비움)
local OFFSETS = {
	Vector3.new(-19, 0, 1),
	Vector3.new(19, 0, 1),
	Vector3.new(-14, 0, 14),
	Vector3.new(14, 0, 14),
	Vector3.new(-14, 0, -12),
	Vector3.new(14, 0, -12),
}

local function groundY(x: number, z: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -140, 0), params)
	return if hit then hit.Position.Y else 0
end

local function buildRoom(folder: Folder, index: number, pos: Vector3): Room
	local y = groundY(pos.X, pos.Z)
	local center = Vector3.new(pos.X, y, pos.Z)
	-- 멍석: 얇고 충돌 없음 (걸려 넘어지지 않게)
	local mat = Util.part({
		Name = "Mat" .. index,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.16, L.PadRadius * 2, L.PadRadius * 2),
		CFrame = CFrame.new(center + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(112, 96, 60),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CastShadow = false,
		Parent = folder,
	})
	-- 가장자리 촛불 넷: 사람이 올라서면 밝아짐
	local lights = {}
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2 + math.pi / 4
		local cp = center + Vector3.new(math.cos(a) * (L.PadRadius - 0.4), 0.45, math.sin(a) * (L.PadRadius - 0.4))
		local candle = Util.part({
			Name = "Candle",
			Size = Vector3.new(0.3, 0.7, 0.3),
			Position = cp,
			Color = Color3.fromRGB(205, 195, 165),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Parent = folder,
		})
		table.insert(lights, Util.pointLight(candle, Color3.fromRGB(255, 180, 110), 9, 0.4))
	end
	local label = Util.billboard(mat, "", 6, UDim2.fromOffset(360, 80))
	return { Index = index, Center = center, Label = label, Members = {}, Timer = 0, LockedUntil = 0, Lights = lights }
end

local function onMat(room: Room, player: Player): boolean
	if PlayerState.getStatus(player) ~= "Lobby" then
		return false
	end
	local root = PlayerState.getRoot(player)
	if not root then
		return false
	end
	local d = root.Position - room.Center
	return Vector3.new(d.X, 0, d.Z).Magnitude <= L.PadRadius and math.abs(d.Y) < 8
end

local function update(room: Room, dt: number)
	local now = os.clock()
	if now < room.LockedUntil then
		room.Label.Text = string.format("방 %d\n출발 중...", room.Index)
		return
	end
	-- 먼저 올라온 순서를 지키며 자리를 채움. 정원이 차면 뒤에 온 사람은 들어가지 못함
	local before = #room.Members
	for i = #room.Members, 1, -1 do
		if not room.Members[i].Parent or not onMat(room, room.Members[i]) then
			table.remove(room.Members, i)
		end
	end
	for _, p in Players:GetPlayers() do
		if #room.Members >= L.MaxPlayers then
			break
		end
		if not table.find(room.Members, p) and onMat(room, p) then
			table.insert(room.Members, p)
		end
	end
	local n = #room.Members
	for _, light in room.Lights do
		light.Brightness = if n > 0 then 1.3 else 0.4
	end
	if n == 0 then
		room.Timer = 0
		room.Label.Text = string.format("방 %d\n올라서면 함께 출발 (최대 %d명)", room.Index, L.MaxPlayers)
		return
	end
	if before == 0 then
		room.Timer = L.Countdown
	elseif n > before then
		-- 누가 더 오면 조금 기다려 줌
		room.Timer = math.max(room.Timer, L.JoinGrace)
	end
	room.Timer -= dt
	room.Label.Text = string.format("방 %d  —  %d / %d명\n%d초 뒤 출발", room.Index, n, L.MaxPlayers, math.max(0, math.ceil(room.Timer)))
	if room.Timer <= 0 then
		local party = table.clone(room.Members)
		table.clear(room.Members)
		room.Timer = 0
		room.LockedUntil = now + 6
		task.spawn(ctx.launch, party)
	end
end

function LobbySystem.init(map: any, context: typeof(ctx))
	ctx = context
	local folder = Instance.new("Folder")
	folder.Name = "LobbyRooms"
	folder.Parent = map.Folder
	for i = 1, math.min(L.Rooms, #OFFSETS) do
		table.insert(rooms, buildRoom(folder, i, M.CampCenter + OFFSETS[i]))
	end
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for _, room in rooms do
				update(room, now - last)
			end
			last = now
		end
	end)
end

return LobbySystem
