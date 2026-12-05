-- 숨는 초가집: 문의 단추로 들어가 숨고, 다시 눌러 나옴. 한 집에 한 명.
-- 귀신이 보는 앞에서 들어가면(GhostSystem.onHide 가 판정) 귀신이 문을 부수고 끌어냄. 문이 부서진 집은 그 판에 다시 못 씀.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local HutBuilder = require(script.Parent.HutBuilder)
local AntiCheat = require(script.Parent.AntiCheat)

local OPEN = -math.rad(100) -- 안쪽으로 열림
local BROKEN = -math.rad(118)

type Hut = HutBuilder.Hut
type Door = {
	Angle: number,
	Goal: number,
	Shake: number,
	Broken: boolean,
	Locked: boolean, -- 귀신이 문을 부수는 중: 나갈 수 없음
	CloseAt: number?,
}

local HutSystem = {}
local huts: { Hut } = {}
local doors: { [Hut]: Door } = {}
local occupant: { [Hut]: Player } = {}
local hiding: { [Player]: Hut } = {}
local lastUse: { [Player]: number } = {}
local ctx: {
	isPlaying: () -> boolean,
	onHide: (Player) -> boolean, -- 귀신이 들어가는 것을 봤으면 true
	onLeave: (Player) -> (),
}

local function swing(hut: Hut)
	local door = doors[hut]
	if door.Broken then
		return
	end
	door.Goal = OPEN
	door.CloseAt = os.clock() + 0.5
	Util.playAt(hut.DoorPos + Vector3.new(0, 3, 0), Config.Sounds.DoorCreak, 0.6, 1)
end

local function clear(player: Player)
	local hut = hiding[player]
	if not hut then
		return
	end
	hiding[player] = nil
	if occupant[hut] == player then
		occupant[hut] = nil
	end
	player:SetAttribute("Hiding", nil)
	if not doors[hut].Broken then
		hut.Prompt.ActionText = "숨기"
	end
end

local function enter(player: Player, hut: Hut)
	local door = doors[hut]
	local root, hum = PlayerState.getRoot(player)
	if not root or not hum or not ctx.isPlaying() or not PlayerState.isAlive(player) then
		return
	end
	if door.Broken then
		Net.notify(player, "문이 부서져 더는 숨을 수 없다.", 3)
		return
	end
	if occupant[hut] then
		Net.notify(player, "누군가 이미 안에 숨어 있다.", 3)
		return
	end
	-- 들어가기 직전의 자리에서 귀신이 봤는지 판정
	local spotted = ctx.onHide(player)
	occupant[hut] = player
	hiding[player] = hut
	player:SetAttribute("Hiding", hut.Index)
	hut.Prompt.ActionText = "나가기"
	-- 안에서는 걸어 다닐 수 있음 (벽과 닫힌 문이 막고 있어 밖으로는 단추로만 나감)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = hut.Inside
	AntiCheat.allow(player) -- 서버가 옮긴 것
	swing(hut)
	if spotted then
		Net.notify(player, "귀신이 들어가는 것을 봤다! 문이 버티지 못한다...", 4)
	elseif player:GetAttribute("LanternOn") == true then
		Net.notify(player, "랜턴 불빛이 문틈으로 새어 나간다. 랜턴을 꺼라!", 4)
	else
		Net.notify(player, "숨었다. 랜턴을 끄고 숨을 죽여라.", 3)
	end
end

