-- 로비: 백룸처럼 생긴 대기 공간. 누런 벽지·카펫·형광등이 이어지는 텅 빈 사무실.
-- 맵에서 멀리 떨어진 곳에 지음. 한쪽 벽의 검은 문 앞에 서면 살목지로 출발.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)

local L = Config.Lobby

local WALL = Color3.fromRGB(188, 170, 96)
local WALL_DARK = Color3.fromRGB(150, 134, 74)
local CARPET = Color3.fromRGB(132, 118, 70)
local CEILING = Color3.fromRGB(196, 190, 156)
local LIGHT = Color3.fromRGB(255, 244, 196)

export type Lobby = {
	Folder: Folder,
	Spawns: { Vector3 },
	ZoneCenter: Vector3,
	ZoneSize: Vector3,
	Label: TextLabel,
}

local LobbyBuilder = {}

function LobbyBuilder.build(parent: Instance): Lobby
	local folder = Instance.new("Folder")
	folder.Name = "Lobby"
	local o = L.Origin
	local S, H, cell = L.Size, L.Height, L.Cell
	local half = S / 2
	local rng = Random.new(L.Seed)

	local function wall(size: Vector3, pos: Vector3, color: Color3?): Part
		return Util.part({
			Name = "Wall",
			Size = size,
			Position = o + pos,
			Color = color or WALL,
			Material = Enum.Material.Plaster,
			Parent = folder,
		})
	end

	-- 바닥(카펫)·천장
	Util.part({
		Name = "Floor",
		Size = Vector3.new(S + 2, 2, S + 2),
		Position = o + Vector3.new(0, -1, 0),
		Color = CARPET,
		Material = Enum.Material.Carpet,
		Parent = folder,
	})
	Util.part({
		Name = "Ceiling",
		Size = Vector3.new(S + 2, 2, S + 2),
		Position = o + Vector3.new(0, H + 1, 0),
		Color = CEILING,
		Material = Enum.Material.Plaster,
		Parent = folder,
	})
	-- 바깥벽 네 면
	wall(Vector3.new(S + 2, H, 1), Vector3.new(0, H / 2, -half - 0.5))
	wall(Vector3.new(S + 2, H, 1), Vector3.new(0, H / 2, half + 0.5))
	wall(Vector3.new(1, H, S + 2), Vector3.new(-half - 0.5, H / 2, 0))
	wall(Vector3.new(1, H, S + 2), Vector3.new(half + 0.5, H / 2, 0))

	-- 출발 문: +Z 벽 가운데. 문 앞 바닥의 얼룩진 자리가 출발 지점
	local doorPos = Vector3.new(0, 0, half)
	local zoneCenter = o + Vector3.new(0, 3, half - 7)
	local zoneSize = Vector3.new(18, 8, 13)
	local spawnCenter = Vector3.new(0, 0, 0)

	-- 칸막이벽: 격자 선 위에 군데군데. 한 칸 길이의 60% 만 세워 어디로든 지나갈 틈이 남음
	local n = math.floor(S / cell)
	local function clear(p: Vector3): boolean
		return (p - spawnCenter).Magnitude > cell * 1.1 and (p - Vector3.new(0, 0, half - 7)).Magnitude > cell * 1.2
	end
	for i = 1, n - 1 do
		local line = -half + i * cell
		for j = 0, n - 1 do
			local mid = -half + (j + 0.5) * cell
			for _, alongX in { true, false } do
				if rng:NextNumber() < L.WallChance then
					local len = cell * 0.6
					local shift = (if rng:NextNumber() < 0.5 then -1 else 1) * (cell - len) / 2
					local pos = if alongX then Vector3.new(mid + shift, H / 2, line) else Vector3.new(line, H / 2, mid + shift)
					if clear(Vector3.new(pos.X, 0, pos.Z)) then
						wall(if alongX then Vector3.new(len, H, 1.2) else Vector3.new(1.2, H, len), pos)
					end
				end
			end
		end
		-- 격자 교차점에 기둥 몇 개
		for j = 1, n - 1 do
			local p = Vector3.new(line, H / 2, -half + j * cell)
			if rng:NextNumber() < 0.3 and clear(Vector3.new(p.X, 0, p.Z)) then
				wall(Vector3.new(2.4, H, 2.4), p, WALL_DARK)
			end
		end
	end

	-- 형광등: 칸마다 천장에 하나. 몇 개는 꺼져 있고 몇 개는 깜빡임
	local flickers: { { Panel: Part, Light: PointLight } } = {}
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local pos = o + Vector3.new(-half + (i + 0.5) * cell, H - 0.1, -half + (j + 0.5) * cell)
			local roll = rng:NextNumber()
			local dead = roll < L.DeadLights
			local panel = Util.part({
				Name = "Fluorescent",
				Size = Vector3.new(5, 0.2, 2.2),
				Position = pos,
				Color = if dead then Color3.fromRGB(120, 116, 100) else LIGHT,
				Material = if dead then Enum.Material.SmoothPlastic else Enum.Material.Neon,
				CanCollide = false,
				CastShadow = false,
				Parent = folder,
			})
			if not dead then
				local light = Util.pointLight(panel, LIGHT, cell * 1.5, L.LightBrightness)
				if roll > 1 - L.FlickerLights then
					table.insert(flickers, { Panel = panel, Light = light })
				end
			end
		end
	end
	task.spawn(function()
		local frng = Random.new()
		while true do
			task.wait(frng:NextNumber(0.05, 0.9))
			if #flickers == 0 then
				continue
			end
			local f = flickers[frng:NextInteger(1, #flickers)]
			local on = frng:NextNumber() < 0.6
			f.Light.Enabled = on
			f.Panel.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end)

	-- 문: 어두운 문틀 안의 새까만 통로. 안쪽에서 빗소리와 찬 빛이 새어 나옴
	local frameColor = Color3.fromRGB(46, 38, 30)
	for _, x in { -3.6, 3.6 } do
		Util.part({
			Name = "DoorFrame",
			Size = Vector3.new(0.8, 9.4, 1.6),
			Position = o + doorPos + Vector3.new(x, 4.7, 0),
			Color = frameColor,
			Material = Enum.Material.Wood,
			Parent = folder,
		})
	end
	Util.part({
		Name = "DoorFrame",
		Size = Vector3.new(8, 0.8, 1.6),
		Position = o + doorPos + Vector3.new(0, 9.4, 0),
		Color = frameColor,
		Material = Enum.Material.Wood,
		Parent = folder,
	})
	local door = Util.part({
		Name = "Door",
		Size = Vector3.new(6.4, 9, 0.6),
		Position = o + doorPos + Vector3.new(0, 4.5, -0.2),
		Color = Color3.fromRGB(4, 6, 9),
		Material = Enum.Material.SmoothPlastic,
		Parent = folder,
	})
	Util.pointLight(door, Color3.fromRGB(110, 150, 200), 16, 0.8)
	local rain = Util.sound(door, Config.Sounds.Rain, { Looped = true, Volume = 0.5, RollOffMaxDistance = 70, RollOffMinDistance = 6 })
	rain:Play()
	-- 문 앞 젖은 얼룩 (출발 지점 표시)
	Util.part({
		Name = "StartStain",
		Size = Vector3.new(zoneSize.X, 0.1, zoneSize.Z),
		Position = Vector3.new(zoneCenter.X, o.Y + 0.05, zoneCenter.Z),
		Color = Color3.fromRGB(84, 78, 56),
		Material = Enum.Material.Carpet,
		CanCollide = false,
		CastShadow = false,
		Parent = folder,
	})
	local label = Util.billboard(door, "살목지", 6.2, UDim2.fromOffset(420, 70))

	local spawns = {}
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		table.insert(spawns, o + spawnCenter + Vector3.new(math.cos(a) * 6, 3, math.sin(a) * 6))
	end

	folder.Parent = parent
	return { Folder = folder, Spawns = spawns, ZoneCenter = zoneCenter, ZoneSize = zoneSize, Label = label }
end

return LobbyBuilder
