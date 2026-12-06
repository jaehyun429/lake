-- 살목지(Dead Lake) 클라이언트 진입점: 입력, HUD, 연출, 관전
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui = game:GetService("StarterGui")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local root = ReplicatedStorage:WaitForChild("DeadLake")
local Config = require(root:WaitForChild("Shared"):WaitForChild("Config"))
local remotes = root:WaitForChild("Remotes")
local toServer = remotes:WaitForChild("ToServer") :: RemoteEvent
local toClient = remotes:WaitForChild("ToClient") :: RemoteEvent
local gs = root:WaitForChild("GameState")

local HUD = require(script.Parent.HUD)
local Effects = require(script.Parent.Effects)
local Spectate = require(script.Parent.Spectate)
local Ambience = require(script.Parent.Ambience)
local WraithAnimator = require(script.Parent.WraithAnimator)
local Weather = require(script.Parent.Weather)
local Localizer = require(script.Parent.Localizer)
local TouchControls = require(script.Parent.TouchControls)
local Locale = require(ReplicatedStorage.DeadLake.Shared.Locale)
local BloodMoon = require(script.Parent.BloodMoon)
local SpiritAnimator = require(script.Parent.SpiritAnimator)
local SpiritFlash = require(script.Parent.SpiritFlash)
local HideView = require(script.Parent.HideView)

local player = Players.LocalPlayer
local grabbed = false

Localizer.init()
HUD.init()
Effects.init()
-- 터치 기기: 화면 버튼을 직접 놓고, 로블록스 가방(도구 칸)은 숨김 (눌러서 랜턴을 집어넣는 일이 없게)
local touch = TouchControls.init()
HUD.setTouch(touch)
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)
Effects.intro(Config.Lobby.IntroTime, Locale.intro() or Config.Lobby.IntroText)
Spectate.init(HUD.setSpectate)
Ambience.init()
WraithAnimator.init()
Weather.init()
BloodMoon.init()
SpiritAnimator.init()
HideView.init()

local function send(kind: string, data: any?)
	toServer:FireServer(kind, data)
end

