-- 부활: 끌려가 쓰러진 사람이 부활권(로벅스 상품)으로 한 판에 정해진 횟수만큼 되살아남.
-- 결제하면 부활권이 적립되고, 그때 쓰러져 있으면 바로 한 장을 씀. 못 쓴 부활권은 남아서 다음에 씀.
-- Config.Revive.ProductId 가 0 이면 전부 꺼져 있음.
local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local StatsSystem = require(script.Parent.StatsSystem)

local V = Config.Revive
local ReviveSystem = {}
local ctx: {
	isPlaying: () -> boolean,
	runId: () -> number,
	revive: (Player) -> (),
}
local used: { [Player]: { Run: number, Count: number } } = {}
local holds: { [Player]: number } = {} -- 이번에 쓰러진 뒤 결제 창 때문에 기다려 준 횟수

local adAttempts: { [Player]: boolean } = {}
local adRuns: { [Player]: number } = {}
local receiptLocks: { [Player]: boolean } = {}

local function isBusy(player: Player): boolean
	return ((player:GetAttribute("ReviveBusyUntil") :: number?) or 0) > workspace:GetServerTimeNow()
end

local function validOffer(player: Player): boolean
	return ctx.isPlaying() and PlayerState.getStatus(player) == "Dead" and ((player:GetAttribute("ReviveUntil") :: number?) or 0) > workspace:GetServerTimeNow()
end

function ReviveSystem.enabled(): boolean
	return V.ProductId > 0
end

local function usedThisRun(player: Player): number
	local u = used[player]
	return if u and u.Run == ctx.runId() then u.Count else 0
end

-- 이번 판에 아직 부활할 수 있는가
function ReviveSystem.canOffer(player: Player): boolean
	return ReviveSystem.enabled() and usedThisRun(player) < V.MaxPerRun
end

-- 쓰러졌을 때: 부활 제안 시간을 알림 (클라이언트가 이 시각까지 버튼을 띄움)
function ReviveSystem.offer(player: Player)
	if ReviveSystem.canOffer(player) then
		holds[player] = 0
		adAttempts[player] = nil
		player:SetAttribute("ReviveBusyUntil", 0)
		player:SetAttribute("ReviveUntil", workspace:GetServerTimeNow() + V.OfferTime)
	end
end

-- 아직 부활 제안이 떠 있는 사람이 있는가 (있으면 전멸 판정을 잠시 미룸)
function ReviveSystem.pending(): boolean
	if not ReviveSystem.enabled() then
		return false
	end
	local now = workspace:GetServerTimeNow()
	for _, p in Players:GetPlayers() do
		local untilTime = p:GetAttribute("ReviveUntil")
		if PlayerState.getStatus(p) == "Dead" and type(untilTime) == "number" and untilTime > now then
			return true
		end
	end
	return false
end

-- 부활권 한 장을 써서 되살림. 조건이 안 맞으면 아무 일도 없음(부활권은 그대로)
function ReviveSystem.tryUse(player: Player): boolean
	if not ReviveSystem.canOffer(player) or not ctx.isPlaying() or PlayerState.getStatus(player) ~= "Dead" then
		return false
	end
	if not StatsSystem.useToken(player) then
		return false
	end
	used[player] = { Run = ctx.runId(), Count = usedThisRun(player) + 1 }
	player:SetAttribute("ReviveUntil", 0)
	player:SetAttribute("ReviveBusyUntil", 0)
	ctx.revive(player)
	Net.notifyAll(string.format("%s님이 되살아났다!", player.DisplayName), 4)
	Net.notify(player, "되살아났다... 다시는 잡히지 마라.", 5)
	return true
end

