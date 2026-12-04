local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local RunService = game:GetService("RunService")
local MS = game:GetService("MarketplaceService")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer
local root = RS:WaitForChild("DeadLake")
local gs = root:WaitForChild("GameState")
local catalog = require(root:WaitForChild("Shared"):WaitForChild("ShopCatalog"))
local remote = root:WaitForChild("Remotes"):WaitForChild("ShopPurchase", 60)
if not remote then
	warn("[DeadLake Shop] Server unavailable")
	return
end
local gui = Instance.new("ScreenGui")
gui.Name = "DeadLakeShop"
gui.ResetOnSpawn = false
gui.DisplayOrder = 30
gui.IgnoreGuiInset = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")
local function make(class, parent, props)
	local x = Instance.new(class)
	for k, v in props do
		x[k] = v
	end
	x.Parent = parent
	return x
end
local function round(x, r)
	make("UICorner", x, { CornerRadius = UDim.new(0, r or 10) })
end
local function stroke(x, color)
	make("UIStroke", x, { Color = color or Color3.fromRGB(64, 75, 77), Thickness = 1 })
end
local white = Color3.fromRGB(237, 239, 232)
local muted = Color3.fromRGB(167, 181, 176)
local accent = Color3.fromRGB(69, 119, 108)
local function text(parent, value, pos, size, fontSize, color)
	return make("TextLabel", parent, {
		BackgroundTransparency = 1,
		Position = pos,
		Size = size,
		Text = value,
		TextSize = fontSize,
		Font = Enum.Font.Gotham,
		TextColor3 = color or white,
		TextWrapped = true,
		AutoLocalize = false,
	})
end
local launch = make("TextButton", gui, {
	Name = "MarketButton",
	Position = UDim2.new(0, 18, 0.43, 0),
	Size = UDim2.fromOffset(52, 56),
	BackgroundColor3 = Color3.fromRGB(22, 29, 28),
	BackgroundTransparency = 0.12,
	Text = "",
	AutoButtonColor = true,
})
round(launch, 12)
stroke(launch)
local launchScale = make("UIScale", launch, { Scale = 1 })
local bag = make("Frame", launch, { Position = UDim2.fromOffset(16, 17), Size = UDim2.fromOffset(20, 19), BackgroundTransparency = 1 })
round(bag, 3)
stroke(bag, white)
local handle = make("Frame", launch, { Position = UDim2.fromOffset(21, 11), Size = UDim2.fromOffset(10, 9), BackgroundTransparency = 1 })
round(handle, 5)
stroke(handle, white)
text(launch, if UIS.TouchEnabled then "마켓" else "마켓 M", UDim2.fromOffset(0, 38), UDim2.fromOffset(52, 14), 10, muted)
local effectText = text(gui, "", UDim2.new(0, 78, 0.43, 0), UDim2.fromOffset(180, 58), 12, muted)
effectText.TextXAlignment = Enum.TextXAlignment.Left
local shade = make("TextButton", gui, {
	Name = "Backdrop",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.35,
	Text = "",
	Visible = false,
	AutoButtonColor = false,
})
local panel = make("Frame", shade, {
	Name = "MarketPanel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(620, 510),
	BackgroundColor3 = Color3.fromRGB(17, 23, 23),
	Active = true,
})
round(panel, 16)
stroke(panel)
local scale = make("UIScale", panel, { Scale = 1 })
local heading = text(panel, "호수의 마켓", UDim2.fromOffset(24, 9), UDim2.fromOffset(480, 30), 24)
heading.TextXAlignment = Enum.TextXAlignment.Left
heading.Font = Enum.Font.GothamBold
local subtitle = text(panel, "구매 확인 즉시 적용 · 일회성 상품", UDim2.fromOffset(24, 40), UDim2.fromOffset(530, 22), 13, muted)
subtitle.TextXAlignment = Enum.TextXAlignment.Left
local close = make("TextButton", panel, {
	Name = "Close",
	Position = UDim2.new(1, -49, 0, 16),
	Size = UDim2.fromOffset(32, 32),
	Text = "×",
	TextSize = 28,
	TextColor3 = white,
	BackgroundTransparency = 1,
	Modal = true,
})
local notice = text(panel, "", UDim2.fromOffset(24, 454), UDim2.fromOffset(572, 40), 13, muted)
local content = make("ScrollingFrame", panel, {
	Name = "Products",
	Position = UDim2.fromOffset(24, 64),
	Size = UDim2.fromOffset(572, 360),
	CanvasSize = UDim2.fromOffset(0, 360),
	ScrollBarThickness = 3,
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollingDirection = Enum.ScrollingDirection.Y,
})
local cards = {}
local infos = {}
local busy = false
local messageUntil = 0
local function playing()
	local phase = gs:GetAttribute("Phase")
	return phase == "Playing" or phase == "Sealing" or phase == "Escape"
