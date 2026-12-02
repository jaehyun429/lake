-- 붉은 달 (내 화면에서만): 진짜 달은 숨기고, 호수 건너편 하늘에 핏빛 달을 띄움.
-- 달 생김새는 원래 달 그림 그대로, 색만 붉게: 기본 달 그림을 멀리 띄운 빌보드에 붉게 물들여 그림 (안개에 묻히지 않고, 산·나무 뒤로는 가려짐). 수치는 Config.Moon
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local S = Config.Moon

local BloodMoon = {}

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

	-- 달빛과 공기에 붉은 기를 살짝 섞음 (밝기는 그대로 두고 색만)
	local t = S.Tint
	if t > 0 then
		Lighting.ColorShift_Top = Lighting.ColorShift_Top:Lerp(Color3.fromRGB(255, 96, 76), t)
		Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(Color3.fromRGB(108, 62, 66), t)
		Lighting.Ambient = Lighting.Ambient:Lerp(Color3.fromRGB(42, 24, 27), t)
		local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmo then
			atmo.Color = atmo.Color:Lerp(Color3.fromRGB(152, 100, 104), t)
			atmo.Decay = atmo.Decay:Lerp(Color3.fromRGB(82, 46, 50), t)
		end
	end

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

	local k = 1 / 2.4 -- 판에서 달이 차지하는 비율
	-- 달: 원래 달 그림(로블록스 기본 달)을 그대로 쓰고 색만 붉게 물들임. 그림 가장자리의 검은 여백은 잘라 내고 원으로 다듬음
	local moon = Instance.new("ImageLabel")
	moon.BorderSizePixel = 0
	moon.BackgroundTransparency = 1
	moon.AnchorPoint = Vector2.new(0.5, 0.5)
	moon.Position = UDim2.fromScale(0.5, 0.5)
	moon.Size = UDim2.fromScale(k, k)
	moon.Image = "rbxasset://sky/moon.jpg"
	moon.ImageRectOffset = Vector2.new(9, 7)
	moon.ImageRectSize = Vector2.new(111, 113)
	moon.ImageColor3 = S.Color
	moon.ZIndex = 5
	Instance.new("UICorner", moon).CornerRadius = UDim.new(0.5, 0)
	moon.Parent = gui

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
