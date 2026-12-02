-- 터치 기기(휴대폰·태블릿)용 화면 버튼: 달리기·랜턴·버리기·뿌리치기·방 설정·부활.
-- 로블록스 기본 터치 버튼은 좁은 칸에 겹쳐 쌓여서, 점프 버튼 둘레에 직접 배치함. 키보드가 있는 기기에서는 아무것도 만들지 않음.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Locale = require(ReplicatedStorage.DeadLake.Shared.Locale)

local TouchControls = {}
local enabled = false
local gui: ScreenGui
local buttons: { [string]: TextButton } = {}
-- 점프 버튼 기준 칸 위치: {오른쪽으로 몇 칸(음수 = 왼쪽), 위로 몇 칸}, 크기 배율
local slots: { [string]: { X: number, Y: number, Scale: number } } = {}

function TouchControls.enabled(): boolean
	return enabled
end

-- 로블록스 점프 버튼의 자리와 크기 (작은 화면 70, 큰 화면 120)
local function jumpRect(): (number, number, number)
	-- 우리 버튼 판(gui)의 크기를 기준으로 함: 화면 아래·오른쪽 끝에서 잰 자리라 노치·안전 영역이 있어도 맞음
	local size = gui.AbsoluteSize
	if math.min(size.X, size.Y) <= 500 then
		return size.X - 95, size.Y - 90, 70
	end
	return size.X - 170, size.Y - 210, 120
end

local function layout()
	local jx, jy, js = jumpRect()
	local gap = js * 0.16
	for id, b in buttons do
		local slot = slots[id]
		local size = js * 0.9 * slot.Scale
		-- 칸의 가운데에 버튼 가운데를 맞춤
		local cx = jx + js / 2 + slot.X * (js + gap)
		local cy = jy + js / 2 - slot.Y * (js + gap)
		b.Size = UDim2.fromOffset(size, size)
		b.Position = UDim2.fromOffset(cx - size / 2, cy - size / 2)
		b.TextSize = math.max(12, size * 0.24)
	end
end

-- 버튼 추가. onPress(true) = 누름, onPress(false) = 뗌
function TouchControls.add(id: string, text: string, x: number, y: number, scale: number, color: Color3, onPress: (boolean) -> ())
	if not enabled then
		return
	end
	local b = Instance.new("TextButton")
	b.Name = id
	b.Text = Locale.t(text)
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.fromRGB(240, 232, 214)
	b.TextWrapped = true
	b.BackgroundColor3 = color
	b.BackgroundTransparency = 0.35
	b.AutoButtonColor = false
	b.Visible = false
	Instance.new("UICorner", b).CornerRadius = UDim.new(0.5, 0)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(235, 225, 200)
	stroke.Transparency = 0.5
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	b.Parent = gui
	local held = false
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			held = true
			b.BackgroundTransparency = 0.1
			onPress(true)
		end
	end)
	b.InputEnded:Connect(function(input)
		if held and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			held = false
			b.BackgroundTransparency = 0.35
			onPress(false)
		end
	end)
	buttons[id] = b
	slots[id] = { X = x, Y = y, Scale = scale }
	layout()
end

-- 켜짐 표시 (랜턴 버튼: 켜져 있으면 밝은 주황)
function TouchControls.setLit(id: string, lit: boolean)
	local b = buttons[id]
	if b then
		b.BackgroundColor3 = if lit then Color3.fromRGB(255, 176, 70) else Color3.fromRGB(70, 56, 36)
		b.TextColor3 = if lit then Color3.fromRGB(40, 24, 8) else Color3.fromRGB(240, 232, 214)
	end
end

function TouchControls.show(id: string, visible: boolean)
	local b = buttons[id]
	if b then
		b.Visible = visible
	end
end

function TouchControls.init(): boolean
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	-- 새 API 가 있으면 그쪽을 따름 (키보드 달린 태블릿 등)
	pcall(function()
		touch = (UserInputService :: any).PreferredInput == (Enum :: any).PreferredInput.Touch
	end)
	enabled = touch or Config.Touch.Force
	if not enabled then
		return false
	end
	gui = Instance.new("ScreenGui")
	gui.Name = "DeadLakeTouch"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.IgnoreGuiInset = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	return true
end

return TouchControls
