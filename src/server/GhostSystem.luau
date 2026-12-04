-- 귀신(사냥꾼): 발각(Awareness) → 호수에서 나와 추격 → 발목 잡기 → 뿌리치기/구조 또는 끌려감. 제단이 차면 봉인.
-- 상태: Lurking(들키기 전, 물 위를 천천히 돎) | Hunting | Searching | Returning | Stunned | Sealed
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local GhostBuilder = require(script.Parent.GhostBuilder)

local G = Config.Ghost
local A = Config.Awareness
local M = Config.Map
local FEET = GhostBuilder.FEET -- 몸통 중심에서 발까지

type PState = {
	Awareness: number,
	Immune: number,
	Phase: string, -- Idle | Grabbed | Dragging
	Timer: number,
	Mash: number,
	LastMash: number,
	RescuePrompt: ProximityPrompt?,
	Rescuers: { [Player]: boolean }?, -- 지금 구조하려고 E 를 누르고 있는 팀원들. 누르는 동안에는 끌려가는 시간이 멈춤
	Rescued: number?, -- 이번 판에 구조받은 횟수 (Config.Ghost.RescueMax 까지)
	Paused: number?, -- 이번에 붙잡힌 뒤 그렇게 멈춰 있던 시간의 합 (한도가 있음)
	Grace: number?, -- 막 시작한 직후: 남은 시간 동안 귀신이 알아채지 못함
	SafeLeft: number?, -- 모닥불이 이 사람을 지켜 줄 수 있는 남은 시간 (초). 캠프에 머물면 줄고, 떠나 있으면 다시 참
	SafeWarned: boolean?,
	Lifted: boolean?, -- 마지막 순간 귀신 손에 들어 올려져 있는 중
}

local GhostSystem = {}
local map: any
local ctx: {
	isPlaying: () -> boolean,
	isFilling: (Player) -> boolean,
	isSprinting: (Player) -> boolean,
	isLanternOn: (Player) -> boolean,
	relicCarrier: () -> Player?,
	dropBucket: (Player, boolean?) -> (),
	onPlayerDragged: (Player) -> (),
}
local states: { [Player]: PState } = {}
local body: Model
local rng = Random.new()

-- 귀신 상태
local gState = "Lurking"
local gPos: Vector3 -- 발 위치
local gLook: Vector3 = Vector3.new(0, 0, 1)
local gTarget: Player? = nil
local gLastKnown: Vector3? = nil
local gTimer = 0
local gWander = 0
local gInvestigate: Vector3? = nil -- 소리를 듣고 살피러 가는 곳 (도착하면 그 둘레를 뒤짐)
local gGiveUp = 0
local gKnock = 0 -- 뿌리쳐졌을 때 뒤로 튕겨나가는 속도
local sinkAmount = 0 -- 0 수면, 1 완전 잠수
local bodyTime = 0
local nextSubmerge = 0
local shopSleepUntil = 0
local sealedAt = 0 -- 봉인된 때 (소멸 장면 동안에는 물에 가라앉지 않고 떠 있음)
local sealed = false
local mood = "Normal" -- Normal | Calm(항아리를 다 채운 뒤 느려짐) | Frenzy(배냇저고리를 파낸 뒤 폭주: 랜턴을 꺼도 쫓아옴)

local function huntSpeed(): number
	if mood == "Calm" then
		return G.HuntSpeed * Config.Relic.CalmSpeedMult
	elseif mood == "Frenzy" then
		return G.HuntSpeed * Config.Relic.FrenzySpeedMult
	end
	return G.HuntSpeed
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function hdist(a: Vector3, b: Vector3): number
	return (flat(a) - flat(b)).Magnitude
end

local function getState(player: Player): PState
	local s = states[player]
	if not s then
		s = { Awareness = 0, Immune = 0, Phase = "Idle", Timer = 0, Mash = 0, LastMash = 0 }
		states[player] = s
		if player:GetAttribute("Lives") == nil then
			player:SetAttribute("Lives", G.Lives)
		end
	end
	return s
end

-- 들키기 전에 도는 원 위의 점 (물 위)
local gLurkAngle = math.pi / 2 -- 캠프 쪽에서 시작
local function idleFeet(): Vector3
	local c = M.LakeCenter
	return Vector3.new(c.X + math.cos(gLurkAngle) * G.LurkRadius, M.WaterLevel + G.LurkHeight, c.Z + math.sin(gLurkAngle) * G.LurkRadius)
end
-- 원을 따라 걷는 방향
local function lurkLook(): Vector3
	return Vector3.new(-math.sin(gLurkAngle), 0, math.cos(gLurkAngle))
end

