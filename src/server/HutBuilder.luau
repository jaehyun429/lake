-- 숨는 초가집(움집): 돌 기단 위 흙벽·나무 기둥·초가지붕, 안쪽 바닥은 땅보다 낮음. 앞쪽에 틈이 벌어진 널문과 살창이 있어 안에서 밖이 내다보임.
-- 안으로는 걸어 들어갈 수 없고 문의 단추로만 들어감 (HutSystem). 파트로만 만듦.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local CampBuilder = require(script.Parent.CampBuilder)

local H = Config.Hut
local HutBuilder = {}

local MUD = Color3.fromRGB(96, 84, 66)
local MUD_DARK = Color3.fromRGB(74, 64, 50)
local STONE = Color3.fromRGB(48, 48, 52)
local OLD_WOOD = Color3.fromRGB(58, 47, 37)
local BEAM = Color3.fromRGB(46, 36, 28)
local DOOR = Color3.fromRGB(50, 40, 31)
local THATCH = Color3.fromRGB(98, 82, 50)
local THATCH_DARK = Color3.fromRGB(70, 58, 36)
local JAR = Color3.fromRGB(44, 30, 24)
local LAMP = Color3.fromRGB(150, 92, 52)
local UP = CFrame.Angles(0, 0, math.rad(90)) -- 원통을 세움

local FLOOR = 0.5 -- 기단 높이 (집 안 바닥)
local DOOR_W = 3.2
local DOOR_H = 5.8
local DOOR_X = -2.2 -- 문 가운데 (집 중심에서 옆으로)

export type DoorPiece = { Part: BasePart, Offset: CFrame }
export type Hut = {
	Index: number,
	Model: Model,
	Frame: CFrame, -- 집 중심(땅 높이). LookVector 가 문이 난 쪽
	HalfW: number,
	HalfD: number,
	Center: Vector3,
	DoorPos: Vector3, -- 문지방 가운데 (땅 높이)
	Front: Vector3, -- 문 앞
	WindowPos: Vector3, -- 살창 한가운데 (벽 바깥 면)
	Stand: Vector3, -- 귀신이 살창 앞에 엎드려 얼굴을 들이미는 자리 (땅)
	Lean: number, -- 안 씀 (0)
	PullOut: Vector3, -- 살창으로 끌려 나온 사람이 떨어지는 자리
	Lattice: { DoorPiece }, -- 살창의 살 (Offset = 제자리)
	Inside: CFrame, -- 숨은 사람이 서는 자리 (문을 바라봄)
	Out: CFrame, -- 나올 때 서는 자리
	Hinge: CFrame,
	Door: { DoorPiece },
	Prompt: ProximityPrompt,
}

-- 문짝을 돌림. angle = 경첩 각도(라디안, 음수가 안쪽으로 열림), shake = 덜컹거림 세기
function HutBuilder.setDoor(hut: Hut, angle: number, shake: number)
	local jitter = CFrame.identity
	if shake > 0 then
		jitter = CFrame.Angles(0, (math.random() - 0.5) * 0.16 * shake, (math.random() - 0.5) * 0.05 * shake)
	end
	local base = hut.Hinge * CFrame.Angles(0, angle, 0) * jitter
	for _, piece in hut.Door do
		piece.Part.CFrame = base * piece.Offset
	end
end

-- 살창의 살을 흔들거나(shake) 감춤(visible = false: 뜯겨 나감)
function HutBuilder.setLattice(hut: Hut, shake: number, visible: boolean)
	for _, piece in hut.Lattice do
		local jitter = CFrame.identity
		if shake > 0 then
			jitter = CFrame.new((math.random() - 0.5) * 0.12 * shake, 0, (math.random() - 0.5) * 0.3 * shake)
				* CFrame.Angles((math.random() - 0.5) * 0.12 * shake, 0, (math.random() - 0.5) * 0.08 * shake)
		end
		piece.Part.CFrame = piece.Offset * jitter
		piece.Part.Transparency = if visible then 0 else 1
	end
end