end
local function available(p)
	-- 놀래키기는 쓰러졌거나 탈출한 뒤 관전하면서도 살 수 있음
	local status = player:GetAttribute("Status")
	local watching = p.Key == "Prank" and (status == "Dead" or status == "Escaped")
	if not playing() or (status ~= "Alive" and not watching) then
		return false, "플레이 중 구매 가능"
	end
	if player:GetAttribute("ShopDataReady") ~= true then
		return false, "구매 정보 확인 중"
	end
	if player:GetAttribute("ShopPending") == true then
		return false, "이전 구매 적용 중"
	end
	if busy then
		return false, "구매 확인 중"
	end
	if not infos[p.Id] then
		return false, "가격 확인 중"
	end
	if infos[p.Id].IsForSale ~= true then
		return false, "판매 준비 중"
	end
	if p.Key == "Ward" and player:GetAttribute("ShopTrapWard") == true then
		return false, "보호 적용 중"
	end
	if p.Key == "Vision" and (player:GetAttribute("ShopVisionUntil") or 0) > workspace:GetServerTimeNow() then
		return false, "야간투시 적용 중"
	end
	if p.Key == "Sleep" and (gs:GetAttribute("ShopSleepUntil") or 0) > workspace:GetServerTimeNow() then
		return false, "귀신 수면 중"
	end
	if p.Key == "Refill" and player:GetAttribute("Carrying") == true then
		return false, "양동이가 가득 참"
	end
	return true, ""
end
local function setOpen(on)
	shade.Visible = on
	if on then
		CAS:BindActionAtPriority("ShopBlockActions", function()
			return Enum.ContextActionResult.Sink
		end, false, 4000, Enum.KeyCode.F, Enum.KeyCode.G, Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY)
		UIS.MouseBehavior = Enum.MouseBehavior.Default
	else
		CAS:UnbindAction("ShopBlockActions")
	end
end
local function message(s)
	notice.Text = s
	messageUntil = os.clock() + 5
end
for i, p in catalog do
	local x = ((i - 1) % 2) * 292
	local y = math.floor((i - 1) / 2) * 180
	local card = make(
		"Frame",
		content,
		{ Name = p.Key, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(280, 168), BackgroundColor3 = Color3.fromRGB(27, 35, 34) }
	)
	round(card, 11)
	stroke(card)
	local icon = make("ImageLabel", card, {
		Name = "Icon",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(9, 12),
		Size = UDim2.fromOffset(84, 84),
		ScaleType = Enum.ScaleType.Fit,
		Image = "",
	})
	local title = text(card, p.Name, UDim2.fromOffset(99, 16), UDim2.fromOffset(171, 23), 18)
	title.Font = Enum.Font.GothamBold
	title.TextXAlignment = Enum.TextXAlignment.Left
	local detail = text(card, p.Detail, UDim2.fromOffset(99, 45), UDim2.fromOffset(170, 52), 13, muted)
	detail.TextXAlignment = Enum.TextXAlignment.Left
	local button = make("TextButton", card, {
		Name = "Purchase",
		Position = UDim2.fromOffset(12, 113),
		Size = UDim2.fromOffset(256, 42),
		Text = "가격 확인 중",
		TextSize = 15,
		TextColor3 = white,
		Font = Enum.Font.GothamBold,
		BackgroundColor3 = accent,
		AutoLocalize = false,
	})
	round(button, 8)
	cards[p.Id] = { Button = button, Icon = icon, Frame = card }
	button.Activated:Connect(function()
		local valid, why = available(p)
		if not valid then
			message(why)
			return
		end
		busy = true
		local ok, allowed, reason = pcall(function()
			return remote:InvokeServer(p.Id)
		end)
		if not ok or not allowed then
			busy = false
			message(if ok then reason else "연결을 확인하고 다시 시도해 주세요")
			return
		end
		setOpen(false)
		local promptOk = pcall(function()
			MS:PromptProductPurchase(player, p.Id)
		end)
		if not promptOk then
			busy = false
			setOpen(true)
			message("구매 창을 열 수 없습니다. 다시 시도해 주세요")
		end
	end)
	task.spawn(function()
		for attempt = 1, 3 do
			local ok, info = pcall(function()
				return MS:GetProductInfoAsync(p.Id, Enum.InfoType.Product)
			end)
			if ok then
				infos[p.Id] = info
				if (info.IconImageAssetId or 0) > 0 then
					icon.Image = "rbxassetid://" .. info.IconImageAssetId
				end
				return
			end
			task.wait(attempt * 2)
		end
	end)
