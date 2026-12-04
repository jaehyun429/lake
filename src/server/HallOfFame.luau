-- 명예의 전당: 가장 빨리 탈출한 사람들. 난이도별로 사람마다 가장 좋은 기록 하나를 남기고, 로비의 나무판에 적어 둠.
-- 기록은 판이 시작된 때부터 그 사람이 문을 나선 때까지의 시간. 판은 팀 전용 서버에서 끝나므로 로비 서버는 주기적으로 다시 읽어 옴.
-- 저장소를 못 쓰는 환경(Studio 등)에서는 판만 세우고 기록은 남기지 않음.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)

local H = Config.Hall
local WOOD = Color3.fromRGB(52, 42, 32)
local INK = Color3.fromRGB(20, 14, 10)

local HallOfFame = {}
local stores: { [string]: OrderedDataStore } = {}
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

-- 탈출 기록을 올림. 그 사람의 이전 기록보다 빠를 때만 바뀜. 새 최고 기록이면 true
function HallOfFame.submit(player: Player, difficulty: string, seconds: number): boolean
	if not H.Enabled or RunService:IsStudio() or seconds < H.MinTime then
		return false
	end
	local ds = storeFor(difficulty)
	if not ds then
		return false
	end
	local value = math.floor(seconds * 100 + 0.5)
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
		return false
	end
	return improved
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

local function refresh()
	for _, difficulty in Config.Difficulty.Order do
		local labels = rowLabels[difficulty]
		local ds = storeFor(difficulty)
		if labels and ds then
			local ok, page = pcall(function()
				return ds:GetSortedAsync(true, H.Rows)
			end)
			if ok then
				local list = page:GetCurrentPage()
				local records = {}
				for rank, entry in ipairs(list) do
					table.insert(records, { Rank = rank, UserId = tonumber(entry.key) or 0, Username = nameOf(tonumber(entry.key) or 0), Centis = entry.value })
				end
				if detailFolder then
					local value = detailFolder:FindFirstChild(difficulty)
					if value then
						value.Value = HttpService:JSONEncode(records)
						value:SetAttribute("Status", "Ready")
					end
				end
				for i, label in labels do
					local entry = list[i]
					if entry then
						label.Text = string.format("%d.  %s   %s", i, nameOf(tonumber(entry.key) or 0), HallOfFame.format(entry.value))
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
