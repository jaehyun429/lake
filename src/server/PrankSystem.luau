-- 놀래키기 (마켓 상품): 같은 판의 살아 있는 팀원 전원의 화면에 귀신 얼굴을 갑자기 띄움 (붙잡혔을 때 보는 그 얼굴).
-- 실제 귀신과는 상관없는 장난이라 잡히거나 하트가 줄지는 않음. 구매가 확인되면 ShopSystem 이 PrankSystem.trigger 를 부름.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local Util = require(script.Parent.Util)
local GhostBuilder = require(script.Parent.GhostBuilder)

local P = Config.Prank

local PrankSystem = {}

-- 놀래킬 수 있는 팀원 (나 말고 살아 있는 사람)
local function targetsOf(player: Player): { Player }
	local list = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and PlayerState.getStatus(other) == "Alive" then
			table.insert(list, other)
		end
	end
	return list
end

function PrankSystem.hasTargets(player: Player): boolean
	return #targetsOf(player) > 0
end

-- 팀원들을 놀래킴. 놀래킨 사람이 있으면 true (없으면 아무 일도 하지 않고 false → 결제가 적용되지 않은 것으로 남음)
function PrankSystem.trigger(player: Player): boolean
	if not P.Enabled then
		return false
	end
	local targets = targetsOf(player)
	if #targets == 0 then
		return false
	end
	for _, other in targets do
		Net.send(other, "Prank", { Time = P.FaceTime, Feet = GhostBuilder.FEET })
		local root = PlayerState.getRoot(other)
		if root then
			Util.playAt(root.Position, Config.Sounds.Scream, 1, 1.05)
		end
		-- 얼굴이 사라진 뒤에 누가 그랬는지 알려 줌
		task.delay(P.FaceTime + 0.4, function()
			if other.Parent then
				Net.notify(other, string.format("%s님이 당신을 놀래켰습니다!", player.DisplayName), 4)
			end
		end)
	end
	Net.notify(player, "팀원들을 놀래켰습니다!", 3)
	return true
end

return PrankSystem