end
launch.Activated:Connect(function()
	setOpen(not shade.Visible)
end)
close.Activated:Connect(function()
	setOpen(false)
end)
shade.Activated:Connect(function()
	setOpen(false)
end)
UIS.InputBegan:Connect(function(input, processed)
	if processed or UIS:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.M then
		setOpen(not shade.Visible)
	elseif input.KeyCode == Enum.KeyCode.ButtonB and shade.Visible then
		setOpen(false)
	end
end)
MS.PromptProductPurchaseFinished:Connect(function(userId, _, purchased)
	if userId ~= player.UserId then
		return
	end
	busy = false
	if purchased then
		message("구매 확인 중 · 확인 후 자동 적용됩니다")
	end
end)
player:GetAttributeChangedSignal("Status"):Connect(function()
	if player:GetAttribute("Status") ~= "Alive" then
		setOpen(false)
	end
end)
gs:GetAttributeChangedSignal("Phase"):Connect(function()
	if not playing() then
		setOpen(false)
	end
end)
-- Local-only illumination: no server light or LanternOn change, so it does not attract the ghost.
local vision = make(
	"ColorCorrectionEffect",
	Lighting,
	{ Name = "ShopNightVision", Enabled = false, TintColor = Color3.fromRGB(182, 255, 220), Brightness = 0.08, Contrast = 0.05, Saturation = -0.25 }
)
local saved = nil
local function visionEnabled(on)
	if on and not saved then
		saved = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, ExposureCompensation = Lighting.ExposureCompensation }
		Lighting.Ambient = Color3.fromRGB(150, 175, 160)
		Lighting.OutdoorAmbient = Color3.fromRGB(160, 185, 170)
		Lighting.ExposureCompensation = 0.65
	elseif not on and saved then
		for k, v in saved do
			Lighting[k] = v
		end
		saved = nil
	end
	vision.Enabled = on
end
local elapsed = 0
RunService.RenderStepped:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.15 then
		return
	end
	elapsed = 0
	local camera = workspace.CurrentCamera
	if camera then
		local v = camera.ViewportSize
		local columns = if v.X < 600 then 1 else 2
		local width = if columns == 1 then 328 else 620
		scale.Scale = math.min(1, (v.X - 24) / width)
		local height = math.min(510, (v.Y - 70) / scale.Scale)
		panel.Size = UDim2.fromOffset(width, height)
		heading.Size = UDim2.fromOffset(width - 85, 30)
		subtitle.Size = UDim2.fromOffset(width - 48, 22)
		content.Size = UDim2.fromOffset(width - 48, math.max(80, height - 108))
		content.CanvasSize = UDim2.fromOffset(0, math.ceil(#catalog / columns) * 180)
		notice.Position = UDim2.fromOffset(24, height - 38)
		notice.Size = UDim2.fromOffset(width - 48, 32)
		for i, p in catalog do
			cards[p.Id].Frame.Position = UDim2.fromOffset(((i - 1) % columns) * 292, math.floor((i - 1) / columns) * 180)
		end
		launchScale.Scale = if v.Y < 500 then 0.75 else 1
		launch.Position = if v.Y < 500 then UDim2.fromOffset(18, 90) else UDim2.new(0, 18, 0.43, 0)
		effectText.Position = if v.Y < 500 then UDim2.fromOffset(63, 90) else UDim2.new(0, 78, 0.43, 0)
	end
	local now = workspace:GetServerTimeNow()
	local remaining = math.max(0, math.ceil((player:GetAttribute("ShopVisionUntil") or 0) - now))
	visionEnabled(remaining > 0 and player:GetAttribute("Status") == "Alive" and playing())
	local statuses = {}
	if player:GetAttribute("ShopTrapWard") == true then
		table.insert(statuses, "덫 보호 1회")
	end
	if remaining > 0 and playing() then
		table.insert(statuses, string.format("영안 %d초", remaining))
	end
	local sleep = math.ceil((gs:GetAttribute("ShopSleepUntil") or 0) - now)
	if sleep > 0 then
		table.insert(statuses, string.format("귀신 수면 %d초", sleep))
	end
	effectText.Text = table.concat(statuses, " · ")
	for _, p in catalog do
		local allowed, reason = available(p)
		local b = cards[p.Id].Button
		local info = infos[p.Id]
		b.Text = tostring((info and info.PriceInRobux) or p.Price) .. " R$ · " .. (if allowed then "구매" else reason)
		b.BackgroundColor3 = if allowed then accent else Color3.fromRGB(46, 54, 52)
		b.AutoButtonColor = allowed
	end
	if os.clock() > messageUntil then
		notice.Text = if not playing()
			then "라운드 시작 후 구매할 수 있어요"
			else "결제 도중 사망·종료 시 다음 유효한 플레이에서 자동 적용"
	end
end)
print("[DeadLake Shop] Client ready")
