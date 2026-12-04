-- 명예의 전당: 가장 빨리 탈출한 사람들. 난이도별로 사람마다 가장 좋은 기록 하나를 남기고, 로비의 나무판에 적어 둠.
-- 기록은 판이 시작된 때부터 그 사람이 문을 나선 때까지의 시간. 판은 팀 전용 서버에서 끝나므로 로비 서버는 주기적으로 다시 읽어 옴.
-- 저장소를 못 쓰는 환경(Studio 등)에서는 판만 세우고 기록은 남기지 않음.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)

local H = Config.Hall
local WOOD = Color3.fromRGB(52, 42, 32)
local INK = Color3.fromRGB(20, 14, 10)

local HallOfFame = {}
local stores: { [string]: OrderedDataStore } = {}
local teamStores: { [string]: DataStore } = {}
-- 읽어 온 팀 명단 (난이도 → UserId → 명단). 기록 시간이 그대로면 다시 읽지 않음
local teamCache: { [string]: { [number]: { Centis: number, Team: { number }, Run: string, At: number } } } = {}
local names: { [number]: string } = {}
local detailFolder: Folder? = nil
local HttpService = game:GetService("HttpService")
local rowLabels: { [string]: { TextLabel } } = {}

-- 100분의 1초 단위 정수 → "3:07.4"
function HallOfFame.format(centis: number): string
	local s = centis / 100
	return string.format("%d:%04.1f", math.floor(s / 60), s % 60)
end

local function storeFor(difficulty: string): OrderedDataStore?
	if stores[difficulty] then
		return stores[difficulty]
	end
	local ok, ds = pcall(function()
		return DataStoreService:GetOrderedDataStore("DeadLakeBestTime_v1_" .. difficulty)
	end)
	if ok then
		stores[difficulty] = ds
		return ds
	end
	return nil
end

-- 기록마다 같이 탈출한 팀 명단을 따로 적어 둠 (순위 저장소는 숫자만 담을 수 있어서)
local function teamStoreFor(difficulty: string): DataStore?
	if teamStores[difficulty] then
		return teamStores[difficulty]
	end
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore("DeadLakeBestTeam_v1_" .. difficulty)
	end)
	if ok then
		teamStores[difficulty] = ds
		return ds
	end
	return nil
end

-- 한 기록에 같이 탈출한 사람들의 명단을 적음. centis = 그 기록 값, team = 탈출에 성공한 사람들의 UserId,
-- runKey = 그 판을 가리키는 글자. 팀원이 뒤이어 탈출할 때마다 다시 불러 명단을 늘림
function HallOfFame.saveTeam(userId: number, difficulty: string, centis: number, team: { number }, runKey: string)
	local ts = teamStoreFor(difficulty)
	if not H.Enabled or RunService:IsStudio() or not ts or #team == 0 then
		return
	end
	local ok, err = pcall(function()
		ts:SetAsync(tostring(userId), { Team = team, Run = runKey, Centis = centis, At = os.time() })
	end)
	if not ok then
		warn("[DeadLake] 팀 명단 저장 실패:", userId, err)
	end
end

-- 탈출 기록을 올림. 그 사람의 이전 기록보다 빠를 때만 바뀜. 새 최고 기록인지와 올린 값(100분의 1초)을 돌려줌
function HallOfFame.submit(player: Player, difficulty: string, seconds: number): (boolean, number)
	local value = math.floor(seconds * 100 + 0.5)
	if not H.Enabled or RunService:IsStudio() or seconds < H.MinTime then
		return false, value
	end
	local ds = storeFor(difficulty)
	if not ds then
		return false, value
	end
	local improved = false
	local ok, err = pcall(function()
		ds:UpdateAsync(tostring(player.UserId), function(old)
			if type(old) ~= "number" or value < old then
				improved = true
				return value
			end
			improved = false
			return nil
		end)
	end)
	if not ok then
		warn("[DeadLake] 탈출 기록 저장 실패:", player.Name, err)
		return false, value
	end
	return improved, value
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and type(name) == "string" then name else "?"
	if ok then
		names[userId] = result
	end
	return result
end

local lookups = 0 -- 이번 차례에 팀 명단을 읽은 횟수

