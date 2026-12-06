-- 진행 관리: 제한시간 없음.
-- 공개 서버는 로비: 캠프의 방(멍석)에 모인 팀을 전용 서버로 보냄. 전용 서버에서는 팀이 도착하면 캠프에서 시작 → 항아리 3개를 채우면 귀신이 느려짐 → 돌탑을 파서 배냇저고리를 찾으면 폭주 →
-- 호수 가운데 버드나무 뿌리에 묶으면 봉인 → 문 열림 → 탈출.
-- 탈출 성공 또는 전원 사망이면 결과 화면 뒤 맵을 되돌리고 전원 캠프에서 다시 시작.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local StatsSystem = require(script.Parent.StatsSystem)
local HallOfFame = require(script.Parent.HallOfFame)
local AntiCheat = require(script.Parent.AntiCheat)
local HutSystem = require(script.Parent.HutSystem)
local CampBuilder = require(script.Parent.CampBuilder)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local LanternSystem = require(script.Parent.LanternSystem)
local TrapSystem = require(script.Parent.TrapSystem)
local StaminaSystem = require(script.Parent.StaminaSystem)

local R = Config.Round
local gs = ReplicatedStorage.DeadLake.GameState

local RoundManager = {}
-- 로비의 방·울타리를 보이거나 치우는 함수 (로비 서버에서만 Main 이 넣어 줌)
RoundManager.setLobbyVisible = nil :: ((boolean) -> ())?
-- 부활 (ReviveSystem 이 있을 때 Main 이 넣어 줌): 쓰러졌을 때 제안을 띄우는 함수, 제안이 아직 떠 있는지
RoundManager.offerRevive = nil :: ((Player) -> ())?
RoundManager.revivePending = nil :: (() -> boolean)?
local map: any
local Water: any
local Ghost: any
local Notes: any
local Relic: any
-- 팀 전용 서버(ReserveServer 로 만든 서버)인가. 공개 서버·VIP 서버는 로비 역할
local isMatch = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
local pendingDifficulty = Config.Difficulty.Default
local runStartClock = 0 -- 판이 시작된 때 (탈출 기록 계산용)
-- 이번 판에서 탈출한 사람들 (명예의 전당에 같이 적힘). 쓰러진 사람은 들어가지 않음
local runEscaped: { { UserId: number, Centis: number, Best: boolean } } = {}
-- 이번 판의 팀 기록: 가장 먼저 탈출한 사람의 시간. 뒤따라 탈출한 팀원도 이 시간으로 올라가 한 줄로 묶임
local runTeamTime: number? = nil
local trapMult = 1
local baseValues: { [string]: number }? = nil -- 난이도를 적용하기 전의 기본 수치
local pendingStart: { Player }? = nil -- (이 서버에서 시작할 때) 방에서 출발한 팀
local runId = 0 -- 판이 바뀌면 예약해 둔 안내를 버리기 위한 번호
local runSize = 0 -- 이번 판을 시작한 인원

-- Waiting(아무도 없음) → Playing → Sealing → Escape → Ended → Playing ...
local phase = "Waiting"
local timeLeft = 0
local filledCount = 0
local jarFill: { [number]: number } = {} -- 사당 인덱스 → 부은 양동이 수
local spawnIndex = 0

local function setPhase(p: string)
	phase = p
	gs:SetAttribute("Phase", p)
	if p ~= "Escape" then
		gs:SetAttribute("SpiritStart", nil) -- 원령들은 탈출 단계에서만 (SpiritSystem)
	end
end

local function setTime(t: number)
	timeLeft = t
	gs:SetAttribute("TimeLeft", math.max(0, math.ceil(t)))
end

local function target(): number
	return #map.Shrines
end

local function isFull(shrine: any): boolean
	return (jarFill[shrine.Index] or 0) >= R.BucketsPerJar
end

