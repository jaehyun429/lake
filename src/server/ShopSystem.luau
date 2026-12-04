local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Catalog = require(RS.DeadLake.Shared.ShopCatalog)
local Ledger = require(script.Parent.ShopLedger)
local Round = require(script.Parent.RoundManager)
local Ghost = require(script.Parent.GhostSystem)
local Water = require(script.Parent.WaterSystem)
local Net = require(script.Parent.Net)
local Prank = require(script.Parent.PrankSystem)
local Shop = {}
local byId = {}
for _, p in Catalog do
	byId[p.Id] = p
end
local function getStore(name)
	if not game:GetService("RunService"):IsStudio() then
		return DataStoreService:GetDataStore(name)
	end
	-- Studio test purchases never touch production receipts or pending balances.
	local data = {}
	local function copy(v)
		if v == nil then
			return nil
		end
		return HttpService:JSONDecode(HttpService:JSONEncode(v))
	end
	return {
		GetAsync = function(_, key)
			return copy(data[key])
		end,
		UpdateAsync = function(_, key, fn)
			local value = fn(copy(data[key]))
			if value ~= nil then
				data[key] = copy(value)
			end
			return copy(data[key])
		end,
	}
end
local ledger = Ledger.new(getStore("DeadLakeShopReceipts_v1"), getStore("DeadLakeShopPending_v1"), game.JobId .. HttpService:GenerateGUID(false))
local pendingUsers = {}
local promptAt = {}
local processing = {}
local gs = RS.DeadLake.GameState
function Shop.canApply(player, productId)
	local p = byId[productId]
	if not p or not player or player.Parent ~= Players then
		return false, "상품을 확인할 수 없습니다"
	end
	-- 놀래키기만은 쓰러졌거나 탈출한 뒤 관전하면서도 살 수 있음 (살아 있는 팀원이 있어야 함)
	if p.Key == "Prank" then
		local status = player:GetAttribute("Status")
		if not Round.isPlaying() or (status ~= "Alive" and status ~= "Dead" and status ~= "Escaped") then
			return false, "플레이 중에 구매할 수 있어요"
		end
		if not Prank.hasTargets(player) then
			return false, "놀래킬 팀원이 없습니다."
		end
		return true, ""
	end
	if not Round.isPlaying() or player:GetAttribute("Status") ~= "Alive" then
		return false, "살아 있는 플레이 중에 구매할 수 있어요"
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return false, "플레이 중에 구매할 수 있어요"
	end
	if p.Key == "Sleep" and not Ghost.canShopSleep() then
		return false, "귀신이 이미 잠들었거나 봉인되어 있어요"
	end
	if p.Key == "Ward" and player:GetAttribute("ShopTrapWard") == true then
		return false, "덫 보호가 이미 적용 중이에요"
	end
	if p.Key == "Vision" and (player:GetAttribute("ShopVisionUntil") or 0) > workspace:GetServerTimeNow() then
		return false, "야간투시가 적용 중이에요"
	end
	if p.Key == "Refill" and player:GetAttribute("Carrying") == true then
		return false, "양동이가 이미 가득 차 있어요"
	end
	return true, ""
end
function Shop.apply(player, id)
	if not Shop.canApply(player, id) then
		return false
	end
	local p = byId[id]
	if p.Key == "Sleep" then
		if not Ghost.shopSleep(20) then
			return false
		end
		Net.notifyAll("진혼 부적: 귀신이 20초 동안 잠듭니다.", 4)
	elseif p.Key == "Ward" then
		player:SetAttribute("ShopTrapWard", true)
		Net.notify(player, "액막이 버선: 다음 덫 한 번을 막습니다.", 4)
	elseif p.Key == "Vision" then
		player:SetAttribute("ShopVisionUntil", workspace:GetServerTimeNow() + 20)
		Net.notify(player, "영안: 야간투시가 20초 동안 적용됩니다.", 4)
	elseif p.Key == "Refill" then
		Water.shopRefill(player)
	elseif p.Key == "Prank" then
		if not Prank.trigger(player) then
			return false
		end
	end
	return true
end
function Shop.processReceipt(info)
	local p = Players:GetPlayerByUserId(info.PlayerId)
	if not p then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	pendingUsers[p] = true
	p:SetAttribute("ShopPending", true)
	local granted = ledger:process(info, function()
		return Shop.canApply(p, info.ProductId)
	end, function()
		return Shop.apply(p, info.ProductId)
	end)
	if granted then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	Net.notify(p, "구매 처리 중입니다. 현재 적용할 수 없다면 다음 플레이에서 자동 적용됩니다.", 6)
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
local function recover(player)
	if processing[player] then
		return
	end
	processing[player] = true
	local ok, list = ledger:list(player.UserId)
	if ok and player.Parent == Players then
		player:SetAttribute("ShopDataReady", true)
		local has = false
		for _, info in list do
			if byId[info.ProductId] then
				has = true
				ledger:process(info, function()
					return Shop.canApply(player, info.ProductId)
				end, function()
					return Shop.apply(player, info.ProductId)
				end)
			end
		end
		player:SetAttribute("ShopPending", has)
		pendingUsers[player] = has
	end
	processing[player] = nil
end
function Shop.init()
	local remote = Instance.new("RemoteFunction")
	remote.Name = "ShopPurchase"
	remote.Parent = RS.DeadLake.Remotes
	remote.OnServerInvoke = function(player, id)
		if type(id) ~= "number" or not byId[id] then
			return false, "잘못된 상품입니다"
		end
		if os.clock() - (promptAt[player] or -100) < 2 then
			return false, "잠시 후 다시 시도해 주세요"
		end
		promptAt[player] = os.clock()
		if player:GetAttribute("ShopDataReady") ~= true then
			return false, "구매 정보를 불러오는 중입니다"
		end
		if player:GetAttribute("ShopPending") == true then
			return false, "이전 구매를 적용하는 중입니다"
		end
		return Shop.canApply(player, id)
	end
	-- Keep any existing revive-product handler. Only this router owns ProcessReceipt.
	local previous = require(script.Parent.ReviveSystem).processReceipt
	MarketplaceService.ProcessReceipt = function(info)
		if byId[info.ProductId] then
			return Shop.processReceipt(info)
		end
		if previous then
			return previous(info)
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local function joined(p)
		p:SetAttribute("ShopDataReady", false)
		p:SetAttribute("ShopPending", false)
		pendingUsers[p] = true
		task.spawn(recover, p)
	end
	Players.PlayerAdded:Connect(joined)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		pendingUsers[p] = nil
		promptAt[p] = nil
	end)
	gs:SetAttribute("ShopReady", true)
	task.spawn(function()
		while true do
			task.wait(8)
			for _, p in Players:GetPlayers() do
				if pendingUsers[p] or p:GetAttribute("ShopDataReady") ~= true then
					task.spawn(recover, p)
				end
			end
		end
	end)
end
return Shop