---------------------------------------------------------------- 지면
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function groundY(x: number, z: number): number
	local exclude = { body }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	local traps = map.Folder:FindFirstChild("Traps")
	if traps then
		table.insert(exclude, traps)
	end
	rayParams.FilterDescendantsInstances = exclude
	local hit = Workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -140, 0), rayParams)
	local y = if hit then hit.Position.Y else 0
	if hdist(Vector3.new(x, 0, z), M.LakeCenter) < M.LakeRadius + 2 then
		y = math.max(y, M.WaterLevel + G.LurkHeight) -- 물귀신: 호수에서는 가라앉지 않고 수면 위를 김
	end
	return y
end

local function placeBody()
	local torso = gPos + Vector3.new(0, FEET - sinkAmount * 12, 0)
	local bob = math.sin(bodyTime * 0.9) * 0.2
	local lookAt = torso + gLook
	body:PivotTo(CFrame.lookAt(torso + Vector3.new(0, bob, 0), Vector3.new(lookAt.X, torso.Y + bob, lookAt.Z)))
end

local function moveToward(targetPos: Vector3, speed: number, dt: number): number
	local to = flat(targetPos) - flat(gPos)
	local d = to.Magnitude
	if d > 0.05 then
		local step = math.min(d, speed * dt)
		local dir = to.Unit
		gLook = gLook:Lerp(dir, math.min(1, dt * 6))
		local nx, nz = gPos.X + dir.X * step, gPos.Z + dir.Z * step
		-- 높이는 서서히 따라감 (물 위를 걷다가 쫓기 시작할 때 뚝 떨어지지 않게)
		local ny = gPos.Y + math.clamp(groundY(nx, nz) - gPos.Y, -dt * 14, dt * 14)
		gPos = Vector3.new(nx, ny, nz)
	end
	return d
end

---------------------------------------------------------------- 지각
local function perceives(player: Player, root: BasePart, hum: Humanoid): boolean
	local d = hdist(gPos, root.Position)
	if ctx.isLanternOn(player) and d < G.SeeRange then
		return true
	end
	if d < G.HearRange then
		return true
	end
	-- 쫓는 중에는 랜턴을 꺼도 가까우면 놓치지 않음. 이 거리 밖으로 벌려야 따돌릴 수 있음
	if gState == "Hunting" and d < G.TrackRange then
		return true
	end
	if ctx.isSprinting(player) and hum.MoveDirection.Magnitude > 0.1 and d < A.SprintRange then
		return true
	end
	local swimming = hum:GetState() == Enum.HumanoidStateType.Swimming or root.Position.Y < M.WaterLevel + 1.5
	if swimming and d < A.SwimRange then
		return true
	end
	return false
end

local function inSafe(pos: Vector3): boolean
	return hdist(pos, M.CampCenter) <= M.SafeRadius
end

-- 모닥불이 이 사람을 지켜 주는 중인가: 캠프 안에 있고, 지켜 주는 시간이 남아 있을 때만.
-- (전에는 캠프에만 있으면 끝없이 안전해서, 한 명이 캠프에서 귀신을 붙잡아 두는 꼼수가 됐음)
local function protected(player: Player, pos: Vector3): boolean
	if M.SafeTime <= 0 or not inSafe(pos) then
		return false
	end
	local s = states[player]
	return not s or (s.SafeLeft or M.SafeTime) > 0
end

---------------------------------------------------------------- 사냥 상태 전환
local function emergeEffects()
	local wp = Vector3.new(gPos.X, M.WaterLevel, gPos.Z)
	GhostBuilder.ripple(wp, map.Folder, 1.6)
	GhostBuilder.splash(wp, map.Folder)
end

local function startHunt(player: Player, pos: Vector3)
	if sealed or workspace:GetServerTimeNow() < shopSleepUntil then
		return
	end
	local wasLurking = gState == "Lurking"
	gState = "Hunting"
	gTarget = player
	gLastKnown = pos
	gGiveUp = 0
	if wasLurking then
		sinkAmount = 0
		emergeEffects()
		Net.notifyAll("호수가 요동친다... 귀신이 물 밖으로 나왔다.", 4)
	end
	Net.broadcast("Hunt", { State = "Hunting", Target = player.Name })
end

local function startSearch(pos: Vector3)
	gInvestigate = nil
	gState = "Searching"
	gTarget = nil
	gLastKnown = pos
	gTimer = G.SearchTime
	gWander = 0
	Net.broadcast("Hunt", { State = "Searching" })
end

local function startReturn()
	-- 돌던 원에서 지금 위치와 가장 가까운 곳으로 돌아감
	local off = flat(gPos) - flat(M.LakeCenter)
	if off.Magnitude > 0.5 then
		gLurkAngle = math.atan2(off.Z, off.X)
	end
	gState = "Returning"
	gTarget = nil
	gLastKnown = nil
	Net.broadcast("Hunt", { State = "Returning" })
