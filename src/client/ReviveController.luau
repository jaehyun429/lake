-- Death-only, opt-in revive controls. Rewards are granted only by the server receipt handler.
local AdService = game:GetService("AdService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Controller = {}

function Controller.init(HUD, player: Player, gs: Instance, send: (string) -> ())
	local showing = false
	local available = false
	local checking = false
	local generation = 0
	local clickedAt = 0
	local function eligible(): boolean
		local phase = gs:GetAttribute("Phase")
		return Config.Revive.ProductId > 0
			and (phase == "Playing" or phase == "Sealing" or phase == "Escape")
			and player:GetAttribute("Status") == "Dead"
			and ((player:GetAttribute("ReviveUntil") :: number?) or 0) > workspace:GetServerTimeNow()
	end
	local function busy(): boolean
		return os.clock() - clickedAt < 1 or ((player:GetAttribute("ReviveBusyUntil") :: number?) or 0) > workspace:GetServerTimeNow()
	end
	local function checkAd()
		generation += 1
		local current = generation
		available = false
		checking = Config.Revive.RewardedAds == true
		if not checking then
			return
		end
		task.spawn(function()
			local ok, result = pcall(function()
				return AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
			end)
			if current ~= generation then
				return
			end
			checking = false
			available = ok and result.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
		end)
	end
	HUD.onRevive(function()
		if not eligible() or busy() then
			return
		end
		clickedAt = os.clock()
		if ((player:GetAttribute("ReviveTokens") :: number?) or 0) > 0 then
			send("Revive")
		else
			send("ReviveBuying") -- server validates before opening the purchase prompt
		end
	end, function()
		if not eligible() or busy() or not available then
			return
		end
		clickedAt = os.clock()
		available = false -- one ad attempt per offer, no request loop
		send("ReviveAd")
	end)
	task.spawn(function()
		while true do
			local show = eligible()
			if show and not showing then
				checkAd()
			elseif not show and showing then
				generation += 1
				available = false
				checking = false
			end
			showing = show
			local tokens = (player:GetAttribute("ReviveTokens") :: number?) or 0
			local left = math.max(0, math.ceil(((player:GetAttribute("ReviveUntil") :: number?) or 0) - workspace:GetServerTimeNow()))
			local waiting = busy()
			HUD.setReviveActions(
				show,
				if tokens > 0 then string.format("부활권 사용 (%d장)", tokens) else "부활권 구매",
				if checking then "광고 확인 중..." elseif available then "광고 보고 부활" else "광고 이용 불가",
				if waiting
					then "처리 중입니다. 잠시 기다려 주세요."
					else string.format("남은 시간 %d초 · 광고를 끝까지 보면 부활권 1장", left),
				waiting,
				available
			)
			task.wait(0.25)
		end
	end)
end
return Controller
