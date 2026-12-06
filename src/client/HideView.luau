-- 상자에 숨은 사람 자신의 화면에서만 뚜껑을 더 들어 올려 틈으로 밖이 보이게 함.
-- 밖에서 보는 사람들에게는 서버가 놓은 대로 아주 살짝만 들려 보임 (Config.Hut.LidTiltOutside / LidTilt)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)

local H = Config.Hut
local HideView = {}
local player = Players.LocalPlayer
local pieces: { { Part: BasePart, Offset: CFrame } } = {}
local hinge: CFrame? = nil
local lift = 0

local function refresh()
	table.clear(pieces)
	hinge = nil
	lift = 0
	local index = player:GetAttribute("Hiding")
	if index == nil then
		return
	end
	local model = workspace:FindFirstChild("Crate" .. tostring(index), true)
	local h = model and model:GetAttribute("LidHinge")
	if not model or typeof(h) ~= "CFrame" then
		return
	end
	hinge = h
	for _, d in model:GetChildren() do
		local offset = d:GetAttribute("LidOffset")
		if d:IsA("BasePart") and typeof(offset) == "CFrame" then
			table.insert(pieces, { Part = d, Offset = offset })
		end
	end
end

function HideView.init()
	player:GetAttributeChangedSignal("Hiding"):Connect(refresh)
	RunService.RenderStepped:Connect(function(dt)
		local h = hinge
		if not h then
			return
		end
		-- 서버가 뚜껑을 살짝 드는 동안 내 화면에서는 끝까지 스르르 들어 올림. 그 뒤로는 계속 그 자리에 둠
		lift = math.min(1, lift + dt * 4)
		local outside = math.rad(H.LidTiltOutside)
		local lid = h * CFrame.Angles(outside + (math.rad(H.LidTilt) - outside) * lift, 0, 0)
		for _, piece in pieces do
			-- 귀신이 뜯어낸 뒤(보이지 않음)에는 건드리지 않음
			if piece.Part.Transparency < 1 then
				piece.Part.CFrame = lid * piece.Offset
			end
		end
	end)
	refresh()
end

return HideView