end

-- 덫 등 외부 경보
function GhostSystem.alert(player: Player, pos: Vector3)
	if workspace:GetServerTimeNow() < shopSleepUntil or sealed or not ctx.isPlaying() or PlayerState.isAdmin(player) or (getState(player).Grace or 0) > 0 then
		return
	end
	getState(player).Awareness = 1
	if gState == "Stunned" then
		gLastKnown = pos
		return
	end
	if gState == "Hunting" and gTarget and gTarget ~= player then
		local troot = PlayerState.getRoot(gTarget)
		if troot and hdist(gPos, troot.Position) < hdist(gPos, pos) then
			return -- 이미 더 가까운 사냥감을 쫓는 중
		end
	end
	startHunt(player, pos)
end

-- 소리(물 긷는 소리)를 듣고 그 자리로 살피러 감. 바로 쫓는 것은 아니고, 가서 둘레를 뒤지다 들키면 그때 쫓음.
-- 이미 쫓는 중이거나 쓰러져 있으면 무시. 귀신이 출발했으면 true
function GhostSystem.investigate(player: Player, pos: Vector3): boolean
	if sealed or not ctx.isPlaying() or PlayerState.isAdmin(player) or (getState(player).Grace or 0) > 0 then
		return false
	end
	if gState ~= "Lurking" and gState ~= "Returning" and gState ~= "Searching" then
		return false
	end
	if gState == "Lurking" then
		sinkAmount = 0
		emergeEffects()
	end
	startSearch(pos)
	gInvestigate = pos
	return true
end

---------------------------------------------------------------- 잡기 / 끌려감
local function freeCharacter(player: Player)
	local char = player.Character
	if not char then
		return
	end
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if root then
		root.Anchored = false
	end
	if hum then
		hum.PlatformStand = false
	end
end

local function release(player: Player, s: PState, reason: string, rescuer: Player?)
	if s.Phase ~= "Grabbed" then
		return
	end
	s.Phase = "Idle"
	s.Awareness = 0
	s.Immune = G.ImmunityAfterEscape
	if s.RescuePrompt then
		s.RescuePrompt:Destroy()
		s.RescuePrompt = nil
	end
	-- 넘어져 있던 몸을 다시 세움
	local heldRoot = PlayerState.getRoot(player)
	if heldRoot then
		local p = heldRoot.Position
		heldRoot.CFrame = CFrame.new(p.X, groundY(p.X, p.Z) + 3, p.Z) * CFrame.Angles(0, select(2, heldRoot.CFrame:ToOrientation()), 0)
	end
	freeCharacter(player)
	PlayerState.setStatus(player, "Alive")
	Net.send(player, "Released", { Reason = reason })
	if reason == "Rescued" and rescuer then
		s.Rescued = (s.Rescued or 0) + 1
		if G.RescueMax > 0 then
			local left = math.max(0, G.RescueMax - (s.Rescued :: number))
			Net.notifyAll(string.format("%s님이 %s님을 구조했습니다! (남은 구조 %d번)", rescuer.DisplayName, player.DisplayName, left), 4)
		else
			Net.notifyAll(string.format("%s님이 %s님을 구조했습니다!", rescuer.DisplayName, player.DisplayName), 3)
		end
	elseif reason == "Escaped" then
		-- 스스로 뿌리치면 힘을 하나 씀
		local lives = math.max(0, ((player:GetAttribute("Lives") :: number?) or G.Lives) - 1)
		player:SetAttribute("Lives", lives)
		if lives > 0 then
			Net.notify(player, string.format("뿌리쳤다! 랜턴을 끄고 도망치세요. (남은 부적 %d장)", lives), 4)
		else
			Net.notify(player, "뿌리쳤다! 하지만 이제 힘이 없다... 다음에 잡히면 팀원만 구해줄 수 있다.", 5)
		end
	end
	if reason ~= "Reset" and not sealed then
		gState = "Stunned"
		gTimer = G.StunTime
		gKnock = G.KnockbackSpeed
		gTarget = nil
		local root = PlayerState.getRoot(player)
		gLastKnown = if root then root.Position else gPos
		Net.broadcast("Hunt", { State = "Stunned" })
	elseif gState == "Holding" and not sealed then
		startReturn()
	end
end