local function refreshShrine(shrine: any, animate: boolean)
	local n = jarFill[shrine.Index] or 0
	local ratio = math.clamp(n / R.BucketsPerJar, 0, 1)
	local water = shrine.Water :: BasePart
	local c = shrine.Center :: Vector3
	local y = shrine.WaterMinY + ratio * (shrine.WaterMaxY - shrine.WaterMinY)
	-- 항아리 위에는 채운 횟수만 간단히 (이름은 띄우지 않음)
	shrine.Label.Text = string.format("%d / %d", n, R.BucketsPerJar)
	shrine.Label.TextColor3 = if ratio >= 1 then Color3.fromRGB(170, 215, 255) else Color3.fromRGB(150, 185, 230)
	if animate then
		Util.tween(water, 1.2, { Position = Vector3.new(c.X, y, c.Z) }, Enum.EasingStyle.Sine)
		for _, light in shrine.Candles do
			Util.tween(light, 1.2, { Brightness = ratio * 1.8 }, Enum.EasingStyle.Sine)
		end
	else
		water.Position = Vector3.new(c.X, y, c.Z)
		water.Color = Color3.fromRGB(40, 90, 120)
		water.Transparency = 0.25
		for _, light in shrine.Candles do
			light.Brightness = ratio * 1.8
			light.Range = 6
		end
	end
end

local function setObjective(text: string)
	gs:SetAttribute("Objective", text)
end

local function publishProgress()
	gs:SetAttribute("Buckets", filledCount)
	gs:SetAttribute("Target", target())
end

function RoundManager.isPlaying(): boolean
	return phase == "Playing" or phase == "Sealing" or phase == "Escape"
end

-- atCamp = true 면 호숫가 대신 캠프(안전지대)에 세움 (부활)
local function spawnPlayer(player: Player, atCamp: boolean?)
	if not player.Parent then
		return
	end
	player:LoadCharacter()
	StaminaSystem.reset(player)
	local char = player.Character or player.CharacterAdded:Wait()
	local root = char:WaitForChild("HumanoidRootPart", 5)
	spawnIndex += 1
	local pos = map.Spawns[(spawnIndex - 1) % #map.Spawns + 1]
	local face = Config.Map.CampCenter
	if R.StartAtLake and not atCamp then
		-- 호숫가(첫 번째 물가 = 낡은 선착장 앞)에 옆으로 나란히 서서 호수를 바라봄
		local M = Config.Map
		local dir = (M.Stations[1].Direction :: Vector3).Unit
		local side = dir:Cross(Vector3.yAxis)
		local slot = (spawnIndex - 1) % 8
		local offset = (if slot % 2 == 0 then 1 else -1) * (math.floor(slot / 2) * 4 + 2)
		pos = M.LakeCenter + dir * (M.LakeRadius + M.BeachWidth + R.StartDistance) + side * offset + Vector3.new(0, 3, 0)
		face = M.LakeCenter
	end
	if root then
		char:PivotTo(CFrame.lookAt(pos, Vector3.new(face.X, pos.Y, face.Z)))
		AntiCheat.allow(player) -- 서버가 옮긴 것이므로 이동 검사를 잠깐 쉼
	end
	LanternSystem.give(player, char)
	Ghost.grantGrace(player, R.StartGrace)
	player:SetAttribute("Carrying", false)
	player:SetAttribute("Sprinting", false)
	PlayerState.applySpeed(player)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			if RoundManager.isPlaying() and PlayerState.getStatus(player) == "Alive" then
				PlayerState.setStatus(player, "Dead")
				Water.resetPlayer(player)
				Net.notifyAll(string.format("%s님이 쓰러졌습니다.", player.DisplayName), 3)
				if RoundManager.offerRevive then
					RoundManager.offerRevive(player)
				end
			end
		end)
	end
end

