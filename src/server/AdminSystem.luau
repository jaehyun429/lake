-- 관리자(테스트) 모드: P 키로 켜고 끔. 켜면 그 사람 화면만 대낮처럼 밝아짐 (다른 플레이어에겐 영향 없음).
-- 허용 대상: Studio 안, 플레이스 소유자, Config.Admin.Users 에 적힌 이름. 그 외에는 요청을 무시한다.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)

local AdminSystem = {}

function AdminSystem.isAdmin(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId == player.UserId then
		return true
	end
	if game.CreatorType == Enum.CreatorType.Group then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		if ok and rank >= Config.Admin.GroupRank then
			return true
		end
	end
	for _, name in Config.Admin.Users do
		-- 사용자 이름(고유)만 봄. 표시 이름은 누구나 바꿀 수 있어서 비교하지 않음
		if name == player.Name then
			return true
		end
	end
	return false
end

function AdminSystem.init()
	-- 놀래키기 미리 보기: 관리자 모드를 켠 사람이 T 를 누르면 자기 화면에만 그 얼굴이 뜸 (혼자서 연출을 확인하는 용도)
	Net.on("PrankTest", function(player)
		if player:GetAttribute("Admin") == true and AdminSystem.isAdmin(player) then
			Net.send(player, "Prank", { Time = Config.Prank.FaceTime, Test = true, Feet = require(script.Parent.GhostBuilder).FEET })
		end
	end)
	Net.on("Admin", function(player)
		if not AdminSystem.isAdmin(player) then
			return
		end
		local on = player:GetAttribute("Admin") ~= true
		player:SetAttribute("Admin", on)
		if on then
			player:SetAttribute("AdminUsed", true) -- 이번 판의 탈출 기록은 명예의 전당에 올리지 않음
		end
		PlayerState.applySpeed(player)
		Net.notify(
			player,
			if on
				then string.format(
					"관리자 모드 켜짐: 밝은 화면, 귀신 무시, 덫 표시·면역, 속도 %d배, 스태미나 무한 (P 로 끄기)",
					Config.Admin.SpeedMult
				)
				else "관리자 모드 꺼짐",
			3
		)
	end)
end

return AdminSystem
