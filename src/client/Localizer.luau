-- 화면 글자 번역기 (내 화면에서만): 내 HUD 와 맵에 있는 글자(표지판·방 팻말·누르기 안내·도구 이름)를 접속 언어로 바꿈.
-- 서버가 글을 바꾸면 다시 번역하고, 번역문이 길어 칸을 넘치면 글씨를 줄여 맞춤. 번역 자체는 Shared/Locale
local Players = game:GetService("Players")
local LocalizationService = game:GetService("LocalizationService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Locale = require(ReplicatedStorage.DeadLake.Shared.Locale)

local Localizer = {}
local seen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- 번역문이 원문보다 길 수 있으므로, 원래 글씨 크기를 넘지 않는 선에서 칸에 맞게 줄어들게 함
local function fit(label: TextLabel | TextButton)
	if label.TextScaled or label:FindFirstChild("LocaleFit") then
		return
	end
	local limit = Instance.new("UITextSizeConstraint")
	limit.Name = "LocaleFit"
	limit.MaxTextSize = math.max(1, label.TextSize)
	limit.MinTextSize = 6
	limit.Parent = label
	label:GetPropertyChangedSignal("TextSize"):Connect(function()
		limit.MaxTextSize = math.max(1, label.TextSize)
	end)
	label.TextScaled = true
end

local function hookText(label: TextLabel | TextButton)
	local function apply()
		local tr = Locale.t(label.Text)
		if tr ~= label.Text then
			fit(label)
			label.Text = tr
		end
	end
	label:GetPropertyChangedSignal("Text"):Connect(apply)
	apply()
end

local function hookProps(inst: Instance, props: { string })
	for _, prop in props do
		local function apply()
			local now = (inst :: any)[prop]
			local tr = Locale.t(now)
			if tr ~= now then
				(inst :: any)[prop] = tr
			end
		end
		inst:GetPropertyChangedSignal(prop):Connect(apply)
		apply()
	end
end

local function visit(inst: Instance)
	if seen[inst] then
		return
	end
	if inst:IsA("TextLabel") or inst:IsA("TextButton") then
		seen[inst] = true
		hookText(inst)
	elseif inst:IsA("ProximityPrompt") then
		seen[inst] = true
		hookProps(inst, { "ActionText", "ObjectText" })
	elseif inst:IsA("Tool") then
		seen[inst] = true
		hookProps(inst, { "Name", "ToolTip" })
	end
end

local function watch(root: Instance)
	for _, d in root:GetDescendants() do
		visit(d)
	end
	root.DescendantAdded:Connect(visit)
end

function Localizer.init()
	local forced = Config.Locale.Force
	local id = if forced ~= "" then forced else LocalizationService.RobloxLocaleId
	-- 터치 기기(TouchControls 와 같은 판정)에서는 키보드 글쇠를 누르라는 말이 든 문구를 터치용으로 바꿈
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	pcall(function()
		touch = (UserInputService :: any).PreferredInput == (Enum :: any).PreferredInput.Touch
	end)
	Locale.set(id, touch or Config.Touch.Force)
	if not Locale.active() then
		return
	end
	local player = Players.LocalPlayer
	watch(player:WaitForChild("PlayerGui"))
	watch(workspace)
	watch(player:WaitForChild("Backpack"))
	player.ChildAdded:Connect(function(child)
		-- 캐릭터를 새로 불러오면 가방도 새로 생김
		if child:IsA("Backpack") then
			watch(child)
		end
	end)
end

return Localizer
