-- 숨는 나무 상자: 앞의 단추로 들어가 숨고, 다시 눌러 나옴. 한 상자에 한 명.
-- 귀신이 보는 앞에서 숨으면(GhostSystem.onHide 가 판정) 귀신이 틈으로 얼굴을 들이밀고 앞판을 뜯어내 끌어냄. 부서진 상자는 그 판에 다시 못 씀.
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local HutBuilder = require(script.Parent.HutBuilder)
local AntiCheat = require(script.Parent.AntiCheat)
local LanternSystem = require(script.Parent.LanternSystem)

type Hut = HutBuilder.Hut
type Door = {
	Shake: number,
	Lift: number, -- 뚜껑이 들린 정도 (0 닫힘 ~ 1). 안에 사람이 있으면 들림
	Broken: boolean, -- 앞판이 뜯겨 나감
	Locked: boolean, -- 귀신이 앞판을 뜯는 중: 나갈 수 없음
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
	isFrenzy: () -> boolean, -- 귀신이 폭주 중 (숨어도 소용없음)
}

local function swing(hut: Hut)
	local door = doors[hut]
	if door.Broken then
		return
	end
	door.Shake = math.max(door.Shake, 0.5) -- 드나들 때 널이 덜컹거림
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
	player:SetAttribute("HideLook", nil)
	LanternSystem.stow(player, false) -- 내려놓았던 랜턴을 다시 듦 (꺼진 채)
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
		Net.notify(player, "상자가 부서져 더는 숨을 수 없다.", 3)
		return
	end
	if occupant[hut] then
		Net.notify(player, "누군가 이미 안에 숨어 있다.", 3)
		return
	end
	-- 들어가기 직전의 자리에서 귀신이 봤는지 판정
	local spotted = ctx.onHide(player)
	LanternSystem.stow(player, true) -- 상자 안에서는 랜턴을 들 수 없음: 끄고 내려놓음
	occupant[hut] = player
	hiding[player] = hut
	player:SetAttribute("Hiding", hut.Index)
	player:SetAttribute("HideLook", hut.WindowPos) -- 숨는 순간 내 화면의 시점을 뚜껑 틈 쪽으로 돌려 줌 (클라이언트, 처음 한 번만)
	hut.Prompt.ActionText = "나가기"
	-- 상자 안에 눕혀 고정 (고개는 돌릴 수 있음)
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	hum.PlatformStand = true
	root.CFrame = hut.Inside
	swing(hut)
	if ctx.isFrenzy() then
		Net.notify(player, "폭주한 귀신에게는 숨어도 소용없다! 호수 가운데 버드나무에 배냇저고리를 묶어야 한다!", 6)
	elseif spotted then
		Net.notify(player, "귀신이 숨는 것을 봤다! 이쪽으로 온다...", 4)
	else
		Net.notify(player, "숨었다. 숨을 죽여라.", 3)
	end
end

-- 밖으로 내보냄. force = 잠겨 있어도, 문이 부서졌어도 내보냄 (판이 끝났을 때 등)
function HutSystem.exit(player: Player, force: boolean?)
	local hut = hiding[player]
	if not hut then
		return
	end
	if doors[hut].Locked and not force then
		Net.notify(player, "몸이 굳어 움직일 수 없다!", 2)
		return
	end
	clear(player)
	ctx.onLeave(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.PlatformStand = false
	end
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

-- 귀신이 앞판을 뜯는 동안 못 나가게 잠금
function HutSystem.lock(hut: Hut, on: boolean)
	doors[hut].Locked = on
end

-- 앞판이 덜컹거림 (strength 0~1)
function HutSystem.knock(hut: Hut, strength: number)
	local door = doors[hut]
	door.Shake = math.max(door.Shake, 0.5 + strength)
	local bangs = Config.Sounds.DoorBangs
	local id = if strength < 0.3 then Config.Sounds.DoorRattle else bangs[math.random(#bangs)]
	Util.playAt(hut.WindowPos, id, 0.6 + strength * 0.4, 1 - strength * 0.12)
end

-- 앞판 널이 뜯겨 밖으로 날아감. 이 판에는 다시 못 씀
function HutSystem.breakWindow(hut: Hut)
	local door = doors[hut]
	door.Broken = true
	door.Locked = false
	door.Shake = 0
	hut.Prompt.Enabled = false
	HutBuilder.setLattice(hut, 0, false, door.Lift)
	Util.playAt(hut.WindowPos, Config.Sounds.DoorBreak, 1, 1)
	-- 뜯긴 널이 밖으로 튕겨 나가 떨어짐
	local out = (hut.Stand - hut.WindowPos) * Vector3.new(1, 0, 1)
	local dir = if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
	for _, piece in hut.Lattice do
		local chip = piece.Part:Clone()
		chip.Name = "LatticeChip"
		chip.Transparency = 0
		chip.Anchored = false
		chip.CanCollide = true
		chip.CFrame = piece.Part.CFrame + dir * 0.6
		chip.Parent = hut.Model
		chip.AssemblyLinearVelocity = dir * (10 + math.random() * 10) + Vector3.new(math.random() * 6 - 3, 6 + math.random() * 6, math.random() * 6 - 3)
		chip.AssemblyAngularVelocity = Vector3.new(math.random() * 16 - 8, math.random() * 16 - 8, math.random() * 16 - 8)
		Debris:AddItem(chip, 6)
	end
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
		door.Shake = 0
		door.Lift = 0
		hut.Prompt.Enabled = true
		hut.Prompt.ActionText = "숨기"
		HutBuilder.setLattice(hut, 0, true, 0)
	end
end

function HutSystem.update(dt: number)
	for _, hut in huts do
		local door = doors[hut]
		local goal = if occupant[hut] then 1 else 0
		if (door.Shake > 0 or door.Lift ~= goal) and not door.Broken then
			door.Shake = math.max(0, door.Shake - dt * 3.5)
			door.Lift += math.clamp(goal - door.Lift, -dt * 4, dt * 4)
			HutBuilder.setLattice(hut, door.Shake, true, door.Lift)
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
		doors[hut] = { Shake = 0, Lift = 0, Broken = false, Locked = false }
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
