-- 놀래키기: 같은 판의 살아 있는 팀원 전원의 화면에 귀신 얼굴을 갑자기 띄움 (붙잡혔을 때 보는 그 얼굴).
-- 실제 귀신과는 상관없는 장난이라 잡히거나 하트가 줄지는 않음. 한 판에 쓸 수 있는 횟수와 쉬는 시간이 있음.
-- 쓰러졌거나 이미 탈출한 사람도 쓸 수 있음 (남은 팀원 놀래키기). 다른 기능(상점 등)에서는 PrankSystem.trigger 를 부르면 됨.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local Util = require(script.Parent.Util)

local P = Config.Prank

type Use = { Run: number, Count: number, Last: number }

local PrankSystem = {}
local ctx: { isPlaying: () -> boolean, runId: () -> number }
local uses: { [Player]: Use } = {}

-- 팀원들을 놀래킴. free = true 면 횟수·쉬는 시간을 따지지 않음 (상점 등에서 부를 때). 놀래킨 사람이 있으면 true
function PrankSystem.trigger(player: Player, free: boolean?): boolean
	if not P.Enabled or not ctx.isPlaying() or PlayerState.getStatus(player) == "Lobby" then
		return false
	end
	local run = ctx.runId()
	local u = uses[player]
	if not u or u.Run ~= run then
		u = { Run = run, Count = 0, Last = -math.huge }
		uses[player] = u
	end
	if not free then
		if u.Count >= P.PerRun then
			Net.notify(player, string.format("놀래키기는 한 판에 %d번까지입니다.", P.PerRun), 3)
			return false
		end
		local wait = P.Cooldown - (os.clock() - u.Last)
		if wait > 0 then
			Net.notify(player, string.format("아직 놀래킬 수 없습니다. (%d초 뒤)", math.ceil(wait)), 3)
			return false
		end
	end
	local targets = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and PlayerState.getStatus(other) == "Alive" then
			table.insert(targets, other)
		end
	end
	if #targets == 0 then
		Net.notify(player, "놀래킬 팀원이 없습니다.", 3)
		return false
	end
	if not free then
		u.Count += 1
		u.Last = os.clock()
	end
	for _, other in targets do
		Net.send(other, "Prank", { Time = P.FaceTime })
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
	Net.notify(player, string.format("팀원들을 놀래켰습니다! (남은 횟수 %d)", P.PerRun - u.Count), 3)
	return true
end

function PrankSystem.init(context: typeof(ctx))
	ctx = context
	Net.on("Prank", function(player: Player)
		PrankSystem.trigger(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		uses[player] = nil
	end)
end

return PrankSystem
