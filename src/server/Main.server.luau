-- 살목지(Dead Lake) 서버 진입점
local RunService = game:GetService("RunService")

local MapBuilder = require(script.Parent.MapBuilder)
local Net = require(script.Parent.Net)
local WaterSystem = require(script.Parent.WaterSystem)
local GhostSystem = require(script.Parent.GhostSystem)
local RoundManager = require(script.Parent.RoundManager)
local LanternSystem = require(script.Parent.LanternSystem)
local TrapSystem = require(script.Parent.TrapSystem)
local StaminaSystem = require(script.Parent.StaminaSystem)
local AdminSystem = require(script.Parent.AdminSystem)
local NoteSystem = require(script.Parent.NoteSystem)
local RelicSystem = require(script.Parent.RelicSystem)
local LobbySystem = require(script.Parent.LobbySystem)
local StatsSystem = require(script.Parent.StatsSystem)
local ReviveSystem = require(script.Parent.ReviveSystem)
local AntiCheat = require(script.Parent.AntiCheat)
local HutSystem = require(script.Parent.HutSystem)
local SpiritSystem = require(script.Parent.SpiritSystem)

local map = MapBuilder.build()

WaterSystem.init(map, {
	isPlaying = RoundManager.isPlaying,
	onDelivered = RoundManager.onDelivered,
	-- 물 긷는 소리를 귀신이 듣고 그 물가로 살피러 옴
	onNoise = function(player: Player, pos: Vector3)
		if GhostSystem.investigate(player, pos) then
			Net.notify(player, "물소리가 호수에 퍼졌다... 무언가 이쪽으로 온다. 랜턴을 끄고 자리를 피해라.", 5)
		end
	end,
})

LanternSystem.init()
require(script.Parent.LanternScare).init()

GhostSystem.init(map, {
	isPlaying = RoundManager.isPlaying,
	isFilling = WaterSystem.isFilling,
	isSprinting = function(player: Player)
		return player:GetAttribute("Sprinting") == true
	end,
	isLanternOn = LanternSystem.isOn,
	relicCarrier = RelicSystem.getCarrier,
	dropBucket = WaterSystem.dropBucket,
	onPlayerDragged = RoundManager.onPlayerDied,
	hutOf = HutSystem.hutOf,
	hutKnock = HutSystem.knock,
	hutLock = HutSystem.lock,
	hutBreak = HutSystem.breakWindow,
	hutRelease = HutSystem.release,
	hutEject = HutSystem.exit,
})

HutSystem.init(map, {
	isPlaying = RoundManager.isPlaying,
	onHide = GhostSystem.onHide,
	isFrenzy = function()
		return GhostSystem.getMood() == "Frenzy"
	end,
	onLeave = GhostSystem.onLeave,
})

TrapSystem.init(map, {
	onTriggered = GhostSystem.alert,
})

NoteSystem.init(map, {
	isLanternOn = LanternSystem.isOn,
})

RelicSystem.init(map, {
	onFound = RoundManager.onRelicFound,
	onTied = RoundManager.onRelicTied,
})

StatsSystem.init()
ReviveSystem.init({
	isPlaying = RoundManager.isPlaying,
	runId = RoundManager.getRunId,
	revive = RoundManager.revive,
})
if ReviveSystem.enabled() then
	RoundManager.offerRevive = ReviveSystem.offer
	RoundManager.revivePending = ReviveSystem.pending
end
SpiritSystem.init({ onTaken = RoundManager.onPlayerDied })
RoundManager.init(map, WaterSystem, GhostSystem, NoteSystem, RelicSystem)
-- 방(멍석)은 로비 서버에만 깖. 팀 전용 서버에서는 들어오는 대로 시작
if not RoundManager.isMatchServer() then
	LobbySystem.init(map, { launch = RoundManager.launchParty })
	RoundManager.setLobbyVisible = LobbySystem.setVisible
end
StaminaSystem.init()
AdminSystem.init()
AntiCheat.init()

RunService.Heartbeat:Connect(function(dt)
	WaterSystem.update(dt)
	GhostSystem.update(dt)
	HutSystem.update(dt)
	SpiritSystem.update(dt)
	StaminaSystem.update(dt)
	AntiCheat.update(dt)
end)

require(script.Parent.ShopSystem).init()
RoundManager.start()
print("[DeadLake] 서버 시작: 맵 생성 완료, 라운드 루프 가동")
