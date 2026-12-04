local Players = game:GetService("Players")
local PPS = game:GetService("ProximityPromptService")
local CAS = game:GetService("ContextActionService")
local RS = game:GetService("RunService")
local Http = game:GetService("HttpService")
local player = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "HallDetailsUI"
gui.ResetOnSpawn = false
gui.DisplayOrder = 60
gui.Parent = player:WaitForChild("PlayerGui")
local function make(kind, props, parent)
	local o = Instance.new(kind)
	for k, v in pairs(props) do
		o[k] = v
	end
	o.Parent = parent
	return o
end
local shade = make("TextButton", {
	Name = "Backdrop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.35,
	Text = "",
	Visible = false,
	AutoButtonColor = false,
}, gui)
local panel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(720, 480),
	BackgroundColor3 = Color3.fromRGB(28, 26, 23),
}, shade)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, panel)
local function label(parent, text, pos, size, fontSize)
	return make("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		Position = pos,
		Size = size,
		TextColor3 = Color3.fromRGB(237, 230, 214),
		Font = Enum.Font.GothamMedium,
		TextSize = fontSize,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, parent)
end
label(panel, "명예의 전당", UDim2.fromOffset(20, 14), UDim2.new(1, -80, 0, 34), 24)
local close = make("TextButton", {
	Name = "Close",
	Text = "×",
	Position = UDim2.new(1, -50, 0, 12),
	Size = UDim2.fromOffset(36, 36),
	BackgroundTransparency = 1,
	TextSize = 30,
	TextColor3 = Color3.new(1, 1, 1),
	Modal = true,
}, panel)
local tabs = {}
local names = { Easy = "쉬움", Normal = "중간", Hard = "어려움" }
local order = { "Easy", "Normal", "Hard" }
local selected = "Easy"
local current
local connections = {}
local enabledBefore
local header = make("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 106), Size = UDim2.new(1, -32, 0, 30) }, panel)
label(header, "순위", UDim2.fromOffset(0, 0), UDim2.fromOffset(42, 30), 14)
label(header, "아이디", UDim2.fromOffset(48, 0), UDim2.new(1, -153, 0, 30), 14)
label(header, "기록 시간", UDim2.new(1, -100, 0, 0), UDim2.fromOffset(100, 30), 14)
local list = make("ScrollingFrame", {
	Name = "Records",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(16, 140),
	Size = UDim2.new(1, -32, 1, -186),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 4,
}, panel)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
local status = label(panel, "", UDim2.new(0, 16, 1, -36), UDim2.new(1, -32, 0, 24), 12)
local function render()
	for _, o in ipairs(list:GetChildren()) do
		if o:IsA("GuiObject") then
			o:Destroy()
		end
	end
	for key, b in pairs(tabs) do
		b.BackgroundColor3 = if key == selected then Color3.fromRGB(115, 86, 48) else Color3.fromRGB(48, 45, 39)
	end
	local data = current and current.Parent and current.Parent:FindFirstChild("HallDetails")
	local value = data and data:FindFirstChild(selected)
	local rows = {}
	local state = value and value:GetAttribute("Status") or "Loading"
	if value then
		local ok, result = pcall(Http.JSONDecode, Http, value.Value)
		if ok and type(result) == "table" then
			rows = result
		end
	end
	for i, entry in ipairs(rows) do
		local row = make("Frame", { Name = "Row" .. i, Size = UDim2.new(1, -8, 0, 48), BackgroundColor3 = Color3.fromRGB(39, 37, 32), LayoutOrder = i }, list)
		label(row, tostring(entry.Rank or i), UDim2.fromOffset(4, 0), UDim2.fromOffset(38, 48), 16)
		-- 아이디 칸: 팀원이 여럿이라 길면 줄을 늘리지 않고 이 칸 안에서만 옆으로 넘겨 봄 (표의 한 칸처럼)
		local cell = make("ScrollingFrame", {
			Name = "UsernameCell",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(48, 0),
			Size = UDim2.new(1, -153, 0, 48),
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 3,
			ClipsDescendants = true,
		}, row)
		local user = label(cell, tostring(entry.Username or entry.UserId or "?"), UDim2.fromOffset(0, 0), UDim2.fromOffset(0, 44), 18)
		user.Name = "Username"
		user.AutomaticSize = Enum.AutomaticSize.X
		user.TextWrapped = false
		user.TextXAlignment = Enum.TextXAlignment.Left
		local centis = tonumber(entry.Centis) or 0
		local seconds = centis / 100
		local time = label(row, string.format("%d:%05.2f", math.floor(seconds / 60), seconds % 60), UDim2.new(1, -100, 0, 0), UDim2.fromOffset(96, 48), 17)
		time.Name = "Time"
	end
	if #rows == 0 then
		label(
			list,
			if state == "Error"
				then "기록을 불러오지 못했습니다. 잠시 후 다시 확인해 주세요."
				elseif state == "Loading" then "기록을 불러오는 중…"
				else "아직 등록된 기록이 없습니다.",
			UDim2.new(),
			UDim2.new(1, -8, 0, 84),
			14
		).TextWrapped =
			true
	end
	status.Text = if state == "Stale" then "최근 조회 기록 · 갱신을 기다리는 중" else "최고 탈출 기록 · 분:초.백분의 일초"
end
local function hide()
	shade.Visible = false
	CAS:UnbindAction("HallDetailsBlock")
	current = nil
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	table.clear(connections)
	if enabledBefore ~= nil then
		PPS.Enabled = enabledBefore
		enabledBefore = nil
	end
	player:SetAttribute("HallDetailsOpen", false)
end
local function show(board)
	hide()
	current = board
	shade.Visible = true
	enabledBefore = PPS.Enabled
	PPS.Enabled = false
	player:SetAttribute("HallDetailsOpen", true)
	CAS:BindActionAtPriority(
		"HallDetailsBlock",
		function(_, state, input)
			if input.KeyCode == Enum.KeyCode.ButtonB and state == Enum.UserInputState.Begin then
				hide()
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		3000,
		Enum.KeyCode.E,
		Enum.KeyCode.F,
		Enum.KeyCode.G,
		Enum.KeyCode.M,
		Enum.KeyCode.Space,
		Enum.KeyCode.ButtonX,
		Enum.KeyCode.ButtonY,
		Enum.KeyCode.ButtonB
	)
	local folder = board.Parent:FindFirstChild("HallDetails")
	if folder then
		for _, v in ipairs(folder:GetChildren()) do
			if v:IsA("StringValue") then
				table.insert(connections, v.Changed:Connect(render))
				table.insert(connections, v:GetAttributeChangedSignal("Status"):Connect(render))
			end
		end
	end
	render()
end
for i, key in ipairs(order) do
	local b = make("TextButton", {
		Name = key,
		Text = names[key],
		Position = UDim2.new((i - 1) / 3, 16, 0, 62),
		Size = UDim2.new(1 / 3, -22, 0, 34),
		TextSize = 16,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		BackgroundColor3 = Color3.fromRGB(48, 45, 39),
	}, panel)
	tabs[key] = b
	b.Activated:Connect(function()
		selected = key
		render()
	end)
end
close.Activated:Connect(hide)
shade.Activated:Connect(hide)
PPS.PromptTriggered:Connect(function(prompt, who)
	if prompt.Name == "HallDetailsPrompt" and (not who or who == player) then
		local anchor = prompt.Parent
		local board = anchor and anchor.Parent
		if board and board:IsA("BasePart") then
			show(board)
		end
	end
end)
player:GetAttributeChangedSignal("Status"):Connect(function()
	if player:GetAttribute("Status") ~= "Lobby" then
		hide()
	end
end)
player.CharacterRemoving:Connect(hide)
local elapsed = 0
RS.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if camera then
		local v = camera.ViewportSize
		panel.Size = UDim2.fromOffset(math.max(280, math.min(720, v.X - 28)), math.max(240, math.min(480, v.Y - 28)))
	end
	elapsed += dt
	if elapsed < 0.2 then
		return
	end
	elapsed = 0
	if shade.Visible then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not current or not current:IsDescendantOf(workspace) or not root or (root.Position - current.Position).Magnitude > 22 then
			hide()
		end
	end
end)
print("[DeadLake Hall] Detail UI ready")
