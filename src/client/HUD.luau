-- 화면 UI: 타이머/양동이, 알림 배너, 물뜨기 게이지, 발목 탈출 연타, 결과, 관전 표시
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("DeadLake"):WaitForChild("Shared"):WaitForChild("Config"))

local HUD = {}
local player = Players.LocalPlayer
local gui: ScreenGui

local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.TextColor3 = Color3.fromRGB(225, 225, 215)
	l.TextStrokeTransparency = 0.5
	l.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.BackgroundColor3 = Color3.fromRGB(10, 12, 14)
	f.BackgroundTransparency = 0.35
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

-- 부적 한 장 (남은 뿌리칠 횟수 하나). 그림 파일 없이 누런 종이 칸에 붉은 글씨를 세로로 적음.
-- 쓰면 아래에서부터 검게 타들어 가며 사라짐 (Burn 이 그 탄 부분)
local TALISMAN_PAPER = Color3.fromRGB(212, 186, 112)
local TALISMAN_INK = Color3.fromRGB(168, 22, 18)
local function buildTalisman(parent: Instance, order: number): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Talisman"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(34, 58)
	holder.LayoutOrder = order
	holder.Parent = parent
	local paper = Instance.new("Frame")
	paper.Name = "Paper"
	paper.AnchorPoint = Vector2.new(0.5, 0.5)
	paper.Position = UDim2.fromScale(0.5, 0.5)
	paper.Size = UDim2.fromOffset(30, 54)
	paper.BorderSizePixel = 0
	paper.BackgroundColor3 = TALISMAN_PAPER
	paper.Rotation = if order % 2 == 0 then 3 else -3 -- 한 장씩 조금 비뚤게
	paper.ClipsDescendants = true
	paper.Parent = holder
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 178, 150))
	shade.Parent = paper
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.fromRGB(70, 52, 24)
	edge.Thickness = 1.5
	edge.Parent = paper
	-- 위쪽의 붉은 가로줄 두 개와 세로 글씨
	for i, y in { 4, 8 } do
		local line = Instance.new("Frame")
		line.BorderSizePixel = 0
		line.BackgroundColor3 = TALISMAN_INK
		line.Size = UDim2.new(1, -8, 0, if i == 1 then 2 else 1)
		line.Position = UDim2.fromOffset(4, y)
		line.Parent = paper
	end
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, 0, 1, -13)
	text.Position = UDim2.fromOffset(0, 11)
	text.Text = "殺\n木\n池"
	text.Font = FONT_BOLD
	text.TextSize = 12
	text.LineHeight = 0.98
	text.TextColor3 = TALISMAN_INK
	text.Parent = paper
	-- 탄 부분: 아래에서 위로 자라남
	local burn = Instance.new("Frame")
	burn.Name = "Burn"
	burn.BorderSizePixel = 0
	burn.AnchorPoint = Vector2.new(0, 1)
	burn.Position = UDim2.fromScale(0, 1)
	burn.Size = UDim2.fromScale(1, 0)
	burn.BackgroundColor3 = Color3.fromRGB(14, 10, 8)
	burn.ZIndex = 3
	burn.Parent = paper
	-- 타들어 가는 경계의 붉은 불씨
	local ember = Instance.new("Frame")
	ember.Name = "Ember"
	ember.BorderSizePixel = 0
	ember.Size = UDim2.new(1, 0, 0, 3)
	ember.Position = UDim2.fromOffset(0, -3)
	ember.BackgroundColor3 = Color3.fromRGB(255, 132, 40)
	ember.Parent = burn
	return holder
end

local livesFrame: Frame
local leftPanel: Frame
local hearts: { Frame } = {} -- 부적들 (예전 이름 그대로 둠)
local shownLives = 0
local timerLabel: TextLabel
local bucketLabel: TextLabel
local phaseLabel: TextLabel
local banner: TextLabel
local gaugeFrame: Frame
local gaugeFill: Frame
local gaugeText: TextLabel
local gaugePercent: TextLabel
local gaugeHead: Frame
local mashFrame: Frame
local mashFill: Frame
local mashBg: Frame
local mashKey: Frame
local mashKeyEdge: UIStroke
local mashKeyHint: TextLabel
local mashSub: TextLabel
local hintLabel: TextLabel
local thoughtLabel: TextLabel
local thoughtShown = ""
local hintShown = false
local mashVisible = false
local notesLabel: TextLabel
local objectiveLabel: TextLabel
local roomFrame: Frame
local roomButtons: { TextButton } = {}
local roomHint: TextLabel
local roomCountdown: TextLabel
local touchMode = false
local reviveLabel: TextLabel
local revivePanel: Frame
local reviveBuy: TextButton
local reviveAd: TextButton
local diffButtons: { [string]: TextButton } = {}
local roomConfirm: TextButton
local roomHandlers: { Size: (number) -> (), Difficulty: (string) -> (), Confirm: () -> () }? = nil
local noteFrame: Frame
local noteTitle: TextLabel
local noteBody: TextLabel

local resultFrame: Frame
local resultTitle: TextLabel
local resultReason: TextLabel
local resultNote: Frame -- 탈출에 성공했을 때 결과 화면에 뜨는 후일담 쪽지
local spectateLabel: TextLabel
local lobbyButton: TextButton
local lobbyConfirm: Frame
local lobbyHandler: (() -> ())? = nil
local helpLabel: Frame
local noteHint: TextLabel
-- 쪽지 다시 보기에서만 보이는 단추: 닫기(×), 앞 쪽지(‹), 다음 쪽지(›)
local noteClose: TextButton
local notePrev: TextButton
local noteNext: TextButton
local noteHandlers: { Prev: () -> (), Next: () -> (), Close: () -> () }? = nil

-- 왼쪽 아래 쌓기: 조작 안내(키 칸 목록)가 떠 있으면 하트와 쪽지 수를 그 위로 올리고, 없으면 원래 자리로
local function stackLeft()
	local lift = if helpLabel.Visible then helpLabel.Size.Y.Offset + 22 - 130 + 16 else 0
	livesFrame.Position = UDim2.new(0, 20, 1, -196 - lift)
	notesLabel.Position = UDim2.new(0, 20, 1, -224 - lift)
end
local adminLabel: TextLabel
local lanternLabel: TextLabel
local awareFrame: Frame
local awareFill: Frame
local awareText: TextLabel
local ghostLabel: TextLabel
local carryLabel: TextLabel
local staminaFill: Frame
local staminaTrack: Frame
local staminaHideToken = 0
local bannerToken = 0

