-- 기록: 탈출 횟수·난이도별 탈출·판 수·부활권을 DataStore 에 저장하고, 배지를 줌.
-- 저장소를 못 쓰는 환경(Studio 에서 API 접근이 꺼져 있을 때 등)에서는 그 접속 동안만 기억함.
-- 불러오기에 실패한 사람의 기록은 덮어쓰지 않음 (0 으로 지워 버리는 일을 막음).
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)

type Record = {
	Escapes: number,
	Runs: number,
	ByDifficulty: { [string]: number },
	Tokens: number, -- 부활권
	Receipts: { string }, -- 처리한 결제 영수증 (중복 지급 방지, 최근 것만)
}
-- Local = 저장소 없이 이 접속 동안만 기억함 (Studio 에서 API 접근이 꺼져 있을 때). 저장은 건너뛰고 성공으로 침
type Entry = { Data: Record, Loaded: boolean, Dirty: boolean, Local: boolean? }

local StatsSystem = {}
local entries: { [Player]: Entry } = {}
local store: DataStore? = nil

local function blank(): Record
	return { Escapes = 0, Runs = 0, ByDifficulty = {}, Tokens = 0, Receipts = {} }
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

local function publish(player: Player, e: Entry)
	player:SetAttribute("ReviveTokens", e.Data.Tokens)
	local board = player:FindFirstChild("leaderstats")
	local value = board and board:FindFirstChild("탈출")
	if value and value:IsA("IntValue") then
		value.Value = e.Data.Escapes
	end
end

-- 저장소에서 기록을 읽어 옴. 성공하면 Loaded. Studio 에서 저장소를 못 쓰면 이 접속 동안만 기억하는 것으로 둠
local function fetch(player: Player, e: Entry)
	local ds = store
	local ok, saved = false, nil :: any
	if ds then
		ok, saved = pcall(function()
			return ds:GetAsync(key(player))
		end)
	end
	if ok then
		e.Loaded = true
		if type(saved) == "table" then
			local d = e.Data
			d.Escapes = tonumber(saved.Escapes) or 0
			d.Runs = tonumber(saved.Runs) or 0
			d.Tokens = (tonumber(saved.Tokens) or 0) + d.Tokens
			d.ByDifficulty = if type(saved.ByDifficulty) == "table" then saved.ByDifficulty else {}
			d.Receipts = if type(saved.Receipts) == "table" then saved.Receipts else {}
		end
	elseif RunService:IsStudio() then
		e.Loaded = true
		e.Local = true
	else
		warn("[DeadLake] 기록을 불러오지 못함:", player.Name, saved)
	end
end

local function load(player: Player)
	local e: Entry = { Data = blank(), Loaded = false, Dirty = false }
	entries[player] = e
	local board = Instance.new("Folder")
	board.Name = "leaderstats"
	local value = Instance.new("IntValue")
	value.Name = "탈출"
	value.Parent = board
	board.Parent = player
	fetch(player, e)
	if player.Parent then
		publish(player, e)
	end
end

-- 저장. 성공했는지 돌려줌 (저장소가 없거나 불러오기에 실패했으면 false)
local function save(player: Player): boolean
	local e = entries[player]
	if e and e.Local then
		e.Dirty = false
		return true
	end
	local ds = store
	if not e or not ds or not e.Loaded then
		return false
	end
	local ok, err = pcall(function()
		ds:SetAsync(key(player), e.Data)
	end)
	if ok then
		e.Dirty = false
	else
		warn("[DeadLake] 기록 저장 실패:", player.Name, err)
	end
	return ok
end

local function touch(player: Player): Entry?
	local e = entries[player]
	if e then
		e.Dirty = true
		publish(player, e)
	end
	return e
end

-- 배지 지급 (Config.Badges 에 ID 가 0 이면 건너뜀)
function StatsSystem.award(player: Player, badgeKey: string)
	local id = (Config.Badges :: any)[badgeKey]
	if type(id) ~= "number" or id <= 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			if not BadgeService:UserHasBadgeAsync(player.UserId, id) then
				BadgeService:AwardBadge(player.UserId, id)
			end
		end)
		if not ok then
			warn("[DeadLake] 배지 지급 실패:", badgeKey, err)
		end
	end)
end

function StatsSystem.onRunStart(players: { Player })
	for _, p in players do
		local e = touch(p)
		if e then
			e.Data.Runs += 1
		end
	end
end

-- 탈출 성공. solo = 혼자 시작한 판, allNotes = 쪽지를 전부 읽은 판
function StatsSystem.onEscape(player: Player, difficulty: string, solo: boolean, allNotes: boolean)
	local e = touch(player)
	if not e then
		return
	end
	local d = e.Data
	d.Escapes += 1
	d.ByDifficulty[difficulty] = (d.ByDifficulty[difficulty] or 0) + 1
	publish(player, e)
	StatsSystem.award(player, "FirstEscape")
	if difficulty == "Hard" then
		StatsSystem.award(player, "HardEscape")
	end
	if solo then
		StatsSystem.award(player, "SoloEscape")
	end
	if allNotes then
		StatsSystem.award(player, "AllNotes")
	end
	task.spawn(save, player)
end

function StatsSystem.tokens(player: Player): number
	local e = entries[player]
	return if e then e.Data.Tokens else 0
end

function StatsSystem.hasReceipt(player: Player, receipt: string): boolean
	local e = entries[player]
	return e ~= nil and table.find(e.Data.Receipts, receipt) ~= nil
end

-- 결제로 부활권 1장 적립. 저장까지 성공해야 true (실패하면 적립을 되돌림 → 로블록스가 결제를 다시 알려 줌)
function StatsSystem.addToken(player: Player, receipt: string): boolean
	local e = entries[player]
	if not e then
		return false
	end
	if not e.Loaded then
		-- 들어올 때 기록을 못 읽은 사람: 한 번 더 읽어 봄 (그대로 두면 결제가 끝없이 처리되지 않음)
		fetch(player, e)
		if not e.Loaded then
			return false
		end
	end
	local d = e.Data
	d.Tokens += 1
	table.insert(d.Receipts, receipt)
	while #d.Receipts > 30 do
		table.remove(d.Receipts, 1)
	end
	if save(player) then
		publish(player, e)
		return true
	end
	d.Tokens -= 1
	table.remove(d.Receipts)
	return false
end

-- 부활권 1장 사용
function StatsSystem.useToken(player: Player): boolean
	local e = entries[player]
	if not e or e.Data.Tokens <= 0 then
		return false
	end
	e.Data.Tokens -= 1
	touch(player)
	task.spawn(save, player)
	return true
end

function StatsSystem.saveAll()
	for player, e in entries do
		if e.Dirty then
			save(player)
		end
	end
end

function StatsSystem.init()
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore("DeadLakeStats_v1")
	end)
	if ok then
		store = ds
	else
		warn("[DeadLake] 기록 저장소를 쓸 수 없음 (이번 접속 동안만 기억):", ds)
	end
	Players.PlayerAdded:Connect(load)
	for _, p in Players:GetPlayers() do
		task.spawn(load, p)
	end
	Players.PlayerRemoving:Connect(function(player)
		local e = entries[player]
		if e and e.Dirty then
			save(player)
		end
		entries[player] = nil
	end)
	game:BindToClose(function()
		StatsSystem.saveAll()
	end)
end

return StatsSystem
