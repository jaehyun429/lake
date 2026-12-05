-- 탈출 단계의 붉은 안개: 그 여자가 봉인되면 붙들려 있던 원령들이 풀려나, 호수에서 안개 띠가 물결처럼 퍼져 나옴.
-- 안개 속에 있으면 원령이 발목을 붙들어 점점 느려지고(TideGrip 0~1), 다 차면 부적이 몇 장 남았든 호수로 끌려감.
-- 안개 밖으로 나오면 서서히 풀림. 물결의 모양은 Shared/TideMath, 숫자는 Config.Tide
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local TideMath = require(ReplicatedStorage.DeadLake.Shared.TideMath)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)

local T = Config.Tide
local M = Config.Map
local gs = ReplicatedStorage.DeadLake.GameState

local TideSystem = {}
local grip: { [Player]: number } = {}
local warned: { [Player]: boolean } = {}
local taking: { [Player]: boolean } = {}
local ctx: { onTaken: (Player) -> () }

local function setGrip(player: Player, value: number)
	grip[player] = value
	local prev = (player:GetAttribute("TideGrip") :: number?) or 0
	if math.abs(prev - value) >= 0.02 or (value == 0 and prev ~= 0) then
		player:SetAttribute("TideGrip", value)
	end
	-- 붙들린 만큼 느려짐 (PlayerState.applySpeed 가 TideSlow 를 곱함)
	local slow = math.floor((1 - T.SlowMax * value) * 20 + 0.5) / 20
	if player:GetAttribute("TideSlow") ~= slow then
		player:SetAttribute("TideSlow", slow)
		PlayerState.applySpeed(player)
	end
end

local function clear(player: Player)
	warned[player] = nil
	if (grip[player] or 0) ~= 0 or player:GetAttribute("TideSlow") ~= nil then
		grip[player] = 0
		player:SetAttribute("TideGrip", 0)
		player:SetAttribute("TideSlow", nil)
		PlayerState.applySpeed(player)
	end
end

-- 원령들에게 끌려감: 그 자리에서 땅속(호수 쪽)으로 빨려 들어감
local function take(player: Player, root: BasePart, hum: Humanoid)
	taking[player] = true
	PlayerState.setStatus(player, "Dead")
	Net.notifyAll(string.format("%s님이 원령들에게 끌려갔습니다...", player.DisplayName), 4)
	Util.playAt(root.Position, Config.Sounds.Scream, 0.9, 0.85)
	Util.playAt(root.Position, Config.Sounds.Grab, 1, 0.8)
	root.Anchored = true
	hum.PlatformStand = true
	local toLake = (M.LakeCenter - root.Position) * Vector3.new(1, 0, 1)
	local dir = if toLake.Magnitude > 1 then toLake.Unit else Vector3.zAxis
	local char = player.Character
	local tw = Util.tween(root, T.TakeTime, { CFrame = root.CFrame + dir * 7 - Vector3.new(0, 8, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tw.Completed:Connect(function()
		taking[player] = nil
		if hum.Parent then
			hum.Health = 0
		end
		task.delay(0.6, function()
			if char and player.Character == char then
				char:Destroy()
			end
		end)
	end)
	clear(player)
	ctx.onTaken(player)
end

function TideSystem.update(dt: number)
	local start = gs:GetAttribute("TideStart") :: number?
	if not T.Enabled or not start then
		for player in grip do
			clear(player)
		end
		return
	end
	local t = workspace:GetServerTimeNow() - start
	for _, player in Players:GetPlayers() do
		local root, hum = PlayerState.getRoot(player)
		if not root or not hum or not PlayerState.isAlive(player) or PlayerState.isAdmin(player) or taking[player] then
			clear(player)
			continue
		end
		local dist = ((root.Position - M.LakeCenter) * Vector3.new(1, 0, 1)).Magnitude
		local g = grip[player] or 0
		if TideMath.inside(t, dist) then
			if not warned[player] then
				warned[player] = true
				Net.notify(player, "원령들이 발목을 붙든다! 안개에서 벗어나라!", 3)
				Util.playAt(root.Position, Config.Sounds.Grab, 0.6, 1.2)
			end
			g = math.min(1, g + dt / T.GripTime)
		else
			g = math.max(0, g - dt / T.GripDecay)
			if g == 0 then
				warned[player] = nil
			end
		end
		setGrip(player, g)
		if g >= 1 then
			take(player, root, hum)
		end
	end
end

function TideSystem.init(context: typeof(ctx))
	ctx = context
	Players.PlayerRemoving:Connect(function(player)
		grip[player] = nil
		warned[player] = nil
		taking[player] = nil
	end)
end

return TideSystem