function HUD.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "DeadLakeHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 10
	gui.Parent = player:WaitForChild("PlayerGui")
	-- 작은 화면(휴대폰)에서는 HUD 전체를 줄여서 겹치지 않게 함
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = gui

	-- 상단: 타이머 + 양동이
	local top = frame(gui, { Size = UDim2.fromOffset(260, 76), Position = UDim2.new(0.5, -130, 0, 18), BackgroundTransparency = 0.45 })
	Instance.new("UICorner", top).CornerRadius = UDim.new(0, 10)
	timerLabel = label(top, { Size = UDim2.new(1, 0, 0, 42), Position = UDim2.fromOffset(0, 4), Text = "--:--", TextSize = 34, Font = FONT_BOLD })
	bucketLabel = label(top, {
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, 44),
		Text = "항아리 0 / 3",
		TextSize = 18,
		TextColor3 = Color3.fromRGB(150, 195, 225),
	})
	phaseLabel =
		label(top, { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 66), Text = "", TextSize = 13, TextColor3 = Color3.fromRGB(170, 170, 160) })

	-- 지금 할 일 한 줄 (상단 패널 바로 아래)
	objectiveLabel = label(gui, {
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.new(0, 0, 0, 110),
		Text = "",
		TextSize = 17,
		TextColor3 = Color3.fromRGB(215, 205, 180),
		TextStrokeTransparency = 0.5,
	})

	-- 방 인원·난이도 선택 (방장에게만). 버튼이 Modal 이라 1인칭에서도 마우스가 풀려 누를 수 있음
	roomFrame = frame(gui, {
		Size = UDim2.fromOffset(460, 268),
		Position = UDim2.new(0.5, -230, 0.5, -60),
		BackgroundColor3 = Color3.fromRGB(22, 22, 24),
		BackgroundTransparency = 0.06,
		Visible = false,
	})
	Instance.new("UICorner", roomFrame).CornerRadius = UDim.new(0, 10)
	local roomEdge = Instance.new("UIStroke")
	roomEdge.Color = Color3.fromRGB(255, 255, 255)
	roomEdge.Transparency = 0.86
	roomEdge.Thickness = 1
	roomEdge.Parent = roomFrame
	label(roomFrame, {
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.fromOffset(0, 8),
		Text = "몇 명이서, 어떤 난이도로 할까요?",
		TextSize = 19,
		Font = FONT_BOLD,
		TextColor3 = Color3.fromRGB(240, 240, 240),
		TextStrokeTransparency = 1,
	})
	local function button(text: string, pos: UDim2, size: UDim2, onClick: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Size = size
		b.Position = pos
		b.BackgroundColor3 = Color3.fromRGB(44, 44, 48)
		b.AutoButtonColor = true
		b.Text = text
		b.TextSize = 20
		b.Font = FONT_BOLD
		b.TextColor3 = Color3.fromRGB(236, 236, 236)
		b.Parent = roomFrame
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.Activated:Connect(onClick)
		return b
	end
	for i = 1, 4 do
		roomButtons[i] = button(string.format("%d명", i), UDim2.fromOffset(22 + (i - 1) * 108, 48), UDim2.fromOffset(92, 56), function()
			if roomHandlers then
				roomHandlers.Size(i)
			end
		end)
	end
	roomButtons[1].Modal = true
	for i, key in Config.Difficulty.Order do
		diffButtons[key] = button(Config.Difficulty.Levels[key].Name, UDim2.fromOffset(22 + (i - 1) * 144, 116), UDim2.fromOffset(128, 56), function()
			if roomHandlers then
				roomHandlers.Difficulty(key)
			end
		end)
	end
	roomConfirm = button("이대로 정하기", UDim2.fromOffset(22, 190), UDim2.fromOffset(416, 60), function()
		if roomHandlers then
			roomHandlers.Confirm()
		end
	end)
	roomConfirm.BackgroundColor3 = Color3.fromRGB(240, 240, 240)
	roomConfirm.TextColor3 = Color3.fromRGB(18, 18, 20)
	roomHint = label(gui, {
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, 0, 0.74, 0),
		Text = "",
		TextSize = 18,
		TextColor3 = Color3.fromRGB(225, 215, 185),
		TextStrokeTransparency = 0.5,
	})

	-- 방 인원이 다 모였을 때 화면 가운데 위에 크게 뜨는 출발 초읽기
	roomCountdown = label(gui, {
		Size = UDim2.new(1, 0, 0, 64),
		Position = UDim2.new(0, 0, 0.2, 0),
		Text = "",
		TextSize = 46,
		Font = FONT_BOLD,
		TextColor3 = Color3.fromRGB(255, 226, 170),
		TextStrokeTransparency = 0.2,
		Visible = false,
	})

	-- 좌측 상단: 랜턴 상태 + 발각 게이지 + 귀신 상태
	local left = frame(gui, { Size = UDim2.fromOffset(250, 96), Position = UDim2.fromOffset(20, 64), BackgroundTransparency = 0.45 })
	leftPanel = left
	-- 왼쪽 위 칸(랜턴 켜짐·꺼짐, 발각 게이지, 귀신 상태)은 띄우지 않음. 랜턴은 손에 든 불빛으로, 위협은 소리와 화면 연출로 알 수 있음
	left.Visible = false
	Instance.new("UICorner", left).CornerRadius = UDim.new(0, 10)
	lanternLabel = label(left, {
		Size = UDim2.new(1, -16, 0, 26),
		Position = UDim2.fromOffset(12, 6),
		Text = "랜턴 꺼짐  [F]",
		TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT_BOLD,
	})
	awareText = label(left, {
		Size = UDim2.new(1, -16, 0, 18),
		Position = UDim2.fromOffset(12, 34),
		Text = "발각",
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(190, 170, 170),
	})
	awareFrame = frame(
		left,
		{ Size = UDim2.new(1, -24, 0, 10), Position = UDim2.fromOffset(12, 54), BackgroundColor3 = Color3.fromRGB(25, 20, 20), BackgroundTransparency = 0 }
	)
	Instance.new("UICorner", awareFrame).CornerRadius = UDim.new(0, 4)
	awareFill = frame(awareFrame, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(200, 60, 50), BackgroundTransparency = 0 })
	Instance.new("UICorner", awareFill).CornerRadius = UDim.new(0, 4)
	ghostLabel = label(left, {
		Size = UDim2.new(1, -16, 0, 20),
		Position = UDim2.fromOffset(12, 70),
		Text = "귀신: 호수 속",
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(160, 170, 190),
	})
	carryLabel = label(gui, {
		Size = UDim2.fromOffset(250, 22),
		Position = UDim2.fromOffset(20, 118),
		Text = "",
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(150, 195, 225),
	})
	-- 발각 자막: 게이지 대신, 많이 찼을 때만 화면 아래에 조용히 뜸
	hintLabel = label(gui, {
		Size = UDim2.new(1, 0, 0, 30),
		Position = UDim2.new(0, 0, 0.8, 0),
		Text = Config.Hud.AwarenessHintText,
		TextSize = 22,
		TextColor3 = Color3.fromRGB(215, 205, 200),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})

	-- 혼잣말: 물 긷는 자리 가까이 갔을 때처럼, 눈앞의 것을 알아챘을 때 화면 아래에 조용히 떴다 사라지는 한 줄
	thoughtLabel = label(gui, {
		Size = UDim2.new(1, 0, 0, 28),
		Position = UDim2.new(0, 0, 0.71, 0),
		Text = "",
		TextSize = 20,
		Font = Enum.Font.GothamMedium,
		TextColor3 = Color3.fromRGB(206, 224, 234),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})

	-- 발각 게이지를 숨기면 그 자리를 당겨서 채움
	if not Config.Hud.ShowAwareness then
		awareText.Visible = false
		awareFrame.Visible = false
		left.Size = UDim2.fromOffset(250, 62)
		ghostLabel.Position = UDim2.fromOffset(12, 36)
	end
	-- 화면 크기에 맞춰 배율을 정하고, 왼쪽 위 칸은 로블록스 메뉴 버튼(왼쪽 위 58픽셀) 아래에 둠
	local function fitScreen()
		local cam = workspace.CurrentCamera
		local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
		local scale = math.clamp(vp.Y / 560, 0.7, 1)
		uiScale.Scale = scale
		local topY = 62 / scale
		left.Position = UDim2.fromOffset(20, topY)
		carryLabel.Position = UDim2.fromOffset(20, topY)
	end
	fitScreen()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end

	-- 알림 배너
	banner = label(gui, {
		Name = "NoticeBanner",
		Size = UDim2.new(0.78, 0, 0, 30),
		Position = UDim2.new(0.11, 0, 0, 118),
		Text = "",
		TextSize = 17,
		TextWrapped = false,
		TextTransparency = 1,
		TextStrokeTransparency = 1,
		Font = FONT_BOLD,
	})

	local bannerLimit = Instance.new("UITextSizeConstraint")
	bannerLimit.Name = "LocaleFit" -- 번역기도 자동 줄바꿈을 켜지 않게 함
	bannerLimit.MinTextSize = 10
	bannerLimit.MaxTextSize = 17
	bannerLimit.Parent = banner
	local function fitBanner()
		local width = TextService:GetTextSize(banner.Text, 17, banner.Font, Vector2.new(100000, 30)).X
		banner.TextSize = math.clamp(math.floor(17 * math.min(1, math.max(1, banner.AbsoluteSize.X - 8) / math.max(1, width))), 10, 17)
		banner.TextWrapped = false
	end
	banner:GetPropertyChangedSignal("Text"):Connect(fitBanner)
	banner:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitBanner)

	-- 물뜨기 게이지
	-- 스태미나 바 (핫바 위). 가운데 기준으로 양쪽이 줄어듦
	staminaTrack = frame(gui, {
		Size = UDim2.fromOffset(240, 4),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -100),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 1,
	})
	staminaFill = frame(staminaTrack, {
		Size = UDim2.new(1, 0, 1, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 1,
	})

	-- 물 긷기 게이지: 얇은 선 하나가 차오르고 끝에 빛나는 점이 따라감. 위에는 짧은 글과 퍼센트만
	local WATER = Color3.fromRGB(158, 208, 232)
	gaugeFrame = frame(gui, { Size = UDim2.fromOffset(300, 44), Position = UDim2.new(0.5, -150, 0.78, 0), BackgroundTransparency = 1, Visible = false })
	gaugeText = label(gaugeFrame, {
		Size = UDim2.new(1, -60, 0, 20),
		Position = UDim2.fromOffset(0, 0),
		Text = "물 긷는 중",
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(226, 232, 236),
		TextStrokeTransparency = 0.7,
	})
	gaugePercent = label(gaugeFrame, {
		Size = UDim2.fromOffset(60, 20),
		Position = UDim2.new(1, -60, 0, 0),
		Text = "0%",
		TextSize = 15,
		Font = FONT_BOLD,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = WATER,
		TextStrokeTransparency = 0.7,
	})
	local gaugeTrack = frame(gaugeFrame, {
		Size = UDim2.new(1, 0, 0, 2),
		Position = UDim2.fromOffset(0, 30),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = 0.82,
	})
	-- 양 끝의 짧은 눈금
	for _, x in { 0, 1 } do
		frame(gaugeFrame, {
			Size = UDim2.fromOffset(1, 9),
			Position = UDim2.new(x, -x, 0, 26),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.55,
		})
	end
	gaugeFill = frame(gaugeTrack, { Size = UDim2.new(0, 0, 0, 2), BackgroundColor3 = WATER, BackgroundTransparency = 0 })
	local gaugeFade = Instance.new("UIGradient")
	gaugeFade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(1, 0) })
	gaugeFade.Parent = gaugeFill
	-- 선 끝을 따라가는 빛나는 점 (바깥의 옅은 빛 + 안쪽의 밝은 점)
	gaugeHead = frame(gaugeTrack, {
		Size = UDim2.fromOffset(18, 18),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = WATER,
		BackgroundTransparency = 0.78,
	})
	Instance.new("UICorner", gaugeHead).CornerRadius = UDim.new(1, 0)
	local gaugeDot = frame(gaugeHead, {
		Size = UDim2.fromOffset(6, 6),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(240, 250, 255),
		BackgroundTransparency = 0,
	})
	Instance.new("UICorner", gaugeDot).CornerRadius = UDim.new(1, 0)

	-- 발목 탈출 연타: 붉은 한 줄 글 아래 키 모양 칸(누를 때마다 눌리는 듯 움찔함)과 얇은 붉은 선
	local BLOOD = Color3.fromRGB(226, 62, 52)
	mashFrame = frame(gui, { Size = UDim2.fromOffset(420, 176), Position = UDim2.new(0.5, -210, 0.54, 0), BackgroundTransparency = 1, Visible = false })
	label(mashFrame, {
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromOffset(0, 0),
		Text = "발목을 잡혔다!",
		TextSize = 26,
		Font = FONT_BOLD,
		TextColor3 = BLOOD,
		TextStrokeTransparency = 0.35,
	})
	mashKey = frame(mashFrame, {
		Size = UDim2.fromOffset(190, 62),
		Position = UDim2.new(0.5, -150, 0, 58),
		BackgroundColor3 = Color3.fromRGB(16, 14, 14),
		BackgroundTransparency = 0.1,
	})
	Instance.new("UICorner", mashKey).CornerRadius = UDim.new(0, 9)
	mashKeyEdge = Instance.new("UIStroke")
	mashKeyEdge.Color = Color3.fromRGB(255, 255, 255)
	mashKeyEdge.Transparency = 0.55
	mashKeyEdge.Thickness = 3
	mashKeyEdge.Parent = mashKey
	label(mashKey, { Size = UDim2.fromScale(1, 1), Text = "SPACE", TextSize = 27, Font = FONT_BOLD, TextColor3 = Color3.fromRGB(238, 234, 226) })
	mashKeyHint = label(mashFrame, {
		Size = UDim2.fromOffset(110, 62),
		Position = UDim2.new(0.5, 56, 0, 58),
		Text = "연타",
		TextSize = 30,
		Font = FONT_BOLD,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(238, 234, 226),
	})
	-- 키 칸이 없을 때(터치 기기·뿌리칠 힘이 없을 때) 그 자리에 뜨는 한 줄
	mashSub = label(mashFrame, {
		Size = UDim2.new(1, 0, 0, 62),
		Position = UDim2.fromOffset(0, 58),
		Text = "",
		TextSize = 19,
		Font = FONT_BOLD,
		TextColor3 = Color3.fromRGB(238, 234, 226),
		Visible = false,
	})
	mashBg = frame(mashFrame, {
		Size = UDim2.new(1, -40, 0, 14),
		Position = UDim2.fromOffset(20, 142),
		BackgroundColor3 = Color3.fromRGB(12, 10, 10),
		BackgroundTransparency = 0.25,
	})
	Instance.new("UICorner", mashBg).CornerRadius = UDim.new(1, 0)
	local mashBgEdge = Instance.new("UIStroke")
	mashBgEdge.Color = Color3.fromRGB(255, 255, 255)
	mashBgEdge.Transparency = 0.6
	mashBgEdge.Thickness = 2
	mashBgEdge.Parent = mashBg
	mashFill = frame(mashBg, { Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = BLOOD, BackgroundTransparency = 0 })
	Instance.new("UICorner", mashFill).CornerRadius = UDim.new(1, 0)

	livesFrame = frame(gui, { Size = UDim2.fromOffset(360, 58), Position = UDim2.new(0, 20, 1, -196), BackgroundTransparency = 1 })
	local heartRow = Instance.new("UIListLayout")
	heartRow.FillDirection = Enum.FillDirection.Horizontal
	heartRow.SortOrder = Enum.SortOrder.LayoutOrder
	heartRow.VerticalAlignment = Enum.VerticalAlignment.Center
	heartRow.Padding = UDim.new(0, 10)
	heartRow.Parent = livesFrame
	for i = 1, 5 do
		hearts[i] = buildTalisman(livesFrame, i)
		hearts[i].Visible = false
	end

	notesLabel = label(gui, {
		Size = UDim2.fromOffset(260, 24),
		Position = UDim2.new(0, 20, 1, -212),
		Text = "",
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(205, 190, 150),
	})

	-- 쪽지: 화면 가운데 누런 종이
	noteFrame = frame(gui, {
		Size = UDim2.fromOffset(520, 430),
		Position = UDim2.new(0.5, -260, 0.5, -215),
		BackgroundColor3 = Color3.fromRGB(196, 180, 142),
		BackgroundTransparency = 0.04,
		Rotation = -1.5,
		Visible = false,
	})
	Instance.new("UICorner", noteFrame).CornerRadius = UDim.new(0, 4)
	local noteEdge = Instance.new("UIStroke")
	noteEdge.Color = Color3.fromRGB(92, 78, 52)
	noteEdge.Thickness = 2
	noteEdge.Parent = noteFrame
	noteTitle = label(noteFrame, {
		Size = UDim2.new(1, -56, 0, 34),
		Position = UDim2.fromOffset(28, 22),
		Text = "",
		TextStrokeTransparency = 1,
		TextSize = 22,
		Font = FONT_BOLD,
		TextColor3 = Color3.fromRGB(58, 40, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	noteBody = label(noteFrame, {
		RichText = true,
		TextScaled = true,
		Size = UDim2.new(1, -56, 1, -116),
		Position = UDim2.fromOffset(28, 68),
		Text = "",
		TextStrokeTransparency = 1,
		TextSize = 19,
		TextColor3 = Color3.fromRGB(44, 34, 26),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.25,
	})
	local function noteButton(text: string, pos: UDim2, size: UDim2, onClick: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Size = size
		b.Position = pos
		b.BackgroundColor3 = Color3.fromRGB(92, 78, 52)
		b.BackgroundTransparency = 0.15
		b.AutoButtonColor = true
		b.Text = text
		b.TextSize = 24
		b.Font = FONT_BOLD
		b.TextColor3 = Color3.fromRGB(240, 230, 205)
		b.Visible = false
		b.Parent = noteFrame
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.Activated:Connect(onClick)
		return b
	end
	noteClose = noteButton("×", UDim2.new(1, -48, 0, 10), UDim2.fromOffset(38, 38), function()
		if noteHandlers then
			noteHandlers.Close()
		end
	end)
	noteClose.Modal = true -- 떠 있는 동안 마우스가 풀려서 단추를 누를 수 있음 (1인칭에서는 평소 마우스가 잠겨 있음)
	notePrev = noteButton("‹", UDim2.new(0, 24, 1, -46), UDim2.fromOffset(52, 34), function()
		if noteHandlers then
			noteHandlers.Prev()
		end
	end)
	noteNext = noteButton("›", UDim2.new(0, 84, 1, -46), UDim2.fromOffset(52, 34), function()
		if noteHandlers then
			noteHandlers.Next()
		end
	end)
	noteHint = label(noteFrame, {
		Size = UDim2.new(1, -56, 0, 20),
		Position = UDim2.new(0, 28, 1, -38),
		Text = "[E] 닫기 · 멀어지면 닫힘",
		TextStrokeTransparency = 1,
		TextSize = 14,
		TextColor3 = Color3.fromRGB(104, 88, 62),
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- 결과 화면
	resultFrame = frame(gui, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(0, 0, 0), BackgroundTransparency = 0.45, Visible = false })
	resultTitle = label(resultFrame, { Size = UDim2.new(1, 0, 0, 80), Position = UDim2.new(0, 0, 0.36, 0), Text = "", TextSize = 56, Font = FONT_BOLD })
	resultReason = label(resultFrame, { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 0.36, 90), Text = "", TextSize = 22 })
	resultNote = frame(resultFrame, {
		Size = UDim2.fromOffset(500, 300),
		Position = UDim2.new(0.5, -250, 0.5, -90),
		BackgroundColor3 = Color3.fromRGB(196, 180, 142),
		BackgroundTransparency = 0.04,
		Rotation = 1.2,
		Visible = false,
	})
	Instance.new("UICorner", resultNote).CornerRadius = UDim.new(0, 4)
	local resultNoteEdge = Instance.new("UIStroke")
	resultNoteEdge.Color = Color3.fromRGB(92, 78, 52)
	resultNoteEdge.Thickness = 2
	resultNoteEdge.Parent = resultNote
	label(resultNote, {
		Size = UDim2.new(1, -56, 0, 30),
		Position = UDim2.fromOffset(28, 20),
		Text = Config.Ending.EpilogueTitle,
		TextSize = 24,
		Font = FONT_BOLD,
		TextStrokeTransparency = 1,
		TextColor3 = Color3.fromRGB(44, 34, 26),
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local epilogue = label(resultNote, {
		Size = UDim2.new(1, -56, 1, -84),
		Position = UDim2.fromOffset(28, 62),
		Text = Config.Ending.EpilogueBody,
		TextScaled = true,
		TextStrokeTransparency = 1,
		TextColor3 = Color3.fromRGB(44, 34, 26),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LineHeight = 1.25,
	})
	local epilogueSize = Instance.new("UITextSizeConstraint")
	epilogueSize.MinTextSize = 11
	epilogueSize.MaxTextSize = 18
	epilogueSize.Parent = epilogue

	-- 관리자 모드 표시 (우측 상단)
	adminLabel = label(gui, {
		Size = UDim2.fromOffset(420, 24),
		Position = UDim2.new(1, -440, 0, 18),
		Text = "관리자 모드  [P]  밝음 · 귀신 무시 · 덫 표시 · 2배속",
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Color3.fromRGB(255, 220, 120),
		Font = FONT_BOLD,
		Visible = false,
	})

	-- 사망 화면: PC·터치에서 같은 버튼 사용.
	revivePanel = frame(gui, {
		Name = "ReviveActions",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -94),
		Size = UDim2.new(0.8, 0, 0, 102),
		BackgroundTransparency = 1,
		Visible = false,
	})
	local reviveSizeLimit = Instance.new("UISizeConstraint", revivePanel)
	reviveSizeLimit.MaxSize = Vector2.new(440, 102)
	local function reviveButton(name: string, x: number, color: Color3): TextButton
		local button = Instance.new("TextButton")
		button.Name = name
		button.Position = UDim2.new(x, 0, 0, 0)
		button.Size = UDim2.new(0.5, -4, 0, 48)
		button.BackgroundColor3 = color
		button.TextColor3 = Color3.fromRGB(245, 240, 225)
		button.Font = FONT_BOLD
		button.TextSize = 18
		button.TextWrapped = true
		button.Modal = true
		button.Parent = revivePanel
		Instance.new("UICorner", button).CornerRadius = UDim.new(0, 6)
		return button
	end
	reviveBuy = reviveButton("BuyRevive", 0, Color3.fromRGB(98, 73, 34))
	reviveAd = reviveButton("AdRevive", 0.5, Color3.fromRGB(40, 68, 61))
	reviveLabel = label(revivePanel, {
		Size = UDim2.new(1, 0, 0, 48),
		Position = UDim2.fromOffset(0, 52),
		Text = "",
		TextSize = 14,
		TextWrapped = true,
		TextColor3 = Color3.fromRGB(230, 220, 195),
	})

	-- 관전 / 도움말
	spectateLabel =
		label(gui, { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.new(0, 0, 1, -80), Text = "", TextSize = 18, TextColor3 = Color3.fromRGB(200, 200, 190) })
	-- 관전 중에 먼저 로비로 돌아가는 단추
	lobbyButton = Instance.new("TextButton")
	lobbyButton.Name = "ToLobby"
	lobbyButton.AnchorPoint = Vector2.new(0.5, 1)
	lobbyButton.Position = UDim2.new(0.5, 0, 1, -136)
	lobbyButton.Size = UDim2.fromOffset(250, 44)
	lobbyButton.BackgroundColor3 = Color3.fromRGB(34, 34, 38)
	lobbyButton.BackgroundTransparency = 0.15
	lobbyButton.AutoButtonColor = true
	lobbyButton.Text = "로비로 이동"
	lobbyButton.TextSize = 20
	lobbyButton.Font = FONT_BOLD
	lobbyButton.TextColor3 = Color3.fromRGB(236, 236, 236)
	lobbyButton.Visible = false
	lobbyButton.Modal = true -- 떠 있는 동안 마우스가 풀려서 누를 수 있음 (관전 시점이 바짝 당겨져 있으면 마우스가 화면 가운데 잠김)
	lobbyButton.Parent = gui
	Instance.new("UICorner", lobbyButton).CornerRadius = UDim.new(0, 6)
	local lobbyStroke = Instance.new("UIStroke")
	lobbyStroke.Color = Color3.fromRGB(200, 200, 200)
	lobbyStroke.Transparency = 0.55
	lobbyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	lobbyStroke.Parent = lobbyButton
	-- 누르면 바로 나가지 않고 확인 창을 띄움
	lobbyConfirm = Instance.new("Frame")
	lobbyConfirm.Name = "ToLobbyConfirm"
	lobbyConfirm.AnchorPoint = Vector2.new(0.5, 0.5)
	lobbyConfirm.Position = UDim2.fromScale(0.5, 0.5)
	lobbyConfirm.Size = UDim2.fromOffset(380, 176)
	lobbyConfirm.BackgroundColor3 = Color3.fromRGB(24, 24, 27)
	lobbyConfirm.BackgroundTransparency = 0.04
	lobbyConfirm.BorderSizePixel = 0
	lobbyConfirm.Visible = false
	lobbyConfirm.ZIndex = 40
	lobbyConfirm.Parent = gui
	Instance.new("UICorner", lobbyConfirm).CornerRadius = UDim.new(0, 8)
	local confirmStroke = Instance.new("UIStroke")
	confirmStroke.Color = Color3.fromRGB(200, 200, 200)
	confirmStroke.Transparency = 0.6
	confirmStroke.Parent = lobbyConfirm
	label(lobbyConfirm, {
		Size = UDim2.new(1, -32, 0, 34),
		Position = UDim2.fromOffset(16, 22),
		Text = "로비로 나가시겠습니까?",
		TextSize = 22,
		Font = FONT_BOLD,
		TextColor3 = Color3.fromRGB(240, 240, 240),
		TextStrokeTransparency = 1,
		ZIndex = 41,
	})
	label(lobbyConfirm, {
		Size = UDim2.new(1, -32, 0, 26),
		Position = UDim2.fromOffset(16, 60),
		Text = "이 판에는 다시 들어올 수 없습니다.",
		TextSize = 16,
		TextColor3 = Color3.fromRGB(170, 170, 170),
		TextStrokeTransparency = 1,
		ZIndex = 41,
	})
	local function confirmButton(text: string, x: number, color: Color3, onClick: () -> ())
		local b = Instance.new("TextButton")
		b.Position = UDim2.fromOffset(x, 108)
		b.Size = UDim2.fromOffset(162, 48)
		b.BackgroundColor3 = color
		b.AutoButtonColor = true
		b.Text = text
		b.TextSize = 20
		b.Font = FONT_BOLD
		b.TextColor3 = Color3.fromRGB(240, 240, 240)
		b.ZIndex = 41
		b.Parent = lobbyConfirm
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
		b.Activated:Connect(onClick)
	end
	confirmButton("확인", 20, Color3.fromRGB(150, 36, 30), function()
		lobbyConfirm.Visible = false
		lobbyButton.Text = "로비로 이동합니다..."
		if lobbyHandler then
			lobbyHandler()
		end
	end)
	confirmButton("취소", 198, Color3.fromRGB(58, 58, 62), function()
		lobbyConfirm.Visible = false
	end)
	lobbyButton.Activated:Connect(function()
		lobbyConfirm.Visible = true
	end)

	-- 조작 안내: 글 대신 키 모양 칸과 짧은 이름을 한 줄씩 (왼쪽 아래)
	local KEYS = {
		{ "F", "랜턴" },
		{ "E", "물 긷기 · 붓기" },
		{ "Shift", "달리기" },
		{ "G", "양동이 버리기" },
		{ "Space", "뿌리치기" },
		{ "N", "쪽지 다시 보기" },
		{ "M", "마켓" },
	}
	local ROW = 32
	helpLabel = frame(gui, {
		Size = UDim2.fromOffset(260, #KEYS * ROW),
		Position = UDim2.new(0, 20, 1, -(#KEYS * ROW) - 22),
		BackgroundTransparency = 1,
	})
	for i, entry in KEYS do
		local cap = frame(helpLabel, {
			Size = UDim2.fromOffset(66, ROW - 5),
			Position = UDim2.fromOffset(0, (i - 1) * ROW),
			BackgroundColor3 = Color3.fromRGB(16, 16, 18),
			BackgroundTransparency = 0.3,
		})
		label(cap, { Size = UDim2.fromScale(1, 1), Text = entry[1], TextSize = 15, Font = FONT_BOLD, TextColor3 = Color3.fromRGB(235, 232, 222) })
		label(helpLabel, {
			Size = UDim2.fromOffset(180, ROW - 5),
			Position = UDim2.fromOffset(78, (i - 1) * ROW),
			Text = entry[2],
			TextSize = 16,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.fromRGB(205, 205, 195),
		})
	end
	stackLeft()
end

-- 타이머는 탈출 제한시간이 있을 때만 숫자를 보임. 그 외에는 밤 표시
function HUD.setTimer(seconds: number)
	local s = math.max(0, math.floor(seconds))
	if s <= 0 then
		timerLabel.Text = "살목지의 밤"
		timerLabel.TextSize = 24
		timerLabel.TextColor3 = Color3.fromRGB(200, 200, 190)
		return
	end
	timerLabel.TextSize = 34
	timerLabel.Text = string.format("%02d:%02d", s // 60, s % 60)
	timerLabel.TextColor3 = if s <= 30 then Color3.fromRGB(240, 90, 80) else Color3.fromRGB(225, 225, 215)
end

-- 로비에서는 게임 진행 표시(항아리·쪽지·하트·랜턴)를 숨김 (게임 설명은 캠프의 나무 게시판에 있음)
function HUD.setLobby(inLobby: boolean)
	bucketLabel.Visible = not inLobby
	notesLabel.Visible = not inLobby
	livesFrame.Visible = not inLobby
	-- 터치 기기에서는 글자를 줄이려고 왼쪽 위 칸을 아예 띄우지 않음 (랜턴 상태는 버튼 색으로 보임)
	leftPanel.Visible = false
end

function HUD.setBuckets(n: number, target: number)
	bucketLabel.Text = string.format("항아리 %d / %d", n, target)
end

function HUD.setPhase(phase: string)
	-- 단계 문구는 바로 아래 목표 한 줄과 겹쳐서 띄우지 않음
	phaseLabel.Text = ""
	-- 조작 안내: 키 칸 몇 줄뿐이라 판이 끝날 때까지 계속 띄워 둠 (터치 기기에서는 화면 버튼이 대신함)
	helpLabel.Visible = not touchMode and phase ~= "Ended"
	stackLeft()
	if phase ~= "Ended" then
		resultFrame.Visible = false
	end
end

function HUD.banner(text: string, seconds: number)
	bannerToken += 1
	local token = bannerToken
	banner.Text = text
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.3
	task.delay(seconds, function()
		if bannerToken == token then
			TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function HUD.setGauge(visible: boolean, progress: number, paused: boolean)
	local p = math.clamp(progress, 0, 1)
	gaugeFrame.Visible = visible
	gaugeFill.Size = UDim2.new(p, 0, 0, 2)
	gaugeHead.Position = UDim2.new(p, 0, 0.5, 0)
	gaugePercent.Text = string.format("%d%%", math.floor(p * 100))
	-- 움직여서 물이 흔들리는 동안에는 색이 탁해짐
	local color = if paused then Color3.fromRGB(214, 170, 96) else Color3.fromRGB(158, 208, 232)
	gaugeText.Text = if paused then "움직이면 물이 흔들립니다" else "물 긷는 중"
	gaugeFill.BackgroundColor3 = color
	gaugeHead.BackgroundColor3 = color
	gaugePercent.TextColor3 = color
end

-- canMash 가 false 면 뿌리칠 힘이 없어 팀원 구조만 기다림
-- 터치 기기: 키 설명을 숨기고, 뿌리치기 안내를 화면 버튼 기준으로 바꿈
function HUD.setTouch(on: boolean)
	touchMode = on
	if on then
		helpLabel.Visible = false
		stackLeft()
		leftPanel.Visible = false
		carryLabel.Visible = false
	else
		leftPanel.Visible = false
	end
end

function HUD.showMash(visible: boolean, canMash: boolean?)
	mashVisible = visible
	hintLabel.Visible = not visible
	thoughtLabel.Visible = not visible
	banner.Visible = not visible
	mashFrame.Visible = visible
	if visible then
		local can = canMash ~= false
		mashFill.Size = UDim2.new(0, 0, 1, 0)
		mashBg.Visible = can
		-- 키보드로 뿌리칠 수 있을 때만 키 칸을 보임. 그 외에는 한 줄 글
		local keys = can and not touchMode
		mashKey.Visible = keys
		mashKeyHint.Visible = keys
		mashSub.Visible = not keys
		mashSub.Text = if can then "뿌리치기 버튼 연타" else "팀원의 구조를 기다리세요"
	end
end

-- hint = 아래 귀퉁이의 안내 한 줄 (없으면 그 자리에서 읽을 때의 기본 안내)
-- 쪽지 다시 보기의 단추들이 눌렸을 때 부를 함수
function HUD.setNoteHandlers(handlers: typeof(noteHandlers))
	noteHandlers = handlers
end

-- paging = 다시 보기로 연 것 (닫기·넘기기 단추를 보임). canPrev/canNext = 앞·다음 쪽지가 있는지
function HUD.showNote(title: string, body: string, hint: string?, paging: boolean?, canPrev: boolean?, canNext: boolean?)
	noteHint.Text = hint or "[E] 닫기 · 멀어지면 닫힘"
	-- 터치 기기에서는 땅의 종이를 직접 읽을 때도 닫기 단추를 보임 (키보드의 [E] 대신)
	noteClose.Visible = paging == true or touchMode
	notePrev.Visible = paging == true and canPrev == true
	noteNext.Visible = paging == true and canNext == true
	if not noteBody:FindFirstChildOfClass("UITextSizeConstraint") then
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize = 12
		limit.MaxTextSize = 19
		limit.Parent = noteBody
	end
	noteTitle.Text = title
	noteBody.Text = body
	noteFrame.Visible = true
end

function HUD.hideNote()
	noteFrame.Visible = false
end

-- 팀이 읽은 쪽지 수 (왼쪽 아래)
-- 방 인원·난이도 선택 창. max = 고를 수 있는 최대 인원, size·difficulty = 지금 골라 둔 값
function HUD.showRoomPicker(visible: boolean, max: number, size: number, difficulty: string, handlers: typeof(roomHandlers))
	roomFrame.Visible = visible
	roomHandlers = handlers
	-- 고른 것은 흰 바탕에 검은 글씨, 나머지는 짙은 회색 바탕에 흰 글씨
	local on, off = Color3.fromRGB(240, 240, 240), Color3.fromRGB(44, 44, 48)
	local onText, offText = Color3.fromRGB(18, 18, 20), Color3.fromRGB(236, 236, 236)
	for i, b in roomButtons do
		b.Visible = i <= max
		b.BackgroundColor3 = if i == size then on else off
		b.TextColor3 = if i == size then onText else offText
	end
	for key, b in diffButtons do
		b.BackgroundColor3 = if key == difficulty then on else off
		b.TextColor3 = if key == difficulty then onText else offText
	end
end

-- 방 안에 있을 때 화면 아래에 뜨는 한 줄
function HUD.setRoomHint(text: string)
	roomHint.Text = text
end

-- 출발 초읽기 (0 이면 숨김)
function HUD.setRoomCountdown(seconds: number)
	roomCountdown.Visible = seconds > 0
	if seconds > 0 then
		roomCountdown.Text = string.format("살목지로 출발까지 %d", seconds)
	end
end

-- urgent = 붉고 크게, 깜빡이며 강조
local objectiveTween: Tween? = nil
function HUD.setObjective(text: string, urgent: boolean?)
	objectiveLabel.Text = text
	local on = urgent == true and text ~= ""
	if on == (objectiveTween ~= nil) then
		return
	end
	if objectiveTween then
		objectiveTween:Cancel()
		objectiveTween = nil
	end
	objectiveLabel.TextTransparency = 0
	objectiveLabel.TextSize = if on then 23 else 17
	objectiveLabel.TextColor3 = if on then Color3.fromRGB(255, 84, 66) else Color3.fromRGB(215, 205, 180)
	objectiveLabel.TextStrokeTransparency = if on then 0.15 else 0.5
	if on then
		local tween =
			TweenService:Create(objectiveLabel, TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextTransparency = 0.45 })
		objectiveTween = tween
		tween:Play()
	end
end

function HUD.setNotes(count: number, total: number)
	notesLabel.Text = if total > 0 then string.format("쪽지  %d / %d", count, total) else ""
end

-- 남은 뿌리칠 횟수를 부적으로 (왼쪽 아래). 쓴 것은 타서 사라짐
function HUD.setLives(lives: number, _max: number)
	for i, holder in hearts do
		local paper = holder:FindFirstChild("Paper")
		local burn = paper and paper:FindFirstChild("Burn")
		if not (paper and paper:IsA("Frame") and burn and burn:IsA("Frame")) then
			continue
		end
		if i <= lives then
			-- 남아 있는 부적: 멀쩡한 모습으로
			holder.Visible = true
			paper.BackgroundTransparency = 0
			burn.Size = UDim2.fromScale(1, 0)
		elseif i <= shownLives and holder.Visible then
			-- 방금 쓴 부적: 아래에서부터 타들어 간 뒤 사라짐
			local tween = TweenService:Create(burn, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(1, 1) })
			tween.Completed:Once(function()
				if i > shownLives then
					holder.Visible = false
					burn.Size = UDim2.fromScale(1, 0)
				end
			end)
			tween:Play()
		else
			holder.Visible = false
		end
	end
	shownLives = lives
end

function HUD.setMash(count: number, required: number)
	local p = math.clamp(count / required, 0, 1)
	TweenService:Create(mashFill, TweenInfo.new(0.08), { Size = UDim2.new(p, 0, 1, 0) }):Play()
	-- 누를 때마다 키 칸이 눌렸다 올라오고 테두리가 붉게 번쩍임
	if count > 0 then
		mashKey.Position = UDim2.new(0.5, -150, 0, 64)
		mashKeyEdge.Color = Color3.fromRGB(226, 62, 52)
		mashKeyEdge.Transparency = 0
		TweenService:Create(mashKey, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, -150, 0, 58) }):Play()
		TweenService:Create(mashKeyEdge, TweenInfo.new(0.25), { Color = Color3.fromRGB(255, 255, 255), Transparency = 0.55 }):Play()
	end
end

function HUD.showResult(win: boolean, reason: string)
	resultFrame.Visible = true
	resultTitle.Text = if win then "살아서 돌아왔다" else "살목지에 삼켜졌다"
	resultTitle.TextColor3 = if win then Color3.fromRGB(190, 230, 200) else Color3.fromRGB(220, 70, 60)
	resultReason.Text = reason
	-- 탈출에 성공하면 제목을 위로 올리고 그 아래에 후일담 쪽지를 펼침
	resultNote.Visible = win
	resultTitle.Position = if win then UDim2.new(0, 0, 0.08, 0) else UDim2.new(0, 0, 0.36, 0)
	resultReason.Position = if win then UDim2.new(0, 0, 0.08, 84) else UDim2.new(0, 0, 0.36, 90)
end

-- 달리기 스태미나: 인벤토리(핫바) 바로 위, 반투명 흰 줄이 양쪽 끝에서 가운데로 줄어듦. 가득 차면 서서히 사라짐
function HUD.setStamina(value: number)
	local v = math.clamp(value, 0, 1)
	TweenService:Create(staminaFill, TweenInfo.new(0.12, Enum.EasingStyle.Linear), { Size = UDim2.new(v, 0, 1, 0) }):Play()
	staminaFill.BackgroundColor3 = if v < 0.26 then Color3.fromRGB(255, 150, 140) else Color3.fromRGB(255, 255, 255)
	staminaHideToken += 1
	local token = staminaHideToken
	if v < 0.999 then
		staminaTrack.BackgroundTransparency = 0.85
		staminaFill.BackgroundTransparency = 0.35
	else
		task.delay(0.8, function()
			if token == staminaHideToken then
				TweenService:Create(staminaTrack, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(staminaFill, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
			end
		end)
	end
end

function HUD.setAdmin(on: boolean)
	adminLabel.Visible = on
end

-- 혼잣말 한 줄을 띄움. 빈 글이면 서서히 지움
function HUD.setThought(text: string)
	if text == thoughtShown then
		return
	end
	thoughtShown = text
	if text ~= "" then
		thoughtLabel.Text = text
	end
	TweenService:Create(thoughtLabel, TweenInfo.new(if text ~= "" then 0.7 else 0.9), {
		TextTransparency = if text ~= "" then 0.08 else 1,
		TextStrokeTransparency = if text ~= "" then 0.55 else 1,
	}):Play()
end

function HUD.setLantern(on: boolean)
	lanternLabel.Text = if on then "랜턴 켜짐  [F]" else "랜턴 꺼짐  [F]"
	lanternLabel.TextColor3 = if on then Color3.fromRGB(255, 200, 120) else Color3.fromRGB(150, 150, 145)
end

function HUD.setAwareness(value: number)
	awareFill.Size = UDim2.fromScale(math.clamp(value, 0, 1), 1)
	awareText.Text = if value >= 0.99 then "발각됐다!" elseif value > 0.6 then "발각 - 눈치채고 있다" else "발각"
	awareText.TextColor3 = if value > 0.6 then Color3.fromRGB(240, 110, 100) else Color3.fromRGB(190, 170, 170)
	-- 게이지가 일정 이상 차면 자막으로만 알림 (조금 내려가도 깜빡이지 않게 여유를 둠)
	local show = not mashVisible and (if hintShown then value >= Config.Hud.AwarenessHint - 0.08 else value >= Config.Hud.AwarenessHint)
	if show ~= hintShown then
		hintShown = show
		TweenService:Create(hintLabel, TweenInfo.new(if show then 0.8 else 1.5), {
			TextTransparency = if show then 0.05 else 1,
			TextStrokeTransparency = if show then 0.5 else 1,
		}):Play()
	end
end

function HUD.setGhost(state: string, targetIsMe: boolean)
	local names = {
		Lurking = "귀신: 호수 속",
		Hunting = if targetIsMe then "귀신: 당신을 쫓고 있다!" else "귀신: 누군가를 쫓는 중",
		Searching = "귀신: 근처를 뒤지는 중",
		Returning = "귀신: 호수로 돌아가는 중",
		Stunned = "귀신: 비틀거린다",
		Sealed = "귀신: 봉인됨",
	}
	ghostLabel.Text = names[state] or ("귀신: " .. state)
	ghostLabel.TextColor3 = if state == "Hunting" and targetIsMe
		then Color3.fromRGB(255, 90, 80)
		elseif state == "Sealed" then Color3.fromRGB(150, 220, 180)
		else Color3.fromRGB(160, 170, 190)
end

function HUD.setCarrying(on: boolean)
	carryLabel.Text = if on then "양동이 들고 있음 (느려짐 · G 버리기)" else ""
end

function HUD.onRevive(buy: () -> (), ad: () -> ())
	reviveBuy.Activated:Connect(buy)
	reviveAd.Activated:Connect(ad)
end

function HUD.setReviveActions(visible: boolean, buyText: string, adText: string, hint: string, busy: boolean, adAvailable: boolean)
	revivePanel.Visible = visible
	reviveBuy.Text = buyText
	reviveAd.Text = adText
	reviveLabel.Text = hint
	reviveBuy.Active = not busy
	reviveBuy.AutoButtonColor = not busy
	reviveAd.Active = not busy and adAvailable
	reviveAd.AutoButtonColor = not busy and adAvailable
	reviveAd.TextTransparency = if adAvailable and not busy then 0 else 0.5
	lobbyButton.Position = UDim2.new(0.5, 0, 1, if visible then -208 else -136)
end

-- 관전 중일 때만 보이는 "로비로 이동" 단추. onClick = 확인 창에서 확인을 눌렀을 때
function HUD.setLobbyButton(visible: boolean, onClick: (() -> ())?)
	if onClick then
		lobbyHandler = onClick
	end
	if visible ~= lobbyButton.Visible then
		lobbyConfirm.Visible = false
		lobbyButton.Text = "로비로 이동"
		lobbyButton.Visible = visible
	end
end

function HUD.setSpectate(text: string)
	spectateLabel.Text = text
end

return HUD