---------------------------------------------------------------- 게임 상태
local lastPhase = ""
local function refreshState()
	local phase = (gs:GetAttribute("Phase") :: string?) or "Waiting"
	if phase ~= lastPhase then
		lastPhase = phase
		if phase ~= "Playing" then
			Ambience.setHunted(false)
			Effects.setHunted(false)
		end
		if phase == "Ended" and gs:GetAttribute("Result") == "Win" then
			Ambience.play(Config.Sounds.Win, 0.7, 1)
		end
	end
	Effects.setResultActive(phase == "Ended")
	if phase == "Playing" or phase == "Waiting" then
		Effects.restoreGhost()
	end
	HUD.setPhase(phase)
	HUD.setTimer((gs:GetAttribute("TimeLeft") :: number?) or 0)
	HUD.setBuckets((gs:GetAttribute("Buckets") :: number?) or 0, (gs:GetAttribute("Target") :: number?) or 0)
	HUD.setNotes((gs:GetAttribute("Notes") :: number?) or 0, (gs:GetAttribute("NotesTotal") :: number?) or #Config.Notes)
	-- 로비에 있는 동안은 방에 올라서라는 안내
	local inLobby = ((player:GetAttribute("Status") :: string?) or "Lobby") == "Lobby"
	HUD.setLobby(inLobby)
	if inLobby then
		HUD.setObjective(if Config.Lobby.Enabled then Config.Lobby.HintText else "")
	else
		local idle = phase == "Ended" or phase == "Waiting"
		HUD.setObjective(if idle then "" else (gs:GetAttribute("Objective") :: string?) or "", not idle and gs:GetAttribute("ObjectiveUrgent") == true)
	end
	if phase == "Ended" then
		local result = gs:GetAttribute("Result")
		if result == "Win" or result == "Lose" then
			HUD.showResult(result == "Win", (gs:GetAttribute("Reason") :: string?) or "")
		end
	end
	local status = (player:GetAttribute("Status") :: string?) or "Lobby"
	local spectating = (phase == "Playing" or phase == "Sealing" or phase == "Escape") and (status == "Dead" or status == "Escaped")
	Spectate.setActive(spectating)
	HUD.setLobbyButton(spectating, function()
		send("ToLobby")
	end)
end
for _, name in { "Phase", "TimeLeft", "Buckets", "Target", "Result", "Notes", "NotesTotal", "Objective", "ObjectiveUrgent" } do
	gs:GetAttributeChangedSignal(name):Connect(refreshState)
end
player:GetAttributeChangedSignal("Status"):Connect(refreshState)
refreshState()

---------------------------------------------------------------- 물뜨기 게이지 / 위협
local function refreshGauge()
	local filling = player:GetAttribute("Filling") == true
	local fill = (player:GetAttribute("Fill") :: number?) or 0
	local show = filling or fill > 0.01
	local paused = false
	if filling then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		paused = hum ~= nil and hrp ~= nil and hum.MoveDirection.Magnitude > 0.1
	end
	HUD.setGauge(show, fill, paused)
end
player:GetAttributeChangedSignal("Fill"):Connect(refreshGauge)

-- 물 긷는 자리 가까이 가면 혼잣말이 뜸 (양동이가 비어 있고, 아직 긷는 중이 아닐 때만)
task.spawn(function()
	local spots: { BasePart } = {}
	local nextScan = 0
	while true do
		task.wait(0.25)
		local now = os.clock()
		if now >= nextScan then
			nextScan = now + 5
			table.clear(spots)
			local map = workspace:FindFirstChild("DeadLake")
			if map then
				for _, d in map:GetDescendants() do
					if d:IsA("BasePart") and d.Name == "Marker" and d:FindFirstChild("Ripple") then
						table.insert(spots, d)
					end
				end
			end
		end
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local near = false
		if
			hrp
			and hrp:IsA("BasePart")
			and player:GetAttribute("Status") == "Alive"
			and player:GetAttribute("Carrying") ~= true
			and player:GetAttribute("Filling") ~= true
			and not grabbed
		then
			for _, spot in spots do
				if (spot.Position - hrp.Position).Magnitude <= Config.Fill.ThoughtRange then
					near = true
					break
				end
			end
		end
		HUD.setThought(if near then "여기에선 물을 떠도 될 것 같다..." else "")
	end
end)
player:GetAttributeChangedSignal("Filling"):Connect(refreshGauge)
player:GetAttributeChangedSignal("Threat"):Connect(function()
	local t = (player:GetAttribute("Threat") :: number?) or 0
	Effects.setThreat(t)
	Ambience.setThreat(t)
end)
player:GetAttributeChangedSignal("Awareness"):Connect(function()
	HUD.setAwareness((player:GetAttribute("Awareness") :: number?) or 0)
end)
player:GetAttributeChangedSignal("Stamina"):Connect(function()
	HUD.setStamina((player:GetAttribute("Stamina") :: number?) or 1)
end)
player:GetAttributeChangedSignal("LanternOn"):Connect(function()
	local on = player:GetAttribute("LanternOn") == true
	HUD.setLantern(on)
	Effects.setLantern(on)
end)
local function refreshLives()
	-- 뿌리칠 수 있는 횟수는 난이도마다 다름
	local level = Config.Difficulty.Levels[(gs:GetAttribute("Difficulty") :: string?) or ""]
	local max = if level then level.Lives else Config.Ghost.Lives
	HUD.setLives((player:GetAttribute("Lives") :: number?) or max, max)
end
player:GetAttributeChangedSignal("Lives"):Connect(refreshLives)
gs:GetAttributeChangedSignal("Difficulty"):Connect(refreshLives)
refreshLives()
player:GetAttributeChangedSignal("Carrying"):Connect(function()
	HUD.setCarrying(player:GetAttribute("Carrying") == true)
end)
HUD.setLantern(player:GetAttribute("LanternOn") == true)
Effects.setLantern(player:GetAttribute("LanternOn") == true)
player:GetAttributeChangedSignal("Admin"):Connect(function()
	local on = player:GetAttribute("Admin") == true
	Effects.setAdminBright(on)
	HUD.setAdmin(on)
end)

---------------------------------------------------------------- 로비의 방
-- 방장(먼저 들어온 사람)이면 인원·난이도 선택 창이 뜸. "이대로 정하기"를 누르면 닫히고, [R] 로 다시 열어 바꿀 수 있음
local pickerOpen = false
local pickSize = 1
local pickDifficulty: string = Config.Difficulty.Default
local refreshRoom: () -> ()
local function showPicker()
	HUD.showRoomPicker(pickerOpen, Config.Lobby.MaxPlayers, pickSize, pickDifficulty, {
		Size = function(n: number)
			pickSize = n
			showPicker()
		end,
		Difficulty = function(key: string)
			pickDifficulty = key
			showPicker()
		end,
		Confirm = function()
			pickerOpen = false
			send("RoomSize", { Size = pickSize, Difficulty = pickDifficulty })
			showPicker()
		end,
	})
end
function refreshRoom()
	local room = (player:GetAttribute("Room") :: number?) or 0
	local leader = player:GetAttribute("RoomLeader") == true
	local size = (player:GetAttribute("RoomSize") :: number?) or 0
	local diffKey = (player:GetAttribute("RoomDifficulty") :: string?) or ""
	local level = Config.Difficulty.Levels[diffKey]
	if room == 0 or not leader then
		pickerOpen = false
	elseif size == 0 and not pickerOpen then
		-- 막 방장이 됨: 기본값으로 창을 엶
		pickerOpen = true
		pickSize = 1
		pickDifficulty = Config.Difficulty.Default
	end
	showPicker()
	local levelName = if level then level.Name else ""
	if room == 0 then
		HUD.setRoomHint("")
	elseif leader then
		HUD.setRoomHint(if size > 0 then string.format("%d번 방 · %d인 · %s 으로 정했습니다   [R] 다시 정하기", room, size, levelName) else "")
	else
		HUD.setRoomHint(
			if size > 0
				then string.format("%d번 방 · %d인 · %s 방입니다. 인원이 모이면 출발합니다", room, size, levelName)
				else string.format("%d번 방 · 방장이 인원과 난이도를 정하는 중입니다", room)
		)
	end
end
for _, name in { "Room", "RoomLeader", "RoomSize", "RoomDifficulty" } do
	player:GetAttributeChangedSignal(name):Connect(refreshRoom)
end
refreshRoom()
-- 방 인원이 다 모이면 출발 초읽기를 크게 띄움
local function refreshCountdown()
	HUD.setRoomCountdown((player:GetAttribute("RoomCountdown") :: number?) or 0)
end
player:GetAttributeChangedSignal("RoomCountdown"):Connect(refreshCountdown)
refreshCountdown()
-- [R] 또는 화면의 "방 설정" 버튼(터치 기기): 방장일 때만 생김
local onRoomKey = function(_, state)
	if state == Enum.UserInputState.Begin and player:GetAttribute("RoomLeader") == true then
		pickerOpen = not pickerOpen
		if pickerOpen then
			-- 지금 정해진 값에서 시작
			local size = (player:GetAttribute("RoomSize") :: number?) or 0
			local key = (player:GetAttribute("RoomDifficulty") :: string?) or ""
			pickSize = if size > 0 then size else 1
			pickDifficulty = if Config.Difficulty.Levels[key] then key else Config.Difficulty.Default
		end
		showPicker()
	end
	return Enum.ContextActionResult.Pass
end
local roomKeyBound = false
local function bindRoomKey(on: boolean)
	if on == roomKeyBound then
		return
	end
	roomKeyBound = on
	if on then
		ContextActionService:BindAction("DeadLakeRoomSize", onRoomKey, false, Enum.KeyCode.R)
	else
		ContextActionService:UnbindAction("DeadLakeRoomSize")
	end
end
local function refreshRoomKey()
	bindRoomKey(player:GetAttribute("RoomLeader") == true and ((player:GetAttribute("Room") :: number?) or 0) > 0)
end
for _, name in { "Room", "RoomLeader" } do
	player:GetAttributeChangedSignal(name):Connect(refreshRoomKey)
end
refreshRoomKey()

---------------------------------------------------------------- 부활
-- 쓰러진 뒤 서버가 알려 준 시각(ReviveUntil)까지 안내를 띄움. [V] 또는 화면 버튼: 부활권이 있으면 쓰고, 없으면 결제 창을 엶
local reviveBound = false
local function onReviveKey(_: string, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		if ((player:GetAttribute("ReviveTokens") :: number?) or 0) > 0 then
			send("Revive")
		else
			send("ReviveBuying") -- 결제하는 동안 서버가 부활 제안을 붙잡아 둠
			MarketplaceService:PromptProductPurchase(player, Config.Revive.ProductId)
		end
	end
	return Enum.ContextActionResult.Sink
end
if Config.Revive.ProductId > 0 then
	task.spawn(function()
		while true do
			task.wait(0.25)
			local untilTime = (player:GetAttribute("ReviveUntil") :: number?) or 0
			local left = math.ceil(untilTime - workspace:GetServerTimeNow())
			local phase = gs:GetAttribute("Phase")
			local playing = phase == "Playing" or phase == "Sealing" or phase == "Escape"
			local show = playing and left > 0 and player:GetAttribute("Status") == "Dead"
			if show then
				local tokens = (player:GetAttribute("ReviveTokens") :: number?) or 0
				HUD.setRevive(
					if tokens > 0
						then string.format("부활권 쓰기 [V] (%d장) · %d초", tokens, left)
						else string.format("부활하기 [V] · %d초", left)
				)
			else
				HUD.setRevive("")
			end
			if show ~= reviveBound then
				reviveBound = show
				if show then
					ContextActionService:BindAction("DeadLakeRevive", onReviveKey, false, Enum.KeyCode.V)
				else
					ContextActionService:UnbindAction("DeadLakeRevive")
				end
			end
		end
	end)
end

---------------------------------------------------------------- 서버 메시지
local playUi = Ambience.play

---------------------------------------------------------------- 쪽지
-- 같은 쪽지를 다시 [E] 하면 닫힘. 멀어지거나 붙잡히거나 죽어도 닫힘
local openNote: number? = nil
local openNoteAt: Vector3? = nil
local journalPos = 0 -- 찾은 쪽지 다시 보기([N])로 연 것이면 몇 번째를 보는 중인지. 0 = 그 자리에서 읽는 중이거나 닫힘
-- 시작하자마자 첫 쪽지가 펼쳐지는 동안에는 안내 문구(알림)를 띄우지 않고 모아 뒀다가, 쪽지를 닫으면 차례로 보여 줌
local heldBanners: { { Text: string, Time: number } } = {}
local holdUntil = 0 -- 이때까지 알림을 모아 둠 (쪽지가 끝내 안 열려도 풀리게 한도를 둠)
local autoNoteOpen = false -- 저절로 펼쳐진 첫 쪽지를 읽는 중
local draining = false
local function drainBanners()
	if draining then
		return
	end
	draining = true
	task.spawn(function()
		while #heldBanners > 0 and os.clock() >= holdUntil do
			local b = table.remove(heldBanners, 1) :: { Text: string, Time: number }
			HUD.banner(b.Text, b.Time)
			task.wait(math.min(b.Time, 6))
		end
		draining = false
	end)
end
local function showBanner(text: string, seconds: number)
	if os.clock() < holdUntil or draining then
		table.insert(heldBanners, { Text = text, Time = seconds })
		if not draining then
			-- 한도가 지나면 저절로 풀림
			task.delay(holdUntil - os.clock() + 0.05, function()
				if os.clock() >= holdUntil then
					drainBanners()
				end
			end)
		end
	else
		HUD.banner(text, seconds)
	end
end
local function closeNote()
	journalPos = 0
	if openNote then
		openNote = nil
		openNoteAt = nil
		HUD.hideNote()
	end
	if autoNoteOpen then
		autoNoteOpen = false
		holdUntil = 0
		drainBanners()
	end
end
local function toggleNote(index: number)
	local def = Config.Notes[index]
	if not def or openNote == index then
		closeNote()
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	journalPos = 0
	openNote = index
	openNoteAt = if hrp and hrp:IsA("BasePart") then hrp.Position else nil
	local title, body = Locale.note(index)
	HUD.showNote(title or def.Title, body or def.Body)
	playUi(Config.Sounds.Paper, 0.6, 1, 3)
end
-- 찾은 쪽지 다시 보기: 팀의 누구든 한 번 찾은 쪽지는 어디서든 [N] 으로 읽을 수 있음 (랜턴 없이도).
-- 누를 때마다 다음 쪽지로 넘어가고, 마지막 다음에는 닫힘
local function foundNotes(): { number }
	local list = {}
	-- 관리자 모드: 확인하기 쉽게 모든 쪽지를 찾은 것으로 침 (내 화면의 다시 보기에서만. 팀의 진행이나 기록에는 영향 없음)
	if player:GetAttribute("Admin") == true then
		for i = 1, #Config.Notes do
			table.insert(list, i)
		end
		return list
	end
	for part in string.gmatch((gs:GetAttribute("NotesRead") :: string?) or "", "%d+") do
		local i = tonumber(part)
		if i and Config.Notes[i] then
			table.insert(list, i)
		end
	end
	return list
end
-- 가장 최근에 찾은 쪽지 (다시 보기를 열면 이것부터 보임)
local newestNote = 0
do
	local known: { [number]: boolean } = {}
	local function track()
		local list = foundNotes()
		if #list == 0 then
			known = {}
			newestNote = 0
		end
		for _, i in list do
			if not known[i] then
				known[i] = true
				newestNote = i
			end
		end
	end
	gs:GetAttributeChangedSignal("NotesRead"):Connect(track)
	track()
end
local function journalAllowed(): boolean
	local status = player:GetAttribute("Status")
	return not (status == "Lobby" or status == "Grabbed" or grabbed)
end
-- 찾은 쪽지 가운데 pos 번째를 펼침
local function showJournal(pos: number)
	local list = foundNotes()
	local index = list[pos]
	if not index then
		return
	end
	local def = Config.Notes[index]
	local title, body = Locale.note(index)
	openNote = index
	openNoteAt = nil
	journalPos = pos
	local hint = if touch
		then string.format("찾은 쪽지 %d / %d", pos, #list)
		else string.format("찾은 쪽지 %d / %d · [←][→] 넘기기 · [N] 닫기", pos, #list)
	HUD.showNote(title or def.Title, body or def.Body, hint, true, pos > 1, pos < #list)
	playUi(Config.Sounds.Paper, 0.6, 1, 3)
end
-- [N]: 열려 있으면 닫고, 닫혀 있으면 가장 최근에 찾은 쪽지를 엶
local function toggleJournal()
	if journalPos > 0 then
		closeNote()
		return
	end
	if not journalAllowed() then
		return
	end
	local list = foundNotes()
	if #list == 0 then
		HUD.banner("아직 찾은 쪽지가 없습니다.", 2)
		return
	end
	showJournal(table.find(list, newestNote) or #list)
end
-- 쪽지를 앞뒤로 넘김 (화면의 ‹ › 단추, 방향키)
local function turnJournal(step: number)
	if journalPos > 0 then
		local pos = journalPos + step
		if pos >= 1 and pos <= #foundNotes() then
			showJournal(pos)
		end
	end
end
HUD.setNoteHandlers({
	Prev = function()
		turnJournal(-1)
	end,
	Next = function()
		turnJournal(1)
	end,
	Close = function()
		closeNote()
	end,
})
ContextActionService:BindAction("DeadLakeJournalTurn", function(_, state, input)
	if state == Enum.UserInputState.Begin and journalPos > 0 then
		turnJournal(if input.KeyCode == Enum.KeyCode.Left then -1 else 1)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Left, Enum.KeyCode.Right)
ContextActionService:BindAction("DeadLakeJournal", function(_, state)
	if state == Enum.UserInputState.Begin then
		toggleJournal()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.N)
-- 다시 보기가 열려 있는 동안: 숫자 키로 몇 번째 쪽지인지 바로 고름
do
	local NUMBER = {
		Enum.KeyCode.One,
		Enum.KeyCode.Two,
		Enum.KeyCode.Three,
		Enum.KeyCode.Four,
		Enum.KeyCode.Five,
		Enum.KeyCode.Six,
		Enum.KeyCode.Seven,
		Enum.KeyCode.Eight,
		Enum.KeyCode.Nine,
	}
	ContextActionService:BindAction("DeadLakeJournalPick", function(_, state, input)
		if state == Enum.UserInputState.Begin and journalPos > 0 then
			local pos = table.find(NUMBER, input.KeyCode)
			if pos and pos ~= journalPos then
				showJournal(pos)
			end
		end
		return Enum.ContextActionResult.Pass
	end, false, table.unpack(NUMBER))
end

RunService.Heartbeat:Connect(function()
	if not openNote then
		return
	end
	if journalPos > 0 then
		-- 다시 보기로 연 쪽지: 걸어 다녀도 닫히지 않고, 붙잡히거나 판이 끝나면 닫힘
		local status = player:GetAttribute("Status")
		if status == "Grabbed" or status == "Lobby" then
			closeNote()
		end
		return
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local away = hrp and hrp:IsA("BasePart") and openNoteAt and (hrp.Position - openNoteAt).Magnitude > 12
	if away or not hrp or player:GetAttribute("Status") ~= "Alive" then
		closeNote()
	end
end)

-- 상자에 숨는 순간 시점을 뚜껑 틈 정면으로 돌려 줌 (처음 한 번만. 그 뒤로는 자유롭게 둘러볼 수 있음)
do
	local frames = 0 -- 남은 맞춤 프레임 수 (몸이 눕혀지는 사이 카메라 자리가 바뀌므로 몇 프레임 동안 다시 맞춤)
	player:GetAttributeChangedSignal("HideLook"):Connect(function()
		frames = if typeof(player:GetAttribute("HideLook")) == "Vector3" then 6 else 0
	end)
	RunService:BindToRenderStep("DeadLakeHideLook", Enum.RenderPriority.Camera.Value + 1, function()
		if frames <= 0 then
			return
		end
		frames -= 1
		local target = player:GetAttribute("HideLook")
		local cam = workspace.CurrentCamera
		if typeof(target) ~= "Vector3" or not cam then
			frames = 0
			return
		end
		local from = cam.CFrame.Position
		local to = target - from
		if to.Magnitude > 0.3 then
			cam.CFrame = CFrame.lookAt(from, from + to.Unit)
		end
	end)
end

-- 상자에 숨어 있는 동안에는 내 화면에서만 풀을 감춤 (틈으로 내다보는 시야를 가리지 않게)
do
	local hidden: { BasePart } = {}
	local function refreshGrass()
		for _, part in hidden do
			part.LocalTransparencyModifier = 0
		end
		table.clear(hidden)
		if player:GetAttribute("Hiding") == nil or not Config.Hut.HideGrass then
			return
		end
		local map = workspace:FindFirstChild("DeadLake")
		local foliage = map and map:FindFirstChild("Foliage")
		local grass = foliage and foliage:FindFirstChild("Grass")
		if grass then
			for _, d in grass:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 1
					table.insert(hidden, d)
				end
			end
		end
	end
	player:GetAttributeChangedSignal("Hiding"):Connect(refreshGrass)
end

toClient.OnClientEvent:Connect(function(kind: string, data: any)
	if kind == "Notify" then
		showBanner(data.Text, data.Time or 3)
	elseif kind == "NoteSoon" then
		-- 곧 첫 쪽지가 펼쳐짐: 그때까지, 그리고 읽는 동안 안내 문구를 미룸
		holdUntil = os.clock() + (data.Hold or 30)
	elseif kind == "Danger" then
		Effects.setWarning(data.Level == 1)
	elseif kind == "Note" then
		toggleNote(data.Index)
		if data.Auto and openNote == data.Index then
			autoNoteOpen = true
		end
	elseif kind == "Grabbed" then
		closeNote()
		grabbed = data.CanMash ~= false
		HUD.showMash(true, data.CanMash ~= false)
		Effects.setWarning(true)
		Effects.setGrabShot(true)
		Effects.shake(0.9, 5)
		Effects.flash(0.4, 0.5)
	elseif kind == "JarFull" then
		Effects.jarHit()
	elseif kind == "Prank" then
		-- 팀원의 장난: 귀신 얼굴이 화면에 확 뜸 (붙잡힌 것은 아님)
		-- (Test = 관리자 미리 보기: 로비에서도 뜸)
		if not grabbed and (data.Test == true or player:GetAttribute("Status") == "Alive") then
			closeNote()
			Effects.prankFace(data.Time or Config.Prank.FaceTime, data.Feet)
		end
	elseif kind == "MashProgress" then
		HUD.setMash(data.Count, data.Required)
	elseif kind == "Released" then
		grabbed = false
		HUD.showMash(false)
		Effects.setWarning(false)
		Effects.setGrabShot(false)
	elseif kind == "Dragged" then
		grabbed = false
		HUD.showMash(false)
		Effects.setWarning(false)
		Effects.setGrabShot(false)
		-- 귀신이 일어서서 지긋이 쳐다본 뒤(Stare 초) 호수로 끌려가며 암전
		local total = data.Time or 2.5
		local stare = math.clamp(data.Stare or 0, 0, total)
		if stare > 0 then
			Effects.killFace(stare)
		end
		task.delay(stare, function()
			Effects.shake(total - stare, 10)
			Effects.flash(0.2, total - stare)
			Effects.dragBlackout(total - stare)
		end)
	elseif kind == "HutFound" then
		-- 숨은 상자 앞에 온 귀신이 나를 알아챔: 고개가 꺾이며 얼굴을 들이대는 순간에 맞춰 화면이 움찔함
		task.delay(data.Snap or 1, function()
			if player:GetAttribute("Hiding") ~= nil then
				-- 얼굴이 잘 보여야 하므로 화면은 흔들지 않음 (웃음소리는 귀신 쪽에서 남)
				Effects.flash(0.75, 0.5)
			end
		end)
	elseif kind == "HutKnock" then
		-- 숨은 상자를 귀신이 잡아 흔듦 (Last = 앞판이 뜯겨 나감)
		if data.Last then
			-- 뚜껑이 뜯기고 얼굴이 코앞으로 덮쳐 옴 (얼굴이 보이게 흔들림은 짧게)
			Effects.shake(0.25, 9)
			Effects.flash(0.45, 0.6)
			if data.Face then
				Effects.hutFace(data.Face)
			end
		else
			Effects.shake(0.2, 2.5) -- 흔들 때는 살짝만 (틈으로 얼굴이 보이게)
		end
	elseif kind == "Lantern" then
		playUi(Config.Sounds.Click, 0.5, if data.On then 1.1 else 0.95)
	elseif kind == "Trapped" then
		Effects.shake(0.5, 8)
		Effects.flash(0.5, 0.6)
		playUi(Config.Sounds.TrapSnap, 0.6, 1)
	elseif kind == "Hunt" then
		HUD.setGhost(data.State, data.Target == player.Name)
		Ambience.setHunted(data.State == "Hunting" and data.Target == player.Name)
		Effects.setHunted(data.State == "Hunting" and data.Target == player.Name)
		if data.State == "Hunting" and data.Target == player.Name then
			playUi(Config.Sounds.Stinger, Config.Audio.StingerVolume, 0.95)
			Effects.setWarning(true)
			HUD.banner("귀신이 당신을 발견했다! 랜턴을 끄고 도망쳐라!", 3)
			task.delay(1.2, function()
				Effects.setWarning(false)
			end)
		elseif data.State == "Hunting" and player:GetAttribute("Status") == "Alive" then
			-- 팀원이 발견됐을 때: 흐느낌이 작게 들림
			playUi(Config.Sounds.Stinger, Config.Audio.StingerTeamVolume, 0.95)
		elseif data.State == "Sealed" then
			Effects.setWarning(false)
		end
	elseif kind == "SpiritFlash" then
		SpiritFlash.play(data)
	elseif kind == "Sfx" then
		if data == "Fill" then
			playUi(Config.Sounds.Fill, 0.6, 1)
		elseif data == "Pour" then
			playUi(Config.Sounds.Pour, 0.5, 1)
		elseif data == "Gate" then
			playUi(Config.Sounds.Gate, 0.5, 0.9)
		elseif data == "Seal" then
			playUi(Config.Sounds.Bell, 1, 0.8)
			playUi(Config.Sounds.Rumble, 0.8, 1, 6)
			Effects.shake(2.5, 4)
			closeNote()
			Effects.sealScene()
		end
	end
end)

---------------------------------------------------------------- 입력
ContextActionService:BindAction("DeadLakeSprint", function(_, state)
	if state == Enum.UserInputState.Begin then
		send("Sprint", true)
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		send("Sprint", false)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)

-- 놀래키기 미리 보기: 관리자 모드(P)를 켠 상태에서 T. 내 화면에만 뜸 (서버가 관리자인지 확인)
ContextActionService:BindAction("DeadLakePrankTest", function(_, state)
	if state == Enum.UserInputState.Begin and player:GetAttribute("Admin") == true then
		send("PrankTest")
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.T)

-- 항아리 효과 미리 듣기: 관리자 모드(P)를 켠 상태에서 J. 내 화면에서만 소리와 흔들림이 남
ContextActionService:BindAction("DeadLakeJarHitTest", function(_, state)
	if state == Enum.UserInputState.Begin and player:GetAttribute("Admin") == true then
		Effects.jarHit()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.J)

-- 항아리 소리 후보 골라 듣기: 관리자 모드에서 K 를 누를 때마다 다음 후보가 남 (화면에 번호가 뜸)
local jarChoice = 0
ContextActionService:BindAction("DeadLakeJarHitChoice", function(_, state)
	if state == Enum.UserInputState.Begin and player:GetAttribute("Admin") == true then
		local list = Config.Sounds.JarHitChoices
		jarChoice = jarChoice % #list + 1
		HUD.banner(string.format("%d / %d", jarChoice, #list), 2)
		Effects.jarHit(list[jarChoice])
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.K)

-- 엔딩 미리 보기: 관리자 모드(P)를 켠 상태에서 L = 소멸 장면, O = 후일담 쪽지가 뜨는 결과 화면. 내 화면에서만 나옴
ContextActionService:BindAction("DeadLakeEndingTest", function(_, state, input)
	if state == Enum.UserInputState.Begin and player:GetAttribute("Admin") == true then
		if input.KeyCode == Enum.KeyCode.L then
			playUi(Config.Sounds.Bell, 1, 0.8)
			playUi(Config.Sounds.Rumble, 0.8, 1, 6)
			Effects.shake(2.5, 4)
			Effects.sealScene()
			-- 미리 보기가 끝나면 사라졌던 그 여자를 다시 보이게 함
			task.delay(Config.Ending.DissolveStart + Config.Ending.DissolveTime + 2, function()
				Effects.restoreGhost()
			end)
		else
			HUD.showResult(true, "1명이 살아서 돌아왔습니다.")
			task.delay(8, function()
				HUD.setPhase((gs:GetAttribute("Phase") :: string?) or "Waiting")
			end)
		end
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.L, Enum.KeyCode.O)

-- 탈출 단계 바로 시험: U. 서버가 허용된 사람(Studio 에서는 누구나)인지 확인한 뒤 봉인 장면부터 탈출 단계로 건너뜀
ContextActionService:BindAction("DeadLakeEscapeTest", function(_, state)
	if state == Enum.UserInputState.Begin then
		send("EscapeTest")
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.U)

-- 관리자(테스트) 모드: P. 서버가 허용된 사람인지 확인한 뒤 Admin 속성을 바꿈
ContextActionService:BindAction("DeadLakeAdmin", function(_, state)
	if state == Enum.UserInputState.Begin then
		send("Admin")
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.P)

ContextActionService:BindAction("DeadLakeLantern", function(_, state)
	if state == Enum.UserInputState.Begin then
		send("Lantern")
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.F, Enum.KeyCode.ButtonY)

ContextActionService:BindAction("DeadLakeDrop", function(_, state)
	if state == Enum.UserInputState.Begin and player:GetAttribute("Carrying") == true then
		send("DropBucket")
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.G, Enum.KeyCode.ButtonX)

-- 탈출 단계에서 원령이 달라붙어 있는가 (뿌리치기로 떼어냄)
local function clung(): boolean
	return not grabbed and ((player:GetAttribute("SpiritCount") :: number?) or 0) > 0 and player:GetAttribute("Status") == "Alive"
end
do
	local shown = false -- 원령 때문에 뿌리치기 표시를 띄워 둔 상태 (귀신에게 붙잡혔을 때의 표시는 건드리지 않음)
	local function refresh()
		if grabbed then
			shown = false
			return
		end
		local n = (player:GetAttribute("SpiritCount") :: number?) or 0
		local on = clung()
		if on or shown then
			HUD.showMash(on, true)
		end
		shown = on
		if on then
			HUD.setMash((player:GetAttribute("SpiritMash") :: number?) or 0, Config.Spirits.MashPer)
			Effects.shake(0.25, 3 + n)
		end
	end
	player:GetAttributeChangedSignal("SpiritCount"):Connect(refresh)
	player:GetAttributeChangedSignal("Status"):Connect(refresh)
	player:GetAttributeChangedSignal("SpiritMash"):Connect(function()
		if clung() then
			HUD.setMash((player:GetAttribute("SpiritMash") :: number?) or 0, Config.Spirits.MashPer)
		end
	end)
end

ContextActionService:BindAction("DeadLakeMash", function(_, state)
	if state == Enum.UserInputState.Begin and grabbed then
		send("Mash")
		Effects.shake(0.1, 2)
	elseif state == Enum.UserInputState.Begin and clung() then
		send("SpiritMash")
		Effects.shake(0.1, 2)
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)

---------------------------------------------------------------- 터치 기기용 화면 버튼 (점프 버튼 둘레)
if touch then
	local DARK = Color3.fromRGB(28, 26, 24)
	TouchControls.add("Lantern", "랜턴", 0, 1, 1, Color3.fromRGB(120, 84, 30), function(down)
		if down then
			send("Lantern")
		end
	end)
	TouchControls.add("Sprint", "달리기", -1, 0, 1, DARK, function(down)
		send("Sprint", down)
	end)
	TouchControls.add("Drop", "버리기", -1, 1, 1, DARK, function(down)
		if down and player:GetAttribute("Carrying") == true then
			send("DropBucket")
		end
	end)
	TouchControls.add("Mash", "뿌리치기", -1.2, 1.3, 1.9, Color3.fromRGB(150, 36, 30), function(down)
		if down and clung() then
			send("SpiritMash")
		elseif down and grabbed then
			send("Mash")
			Effects.shake(0.1, 2)
		end
	end)
	TouchControls.add("Room", "방 설정", 0, 1, 1, Color3.fromRGB(96, 46, 40), function(down)
		if down then
			onRoomKey("", Enum.UserInputState.Begin)
		end
	end)
	TouchControls.add("Revive", "부활", -0.6, 1.2, 1.6, Color3.fromRGB(150, 110, 30), function(down)
		if down then
			onReviveKey("", Enum.UserInputState.Begin)
		end
	end)
	-- 관전 중: 대상 바꾸기 (키보드의 ← →). 부활 버튼과 겹치지 않게 그 왼쪽에 둠
	TouchControls.add("SpecPrev", "‹", -3, 1, 1, DARK, function(down)
		if down then
			Spectate.cycle(-1)
		end
	end)
	TouchControls.add("SpecNext", "›", -2, 1, 1, DARK, function(down)
		if down then
			Spectate.cycle(1)
		end
	end)
	TouchControls.add("Journal", "쪽지", -2, 0, 1, Color3.fromRGB(70, 58, 40), function(down)
		if down then
			toggleJournal()
		end
	end)
	-- 상황에 맞는 버튼만 보임
	task.spawn(function()
		while true do
			local status = player:GetAttribute("Status")
			local alive = status == "Alive"
			TouchControls.show("Lantern", alive and not grabbed)
			TouchControls.setLit("Lantern", player:GetAttribute("LanternOn") == true)
			TouchControls.show("Sprint", alive and not grabbed)
			TouchControls.show("Drop", alive and not grabbed and player:GetAttribute("Carrying") == true)
			TouchControls.show("Mash", grabbed or clung())
			TouchControls.show("SpecPrev", Spectate.isActive())
			TouchControls.show("SpecNext", Spectate.isActive())
			TouchControls.show("Room", status == "Lobby" and roomKeyBound)
			TouchControls.show("Revive", reviveBound)
			TouchControls.show("Journal", status ~= "Lobby" and status ~= nil and not grabbed and ((gs:GetAttribute("Notes") :: number?) or 0) > 0)
			task.wait(0.15)
		end
	end)
end

print("[DeadLake] 클라이언트 준비 완료")