-- 한 기록의 팀 명단. 명단이 없거나 그 뒤로 기록이 바뀌었으면 본인 혼자로 침 (명단 기능이 생기기 전의 기록도 그대로 남음)
local function teamOf(difficulty: string, userId: number, centis: number): ({ number }, string)
	local cache = teamCache[difficulty]
	if not cache then
		cache = {}
		teamCache[difficulty] = cache
	end
	local hit = cache[userId]
	-- 막 올라온 기록은 그 판의 팀원이 아직 탈출하는 중일 수 있으니 한동안은 다시 읽어 명단을 새로 받음
	if hit and hit.Centis == centis and os.time() - hit.At > H.TeamSettleTime then
		return hit.Team, hit.Run
	end
	local team, run = { userId }, "u" .. userId
	-- 명단이 아직 안 적힌 기록(방금 올라왔거나, 명단 기능 전의 기록)은 처음 본 때부터 한동안만 다시 읽음
	local at = os.time()
	if hit and hit.Centis == centis then
		team, run, at = hit.Team, hit.Run, hit.At -- 이번에 못 읽으면 전에 읽은 명단을 그대로 씀
	end
	local ts = teamStoreFor(difficulty)
	local readOk = false
	-- 한 번에 읽는 양을 제한함 (저장소 요청 한도). 못 읽은 것은 일단 혼자 이름으로 두고 다음 차례에 마저 읽음
	if ts and lookups < H.LookupsPerRefresh then
		lookups += 1
		local ok, saved = pcall(function()
			return ts:GetAsync(tostring(userId))
		end)
		readOk = ok
		if ok and type(saved) == "table" and saved.Centis == centis and type(saved.Team) == "table" and #saved.Team > 0 then
			-- 기록의 주인을 맨 앞에, 그 뒤로 같이 탈출한 팀원
			team = { userId }
			for _, id in saved.Team do
				if type(id) == "number" and id ~= userId then
					table.insert(team, id)
				end
			end
			at = if type(saved.At) == "number" then saved.At else 0
			if type(saved.Run) == "string" and saved.Run ~= "" then
				run = saved.Run
			end
		end
	end
	if readOk then
		cache[userId] = { Centis = centis, Team = team, Run = run, At = at }
	end
	return team, run
end

-- 판의 한 줄에 들어가게 이름을 글자 단위로 줄임. 자동 줄임은 낱말 단위라 이름이 길면 통째로 사라지기 때문
local function fitRow(label: TextLabel, head: string, name: string, tail: string): string
	local width = if label.AbsoluteSize.X > 0 then label.AbsoluteSize.X else 180
	local function fits(str: string): boolean
		local ok, size = pcall(function()
			return TextService:GetTextSize(str, label.TextSize, label.Font, Vector2.new(10000, 100))
		end)
		return not ok or size.X <= width - 4
	end
	if fits(head .. name .. tail) then
		return head .. name .. tail
	end
	for n = #name - 1, 1, -1 do
		local str = head .. string.sub(name, 1, n) .. "…" .. tail
		if fits(str) then
			return str
		end
	end
	return head .. "…" .. tail
end

local function refresh()
	for _, difficulty in Config.Difficulty.Order do
		lookups = 0 -- 난이도마다 따로 셈 (앞 난이도가 한도를 다 써서 뒤 난이도 명단을 못 읽는 일이 없게)
		local labels = rowLabels[difficulty]
		local ds = storeFor(difficulty)
		if labels and ds then
			local ok, page = pcall(function()
				-- MergeRuns 를 켜면 같은 판의 줄들을 하나로 묶으므로 그만큼 넉넉히 읽음
				return ds:GetSortedAsync(true, math.min(100, H.DetailRows * (if H.MergeRuns then 4 else 1)))
			end)
			if ok then
				local list = page:GetCurrentPage()
				local records = {}
				local seenRun: { [string]: boolean } = {}
				-- 이미 적힌 줄의 팀원들: 같은 시간으로 올라온 그 사람의 줄은 명단을 읽지 않고도 같은 판으로 묶음
				local claimed: { [number]: number } = {}
				for _, entry in ipairs(list) do
					local userId = tonumber(entry.key) or 0
					if H.MergeRuns and claimed[userId] == entry.value then
						continue
					end
					local team, run = teamOf(difficulty, userId, entry.value)
					if not (H.MergeRuns and seenRun[run]) then
						seenRun[run] = true
						for _, id in team do
							claimed[id] = entry.value
						end
						local who = {}
						for _, id in team do
							table.insert(who, nameOf(id))
						end
						table.insert(records, {
							Rank = #records + 1,
							UserId = userId,
							Username = table.concat(who, ", "),
							First = who[1],
							Others = #who - 1,
							Centis = entry.value,
						})
						if #records >= H.DetailRows then
							break
						end
					end
				end
				if detailFolder then
					local value = detailFolder:FindFirstChild(difficulty)
					if value then
						value.Value = HttpService:JSONEncode(records)
						value:SetAttribute("Status", "Ready")
					end
				end
				for i, label in labels do
					local record = records[i]
					if record then
						-- 시간을 앞에 둠. 판에는 첫 사람 이름과 "+같이 탈출한 수"만 적음 (전체 명단은 자세히 보기)
						local head = string.format("%d.  %s  ", i, HallOfFame.format(record.Centis))
						local tail = if record.Others > 0 then string.format(" +%d", record.Others) else ""
						label.Text = fitRow(label, head, record.First, tail)
					else
						label.Text = string.format("%d.  -", i)
					end
				end
			else
				if detailFolder then
					local value = detailFolder:FindFirstChild(difficulty)
					if value then
						value:SetAttribute("Status", if value.Value == "[]" then "Error" else "Stale")
					end
				end
				warn("[DeadLake] 명예의 전당을 읽지 못함:", difficulty, page)
			end
		end
	end