function HutBuilder.build(parent: Instance, index: number, position: Vector3, face: Vector3): Hut
	local model = Instance.new("Model")
	model.Name = "Hut" .. index
	model.Parent = parent
	local ground = Vector3.new(position.X, 0, position.Z)
	local dir = Vector3.new(face.X, 0, face.Z).Unit
	local frame = CFrame.lookAt(ground, ground + dir)
	local hw, hd = H.Width / 2, H.Depth / 2
	local wallH = H.WallHeight
	local eave = FLOOR + wallH
	local t = 0.6 -- 벽 두께

	local function p(props: { [string]: any }): Part
		props.Parent = model
		props.Material = props.Material or Enum.Material.Wood
		if props.CanQuery == nil then
			props.CanQuery = false -- 귀신의 지면 검사나 다른 광선에 걸리지 않게
		end
		return Util.part(props)
	end
	-- 앞에서 봤을 때 x0~x1, 높이 y0~y1 을 채우는 벽 조각 (z 는 벽 가운데)
	local function wall(name: string, x0: number, x1: number, y0: number, y1: number, z: number)
		p({
			Name = name,
			Size = Vector3.new(x1 - x0, y1 - y0, t),
			CFrame = frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, z),
			Color = MUD,
			Material = Enum.Material.Sand,
		})
	end

	-- 움집: 안쪽 바닥이 땅보다 FloorSink 만큼 낮음. 밖에서는 살창이 땅 가까이(기어 온 귀신의 머리 높이)에 나 있지만
	-- 안에 선 사람에게는 눈높이가 됨. 집 자리의 땅을 파내고 돌로 벽과 바닥을 댐
	local pitY = -H.FloorSink -- 안쪽 바닥 높이
	workspace.Terrain:FillBlock(frame * CFrame.new(0, (pitY - 0.4 + 1) / 2, 0), Vector3.new(H.Width - 0.6, 1 - (pitY - 0.4), H.Depth - 0.6), Enum.Material.Air)
	p({
		Name = "PitFloor",
		Size = Vector3.new(H.Width, 0.6, H.Depth),
		CFrame = frame * CFrame.new(0, pitY - 0.3, 0),
		Color = Color3.fromRGB(44, 37, 30),
		Material = Enum.Material.Ground,
		CanQuery = true, -- 안에서 걸어 다니는 사람의 바닥
	})
	-- 파낸 자리의 돌 벽 (땅 아래 부분) 과 땅 위로 두른 돌 기단
	for _, z in { -hd + t / 2, hd - t / 2 } do
		p({
			Name = "PitWall",
			Size = Vector3.new(H.Width, FLOOR - pitY + 0.6, t),
			CFrame = frame * CFrame.new(0, (FLOOR + pitY - 0.6) / 2, z),
			Color = STONE,
			Material = Enum.Material.Slate,
		})
	end
	for _, x in { -hw + t / 2, hw - t / 2 } do
		p({
			Name = "PitWall",
			Size = Vector3.new(t, FLOOR - pitY + 0.6, H.Depth),
			CFrame = frame * CFrame.new(x, (FLOOR + pitY - 0.6) / 2, 0),
			Color = STONE,
			Material = Enum.Material.Slate,
		})
	end
	for _, z in { -hd - 0.05, hd + 0.05 } do
		p({
			Name = "Footing",
			Size = Vector3.new(H.Width + 1.4, FLOOR, 1.3),
			CFrame = frame * CFrame.new(0, FLOOR / 2, z),
			Color = STONE,
			Material = Enum.Material.Slate,
		})
	end
	for _, x in { -hw - 0.05, hw + 0.05 } do
		p({
			Name = "Footing",
			Size = Vector3.new(1.3, FLOOR, H.Depth + 1.4),
			CFrame = frame * CFrame.new(x, FLOOR / 2, 0),
			Color = STONE,
			Material = Enum.Material.Slate,
		})
	end
	-- 문 안쪽에서 바닥으로 내려가는 디딤단
	local drop = FLOOR - pitY
	local steps = math.max(1, math.ceil(drop / 0.75))
	for i = 1, steps - 1 do
		local top = FLOOR - drop * i / steps
		p({
			Name = "InnerStep",
			Size = Vector3.new(3.2, top - pitY, 1),
			CFrame = frame * CFrame.new(DOOR_X, (top + pitY) / 2, -hd + t + 0.5 + (i - 1)),
			Color = STONE,
			Material = Enum.Material.Slate,
		})
	end
	p({
		Name = "Step",
		Size = Vector3.new(3.6, 0.3, 1.7),
		CFrame = frame * CFrame.new(DOOR_X, 0.15, -hd - 1.5),
		Color = STONE,
		Material = Enum.Material.Slate,
	})
	-- 안쪽 바닥의 멍석
	p({
		Name = "Mat",
		Size = Vector3.new(6, 0.08, 4),
		CFrame = frame * CFrame.new(0.8, pitY + 0.04, 1.2),
		Color = THATCH_DARK,
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CastShadow = false,
	})

	-- 앞벽: 문 자리와 살창 자리를 비우고 채움
	local zf = -hd + t / 2
	local d0, d1 = DOOR_X - DOOR_W / 2, DOOR_X + DOOR_W / 2
	local w0, w1 = 1.9, 4.7 -- 살창 좌우
	local wy0, wy1 = H.WindowCenter - H.WindowHeight / 2, H.WindowCenter + H.WindowHeight / 2 -- 살창 아래위 (기어 온 귀신의 머리 높이)
	local lattice: { DoorPiece } = {}
	wall("FrontWall", -hw, d0, FLOOR, eave, zf)
	wall("Lintel", d0, d1, FLOOR + DOOR_H + 0.2, eave, zf)
	wall("FrontWall", d1, w0, FLOOR, eave, zf)
	wall("FrontWall", w0, w1, FLOOR, wy0, zf)
	wall("FrontWall", w0, w1, wy1, eave, zf)
	wall("FrontWall", w1, hw, FLOOR, eave, zf)
	-- 살창: 세로 살 넷과 가로 살 하나. 귀신이 뜯어낼 수 있음
	local function bar(size: Vector3, x: number)
		local cf = frame * CFrame.new(x, (wy0 + wy1) / 2, zf)
		local part = p({ Name = "Lattice", Size = size, CFrame = cf, Color = BEAM, CanCollide = false })
		table.insert(lattice, { Part = part, Offset = cf })
	end
	for i = 1, 4 do
		bar(Vector3.new(0.14, wy1 - wy0, 0.14), w0 + (w1 - w0) * i / 5)
	end
	bar(Vector3.new(w1 - w0, 0.14, 0.14), (w0 + w1) / 2)
	-- 살이 뜯겨도 걸어서 드나들 수는 없게 막는 보이지 않는 벽
	p({
		Name = "WindowBlock",
		Size = Vector3.new(w1 - w0, wy1 - wy0, 0.2),
		CFrame = frame * CFrame.new((w0 + w1) / 2, (wy0 + wy1) / 2, zf),
		Transparency = 1,
		CastShadow = false,
	})
	-- 뒷벽과 옆벽
	wall("BackWall", -hw, hw, FLOOR, eave, hd - t / 2)
	for _, side in { -1, 1 } do
		p({
			Name = "SideWall",
			Size = Vector3.new(t, wallH, H.Depth),
			CFrame = frame * CFrame.new(side * (hw - t / 2), FLOOR + wallH / 2, 0),
			Color = MUD,
			Material = Enum.Material.Sand,
		})
	end
	-- 벽 아랫단의 짙은 띠 (비에 젖은 자국)
	for _, z in { -hd - 0.02, hd + 0.02 } do
		p({
			Name = "Damp",
			Size = Vector3.new(if z < 0 then hw + d0 else H.Width, 1.3, 0.06),
			CFrame = frame * CFrame.new(if z < 0 then (-hw + d0) / 2 else 0, FLOOR + 0.65, z),
			Color = MUD_DARK,
			Material = Enum.Material.Sand,
			CanCollide = false,
			CastShadow = false,
		})
	end

	-- 네 귀퉁이 기둥과 문설주, 도리
	for _, x in { -hw, hw } do
		for _, z in { -hd, hd } do
			p({
				Name = "Post",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(eave, 0.8, 0.8),
				CFrame = frame * CFrame.new(x, eave / 2, z) * UP,
				Color = OLD_WOOD,
			})
		end
	end
	for _, x in { d0 - 0.18, d1 + 0.18 } do
		p({ Name = "DoorPost", Size = Vector3.new(0.36, DOOR_H + 0.4, 0.8), CFrame = frame * CFrame.new(x, FLOOR + (DOOR_H + 0.4) / 2, zf), Color = OLD_WOOD })
	end
	p({ Name = "DoorHead", Size = Vector3.new(DOOR_W + 1, 0.4, 0.85), CFrame = frame * CFrame.new(DOOR_X, FLOOR + DOOR_H + 0.4, zf), Color = OLD_WOOD })
	for _, z in { -hd, hd } do
		p({ Name = "Beam", Size = Vector3.new(H.Width + 1.8, 0.5, 0.5), CFrame = frame * CFrame.new(0, eave, z), Color = BEAM, CanCollide = false })
	end

	-- 지붕: 앞뒤로 내려오는 두툼한 초가. 처마가 벽보다 over 만큼 나옴
	local over = 2
	local rise = 4.2
	local run = hd + over
	local len = math.sqrt(run * run + rise * rise)
	local pitch = math.atan2(rise, run)
	-- 박공(옆벽 위 세모): 처마 높이의 띠 + 쐐기 둘
	local band = rise * over / run
	for _, side in { -1, 1 } do
		local x = side * (hw - t / 2)
		p({
			Name = "GableBand",
			Size = Vector3.new(t, band, H.Depth),
			CFrame = frame * CFrame.new(x, eave + band / 2, 0),
			Color = MUD,
			Material = Enum.Material.Sand,
			CanCollide = false,
		})
		for _, half in { -1, 1 } do
			local wedge = Instance.new("WedgePart")
			wedge.Name = "Gable"
			wedge.Anchored = true
			wedge.CanCollide = false
			wedge.CanQuery = false
			wedge.TopSurface = Enum.SurfaceType.Smooth
			wedge.BottomSurface = Enum.SurfaceType.Smooth
			wedge.Material = Enum.Material.Sand
			wedge.Color = MUD
			wedge.Size = Vector3.new(t, rise - band, hd)
			-- 쐐기의 높은 쪽(+Z 면)이 집 가운데(용마루)를 향하게
			wedge.CFrame = frame * CFrame.new(x, eave + band + (rise - band) / 2, half * hd / 2) * CFrame.Angles(0, if half > 0 then math.pi else 0, 0)
			wedge.Parent = model
		end
	end
	for _, side in { -1, 1 } do
		local cf = frame * CFrame.new(0, eave + rise / 2 + 0.55, side * run / 2) * CFrame.Angles(side * pitch, 0, 0)
		p({ Name = "Thatch", Size = Vector3.new(H.Width + 4, 1.1, len + 0.7), CFrame = cf, Color = THATCH, Material = Enum.Material.Grass, CanCollide = false })
		p({
			Name = "ThatchEave",
			Size = Vector3.new(H.Width + 4.3, 1.3, 1.7),
			CFrame = cf * CFrame.new(0, -0.05, side * (len / 2 - 0.5)),
			Color = THATCH_DARK,
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		-- 지붕을 누르는 새끼줄
		for _, x in { -H.Width / 3, 0, H.Width / 3 } do
			p({
				Name = "ThatchRope",
				Size = Vector3.new(0.14, 0.14, len + 0.6),
				CFrame = cf * CFrame.new(x, 0.6, 0),
				Color = THATCH_DARK,
				Material = Enum.Material.Fabric,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
	p({
		Name = "ThatchRidge",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(H.Width + 4.4, 1.5, 1.5),
		CFrame = frame * CFrame.new(0, eave + rise + 0.95, 0),
		Color = THATCH_DARK,
		Material = Enum.Material.Grass,
		CanCollide = false,
	})

	-- 벽 옆의 장독 둘
	for i, x in { -hw + 1.2, -hw - 0.6 } do
		local h = if i == 1 then 2.3 else 1.7
		local dia = if i == 1 then 1.8 else 1.4
		p({
			Name = "Jar",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h, dia, dia),
			CFrame = frame * CFrame.new(x, h / 2, -hd - 1.6) * UP,
			Color = JAR,
			Material = Enum.Material.Slate,
		})
		p({
			Name = "JarLid",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.25, dia + 0.3, dia + 0.3),
			CFrame = frame * CFrame.new(x, h + 0.12, -hd - 1.6) * UP,
			Color = JAR,
			Material = Enum.Material.Slate,
			CanCollide = false,
		})
	end

	-- 처마 밑의 흐린 등 (멀리서 집을 알아볼 수 있게)
	if H.LampBrightness > 0 then
		local lamp = CampBuilder.paperLantern(model, frame * CFrame.new(d1 + 1.1, eave - 1.5, -hd - 1.3), 0.3, 0.8, LAMP)
		Util.pointLight(lamp, LAMP, H.LampRange, H.LampBrightness)
	end

	-- 널문: 틈이 벌어진 널 다섯 장 + 안쪽 띠장. 경첩은 문 왼쪽 끝
	local hinge = frame * CFrame.new(d0, FLOOR, zf)
	local door: { DoorPiece } = {}
	local function doorPiece(name: string, size: Vector3, offset: CFrame, collide: boolean)
		local part = p({ Name = name, Size = size, CFrame = hinge * offset, Color = DOOR, CanCollide = collide })
		table.insert(door, { Part = part, Offset = offset })
	end
	local plankW = DOOR_W / 5
	for i = 1, 5 do
		local sag = if i % 2 == 0 then 0.06 else 0
		doorPiece("DoorPlank", Vector3.new(plankW - 0.11, DOOR_H - sag, 0.22), CFrame.new((i - 0.5) * plankW, 0.1 + (DOOR_H - sag) / 2, 0), true)
	end
	for _, y in { 1.3, DOOR_H - 1.2 } do
		doorPiece("DoorBatten", Vector3.new(DOOR_W - 0.1, 0.4, 0.12), CFrame.new(DOOR_W / 2, y, 0.17), false)
	end

	-- 숨기 / 나가기 단추
	local anchor = p({
		Name = "PromptAnchor",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = frame * CFrame.new(DOOR_X, FLOOR + 3, zf),
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "숨기"
	prompt.ObjectText = "초가집"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = H.PromptRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	-- 귀신은 기어서 오므로 살창은 기는 머리 높이에 낮게 나 있음
	local wy = (wy0 + wy1) / 2
	local wx = (w0 + w1) / 2
	local inside = frame:PointToWorldSpace(Vector3.new(0.8, pitY + 3, 1.2))
	local doorAt = frame:PointToWorldSpace(Vector3.new(DOOR_X, FLOOR + 3, -hd))
	local out = frame:PointToWorldSpace(Vector3.new(DOOR_X, 3, -hd - 3.6))
	return {
		Index = index,
		Model = model,
		Frame = frame,
		HalfW = hw,
		HalfD = hd,
		Center = ground,
		DoorPos = frame:PointToWorldSpace(Vector3.new(DOOR_X, 0, -hd)),
		Front = frame:PointToWorldSpace(Vector3.new(DOOR_X, 0, -hd - 4.2)),
		WindowPos = frame:PointToWorldSpace(Vector3.new(wx, wy, -hd)),
		Stand = frame:PointToWorldSpace(Vector3.new(wx, 0, -hd - H.FaceDistance)),
		Lean = 0,
		PullOut = frame:PointToWorldSpace(Vector3.new(wx, 2.5, -hd - H.FaceDistance - 4.6)),
		Lattice = lattice,
		Inside = CFrame.lookAt(inside, Vector3.new(doorAt.X, inside.Y, doorAt.Z)),
		Out = CFrame.lookAt(out, out + dir),
		Hinge = hinge,
		Door = door,
		Prompt = prompt,
	}
end

return HutBuilder
