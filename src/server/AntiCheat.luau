-- 이동 핵 검사 (속도·순간이동·비행). Roblox 는 캐릭터 이동을 각자의 컴퓨터가 정하므로, 서버가 위치를 주기적으로 보고
-- 낼 수 있는 속도보다 훨씬 멀리 움직였으면 원래 자리로 되돌림. 여러 번 걸리면 그 판의 기록을 명예의 전당에서 뺌.
-- 렉으로 위치가 한꺼번에 몰려 오는 경우를 봐주려고, 못 쓴 이동 거리를 몇 초 치까지 모아 둠 (Config.AntiCheat.Burst).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("DeadLake"):WaitForChild("Shared")
local Config = require(shared:WaitForChild("Config"))
local PlayerState = require(script.Parent.PlayerState)

local C = Config.AntiCheat
local AntiCheat = {}

type Track = {
	Root: BasePart?,
	Good: CFrame?, -- 마지막으로 정상이라고 본 자리 (걸리면 여기로 되돌림)
	Budget: number, -- 지금까지 모아 둔, 움직여도 되는 거리 (스터드)
	Grace: number, -- 남은 유예 시간 (초). 막 세워졌거나 서버가 옮긴 직후
	Strikes: number,
	Ground: CFrame?, -- 마지막으로 땅 가까이에 있던 자리 (비행으로 걸리면 여기로 되돌림)
	Air: number, -- 계속 떠 있던 시간 (초)
}

local tracks: { [Player]: Track } = {}
local elapsed = 0

local function trackOf(player: Player): Track
	local t = tracks[player]
	if not t then
		t = { Budget = 0, Grace = C.Grace, Strikes = 0, Air = 0 }
		tracks[player] = t
	end
	return t
end

-- 서버가 일부러 옮겼을 때(세우기, 부활 등) 불러서 잠깐 검사를 쉼
function AntiCheat.allow(player: Player, seconds: number?)
	local t = trackOf(player)
	t.Good = nil
	t.Grace = math.max(t.Grace, seconds or C.Grace)
end

-- 새 판이 시작될 때: 걸린 횟수와 기록 제외 표시를 지움
function AntiCheat.resetRun(player: Player)
	local t = trackOf(player)
	t.Strikes = 0
	t.Good = nil
	t.Grace = C.Grace
	player:SetAttribute("RecordVoid", false)
end

local function strike(player: Player, t: Track, root: BasePart, back: CFrame, what: string)
	t.Strikes += 1
	warn(string.format("[DeadLake] 이동 검사(%s): %s, %d번째", what, player.Name, t.Strikes))
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = back
	t.Good = back
	t.Budget = 0
	t.Air = 0
	t.Grace = 0.5
	if t.Strikes >= C.VoidStrikes and player:GetAttribute("RecordVoid") ~= true then
		player:SetAttribute("RecordVoid", true) -- 이번 판의 탈출 기록은 명예의 전당에 올리지 않음
	end
end

-- 발밑 가까이에 땅이나 물, 구조물이 있는가
local function nearGround(player: Player, root: BasePart): boolean
	-- 호수에서 헤엄치는 중: 물속에서는 바닥이 멀 수 있으므로 수면 높이 근처면 땅에 있는 것으로 침
	local M = Config.Map
	local p = root.Position
	local fromLake = Vector3.new(p.X - M.LakeCenter.X, 0, p.Z - M.LakeCenter.Z).Magnitude
	if p.Y <= M.WaterLevel + 5 and fromLake <= M.LakeRadius + M.BeachWidth + 6 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	params.IgnoreWater = false
	return workspace:Raycast(root.Position, Vector3.new(0, -C.FlyHeight, 0), params) ~= nil
end

local function check(player: Player, dt: number)
	local t = trackOf(player)
	local root, hum = PlayerState.getRoot(player)
	-- 살아서 돌아다니는 사람만 봄. 붙잡혀 고정돼 있거나(서버가 옮김) 관리자 모드면 건너뜀
	if not root or not hum or hum.Health <= 0 or PlayerState.getStatus(player) ~= "Alive" or root.Anchored or PlayerState.isAdmin(player) then
		t.Good = nil
		t.Ground = nil
		t.Air = 0
		t.Grace = C.Grace
		return
	end
	if root ~= t.Root then
		t.Root = root
		t.Good = nil
		t.Ground = nil
		t.Air = 0
		t.Grace = C.Grace
	end
	local speed = Config.Player.SprintSpeed * C.SpeedSlack
	local cap = speed * C.Burst
	if t.Grace > 0 or not t.Good then
		t.Grace = math.max(0, t.Grace - dt)
		t.Good = root.CFrame
		t.Budget = cap
		return
	end
	t.Budget = math.min(cap, t.Budget + speed * dt)
	local good = t.Good :: CFrame
	local moved = Vector3.new(root.Position.X - good.Position.X, 0, root.Position.Z - good.Position.Z).Magnitude
	if moved > t.Budget + C.Slack then
		strike(player, t, root, good, string.format("speed %.0f studs", moved))
		return
	end
	t.Budget = math.max(0, t.Budget - moved)
	t.Good = root.CFrame
	-- 비행: 발밑에 아무것도 없는 채로 오래 떠 있음
	if nearGround(player, root) then
		t.Ground = root.CFrame
		t.Air = 0
	else
		t.Air += dt
		if t.Air >= C.FlyTime and t.Ground then
			strike(player, t, root, t.Ground :: CFrame, "fly")
		end
	end
end

function AntiCheat.update(dt: number)
	if not C.Enabled then
		return
	end
	elapsed += dt
	if elapsed < C.Interval then
		return
	end
	local step = elapsed
	elapsed = 0
	for _, player in Players:GetPlayers() do
		check(player, step)
	end
end

function AntiCheat.init()
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
	end)
end

return AntiCheat