local function drag(player: Player, s: PState)
	s.Phase = "Dragging"
	if s.RescuePrompt then
		s.RescuePrompt:Destroy()
		s.RescuePrompt = nil
	end
	local root, hum = PlayerState.getRoot(player)
	local stare = Config.Scare.KillFaceTime
	Net.send(player, "Dragged", { Time = G.DragTime + stare, Stare = stare })
	Net.notifyAll(string.format("%s님이 호수로 끌려갔습니다...", player.DisplayName), 4)
	local finish = function()
		s.Phase = "Idle"
		s.Awareness = 0
		PlayerState.setStatus(player, "Dead")
		ctx.onPlayerDragged(player)
		if not sealed then
			startReturn()
		end
	end
	if root and hum then
		local dirToLake = flat(M.LakeCenter - root.Position)
		if dirToLake.Magnitude < 1 then
			dirToLake = Vector3.new(0, 0, -1)
		end
		dirToLake = dirToLake.Unit
		local shore = M.LakeCenter - dirToLake * (M.LakeRadius - 12)
		local target = Vector3.new(shore.X, M.WaterLevel - 9, shore.Z)
		Util.playAt(root.Position, Config.Sounds.Grab, 1, 0.85)
		root.Anchored = true
		hum.PlatformStand = true
		local goal = CFrame.new(target) * root.CFrame.Rotation -- 누운 자세로 발목을 잡혀 끌려감
		local char = player.Character
		local lying = root.CFrame
		local function pull()
			root.CFrame = lying -- 들어 올렸던 몸을 다시 바닥에 내동댕이침
			local tw = Util.tween(root, G.DragTime, { CFrame = goal }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(G.DragTime * 0.8, function()
				GhostBuilder.splash(Vector3.new(shore.X, M.WaterLevel, shore.Z), map.Folder)
			end)
			tw.Completed:Connect(function()
				hum.Health = 0
				task.delay(0.6, function()
					if player.Character == char and char then
						char:Destroy()
					end
				end)
				finish()
			end)
		end
		if stare > 0 then
			-- 귀신이 일어서서 한 손으로 들어 올리고 쳐다봄: 내 눈높이를 귀신 얼굴에 맞춰 마주 보게 세움
			s.Lifted = true
			body:SetAttribute("Kill", true)
			local at = gPos + gLook * Config.Scare.KillHoldForward + Vector3.new(0, Config.Scare.KillFaceHeight - 1.6, 0)
			Util.tween(root, 0.4, { CFrame = CFrame.lookAt(at, at - gLook) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			task.delay(stare, function()
				s.Lifted = false
				body:SetAttribute("Kill", false)
				if s.Phase ~= "Dragging" then
					return -- 그사이 판이 끝나 되돌려짐
				end
				if root.Parent then
					Util.playAt(root.Position, Config.Sounds.Scream, 0.9, 0.8)
					pull()
				else
					finish()
				end
			end)
		else
			pull()
		end
	else
		finish()
	end
end

local function grab(player: Player, s: PState, root: BasePart, hum: Humanoid)
	s.Phase = "Grabbed"
	-- 스스로 못 뿌리치는 사람(부적 없음)은 팀원이 올 수 있게 조금 더 버팀
	local hasLives = ((player:GetAttribute("Lives") :: number?) or G.Lives) > 0
	-- 구조받을 수 있는 횟수를 다 쓴 사람에게는 구조 단추가 생기지 않음
	local canRescue = G.RescueMax <= 0 or (s.Rescued or 0) < G.RescueMax
	s.Timer = G.GrabEscapeTime + (if hasLives or not canRescue then 0 else G.NoLivesExtraTime)
	s.Mash = 0
	s.Rescuers = {}
	s.Paused = 0
	PlayerState.setStatus(player, "Grabbed")
	ctx.dropBucket(player, true)
	-- 기어 온 귀신이 발목을 잡아 넘어뜨림: 플레이어는 하늘을 보고 눕고 발이 귀신 쪽
	local dir = flat(root.Position - gPos)
	if dir.Magnitude < 0.5 then
		dir = flat(root.CFrame.LookVector)
	end
	dir = dir.Unit
	gLook = dir
	gPos = Vector3.new(gPos.X, groundY(gPos.X, gPos.Z), gPos.Z)
	gTarget = player
	gState = "Holding" -- 붙잡고 있는 동안은 그 자리에 머묾
	local hold = gPos + dir * Config.Scare.HoldForward + Vector3.new(0, Config.Scare.HoldHeight, 0)
	root.Anchored = true
	hum.PlatformStand = true
	root.CFrame = CFrame.fromMatrix(hold, Vector3.yAxis:Cross(dir), dir)
	Util.playAt(root.Position, Config.Sounds.Grab, 1, 1)
	Util.playAt(root.Position, Config.Sounds.Scream, 0.8, 1)

	if canRescue then
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "구조하기"
		prompt.ObjectText = player.DisplayName
		prompt.HoldDuration = G.RescueHoldTime
		prompt.MaxActivationDistance = G.RescueRange
		prompt.RequiresLineOfSight = false
		prompt.Parent = root
		-- 팀원이 누르고 있는 동안에는 끌려가는 시간이 멈춤 (다 왔는데 한끗 차이로 놓치지 않게)
		prompt.PromptButtonHoldBegan:Connect(function(rescuer: Player)
			if rescuer ~= player and PlayerState.isAlive(rescuer) and s.Rescuers then
				s.Rescuers[rescuer] = true
			end
		end)
		prompt.PromptButtonHoldEnded:Connect(function(rescuer: Player)
			if s.Rescuers then
				s.Rescuers[rescuer] = nil
			end
		end)
		prompt.Triggered:Connect(function(rescuer: Player)
			if rescuer ~= player and PlayerState.isAlive(rescuer) then
				release(player, s, "Rescued", rescuer)
			end
		end)
		s.RescuePrompt = prompt
	end
	local canMash = ((player:GetAttribute("Lives") :: number?) or G.Lives) > 0
	Net.send(player, "Grabbed", { Time = s.Timer, Mash = G.MashRequired, CanMash = canMash })
	for _, other in Players:GetPlayers() do
		if other ~= player then
			if canRescue then
				Net.notify(other, string.format("%s님이 붙잡혔습니다! 가까이 가서 구조하세요.", player.DisplayName), 4)
			else
				Net.notify(
					other,
					string.format("%s님이 붙잡혔습니다! 구조 횟수를 다 써서 더는 구조할 수 없습니다.", player.DisplayName),
					4
				)
			end
		end
	end
end

---------------------------------------------------------------- 봉인
function GhostSystem.seal()
	sealed = true
	sealedAt = os.clock()
	gState = "Sealed"
	gTarget = nil
	for player, s in states do
		if s.Phase == "Grabbed" then
			release(player, s, "Reset")
			Net.notify(player, "귀신의 손아귀가 풀렸다!", 3)
		end
	end
	Util.playAt(gPos + Vector3.new(0, 5, 0), Config.Sounds.Scream, 1, 0.7)
	Net.broadcast("Hunt", { State = "Sealed" })
end

-- 막 시작(합류)한 사람에게 유예 시간을 줌
function GhostSystem.grantGrace(player: Player, seconds: number)
	getState(player).Grace = seconds
end

function GhostSystem.setMood(m: string)
	if mood == m then
		return
	end
	mood = m
	if m == "Frenzy" and not sealed then
		Util.playAt(gPos + Vector3.new(0, 5, 0), Config.Sounds.Scream, 1, 0.75)
	end
end

function GhostSystem.resetAll()
	shopSleepUntil = 0
	ReplicatedStorage.DeadLake.GameState:SetAttribute("ShopSleepUntil", 0)
	mood = "Normal"
	body:SetAttribute("Kill", false)
	for player, s in states do
		if s.Phase == "Grabbed" then
			release(player, s, "Reset")
		end
		s.Awareness = 0
		s.Phase = "Idle"
		s.Rescued = 0
		player:SetAttribute("Awareness", 0)
		player:SetAttribute("Threat", 0)
	end
	for _, player in Players:GetPlayers() do
		player:SetAttribute("Lives", G.Lives)
	end
	sealed = false
	gState = "Lurking"
	gTarget = nil
	gLastKnown = nil
	sinkAmount = 0
	gLurkAngle = math.pi / 2
	gPos = idleFeet()
	gLook = lurkLook()
	nextSubmerge = bodyTime + rng:NextNumber(G.SubmergeMin, G.SubmergeMax)
end

---------------------------------------------------------------- 메인 업데이트
local function updateLurking(dt: number)
	if bodyTime >= nextSubmerge then
		local goDown = sinkAmount < 0.5
		nextSubmerge = bodyTime + (if goDown then rng:NextNumber(8, 16) else rng:NextNumber(G.SubmergeMin, G.SubmergeMax))
		local v = Instance.new("NumberValue")
		v.Value = sinkAmount
		v.Changed:Connect(function(x)
			if gState == "Lurking" then
				sinkAmount = x
			end
		end)
		local tw = TweenService:Create(
			v,
			TweenInfo.new(if goDown then 4 else 2.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ Value = if goDown then 1 else 0 }
		)
		tw:Play()
		tw.Completed:Connect(function()
			v:Destroy()
		end)
		if goDown then
			GhostBuilder.ripple(Vector3.new(gPos.X, M.WaterLevel, gPos.Z), map.Folder, 1.4)
		end
	end
	-- 물 위를 천천히 걸어 원을 돎. 원에서 벗어나 있으면(막 돌아왔을 때) 조금 빨리 따라붙고, 물속에 있었으면 서서히 떠오름
	gLurkAngle = (gLurkAngle + G.LurkSpeed / G.LurkRadius * dt) % (math.pi * 2)
	local target = idleFeet()
	local to = flat(target) - flat(gPos)
	local d = to.Magnitude
	local stepped = if d > 0.01 then to.Unit * math.min(d, G.LurkSpeed * 2 * dt) else Vector3.zero
	local y = gPos.Y + math.clamp(target.Y - gPos.Y, -dt * 2.5, dt * 2.5)
	gPos = Vector3.new(gPos.X + stepped.X, y, gPos.Z + stepped.Z)
	gLook = gLook:Lerp(lurkLook(), math.min(1, dt * 2))
end

function GhostSystem.update(dt: number)
	if workspace:GetServerTimeNow() < shopSleepUntil then
		GhostBuilder.setMoving(body, false)
		body:SetAttribute("State", "Stunned")
		for _, p in Players:GetPlayers() do
			p:SetAttribute("Awareness", 0)
			p:SetAttribute("Threat", 0)
		end
		return
	end
	bodyTime += dt
	local playing = ctx.isPlaying()

	-- 플레이어별 발각/잡힘 처리
	local perceived: { [Player]: boolean } = {}
	for _, player in Players:GetPlayers() do
		local s = getState(player)
		local root, hum = PlayerState.getRoot(player)
		local status = PlayerState.getStatus(player)

		if s.Phase == "Dragging" then
			if root and not s.Lifted then
				-- 발목을 잡은 채 함께 호수로 들어감
				local behind = root.Position - gLook * Config.Scare.HoldForward
				gPos = Vector3.new(behind.X, behind.Y - Config.Scare.HoldHeight, behind.Z)
			end
			continue
		end
		if s.Phase == "Grabbed" then
			if not root or status ~= "Grabbed" or not playing then
				release(player, s, "Reset")
			else
				-- 살아 있는 팀원이 구조하려고 누르고 있으면 시간이 멈춤 (한도까지만)
				local held = false
				if s.Rescuers and (s.Paused or 0) < G.RescuePauseMax then
					for rescuer in s.Rescuers do
						if rescuer.Parent and PlayerState.isAlive(rescuer) then
							held = true
						else
							s.Rescuers[rescuer] = nil
						end
					end
				end
				if held then
					s.Paused = (s.Paused or 0) + dt
				else
					s.Timer -= dt
				end
				if s.Timer <= 0 then
					drag(player, s)
				end
			end
			continue
		end
		if not root or not hum or status ~= "Alive" or not playing or sealed or PlayerState.isAdmin(player) then
			s.Awareness = 0
			player:SetAttribute("Awareness", 0)
			player:SetAttribute("Threat", 0)
			continue
		end
		-- 모닥불이 지켜 주는 시간: 캠프 안에서는 줄고, 밖에서는 천천히 다시 참
		do
			local left = s.SafeLeft or M.SafeTime
			if inSafe(root.Position) then
				local before = left
				left = math.max(0, left - dt)
				if left <= M.SafeWarnTime and not s.SafeWarned and left > 0 then
					s.SafeWarned = true
					Net.notify(player, "모닥불의 기운이 약해진다... 곧 이곳도 안전하지 않다.", 4)
				end
				if left <= 0 and before > 0 then
					Net.notify(player, "모닥불의 기운이 다했다. 이제 이곳도 안전하지 않다!", 5)
				end
			else
				left = math.min(M.SafeTime, left + dt * M.SafeTime / M.SafeRecharge)
				if left > M.SafeWarnTime * 2 then
					s.SafeWarned = false
				end
			end
			s.SafeLeft = left
		end
		if s.Immune > 0 then
			s.Immune -= dt
		end
		-- 막 시작한 직후에는 발각 게이지가 차지 않고 귀신 눈에도 띄지 않음
		local grace = s.Grace or 0
		if grace > 0 then
			s.Grace = grace - dt
			s.Awareness = 0
			player:SetAttribute("Awareness", 0)
			player:SetAttribute("Threat", 0)
			continue
		end

		local d = hdist(gPos, root.Position)
		local rate = 0
		if not protected(player, root.Position) then
			if ctx.isLanternOn(player) then
				local vis = math.clamp(1 - (d - A.LanternNear) / (A.LanternFar - A.LanternNear), 0, 1)
				rate += A.LanternRate * vis
			end
			if ctx.isSprinting(player) and hum.MoveDirection.Magnitude > 0.1 and d < A.SprintRange then
				rate += A.SprintRate
			end
			if ctx.isFilling(player) and d < A.FillRange then
				rate += A.FillRate
			end
			local swimming = hum:GetState() == Enum.HumanoidStateType.Swimming or root.Position.Y < M.WaterLevel + 1.5
			if swimming and d < A.SwimRange then
				rate += A.SwimRate
			end
		end
		if rate > 0 then
			s.Awareness = math.min(1, s.Awareness + rate * dt)
		else
			s.Awareness = math.max(0, s.Awareness - A.DecayPerSecond * dt)
		end
		-- 폭주 중에는 숨을 수 없음 (안전지대만 예외)
		local frenzy = mood == "Frenzy"
		if frenzy and not protected(player, root.Position) then
			s.Awareness = 1
		end
		perceived[player] = (frenzy or perceives(player, root, hum)) and not protected(player, root.Position)

		-- 사냥 시작. 폭주 중이면 배냇저고리를 든 사람부터 (없거나 안전지대에 있으면 아무나)
		local carrier = if frenzy then ctx.relicCarrier() else nil
		local carrierRoot = if carrier and PlayerState.isAlive(carrier) then PlayerState.getRoot(carrier) else nil
		local yields = carrier ~= nil and carrier ~= player and carrierRoot ~= nil and not protected(carrier :: Player, carrierRoot.Position)
		if s.Awareness >= 1 and not yields and s.Immune <= 0 and (gState == "Lurking" or gState == "Returning" or gState == "Searching") then
			startHunt(player, root.Position)
		end

		-- 심장박동용 위협값
		local prox = if gState == "Hunting" or gState == "Searching" then math.clamp(1 - d / 90, 0, 1) else 0
		if gTarget == player then
			prox = math.max(prox, 0.45)
		end
		player:SetAttribute("Awareness", s.Awareness)
		player:SetAttribute("Threat", math.max(prox, s.Awareness * 0.5))
	end

	-- 귀신 상태 머신
	if gState == "Lurking" or gState == "Sealed" then
		if gState == "Sealed" then
			-- 호수 가운데로 끌려가며, 각자의 화면에서 스러져 사라짐 (Effects 의 소멸 장면). 다 사라진 뒤에 물속으로 치움
			moveToward(M.LakeCenter, Config.Ending.DragSpeed, dt)
			if os.clock() - sealedAt > Config.Ending.DissolveStart + Config.Ending.DissolveTime + 0.5 then
				sinkAmount = 1
			end
		else
			updateLurking(dt)
		end
	elseif gState == "Stunned" then
		-- 뿌리쳐진 직후 뒤로 튕겨나갔다가 멈춤
		if gKnock > 0 then
			local back = gPos - gLook * gKnock * dt
			gPos = Vector3.new(back.X, groundY(back.X, back.Z), back.Z)
			gKnock = math.max(0, gKnock - G.KnockbackSpeed / G.KnockbackTime * dt)
		end
		gTimer -= dt
		if gTimer <= 0 then
			startSearch(gLastKnown or gPos)
		end
	elseif gState == "Holding" then
		-- 붙잡은 사람이 나가는 등으로 사라지면 돌아감
		local held = gTarget and states[gTarget]
		if not held or (held.Phase ~= "Grabbed" and held.Phase ~= "Dragging") then
			startReturn()
		end
	elseif gState == "Hunting" then
		local target = gTarget
		local troot = target and PlayerState.getRoot(target)
		if not target or not troot or PlayerState.getStatus(target) ~= "Alive" or PlayerState.isAdmin(target) then
			startSearch(gLastKnown or gPos)
		else
			local s = getState(target)
			if perceived[target] then
				gLastKnown = troot.Position
			end
			-- 더 가까운 다른 먹잇감
			for other, seen in perceived do
				if seen and other ~= target then
					local oroot = PlayerState.getRoot(other)
					if oroot and getState(other).Immune <= 0 and hdist(gPos, oroot.Position) + 6 < hdist(gPos, gLastKnown or troot.Position) then
						gTarget = other
						gLastKnown = oroot.Position
						target = other
						troot = oroot
						s = getState(other)
						Net.broadcast("Hunt", { State = "Hunting", Target = other.Name })
						break
					end
				end
			end
			local dest = gLastKnown or troot.Position
			if inSafe(dest) and protected(target, troot.Position) then
				-- 안전지대 경계에서 서성이다 포기
				local edge = M.CampCenter + flat(dest - M.CampCenter).Unit * (M.SafeRadius + 3)
				moveToward(edge, huntSpeed(), dt)
				gGiveUp += dt
				if gGiveUp >= G.GiveUpTime then
					startReturn()
				end
			else
				-- 경계를 들락거려도 포기 시간이 바로 되돌아가지 않음 (캠프 가장자리에서 귀신을 묶어 두지 못하게)
				gGiveUp = math.max(0, gGiveUp - dt * 0.5)
				local d = moveToward(dest, huntSpeed(), dt)
				local _, thum = PlayerState.getRoot(target)
				if thum and hdist(gPos, troot.Position) <= G.CatchRange and s.Immune <= 0 and s.Phase == "Idle" and not protected(target, troot.Position) then
					grab(target, s, troot, thum)
				elseif d < 3 and not perceived[target] then
					startSearch(dest)
				end
			end
		end
	elseif gState == "Searching" then
		local going = gInvestigate
		if going then
			-- 소리가 난 곳으로 가는 중: 도착할 때까지는 뒤지는 시간이 줄지 않음
			local d = moveToward(going, G.InvestigateSpeed * huntSpeed() / G.HuntSpeed, dt)
			if d < 6 then
				gInvestigate = nil
				gLastKnown = going
				gTimer = G.SearchTime
				gWander = 0
			end
		else
			gTimer -= dt
			gWander -= dt
			if gWander <= 0 then
				gWander = 1.5
				local base = gLastKnown or gPos
				gLastKnown = base + Vector3.new(rng:NextNumber(-7, 7), 0, rng:NextNumber(-7, 7))
			end
			moveToward(gLastKnown or gPos, huntSpeed() * 0.5, dt)
		end
		local bestP: Player? = nil
		local bestD = math.huge
		for player, seen in perceived do
			if seen and getState(player).Immune <= 0 then
				local r = PlayerState.getRoot(player)
				if r then
					local d = hdist(gPos, r.Position)
					if d < bestD then
						bestD = d
						bestP = player
					end
				end
			end
		end
		if bestP then
			local r = PlayerState.getRoot(bestP)
			if r then
				startHunt(bestP, r.Position)
			end
		elseif gTimer <= 0 then
			startReturn()
		end
	elseif gState == "Returning" then
		local d = moveToward(idleFeet(), G.ReturnSpeed, dt)
		if d < 3 then
			gState = "Lurking"
			nextSubmerge = bodyTime + rng:NextNumber(G.SubmergeMin, G.SubmergeMax)
			Net.broadcast("Hunt", { State = "Lurking" })
		end
	end

	GhostBuilder.setMoving(body, gState == "Hunting" or gState == "Returning" or gState == "Searching")
	-- 클라이언트가 자세(서 있음/기어감/쓰러짐)를 고를 수 있게 상태를 알려줌
	if body:GetAttribute("State") ~= gState then
		body:SetAttribute("State", gState)
	end
	placeBody()
end

function GhostSystem.getState(): string
	return gState
end

function GhostSystem.init(mapInfo: any, context: typeof(ctx))
	map = mapInfo
	ctx = context
	body = GhostBuilder.buildBody(map.Folder)
	gLurkAngle = math.pi / 2
	gPos = idleFeet()
	gLook = lurkLook()
	nextSubmerge = rng:NextNumber(G.SubmergeMin, G.SubmergeMax)
	placeBody()
	-- 귀신 몸에서 나는 속삭임: 가까이 올수록 크게 들림
	if body.PrimaryPart then
		Util.sound(body.PrimaryPart, Config.Sounds.GhostLoop, {
			Name = "Whisper",
			Looped = true,
			Volume = Config.Audio.GhostLoopVolume,
			RollOffMode = Enum.RollOffMode.Linear,
			RollOffMinDistance = 6,
			RollOffMaxDistance = Config.Audio.GhostLoopRange,
		}):Play()
	end

	Net.on("Mash", function(player)
		local s = states[player]
		if not s or s.Phase ~= "Grabbed" or ((player:GetAttribute("Lives") :: number?) or G.Lives) <= 0 then
			return
		end
		local now = os.clock()
		if now - s.LastMash < 0.06 then
			return
		end
		s.LastMash = now
		s.Mash += 1
		Net.send(player, "MashProgress", { Count = s.Mash, Required = G.MashRequired })
		if s.Mash >= G.MashRequired then
			release(player, s, "Escaped")
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		local s = states[player]
		if s and s.RescuePrompt then
			s.RescuePrompt:Destroy()
		end
		states[player] = nil
		if gTarget == player then
			startSearch(gLastKnown or gPos)
		end
	end)
end

function GhostSystem.canShopSleep()
	if sealed or not ctx.isPlaying() or workspace:GetServerTimeNow() < shopSleepUntil then
		return false
	end
	for _, s in states do
		if s.Phase == "Dragging" then
			return false
		end
	end
	return true
end
function GhostSystem.shopSleep(seconds)
	if not GhostSystem.canShopSleep() then
		return false
	end
	for p, s in states do
		if s.Phase == "Grabbed" then
			release(p, s, "Reset")
		end
		s.Awareness = 0
	end
	shopSleepUntil = workspace:GetServerTimeNow() + seconds
	ReplicatedStorage.DeadLake.GameState:SetAttribute("ShopSleepUntil", shopSleepUntil)
	gState = "Stunned"
	gTimer = 0.1
	gKnock = 0
	gTarget = nil
	gLastKnown = gPos
	Net.broadcast("Hunt", { State = "Stunned" })
	return true
end
return GhostSystem
