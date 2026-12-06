-- 랜턴을 켜는 순간, 낮은 확률로 원령이 코앞에 나타나 덮쳐 오는 깜짝 장면 (그 사람의 화면에서만 보이고 피해는 없음).
-- 조건과 확률은 여기서 정하고, 장면은 클라이언트의 SpiritFlash 가 보여 줌. 숫자는 Config.LanternScare
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local LanternSystem = require(script.Parent.LanternSystem)

local C = Config.LanternScare
local gs = ReplicatedStorage.DeadLake.GameState
local LanternScare = {}
local rng = Random.new()
local roundStart = 0
local last: { [Player]: number } = {}

local function onLit(player: Player)
	if not C.Enabled or gs:GetAttribute("Phase") ~= "Playing" or not PlayerState.isAlive(player) then
		return
	end
	local now = os.clock()
	if not C.TestAlways then
		-- 판 초반, 방금 나온 직후, 귀신이 가까이 있거나 쫓기는 중에는 나오지 않음
		if now - roundStart < C.StartGrace or now - (last[player] or -math.huge) < C.Cooldown then
			return
		end
		if ((player:GetAttribute("Threat") :: number?) or 0) > C.MaxThreat or player:GetAttribute("Hiding") ~= nil then
			return
		end
		if rng:NextNumber() > C.Chance then
			return
		end
	end
	last[player] = now
	Net.send(player, "SpiritFlash")
end

function LanternScare.init()
	LanternSystem.onLit = onLit
	gs:GetAttributeChangedSignal("Phase"):Connect(function()
		if gs:GetAttribute("Phase") == "Playing" then
			roundStart = os.clock()
			table.clear(last)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		last[player] = nil
	end)
end

return LanternScare