-- 밖으로 내보냄. force = 잠겨 있어도, 문이 부서졌어도 내보냄 (판이 끝났을 때 등)
function HutSystem.exit(player: Player, force: boolean?)
	local hut = hiding[player]
	if not hut then
		return
	end
	if doors[hut].Locked and not force then
		Net.notify(player, "문이 덜컹거린다... 나갈 수 없다!", 2)
		return
	end
	clear(player)
	ctx.onLeave(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.CFrame = hut.Out
		root.Anchored = false
		AntiCheat.allow(player) -- 서버가 옮긴 것
	end
	swing(hut)
end

-- 그 사람이 숨어 있는 집 (없으면 nil)
function HutSystem.hutOf(player: Player): Hut?
	return hiding[player]
end

-- 귀신이 문을 부수는 동안 못 나가게 잠금
function HutSystem.lock(hut: Hut, on: boolean)
	doors[hut].Locked = on
end

-- 문이 덜컹거림 (strength 0~1)
function HutSystem.knock(hut: Hut, strength: number)
	local door = doors[hut]
	door.Shake = math.max(door.Shake, 0.5 + strength)
	local bangs = Config.Sounds.DoorBangs
	local id = if strength < 0.3 then Config.Sounds.DoorRattle else bangs[math.random(#bangs)]
	Util.playAt(hut.DoorPos + Vector3.new(0, 3, 0), id, 0.6 + strength * 0.4, 1 - strength * 0.12)
end

-- 문이 부서져 안으로 젖혀짐. 이 판에는 다시 못 씀
function HutSystem.breakDoor(hut: Hut)
	local door = doors[hut]
	door.Broken = true
	door.Locked = false
	door.Goal = BROKEN
	door.CloseAt = nil
	door.Shake = 1.5
	hut.Prompt.Enabled = false
	Util.playAt(hut.DoorPos + Vector3.new(0, 3, 0), Config.Sounds.DoorBreak, 1, 1)
end

-- 귀신이 끌어낸 사람: 자리는 귀신이 옮기므로 숨은 상태만 지움
function HutSystem.release(player: Player)
	clear(player)
end

function HutSystem.resetAll()
	for _, player in Players:GetPlayers() do
		if hiding[player] then
			HutSystem.exit(player, true)
		end
	end
	for _, hut in huts do
		local door = doors[hut]
		door.Broken = false
		door.Locked = false
		door.Goal = 0
		door.Angle = 0
		door.Shake = 0
		door.CloseAt = nil
		hut.Prompt.Enabled = true
		hut.Prompt.ActionText = "숨기"
		HutBuilder.setDoor(hut, 0, 0)
	end
end

function HutSystem.update(dt: number)
	local now = os.clock()
	for _, hut in huts do
		local door = doors[hut]
		if door.CloseAt and now >= door.CloseAt then
			door.CloseAt = nil
			if not door.Broken then
				door.Goal = 0
			end
		end
		local moving = door.Angle ~= door.Goal
		if moving or door.Shake > 0 then
			local speed = if door.Broken then 9 else 5
			door.Angle += math.clamp(door.Goal - door.Angle, -dt * speed, dt * speed)
			door.Shake = math.max(0, door.Shake - dt * 3.5)
			HutBuilder.setDoor(hut, door.Angle, door.Shake)
		end
	end
	-- 숨어 있던 사람이 쓰러지거나 캐릭터가 사라지면 자리를 비움
	for player, hut in hiding do
		local root = PlayerState.getRoot(player)
		local gone = not root or not player.Parent or not PlayerState.isAlive(player)
		if root and not gone then
			-- 어쩌다 벽 밖으로 빠져나왔으면 숨은 것으로 치지 않음
			local l = hut.Frame:PointToObjectSpace(root.Position)
			gone = math.abs(l.X) > hut.HalfW + 1 or math.abs(l.Z) > hut.HalfD + 1
		end
		if gone then
			clear(player)
			ctx.onLeave(player)
		end
	end
end

function HutSystem.init(map: any, context: typeof(ctx))
	ctx = context
	huts = map.Huts or {}
	for _, hut in huts do
		doors[hut] = { Angle = 0, Goal = 0, Shake = 0, Broken = false, Locked = false }
		hut.Prompt.Triggered:Connect(function(player: Player)
			local now = os.clock()
			if now - (lastUse[player] or 0) < 0.8 then
				return
			end
			lastUse[player] = now
			if hiding[player] == hut then
				HutSystem.exit(player)
			elseif not hiding[player] then
				enter(player, hut)
			end
		end)
	end
	Players.PlayerRemoving:Connect(function(player)
		clear(player)
		lastUse[player] = nil
	end)
end

return HutSystem