-- 로비(캠프)에 세움: 처음 들어왔을 때, 판이 끝났을 때, 로비에서 죽었을 때
local lobbyIndex = 0
local lobbySpawning: { [Player]: boolean } = {} -- 캐릭터를 불러오는 중 (겹쳐 부르지 않게)
local function spawnLobby(player: Player)
	if not player.Parent or lobbySpawning[player] then
		return
	end
	lobbySpawning[player] = true
	task.delay(3, function()
		lobbySpawning[player] = nil
	end)
	PlayerState.setStatus(player, "Lobby")
	LanternSystem.set(player, false)
	player:SetAttribute("Carrying", false)
	player:SetAttribute("Sprinting", false)
	player:LoadCharacter()
	StaminaSystem.reset(player)
	local char = player.Character or player.CharacterAdded:Wait()
	local root = char:WaitForChild("HumanoidRootPart", 5)
	lobbyIndex += 1
	local pos = map.Spawns[(lobbyIndex - 1) % #map.Spawns + 1]
	if root then
		char:PivotTo(CFrame.lookAt(pos, Vector3.new(Config.Map.CampCenter.X, pos.Y, Config.Map.CampCenter.Z)))
	end
	-- 로비 울타리에 막히는 충돌 그룹 (게임이 시작돼 캐릭터를 새로 불러오면 풀림)
	local function confine(inst: Instance)
		if inst:IsA("BasePart") then
			inst.CollisionGroup = "LobbyPlayer"
		end
	end
	for _, d in char:GetDescendants() do
		confine(d)
	end
	char.DescendantAdded:Connect(confine)
	-- 로비에서는 랜턴을 주지 않음 (방마다 등이 달려 있음). 게임이 시작될 때 지급
	PlayerState.applySpeed(player)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Connect(function()
			task.wait(2)
			if player.Parent and PlayerState.getStatus(player) == "Lobby" and player.Character == char then
				spawnLobby(player)
			end
		end)
	end
end

local function lobbyPlayers(): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		if PlayerState.getStatus(p) == "Lobby" then
			table.insert(list, p)
		end
	end
	return list
end

local function countStatus(...: string): number
	local wanted = { ... }
	local n = 0
	for _, p in Players:GetPlayers() do
		local st = PlayerState.getStatus(p)
		for _, w in wanted do
			if st == w then
				n += 1
				break
			end
		end
	end
	return n
end

local gateToken = 0
local function setGate(open: boolean)
	local gate = map.Gate
	gateToken += 1
	local token = gateToken
	gate.Blocker.CanCollide = not open
	-- 빗장은 열릴 때 벗겨짐
	for _, part in { gate.Bar, table.unpack(gate.Bar:GetChildren()) } do
		if part:IsA("BasePart") then
			part.Transparency = if open then 1 else 0
		end
	end
	if not open then
		CampBuilder.setGateOpen(gate, 0)
		return
	end
	Util.playAt(Config.Map.GatePosition + Vector3.new(0, 4.75, 0), Config.Sounds.Gate, 1, 0.9)
	-- 문짝 둘이 바깥으로 천천히 열림
	task.spawn(function()
		local duration = Config.Map.GateOpenTime
		local t = 0
		while t < duration and token == gateToken do
			t += task.wait()
			local a = math.clamp(t / duration, 0, 1)
			CampBuilder.setGateOpen(gate, a * a * (3 - 2 * a))
		end
	end)
end

local function endRun(win: boolean, reason: string)
	if phase == "Ended" then
		return
	end
	setPhase("Ended")
	gs:SetAttribute("Result", if win then "Win" else "Lose")
	gs:SetAttribute("Reason", reason)
	Ghost.resetAll()
	HutSystem.resetAll()
	Water.resetAll()
	Notes.resetAll()
	Relic.resetAll()
	setObjective("")
	if win then
		Net.notifyAll("탈출 성공! " .. reason, R.WinEndingTime)
	end
	task.spawn(StatsSystem.saveAll)
end

local function checkEnd()
	local alive = countStatus("Alive", "Grabbed")
	-- 쓰러진 사람에게 부활 제안이 떠 있는 동안은 전멸로 치지 않음
	if alive == 0 and RoundManager.revivePending and RoundManager.revivePending() then
		return
	end
	local escaped = countStatus("Escaped")
	if phase == "Playing" then
		if alive == 0 then
			endRun(false, "모두 살목지에 삼켜졌습니다.")
		end
	elseif phase == "Sealing" then
		if alive == 0 then
			endRun(false, "봉인은 됐지만 아무도 남지 않았습니다.")
		end
	elseif phase == "Escape" then
		local timeUp = R.EscapeTime > 0 and timeLeft <= 0
		if alive == 0 or timeUp then
			if escaped > 0 then
				endRun(true, string.format("%d명이 살아서 돌아왔습니다.", escaped))
			else
				endRun(false, "아무도 출구를 넘지 못했습니다.")
			end
		end
	end
end

local function beginEscape()
	setPhase("Escape")
	setTime(R.EscapeTime)
	setGate(true)
	setObjective("캠프의 문으로 탈출하자")
	Net.notifyAll("귀신이 봉인됐습니다! 출구 문이 열립니다. 캠프의 문으로 탈출하세요!", 6)
	Net.broadcast("Sfx", "Gate")
	if Config.Spirits.Enabled then
		-- 풀려난 원령들이 땅에서 솟아 쫓아옴
		gs:SetAttribute("SpiritStart", workspace:GetServerTimeNow())
		Net.notifyAll("그 여자에게 붙들려 있던 원령들이 풀려났다! 붙잡히기 전에 문으로 달려라!", 6)
	end
end

local function sealGhost()
	setPhase("Sealing")
	Ghost.seal()
	setObjective("")
	Net.notifyAll("배냇저고리가 뿌리에 묶였다... 호수가 울부짖는다!", 4)
	Net.broadcast("Sfx", "Seal")
	for _, shrine in map.Shrines do
		for _, light in shrine.Candles do
			Util.tween(light, 0.5, { Brightness = 6, Range = 14 }, Enum.EasingStyle.Quad)
		end
		Util.tween(shrine.Water, 1.5, { Color = Color3.fromRGB(120, 180, 255), Transparency = 0 })
	end
	-- 소멸 장면이 끝난 뒤에 문이 열림
	task.delay(Config.Ending.SealTime, function()
		if phase == "Sealing" then
			beginEscape()
		end
	end)
end

-- 다음 할 일을 단계적으로 알려 줌: 해당 쪽지를 읽은 팀은 곧바로, 안 읽은 팀은 흐릿한 힌트를 거쳐 나중에
local function stagedHint(note: number, halfTime: number, still: () -> boolean, half: { string }, direct: { string })
	local id = runId
	task.spawn(function()
		local t = 0
		local halfShown = false
		while true do
			task.wait(1)
			t += 1
			if id ~= runId or phase ~= "Playing" or not still() then
				return
			end
			if (Notes.isRead(note) and t >= Config.Relic.HintDelay) or t >= halfTime * 2 then
				setObjective(direct[1])
				Net.notifyAll(direct[2], 6)
				return
			elseif t >= halfTime and not halfShown then
				halfShown = true
				setObjective(half[1])
				Net.notifyAll(half[2], 6)
			end
		end
	end)
end

-- 항아리가 모두 찼을 때: 귀신이 느려짐. 무엇을 해야 하는지는 암시만 하고 쪽지에 맡김
local function beginSearch()
	Ghost.setMood("Calm")
	Relic.startSearch()
	setObjective("호수가 잠잠해졌다... 하지만 아직 끝나지 않았다")
	Net.notifyAll(
		"항아리가 모두 찼다... 호수가 잠잠해졌다. 귀신의 움직임이 느려진 것 같다. 하지만 아직 끝나지 않았다.",
		6
	)
	for _, shrine in map.Shrines do
		for _, light in shrine.Candles do
			Util.tween(light, 0.8, { Brightness = 3, Range = 10 }, Enum.EasingStyle.Quad)
		end
	end
	stagedHint(
		Config.Relic.DigNote,
		Config.Relic.DigHalfHintTime,
		function()
			return not Relic.isFound()
		end,
		{ "서쪽 돌탑 쪽 땅이 이상하다...", "서쪽 돌탑 쪽에서 흙냄새가 난다. 누가 땅을 팠다 덮은 것 같다..." },
		{ "서쪽 돌탑 둘레의 흙무더기를 파 보자", "아이의 옷은 돌탑 밑에 묻었다고 했다. 서쪽 돌탑 둘레를 파 보자." }
	)
end

function RoundManager.onRelicFound(player: Player)
	if phase ~= "Playing" then
		return
	end
	Ghost.setMood("Frenzy")
	setObjective("아이의 것을 돌려주어야 한다...")
	Net.notifyAll(string.format("%s님이 배냇저고리를 파냈다... 귀신이 폭주한다! 랜턴을 꺼도 쫓아온다!", player.DisplayName), 8)
	stagedHint(Config.Relic.TieNote, Config.Relic.TieHalfHintTime, function()
		return not Relic.isTied()
	end, { "호수 한가운데에서 무언가 부르는 것 같다...", "품에 안은 옷이 호수 한가운데 쪽으로 끌리는 것 같다..." }, {
		"배냇저고리를 호수 가운데 버드나무 뿌리에 묶자",
		"아이의 것을 돌려주자. 호수를 헤엄쳐 가운데 버드나무 뿌리에 묶어라!",
	})
end

function RoundManager.onRelicTied(_player: Player)
	if phase == "Playing" then
		sealGhost()
	end
end

-- 물을 부었을 때. 이미 가득 찬 항아리면 false (양동이는 그대로)
function RoundManager.onDelivered(player: Player, shrine: any): boolean
	if phase ~= "Playing" or isFull(shrine) then
		return false
	end
	jarFill[shrine.Index] = (jarFill[shrine.Index] or 0) + 1
	refreshShrine(shrine, true)
	if isFull(shrine) then
		filledCount += 1
		publishProgress()
		Net.notifyAll(string.format("%s님이 %s을(를) 채웠습니다. (%d / %d)", player.DisplayName, shrine.Name, filledCount, target()), 3)
		-- 항아리가 찰 때마다 모두의 화면이 쿵 울리며 흔들림 (호수가 알아챈 느낌)
		Net.broadcast("JarFull", { Count = filledCount })
		if filledCount >= target() then
			beginSearch()
		end
	else
		Net.notify(player, string.format("%s  %d / %d", shrine.Name, jarFill[shrine.Index], R.BucketsPerJar), 2)
	end
	return true
end

function RoundManager.onPlayerDied(player: Player)
	-- 상태는 GhostSystem 에서 이미 Dead 로 바꿈. 종료 조건은 루프에서 확인.
	if RoundManager.isPlaying() and RoundManager.offerRevive then
		RoundManager.offerRevive(player)
	end
end

function RoundManager.getRunId(): number
	return runId
end

-- 부활: 쓰러진 사람을 캠프 안전지대에 다시 세움. 하트는 Config.Revive.Lives
function RoundManager.revive(player: Player)
	if not RoundManager.isPlaying() or PlayerState.getStatus(player) ~= "Dead" then
		return
	end
	PlayerState.setStatus(player, "Alive")
	player:SetAttribute("Lives", Config.Revive.Lives)
	task.spawn(spawnPlayer, player, true)
end

local function onEscaped(player: Player)
	if phase ~= "Escape" or PlayerState.getStatus(player) ~= "Alive" then
		return
	end
	PlayerState.setStatus(player, "Escaped")
	Water.resetPlayer(player)
	local allNotes = true
	for i = 1, #Config.Notes do
		allNotes = allNotes and Notes.isRead(i)
	end
	local difficulty = (gs:GetAttribute("Difficulty") :: string?) or Config.Difficulty.Default
	StatsSystem.onEscape(player, difficulty, runSize <= 1, allNotes)
	Net.notify(player, "탈출했습니다! 남은 팀원을 기다리는 중...", 4)
	-- 탈출 기록: 판 시작부터 문을 나서기까지. 명예의 전당에 올림 (관리자 모드를 쓴 판은 제외)
	local elapsed = os.clock() - runStartClock
	local counted = player:GetAttribute("AdminUsed") ~= true and player:GetAttribute("RecordVoid") ~= true
	if counted then
		-- 팀 기록은 가장 먼저 탈출한 사람의 시간. 뒤따라 나온 팀원도 같은 시간으로 올라감
		if not runTeamTime then
			runTeamTime = elapsed
		end
		elapsed = runTeamTime :: number
	end
	local record = HallOfFame.format(math.floor(elapsed * 100 + 0.5))
	local escapeRun = runId
	task.spawn(function()
		local best = false
		if counted then
			local list = runEscaped
			local improved, centis = HallOfFame.submit(player, difficulty, elapsed)
			best = improved
			-- 다른 판이 이미 시작됐으면(목록이 바뀜) 명단은 건드리지 않음
			if list == runEscaped then
				table.insert(list, { UserId = player.UserId, Centis = centis, Best = improved })
				-- 탈출한 사람이 늘 때마다, 이번 판에서 최고 기록을 세운 사람들의 명단을 지금까지 탈출한 사람 전원으로 다시 적음
				local ids = {}
				for _, e in list do
					table.insert(ids, e.UserId)
				end
				local runKey = game.JobId .. ":" .. escapeRun
				for _, e in list do
					if e.Best then
						HallOfFame.saveTeam(e.UserId, difficulty, e.Centis, ids, runKey)
					end
				end
			end
		end
		task.wait(4)
		if player.Parent then
			Net.notify(player, string.format(if best then "내 최고 기록! %s" else "탈출 기록 %s", record), 6)
		end
	end)
	Net.notifyAll(string.format("%s님이 탈출했습니다!", player.DisplayName), 3)
	local char = player.Character
	task.delay(0.3, function()
		if char and char.Parent then
			char:Destroy()
		end
	end)
end

-- 난이도 적용: 기본 수치를 기억해 두고 그 위에 배율을 곱함 (서버의 Config 만 바뀜)
local function applyDifficulty(key: string)
	local level = Config.Difficulty.Levels[key] or Config.Difficulty.Levels[Config.Difficulty.Default]
	local G, A = Config.Ghost, Config.Awareness
	if not baseValues then
		baseValues = { HuntSpeed = G.HuntSpeed, LanternRate = A.LanternRate, SprintRate = A.SprintRate, FillRate = A.FillRate, SwimRate = A.SwimRate }
	end
	local base = baseValues :: { [string]: number }
	G.HuntSpeed = base.HuntSpeed * level.GhostSpeed
	G.Lives = level.Lives
	G.MashRequired = level.Mash
	G.GrabEscapeTime = level.GrabTime
	A.LanternRate = base.LanternRate * level.Awareness
	A.SprintRate = base.SprintRate * level.Awareness
	A.FillRate = base.FillRate * level.Awareness
	A.SwimRate = base.SwimRate * level.Awareness
	R.BucketsPerJar = level.BucketsPerJar
	Config.Hut.SpotRange = level.HideRange
	trapMult = level.Traps
	gs:SetAttribute("Difficulty", if Config.Difficulty.Levels[key] then key else Config.Difficulty.Default)
end

-- 맵을 처음 상태로 되돌리고 출발한 팀을 호숫가(또는 캠프)에 세움
local function startRun(players: { Player }, difficulty: string)
	applyDifficulty(difficulty)
	-- 게임이 시작되면 로비(방·울타리)는 치움
	if RoundManager.setLobbyVisible then
		RoundManager.setLobbyVisible(false)
	end
	filledCount = 0
	table.clear(jarFill)
	gs:SetAttribute("Result", "")
	gs:SetAttribute("Reason", "")
	for _, shrine in map.Shrines do
		refreshShrine(shrine, false)
	end
	publishProgress()
	setGate(false)
	Ghost.resetAll()
	HutSystem.resetAll()
	Water.resetAll()
	Notes.resetAll()
	Relic.resetAll()
	TrapSystem.clear()
	TrapSystem.spawn(math.floor((Config.Traps.Base + Config.Traps.PerPlayer * #players) * trapMult + 0.5))
	spawnIndex = 0
	runSize = #players
	StatsSystem.onRunStart(players)
	runStartClock = os.clock()
	runEscaped = {}
	runTeamTime = nil
	for _, p in players do
		p:SetAttribute("AdminUsed", p:GetAttribute("Admin") == true)
		AntiCheat.resetRun(p)
		p:SetAttribute("ReviveUntil", 0)
		PlayerState.setStatus(p, "Alive")
		task.spawn(spawnPlayer, p)
	end
	Notes.startRun(players)
	setTime(0)
	setPhase("Playing")
	setObjective(string.format("호수에서 물을 길어 항아리 %d개를 채우자", target()))
	Net.notifyAll(
		string.format(
			"[%s] 물가에서 푸르게 빛나는 자리를 찾아 물을 긷고, 사당의 항아리 %d개를 채우세요. 랜턴(F)을 켜면 그 여자가 곧바로 찾아옵니다.",
			Config.Difficulty.Levels[gs:GetAttribute("Difficulty") :: string].Name,
			target()
		),
		10
	)
	-- 처음 안내: 차례로 한 줄씩
	runId += 1
	local id = runId
	for _, tip in Config.Tutorial do
		task.delay(tip.Time, function()
			if id == runId and phase == "Playing" and filledCount == 0 then
				Net.notifyAll(tip.Text, 7)
			end
		end)
	end
end

-- 진행 중인 판에 합류 (늦게 도착한 팀원 등)
local function joinRun(player: Player)
	PlayerState.setStatus(player, "Alive")
	task.spawn(spawnPlayer, player)
	Notes.joinRun(player)
	Net.notify(player, "밤이 이미 시작됐습니다. 캠프에서 합류합니다.", 4)
end

function RoundManager.isMatchServer(): boolean
	return isMatch
end

-- 방에서 초읽기가 끝난 팀을 출발시킴.
-- 공개 서버에서는 그 팀만의 전용 서버를 만들어 보내고, Studio 이거나 이동에 실패하면 이 서버에서 바로 시작.
function RoundManager.launchParty(party: { Player }, difficulty: string)
	local list = {}
	for _, p in party do
		if p.Parent and PlayerState.getStatus(p) == "Lobby" then
			table.insert(list, p)
		end
	end
	if #list == 0 then
		return
	end
	if not RunService:IsStudio() and not isMatch then
		for _, p in list do
			Net.notify(p, "살목지로 이동합니다...", 6)
		end
		local ok, err = pcall(function()
			local code = TeleportService:ReserveServer(game.PlaceId)
			local opts = Instance.new("TeleportOptions")
			opts.ReservedServerAccessCode = code
			opts:SetTeleportData({ Party = #list, Difficulty = difficulty })
			TeleportService:TeleportAsync(game.PlaceId, list, opts)
		end)
		if ok then
			return
		end
		warn("[DeadLake] 전용 서버 이동 실패:", err)
		for _, p in list do
			Net.notify(p, "서버 이동에 실패해 이 서버에서 시작합니다.", 4)
		end
	end
	if phase == "Waiting" then
		pendingDifficulty = difficulty
		pendingStart = list
	elseif RoundManager.isPlaying() then
		for _, p in list do
			joinRun(p)
		end
	else
		for _, p in list do
			Net.notify(p, "밤이 끝나는 중입니다. 잠시 뒤 다시 올라서세요.", 4)
		end
	end
end

-- 전용 서버: 함께 온 팀원이 다 도착하면(또는 조금 기다린 뒤) 시작
local function waitForParty(): ({ Player }, string)
	while #Players:GetPlayers() < 1 do
		task.wait(0.5)
	end
	local expected = 1
	local first = Players:GetPlayers()[1]
	local ok, data = pcall(function()
		return first:GetJoinData().TeleportData
	end)
	local difficulty = Config.Difficulty.Default
	if ok and type(data) == "table" then
		if type(data.Party) == "number" then
			expected = data.Party
		end
		if type(data.Difficulty) == "string" and Config.Difficulty.Levels[data.Difficulty] then
			difficulty = data.Difficulty
		end
	end
	local waited = 0
	while #Players:GetPlayers() < expected and waited < Config.Lobby.ArriveTimeout do
		task.wait(0.5)
		waited += 0.5
	end
	return Players:GetPlayers(), difficulty
end

function RoundManager.start()
	task.spawn(function()
		while true do
			setPhase("Waiting")
			setObjective("")
			pendingStart = nil
			pendingDifficulty = Config.Difficulty.Default
			if RoundManager.setLobbyVisible then
				RoundManager.setLobbyVisible(true)
			end
			local starters: { Player }
			if isMatch then
				starters, pendingDifficulty = waitForParty()
			else
				-- 로비: 전원을 캠프에 세우고, 방에서 팀이 출발하기를 기다림
				for _, p in Players:GetPlayers() do
					if PlayerState.getStatus(p) ~= "Lobby" or (not p.Character and not lobbySpawning[p]) then
						task.spawn(spawnLobby, p)
					end
				end
				while true do
					task.wait(0.25)
					if not Config.Lobby.Enabled then
						local all = lobbyPlayers()
						if #all >= R.MinPlayers then
							pendingStart = all
						end
					end
					local list = pendingStart
					if list and #list > 0 then
						starters = list
						break
					end
				end
			end
			startRun(starters, pendingDifficulty)
			local last = os.clock()
			while RoundManager.isPlaying() do
				task.wait(0.2)
				local now = os.clock()
				local dt = now - last
				last = now
				if phase == "Escape" and R.EscapeTime > 0 then
					setTime(timeLeft - dt)
				end
				if not isMatch and not Config.Lobby.Enabled then
					for _, p in lobbyPlayers() do
						joinRun(p)
					end
				end
				checkEnd()
			end
			task.wait(if gs:GetAttribute("Result") == "Win" then R.WinEndingTime else R.EndingTime)
			if isMatch then
				-- 판이 끝나면 전원 로비 서버로 돌려보냄
				local all = Players:GetPlayers()
				if #all > 0 then
					local ok, err = pcall(function()
						TeleportService:TeleportAsync(game.PlaceId, all)
					end)
					if not ok then
						warn("[DeadLake] 로비 이동 실패:", err)
					end
					task.wait(8)
				end
			end
		end
	end)
end

function RoundManager.init(mapInfo: any, water: any, ghost: any, notes: any, relic: any)
	map = mapInfo
	Water = water
	Ghost = ghost
	Notes = notes
	Relic = relic
	Players.CharacterAutoLoads = false
	-- 로비 울타리(LobbyWall)는 로비에 있는 사람(LobbyPlayer)만 막음. 게임 중인 사람·귀신은 그냥 지나감
	PhysicsService:RegisterCollisionGroup("LobbyPlayer")
	PhysicsService:RegisterCollisionGroup("LobbyWall")
	PhysicsService:CollisionGroupSetCollidable("LobbyWall", "Default", false)
	PhysicsService:CollisionGroupSetCollidable("LobbyWall", "LobbyWall", false)
	PhysicsService:CollisionGroupSetCollidable("LobbyWall", "LobbyPlayer", true)
	-- 테스트: 관리자가 U 를 누르면 봉인 장면부터 탈출 단계로 건너뜀 (원령들을 바로 시험하는 용도)
	Net.on("EscapeTest", function(player)
		if not require(script.Parent.AdminSystem).isAdmin(player) then
			return
		end
		-- 탈출 단계의 원령을 꺼 둔 동안에는 U 가 랜턴 깜짝 장면(LanternScare)을 바로 보여 줌
		if not Config.Spirits.Enabled then
			-- 누를 때마다 원령을 45도씩 더 돌려 오래 보여 줌: 정면을 볼 때 화면에 뜬 숫자가 맞는 MeshYaw
			local extra = (player:GetAttribute("SpiritYawTest") :: number?) or -45
			extra = (extra + 45) % 360
			player:SetAttribute("SpiritYawTest", extra)
			Net.send(player, "SpiritFlash", { Yaw = extra, Hold = 6 })
			Net.notify(player, `MeshYaw = {(Config.Spirits.MeshYaw + extra) % 360}`, 6)
			return
		end
		if phase ~= "Playing" then
			Net.notify(player, "판이 진행 중일 때만 탈출 단계로 건너뛸 수 있습니다.", 3)
			return
		end
		player:SetAttribute("AdminUsed", true) -- 이번 판의 탈출 기록은 명예의 전당에 올리지 않음
		Net.notify(player, "테스트: 봉인 장면부터 탈출 단계로 건너뜁니다.", 3)
		sealGhost()
	end)
	setPhase("Waiting")
	gs:SetAttribute("TimeLeft", 0)
	gs:SetAttribute("Buckets", 0)
	gs:SetAttribute("Target", target())
	gs:SetAttribute("Result", "")
	gs:SetAttribute("Reason", "")
	gs:SetAttribute("Difficulty", Config.Difficulty.Default)

	local function onPlayer(player: Player)
		PlayerState.setStatus(player, "Lobby")
		player:SetAttribute("Threat", 0)
		player:SetAttribute("Fill", 0)
		if isMatch then
			-- 전용 서버: 시작 전이면 루프가 곧 캠프에 세움. 팀원이 늦게 도착했으면 바로 합류
			if RoundManager.isPlaying() then
				joinRun(player)
			end
			return
		end
		-- 로비 서버: 캠프에 섬. 방에 들어가면 출발
		spawnLobby(player)
		if RoundManager.isPlaying() then
			Net.notify(player, "이 서버에서 판이 진행 중입니다. 끝나면 방이 다시 열립니다.", 6)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayer, p)
	end

	-- 쓰러졌거나 탈출해서 관전 중인 사람이 판이 끝나기를 기다리지 않고 먼저 로비로 돌아감
	local leaving: { [Player]: boolean } = {}
	Players.PlayerRemoving:Connect(function(p)
		leaving[p] = nil
	end)
	Net.on("ToLobby", function(player)
		local status = PlayerState.getStatus(player)
		if leaving[player] or not RoundManager.isPlaying() or (status ~= "Dead" and status ~= "Escaped") then
			return
		end
		if not isMatch then
			-- 로비와 같은 서버에서 도는 판(Studio 시험 등)에서는 옮길 곳이 없음
			Net.notify(player, "이 서버에서는 판이 끝나면 로비로 돌아갑니다.", 4)
			return
		end
		leaving[player] = true
		Net.notify(player, "로비로 이동합니다...", 6)
		local ok, err = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, { player })
		end)
		if not ok then
			warn("[DeadLake] 로비 이동 실패:", player.Name, err)
			leaving[player] = nil
			Net.notify(player, "로비로 이동하지 못했습니다. 잠시 후 다시 눌러 주세요.", 4)
		end
	end)

	Net.on("Sprint", function(player, on)
		player:SetAttribute("Sprinting", on == true and StaminaSystem.canSprint(player))
		PlayerState.applySpeed(player)
	end)

	map.ExitZone.Touched:Connect(function(hit: BasePart)
		local char = hit.Parent
		local player = char and Players:GetPlayerFromCharacter(char)
		if player then
			onEscaped(player)
		end
	end)
end

return RoundManager
