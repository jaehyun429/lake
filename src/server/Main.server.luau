-- 살목지(Dead Lake) 서버 진입점
local RunService = game:GetService("RunService")

local MapBuilder = require(script.Parent.MapBuilder)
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

local map = MapBuilder.build()

WaterSystem.init(map, {
	isPlaying = RoundManager.isPlaying,
	onDelivered = RoundManager.onDelivered,
})

LanternSystem.init()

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
RoundManager.init(map, WaterSystem, GhostSystem, NoteSystem, RelicSystem)
-- 방(멍석)은 로비 서버에만 깖. 팀 전용 서버에서는 들어오는 대로 시작
if not RoundManager.isMatchServer() then
	LobbySystem.init(map, { launch = RoundManager.launchParty })
	RoundManager.setLobbyVisible = LobbySystem.setVisible
end
StaminaSystem.init()
AdminSystem.init()

RunService.Heartbeat:Connect(function(dt)
	WaterSystem.update(dt)
	GhostSystem.update(dt)
	StaminaSystem.update(dt)
end)

RoundManager.start()
print("[DeadLake] 서버 시작: 맵 생성 완료, 라운드 루프 가동")