end

-- 로비에 나무판을 세움. frame = 판이 서는 자리 (앞면이 -Z, 모닥불 쪽)
function HallOfFame.build(parent: Instance, frame: CFrame)
	if not H.Enabled then
		return
	end
	local model = Instance.new("Model")
	model.Name = "HallOfFame"
	model.Parent = parent
	detailFolder = Instance.new("Folder")
	detailFolder.Name = "HallDetails"
	detailFolder.Parent = model
	for _, key in ipairs(Config.Difficulty.Order) do
		local value = Instance.new("StringValue")
		value.Name = key
		value.Value = "[]"
		value:SetAttribute("Status", "Loading")
		value.Parent = detailFolder
	end
	local function part(props: { [string]: any }): Part
		props.Parent = model
		return Util.part(props)
	end
	for _, x in { -7.9, 7.9 } do
		part({ Name = "Post", Size = Vector3.new(0.7, 12.4, 0.7), CFrame = frame * CFrame.new(x, 6.2, 0.1), Color = WOOD, Material = Enum.Material.Wood })
	end
	local board = part({
		Name = "Board",
		Size = Vector3.new(15, 9, 0.3),
		CFrame = frame * CFrame.new(0, 6.6, -0.2),
		Color = Color3.fromRGB(104, 84, 60),
		Material = Enum.Material.WoodPlanks,
	})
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

	local anchor = Instance.new("Attachment")
	anchor.Name = "DetailsAnchor"
	anchor.Position = Vector3.new(0, -2, -0.4)
	anchor.Parent = board
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HallDetailsPrompt"
	prompt.ActionText = "자세히 보기"
	prompt.ObjectText = "명예의 전당"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.15
	sg.Brightness = 1.8
	sg.Parent = board
	local function text(pos: UDim2, size: UDim2, str: string, textSize: number, color: Color3, align: Enum.TextXAlignment): TextLabel
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Position = pos
		t.Size = size
		t.Text = str
		t.TextSize = textSize
		t.Font = Enum.Font.GothamBold
		t.TextColor3 = color
		t.TextXAlignment = align
		t.TextTruncate = Enum.TextTruncate.AtEnd
		t.Parent = sg
		return t
	end
	text(UDim2.fromOffset(0, 10), UDim2.new(1, 0, 0, 48), H.Title, 40, INK, Enum.TextXAlignment.Center)
	text(UDim2.fromOffset(0, 58), UDim2.new(1, 0, 0, 30), H.Sub, 22, Color3.fromRGB(150, 16, 16), Enum.TextXAlignment.Center)
	local order = Config.Difficulty.Order
	for c, difficulty in order do
		local x = (c - 1) / #order
		local level = Config.Difficulty.Levels[difficulty]
		text(UDim2.new(x, 14, 0, 100), UDim2.new(1 / #order, -20, 0, 34), level.Name, 28, INK, Enum.TextXAlignment.Left)
		local labels = {}
		for i = 1, H.Rows do
			labels[i] =
				text(UDim2.new(x, 14, 0, 106 + i * 28), UDim2.new(1 / #order, -20, 0, 26), string.format("%d.  -", i), 19, INK, Enum.TextXAlignment.Left)
		end
		rowLabels[difficulty] = labels
	end

	task.spawn(function()
		while true do
			-- 로비가 치워져 있는 동안(이 서버에서 판이 도는 동안)에는 읽지 않음
			if model:IsDescendantOf(workspace) then
				refresh()
			end
			task.wait(H.Refresh)
		end
	end)
end

return HallOfFame
