-- 붉은 달 (내 화면에서만): 진짜 달은 숨기고, 호수 건너편 하늘에 핏빛 달을 띄움.
-- 달 그림을 올릴 수 없어서 멀리 띄운 빌보드에 원을 겹쳐 그림 (안개에 묻히지 않고, 산·나무 뒤로는 가려짐). 수치는 Config.Moon
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local S = Config.Moon

local BloodMoon = {}

local function disc(parent: Instance, center: Vector2, diameter: number, color: Color3, transparency: number, z: number): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(center.X, center.Y)
	f.Size = UDim2.fromScale(diameter, diameter)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.ZIndex = z
	Instance.new("UICorner", f).CornerRadius = UDim.new(0.5, 0)
	f.Parent = parent
	return f
end

function BloodMoon.init()
	if not S.Enabled then
		return
	end
	-- 진짜 달 숨김
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		sky.Parent = Lighting
	end
	sky.MoonAngularSize = 0

	local anchor = Instance.new("Part")
	anchor.Name = "BloodMoon"
	anchor.Size = Vector3.one
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Parent = workspace

	-- 달무리까지 담는 판 (달 지름의 2.4배)
	local diameter = 2 * S.Distance * math.tan(math.rad(S.AngularSize / 2))
	local gui = Instance.new("BillboardGui")
	gui.Name = "Moon"
	gui.Size = UDim2.fromScale(diameter * 2.4, diameter * 2.4)
	gui.LightInfluence = 0
	gui.Brightness = S.Brightness
	gui.MaxDistance = math.huge
	gui.ClipsDescendants = false
	gui.Adornee = anchor
	gui.Parent = anchor

	local mid = Vector2.new(0.5, 0.5)
	local k = 1 / 2.4 -- 판에서 달이 차지하는 비율
	-- 달무리: 옅은 붉은 원을 겹침
	disc(gui, mid, 1.0, S.Color, 0.94, 1)
	disc(gui, mid, 0.8, S.Color, 0.9, 2)
	disc(gui, mid, 0.62, S.Color, 0.84, 3)
	disc(gui, mid, 0.5, S.Color, 0.7, 4)
	-- 달: 위 왼쪽이 밝고 아래 오른쪽이 검붉게 저묾
	local moon = disc(gui, mid, k, Color3.new(1, 1, 1), 0, 5)
	local grad = Instance.new("UIGradient")
	grad.Rotation = 55
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, S.Color:Lerp(Color3.fromRGB(255, 150, 110), 0.45)),
		ColorSequenceKeypoint.new(0.45, S.Color),
		ColorSequenceKeypoint.new(1, S.Color:Lerp(Color3.new(0, 0, 0), 0.6)),
	})
	grad.Parent = moon
	-- 달의 얼룩 (바다)
	local dark = S.Color:Lerp(Color3.new(0, 0, 0), 0.55)
	for _, spot in { { -0.12, -0.1, 0.3 }, { 0.14, -0.2, 0.2 }, { 0.08, 0.12, 0.26 }, { -0.22, 0.16, 0.16 }, { 0.26, 0.06, 0.12 }, { -0.02, 0.3, 0.14 } } do
		disc(gui, mid + Vector2.new(spot[1], spot[2]) * k, spot[3] * k, dark, 0.72, 6)
	end

	local dir = S.Direction.Unit
	RunService:BindToRenderStep("DeadLakeBloodMoon", Enum.RenderPriority.Camera.Value + 2, function()
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		anchor.Position = cam.CFrame.Position + dir * S.Distance
		-- 관리자 모드(낮)에서는 숨김
		gui.Enabled = Lighting.ClockTime < 5 or Lighting.ClockTime > 19
	end)
end

return BloodMoon
