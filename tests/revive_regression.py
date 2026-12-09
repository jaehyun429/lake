from pathlib import Path
import os, subprocess, tempfile
os.chdir(Path(__file__).resolve().parents[1])
src=Path('src/server/ReviveSystem.luau').read_text()
src=src.replace('local Config = require(ReplicatedStorage.DeadLake.Shared.Config)','local Config = CONFIG').replace('local Net = require(script.Parent.Net)','local Net = NET').replace('local PlayerState = require(script.Parent.PlayerState)','local PlayerState = STATE').replace('local StatsSystem = require(script.Parent.StatsSystem)','local StatsSystem = STATS')
harness='''local warn = print
local now, run, playing = 100, 1, true
local attrs = {Status="Dead", ReviveTokens=0}
local player = {Parent=true, Name="Tester", DisplayName="Tester", UserId=1}
function player:GetAttribute(k) return attrs[k] end
function player:SetAttribute(k,v) attrs[k]=v end
local function signal() local s={} function s:Connect(fn) self.fn=fn end return s end
local services = {Players={PlayerRemoving=signal()}, MarketplaceService={PromptProductPurchaseFinished=signal()}, AdService={}, ReplicatedStorage={}}
function services.Players:GetPlayers() return {player} end
function services.Players:GetPlayerByUserId(id) return if id==1 and player.Parent then player else nil end
local purchases, ads, revived = 0,0,0
function services.MarketplaceService:PromptProductPurchase(p,id) purchases+=1 end
function services.AdService:CreateAdRewardFromDevProductId(id) return id end
local adResult="completed"
function services.AdService:ShowRewardedVideoAdAsync(p,r) ads+=1 if adResult=="error" then error("no ad") end return adResult end
local game = {} function game:GetService(n) return services[n] end
local workspace = {} function workspace:GetServerTimeNow() return now end
local Enum={ProductPurchaseDecision={NotProcessedYet="retry",PurchaseGranted="granted"},ShowAdResult={ShowCompleted="completed"},ProductPurchaseChannel={AdReward="ad"}}
local CONFIG={Revive={ProductId=123,MaxPerRun=1,OfferTime=20,BuyTime=60,BuyHolds=2,RewardedAds=true,AdTime=120}}
local handlers = {}
local NET={} function NET.on(k,f) handlers[k]=f end function NET.notify(...) end function NET.notifyAll(...) end
local STATE={} function STATE.getStatus(p) return attrs.Status end
local receipts, tokens, saveOK={},0,true
local STATS={}
function STATS.tokens(p) return tokens end
function STATS.hasReceipt(p,id) return receipts[id] end
function STATS.addToken(p,id) if not saveOK then return false end receipts[id]=true tokens+=1 return true end
function STATS.useToken(p) if tokens==0 then return false end tokens-=1 return true end
local function module()
'''+src+'''
end
local V=module()
V.init({isPlaying=function() return playing end,runId=function() return run end,revive=function(p) revived+=1 attrs.Status="Alive" end})
local checks=0
local function check(value,msg) assert(value,msg) checks+=1 print("PASS",msg) end
local function offer() run+=1 attrs.Status="Dead" now+=200 V.offer(player) end
local function receipt(id,channel) return V.processReceipt({PlayerId=1,ProductId=123,PurchaseId=id,ProductPurchaseChannel=channel}) end
offer()
check(V.pending(),"death offer delays wipe")
handlers.ReviveBuying(player)
check(purchases==1 and attrs.ReviveUntil==now+60,"paid prompt opens after server validation")
handlers.ReviveBuying(player); handlers.ReviveAd(player)
check(purchases==1 and ads==0,"busy purchase blocks duplicate purchase and ad")
services.MarketplaceService.PromptProductPurchaseFinished.fn(1,123,false)
check(attrs.ReviveBusyUntil==0 and attrs.ReviveUntil==now+6,"purchase cancellation releases wait")
now+=7 handlers.ReviveBuying(player)
check(purchases==1,"expired offer cannot open a purchase")
offer(); handlers.ReviveAd(player)
check(ads==1 and revived==0 and tokens==0,"ad playback result alone never awards reward")
check(attrs.ReviveUntil==now+20,"completed playback keeps receipt grace window")
check(receipt("ad-1","ad")=="granted" and revived==1 and tokens==0,"verified ad receipt grants and consumes one token")
check(receipt("ad-1","ad")=="granted" and revived==1,"duplicate receipt is idempotent")
check(not V.canOffer(player),"one revive per run")
offer(); adResult="cancelled"; handlers.ReviveAd(player)
check(tokens==0 and attrs.ReviveBusyUntil==0,"cancelled ad has no reward and releases wait")
handlers.ReviveAd(player); check(ads==2,"one ad attempt per death")
offer(); adResult="error"; handlers.ReviveAd(player)
check(attrs.ReviveUntil==now+8 and tokens==0,"unavailable ad fails safely")
offer(); adResult="completed"; handlers.ReviveAd(player); run+=1
check(receipt("late-ad","ad")=="granted" and tokens==1 and revived==1,"late ad receipt stores token instead of reviving next round")
offer(); handlers.Revive(player)
check(revived==2 and tokens==0,"stored token can be explicitly used")
offer(); saveOK=false
check(receipt("save-failed","paid")=="retry" and revived==2,"storage failure does not acknowledge or revive")
saveOK=true
check(receipt("save-failed","paid")=="granted" and revived==3,"retry after storage recovery grants once")
offer(); attrs.Status="Alive"; handlers.ReviveAd(player); handlers.ReviveBuying(player)
check(ads==4 and purchases==1,"living player cannot start ad or payment")
player.Parent=false
check(receipt("disconnected","ad")=="retry","disconnected receipt retries")
print("ALL",checks,"CHECKS PASSED")
'''
with tempfile.TemporaryDirectory(prefix='deadlake-revive-') as directory:
    path = Path(directory) / 'test.luau'
    path.write_text(harness)
    subprocess.run([os.environ.get('LUAU_BIN', 'luau'), str(path)], check=True)