function ReviveSystem.init(context: typeof(ctx))
	ctx = context
	Players.PlayerRemoving:Connect(function(player)
		used[player] = nil
		holds[player] = nil
		adAttempts[player] = nil
		adRuns[player] = nil
		receiptLocks[player] = nil
	end)
	if not ReviveSystem.enabled() then
		return
	end
	Net.on("Revive", function(player)
		if validOffer(player) and not isBusy(player) then
			ReviveSystem.tryUse(player)
		end
	end)
	-- 결제 창을 연 사람: 결제가 끝날 때까지 부활 제안(과 전멸 판정)을 붙잡아 둠.
	-- 전에는 결제하는 사이에 제안 시간이 끝나 판이 끝나 버리면, 돈은 냈는데 부활이 안 되고 부활권만 남았음
	Net.on("ReviveBuying", function(player)
		local now = workspace:GetServerTimeNow()
		local untilTime = (player:GetAttribute("ReviveUntil") :: number?) or 0
		if not ReviveSystem.canOffer(player) or not validOffer(player) or isBusy(player) then
			return
		end
		if (holds[player] or 0) >= V.BuyHolds then
			return
		end
		holds[player] = (holds[player] or 0) + 1
		player:SetAttribute("ReviveUntil", math.max(untilTime, now + V.BuyTime))
		player:SetAttribute("ReviveBusyUntil", now + V.BuyTime)
		local ok = pcall(function()
			MarketplaceService:PromptProductPurchase(player, V.ProductId)
		end)
		if not ok then
			player:SetAttribute("ReviveBusyUntil", 0)
			Net.notify(player, "구매 창을 열지 못했습니다. 다시 시도해 주세요.", 4)
		end
	end)
	-- Ad completion itself never grants a revive: only ProcessReceipt below can do so.
	Net.on("ReviveAd", function(player)
		if not V.RewardedAds or not ReviveSystem.canOffer(player) or not validOffer(player) or isBusy(player) or adAttempts[player] then
			return
		end
		adAttempts[player] = true
		local run = ctx.runId()
		adRuns[player] = run
		local deadline = workspace:GetServerTimeNow() + V.AdTime
		player:SetAttribute("ReviveUntil", deadline)
		player:SetAttribute("ReviveBusyUntil", deadline)
		local ok, result = pcall(function()
			local reward = AdService:CreateAdRewardFromDevProductId(V.ProductId)
			return AdService:ShowRewardedVideoAdAsync(player, reward)
		end)
		if not player.Parent or ctx.runId() ~= run or not validOffer(player) then
			return
		end
		local completed = ok and result == Enum.ShowAdResult.ShowCompleted
		local now = workspace:GetServerTimeNow()
		player:SetAttribute("ReviveUntil", math.min(deadline, now + (if completed then 20 else 8)))
		player:SetAttribute("ReviveBusyUntil", if completed then math.min(deadline, now + 20) else 0)
		if not completed then
			Net.notify(player, "광고가 완료되지 않았습니다. 부활권 구매 또는 로비 이동을 이용해 주세요.", 5)
		end
	end)
	-- 결제 창이 닫혔을 때: 샀으면 영수증이 올 때까지 조금 더 기다리고, 취소했으면 곧 제안을 거둠
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: number, purchased: boolean)
		if productId ~= V.ProductId then
			return
		end
		local player = Players:GetPlayerByUserId(userId)
		if not player or PlayerState.getStatus(player) ~= "Dead" or (holds[player] or 0) <= 0 then
			return
		end
		local now = workspace:GetServerTimeNow()
		local untilTime = (player:GetAttribute("ReviveUntil") :: number?) or 0
		if untilTime <= now then
			return
		end
		player:SetAttribute("ReviveUntil", now + (if purchased then 20 else 6))
		player:SetAttribute("ReviveBusyUntil", if purchased then now + 20 else 0)
	end)
	ReviveSystem.processReceipt = function(info)
		if info.ProductId ~= V.ProductId then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local player = Players:GetPlayerByUserId(info.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if receiptLocks[player] then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		if StatsSystem.hasReceipt(player, info.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		receiptLocks[player] = true
		local ok, granted = pcall(StatsSystem.addToken, player, info.PurchaseId)
		receiptLocks[player] = nil
		if not ok or not granted then
			warn("[DeadLake] 부활 결제: 부활권을 저장하지 못해 다시 시도함:", player.Name)
			Net.notify(player, "결제를 처리하는 중입니다. 잠시만 기다려 주세요.", 5)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local isAd = info.ProductPurchaseChannel == Enum.ProductPurchaseChannel.AdReward
		-- A late ad receipt must not unexpectedly revive a player in a different round.
		local sameRun = not isAd or adRuns[player] == ctx.runId()
		if not (sameRun and ReviveSystem.tryUse(player)) then
			warn("[DeadLake] 부활 결제: 바로 쓰지 못해 부활권으로 남김:", player.Name, ctx.isPlaying(), PlayerState.getStatus(player))
			Net.notify(
				player,
				string.format("부활권을 받았습니다. (%d장) 다음에 쓰러졌을 때 쓸 수 있습니다.", StatsSystem.tokens(player)),
				6
			)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

return ReviveSystem
