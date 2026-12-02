-- 캠프 쪽 구조물: 마을 어귀 문(출구)과 로비 방의 초가 정자.
-- 호수의 사당들과 같은 분위기(낡은 나무·기와·돌담·금줄·장승)로 맞춤. 파트로만 만들어 Studio 없이도 미리보기 가능 (tools/preview)
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)

local CampBuilder = {}

local PILLAR = Color3.fromRGB(78, 38, 30) -- 빛바랜 붉은 기둥
local BEAM = Color3.fromRGB(46, 36, 28)
local OLD_WOOD = Color3.fromRGB(58, 47, 37)
local DOOR = Color3.fromRGB(50, 40, 31)
local TILE = Color3.fromRGB(30, 32, 36)
local TILE_RIB = Color3.fromRGB(22, 23, 26)
local IRON = Color3.fromRGB(26, 26, 28)
local STRAW = Color3.fromRGB(128, 108, 66)
local THATCH = Color3.fromRGB(98, 82, 50)
local THATCH_DARK = Color3.fromRGB(70, 58, 36)
local PAPER = Color3.fromRGB(214, 206, 188)
local TALISMAN = Color3.fromRGB(196, 160, 62)
local BLOOD = Color3.fromRGB(120, 22, 18)
local GATE_LAMP = Color3.fromRGB(150, 92, 52) -- 문의 등은 어둑하게 (멀리서 혼자 번쩍이지 않게)
local BLOOD_INK = Color3.fromRGB(150, 8, 8) -- 부적 글씨: 갓 흐른 피
local BLOOD_DRIED = Color3.fromRGB(84, 4, 6) -- 말라붙은 피
local UP = CFrame.Angles(0, 0, math.rad(90)) -- 원통을 세움

export type GateLeaf = { Part: BasePart, Hinge: CFrame, Side: number, Width: number }
export type Gate = {
	Leaves: { GateLeaf },
	Bar: BasePart, -- 빗장 (열릴 때 사라짐)
	Blocker: BasePart, -- 보이지 않는 벽 (닫혀 있을 때만 막음)
	OpenAngle: number,
}

local function surfaceText(board: BasePart, face: Enum.NormalId, text: string, color: Color3, font: Enum.Font, pixelsPerStud: number)
	local sg = Instance.new("SurfaceGui")
	sg.Face = face
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = pixelsPerStud
	sg.LightInfluence = 0.6
	sg.Brightness = 1.4
	sg.Parent = board
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = font
	t.TextColor3 = color
	t.Parent = sg
end

-- 기둥에 붙이는 부적: 누런 종이에 피로 쓴 한자(세로). 글씨가 번지고 핏물이 흘러내려 종이 아래 기둥까지 줄줄 흐름.
-- at = 종이 중심 (앞면이 -Z), scale = 크기 배율
local talismanSeed = 0
local function pillarTalisman(parent: Instance, at: CFrame, text: string, scale: number?)
	local k = scale or 1
	talismanSeed += 1
	local rng = Random.new(9100 + talismanSeed)
	local W, H = 1.25 * k, 3.6 * k
	local paper = Util.part({
		Name = "PillarTalisman",
		Size = Vector3.new(W, H, 0.05),
		CFrame = at,
		Color = TALISMAN:Lerp(Color3.fromRGB(120, 92, 40), 0.25),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 90 / k
	sg.LightInfluence = 0.7
	sg.Brightness = 1.3
	sg.Parent = paper
	local function blob(x: number, y: number, w: number, h: number, color: Color3, transparency: number, z: number): Frame
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.BackgroundColor3 = color
		f.BackgroundTransparency = transparency
		f.ZIndex = z
		Instance.new("UICorner", f).CornerRadius = UDim.new(0.5, 0)
		f.Parent = sg
		return f
	end
	-- 종이에 번진 핏자국 (글씨 밑에 깔림)
	for _ = 1, 5 do
		local d = rng:NextNumber(0.25, 0.6)
		blob(rng:NextNumber(0.15, 0.85), rng:NextNumber(0, 0.85), d, d * W / H, BLOOD_DRIED, rng:NextNumber(0.72, 0.86), 1)
	end
	-- 글자: 한 자씩 세로로. 조금씩 삐뚤고, 짙은 테두리로 번진 느낌
	local chars = {}
	for _, code in utf8.codes(text) do
		table.insert(chars, utf8.char(code))
	end
	local cell = 0.84 / math.max(1, #chars)
	for i, ch in chars do
		local cx = 0.5 + rng:NextNumber(-0.05, 0.05)
		local top = 0.03 + (i - 1) * cell
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.AnchorPoint = Vector2.new(0.5, 0)
		t.Position = UDim2.fromScale(cx, top)
		t.Size = UDim2.fromScale(0.92, cell)
		t.Rotation = rng:NextNumber(-7, 7)
		t.Text = ch
		t.TextScaled = true
		t.Font = Enum.Font.Antique
		t.TextColor3 = BLOOD_INK
		t.ZIndex = 3
		local stroke = Instance.new("UIStroke")
		stroke.Color = BLOOD_DRIED
		stroke.Thickness = 2
		stroke.Transparency = 0.25
		stroke.Parent = t
		t.Parent = sg
		-- 획 끝에서 흘러내린 핏줄기와 맺힌 방울
		for _ = 1, rng:NextInteger(2, 3) do
			local dx = cx + rng:NextNumber(-0.3, 0.3)
			local dy = top + cell * rng:NextNumber(0.55, 0.9)
			local len = rng:NextNumber(0.05, 0.2)
			local wd = rng:NextNumber(0.045, 0.08)
			blob(dx, dy, wd, len, BLOOD_INK, 0.05, 2)
			blob(dx, dy + len - 0.012, wd * 1.5, wd * 1.5 * W / H, BLOOD_INK, 0, 2)
		end
	end
	-- 종이 아래 끝에 고였다가 넘쳐 흐르는 핏줄기 (종이 밖 기둥을 타고 내려감)
	for _ = 1, 3 do
		local x = rng:NextNumber(-0.38, 0.38) * W
		local len = rng:NextNumber(0.5, 1.9) * k
		blob(0.5 + x / W, 0.86, rng:NextNumber(0.05, 0.08), 0.16, BLOOD_INK, 0.05, 2)
		Util.part({
			Name = "BloodDrip",
			Size = Vector3.new(0.07 * k + 0.02, len, 0.03),
			CFrame = at * CFrame.new(x, -H / 2 - len / 2 + 0.05, 0.01),
			Color = BLOOD_DRIED,
			Material = Enum.Material.Glass,
			Reflectance = 0.15,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- 종이 등: 나무 뚜껑과 살이 있는 원통 등. 몸통 파트를 돌려줌 (빛은 부르는 쪽에서 닮)
function CampBuilder.paperLantern(parent: Instance, at: CFrame, radius: number, height: number, color: Color3): BasePart
	local function cyl(name: string, diameter: number, h: number, y: number, c: Color3, material: Enum.Material, transparency: number?): Part
		return Util.part({
			Name = name,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h, diameter, diameter),
			CFrame = at * CFrame.new(0, y, 0) * UP,
			Color = c,
			Material = material,
			Transparency = transparency or 0,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	local d = radius * 2
	cyl("LanternCord", 0.08, 0.9, height / 2 + 0.6, IRON, Enum.Material.Fabric)
	cyl("LanternTop", d * 0.8, 0.2, height / 2 + 0.1, BEAM, Enum.Material.Wood)
	local body = cyl("LanternBody", d, height, 0, color, Enum.Material.Neon, 0.12)
	for _, y in { -height * 0.25, height * 0.25 } do
		cyl("LanternRib", d + 0.07, 0.07, y, BEAM, Enum.Material.Wood)
	end
	cyl("LanternBottom", d * 0.8, 0.2, -height / 2 - 0.1, BEAM, Enum.Material.Wood)
	cyl("LanternTassel", 0.1, 0.8, -height / 2 - 0.6, BLOOD, Enum.Material.Fabric)
	return body
end

-- 축 늘어진 금줄과 거기 매단 종이·천 조각
local function sagRope(parent: Instance, a: Vector3, b: Vector3, sag: number, strips: number, stripColor: (number) -> Color3)
	local steps = 6
	local prev = a
	for i = 1, steps do
		local t = i / steps
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		Util.segment(
			prev,
			p,
			0.24,
			{ Name = "StrawRope", Color = STRAW, Material = Enum.Material.Fabric, CanCollide = false, CanQuery = false, Parent = parent }
		)
		prev = p
	end
	local along = (b - a) * Vector3.new(1, 0, 1)
	local yaw = math.atan2(-along.Z, along.X)
	for i = 1, strips do
		local t = i / (strips + 1)
		local p = a:Lerp(b, t) - Vector3.new(0, math.sin(t * math.pi) * sag, 0)
		local long = if i % 2 == 0 then 1.5 else 1.1
		Util.part({
			Name = "RopeStrip",
			Size = Vector3.new(0.42, long, 0.05),
			CFrame = CFrame.new(p - Vector3.new(0, long / 2 + 0.05, 0)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, math.rad((i % 3 - 1) * 5)),
			Color = stripColor(i),
			Material = Enum.Material.Fabric,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- 맞배 기와지붕 한 쪽 면 (용마루는 X 방향). side = 앞(-1)/뒤(1)
local function tileSlope(parent: Instance, center: CFrame, side: number, width: number, run: number, rise: number)
	local len = math.sqrt(run * run + rise * rise)
	local cf = center * CFrame.new(0, -rise / 2, side * run / 2) * CFrame.Angles(side * math.atan2(rise, run), 0, 0)
	Util.part({
		Name = "RoofSlab",
		Size = Vector3.new(width, 0.5, len + 0.3),
		CFrame = cf,
		Color = TILE,
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = parent,
	})
	-- 기왓골
	local n = math.floor(width / 1.15)
	for i = 0, n do
		local x = -width / 2 + 0.25 + i * (width - 0.5) / n
		Util.part({
			Name = "TileRib",
			Size = Vector3.new(0.34, 0.3, len + 0.5),
			CFrame = cf * CFrame.new(x, 0.32, 0),
			Color = TILE_RIB,
			Material = Enum.Material.Slate,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	-- 처마 끝 막새 줄
	Util.part({
		Name = "EaveEdge",
		Size = Vector3.new(width + 0.2, 0.45, 0.4),
		CFrame = cf * CFrame.new(0, 0.1, side * (len / 2 + 0.2)),
		Color = TILE_RIB,
		Material = Enum.Material.Slate,
		CanCollide = false,
		Parent = parent,
	})
end

-- 장승: 눈을 부릅뜬 나무 기둥. front = 얼굴이 보는 쪽
local function jangseung(parent: Instance, base: Vector3, facing: Vector3, text: string, lean: number)
	local cf = CFrame.lookAt(base, base + facing) * CFrame.Angles(0, 0, math.rad(lean))
	local function p(props: { [string]: any }): Part
		props.Parent = parent
		props.Material = props.Material or Enum.Material.Wood
		return Util.part(props)
	end
	p({ Name = "JangseungPost", Shape = Enum.PartType.Cylinder, Size = Vector3.new(8.4, 1.5, 1.5), CFrame = cf * CFrame.new(0, 4.0, 0) * UP, Color = OLD_WOOD })
	-- 머리: 조금 굵고, 위에 삐뚜름한 갓
	p({ Name = "JangseungHead", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 1.8, 1.8), CFrame = cf * CFrame.new(0, 7.4, 0) * UP, Color = OLD_WOOD })
	p({
		Name = "JangseungHat",
		Size = Vector3.new(2.5, 0.35, 2.5),
		CFrame = cf * CFrame.new(0, 8.85, 0) * CFrame.Angles(0, math.rad(12), math.rad(4)),
		Color = BEAM,
		CanCollide = false,
	})
	p({ Name = "JangseungTopknot", Size = Vector3.new(0.8, 0.7, 0.8), CFrame = cf * CFrame.new(0, 9.3, 0), Color = BEAM, CanCollide = false })
	for _, side in { -1, 1 } do
		-- 부릅뜬 눈과 치켜 올라간 눈썹
		p({
			Name = "JangseungEye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.56, 0.56, 0.56),
			CFrame = cf * CFrame.new(side * 0.42, 7.85, -0.74),
			Color = PAPER,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
		})
		p({
			Name = "JangseungPupil",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.24, 0.24, 0.24),
			CFrame = cf * CFrame.new(side * 0.4, 7.83, -0.98),
			Color = Color3.fromRGB(10, 8, 8),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
		})
		p({
			Name = "JangseungBrow",
			Size = Vector3.new(0.7, 0.16, 0.2),
			CFrame = cf * CFrame.new(side * 0.44, 8.24, -0.84) * CFrame.Angles(0, 0, math.rad(side * 22)),
			Color = BEAM,
			CanCollide = false,
			CastShadow = false,
		})
	end
	p({ Name = "JangseungNose", Size = Vector3.new(0.34, 0.8, 0.4), CFrame = cf * CFrame.new(0, 7.4, -0.95), Color = OLD_WOOD, CanCollide = false })
	-- 벌린 입과 이빨
	p({
		Name = "JangseungMouth",
		Size = Vector3.new(1.1, 0.46, 0.2),
		CFrame = cf * CFrame.new(0, 6.72, -0.84),
		Color = Color3.fromRGB(16, 10, 10),
		CanCollide = false,
		CastShadow = false,
	})
	for i = -2, 2 do
		p({
			Name = "JangseungTooth",
			Size = Vector3.new(0.16, 0.3, 0.1),
			CFrame = cf * CFrame.new(i * 0.2, 6.78 - math.abs(i) * 0.02, -0.93),
			Color = PAPER,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CastShadow = false,
		})
	end
	-- 몸통에 새긴 글씨 (깎아 낸 자리)
	local plaque = p({
		Name = "JangseungPlaque",
		Size = Vector3.new(0.9, 4.6, 0.12),
		CFrame = cf * CFrame.new(0, 3.6, -0.74),
		Color = Color3.fromRGB(92, 76, 56),
		CanCollide = false,
		CastShadow = false,
	})
	surfaceText(plaque, Enum.NormalId.Front, text, Color3.fromRGB(18, 12, 10), Enum.Font.Antique, 50)
	-- 발치에 쌓인 돌
	for i = 1, 4 do
		local a = i * 1.7
		p({
			Name = "JangseungStone",
			Size = Vector3.new(1.1, 0.7, 0.9),
			CFrame = CFrame.new(base + Vector3.new(math.cos(a) * 1.1, 0.25, math.sin(a) * 1.1)) * CFrame.Angles(0, a, 0),
			Color = Color3.fromRGB(44, 44, 46),
			Material = Enum.Material.Slate,
		})
	end
end

-- 돌담: 문 양옆으로 길게. 돌 크기가 들쭉날쭉. startX = 문 중심에서 담이 시작되는 거리
local function stoneWalls(model: Instance, g: Vector3, rng: Random, startX: number)
	local function p(props: { [string]: any }): Part
		return Util.part(props)
	end
	local wall = Instance.new("Model")
	wall.Name = "StoneWall"
	wall.Parent = model
	for _, side in { -1, 1 } do
		local x = startX
		while x < 90 do
			local w = rng:NextNumber(3.0, 4.8)
			local h = rng:NextNumber(3.3, 4.5)
			local d = rng:NextNumber(1.8, 2.5)
			local shade = rng:NextInteger(34, 50)
			p({
				Name = "WallStone",
				Size = Vector3.new(w + 0.2, h, d),
				CFrame = CFrame.new(g + Vector3.new(side * (x + w / 2), h / 2 - 0.5, rng:NextNumber(-0.25, 0.25)))
					* CFrame.Angles(0, math.rad(rng:NextNumber(-5, 5)), 0),
				Color = Color3.fromRGB(shade, shade, shade + 3),
				Material = Enum.Material.Slate,
				Parent = wall,
			})
			if rng:NextNumber() < 0.6 then
				local cw = rng:NextNumber(1.4, 2.4)
				p({
					Name = "WallCap",
					Size = Vector3.new(cw, rng:NextNumber(0.6, 1.0), d * 0.8),
					CFrame = CFrame.new(g + Vector3.new(side * (x + w / 2 + rng:NextNumber(-0.6, 0.6)), h - 0.2, 0))
						* CFrame.Angles(0, math.rad(rng:NextNumber(-14, 14)), 0),
					Color = Color3.fromRGB(shade - 6, shade - 6, shade - 2),
					Material = Enum.Material.Slate,
					CanCollide = false,
					Parent = wall,
				})
			end
			x += w
		end
	end
end

-- 마을 어귀 문. g = 문 한가운데 땅, 앞(-Z)이 캠프 쪽. 문짝은 바깥(+Z)으로 열림
function CampBuilder.gate(parent: Instance, g: Vector3): Gate
	local rng = Random.new(77)
	local model = Instance.new("Model")
	model.Name = "VillageGate"
	model.Parent = parent
	local function p(props: { [string]: any }): Part
		props.Parent = props.Parent or model
		return Util.part(props)
	end
	local half = 6.5 -- 기둥 중심까지

	stoneWalls(model, g, rng, half + 1.6)

	-- 주춧돌과 기둥
	for _, side in { -1, 1 } do
		p({
			Name = "PillarBase",
			Size = Vector3.new(2.4, 1.1, 2.4),
			Position = g + Vector3.new(side * half, 0.45, 0),
			Color = Color3.fromRGB(52, 52, 54),
			Material = Enum.Material.Slate,
		})
		p({
			Name = "Pillar",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(11.6, 1.5, 1.5),
			CFrame = CFrame.new(g + Vector3.new(side * half, 6.8, 0)) * UP,
			Color = PILLAR,
			Material = Enum.Material.Wood,
		})
		-- 기둥에서 지붕을 받치는 까치발
		p({
			Name = "Bracket",
			Size = Vector3.new(0.5, 0.5, 3.4),
			CFrame = CFrame.new(g + Vector3.new(side * half, 11.6, 0)) * CFrame.Angles(0, 0, 0),
			Color = BEAM,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	for i, side in { -1, 1 } do
		pillarTalisman(model, CFrame.new(g + Vector3.new(side * half, 6.4 + i * 0.4, -0.8)) * CFrame.Angles(0, 0, math.rad(side * 4)), Config.Map.TalismanText)
	end
	-- 창방(아래 가로대)과 도리(위 가로대)
	p({
		Name = "LowerBeam",
		Size = Vector3.new(15.6, 0.9, 1.1),
		Position = g + Vector3.new(0, 10.4, 0),
		Color = BEAM,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	p({
		Name = "UpperBeam",
		Size = Vector3.new(17.4, 0.8, 1.3),
		Position = g + Vector3.new(0, 12.2, 0),
		Color = BEAM,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	for i = -2, 2 do
		p({
			Name = "Strut",
			Size = Vector3.new(0.5, 1.0, 0.7),
			Position = g + Vector3.new(i * 3.2, 11.3, 0),
			Color = PILLAR,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	-- 서까래
	for i = -4, 4 do
		p({
			Name = "Rafter",
			Size = Vector3.new(0.4, 0.4, 8.6),
			Position = g + Vector3.new(i * 2.1, 12.75, 0),
			Color = BEAM,
			Material = Enum.Material.Wood,
			CanCollide = false,
			CastShadow = false,
		})
	end
	-- 기와지붕
	local ridge = CFrame.new(g + Vector3.new(0, 15.6, 0))
	tileSlope(model, ridge, -1, 19.6, 4.6, 2.7)
	tileSlope(model, ridge, 1, 19.6, 4.6, 2.7)
	p({
		Name = "RidgeCap",
		Size = Vector3.new(20, 0.75, 0.9),
		Position = g + Vector3.new(0, 15.85, 0),
		Color = TILE_RIB,
		Material = Enum.Material.Slate,
		CanCollide = false,
	})
	for _, side in { -1, 1 } do
		p({
			Name = "RidgeEnd",
			Size = Vector3.new(1.6, 0.75, 0.9),
			CFrame = CFrame.new(g + Vector3.new(side * 10.3, 16.15, 0)) * CFrame.Angles(0, 0, math.rad(side * 24)),
			Color = TILE_RIB,
			Material = Enum.Material.Slate,
			CanCollide = false,
		})
	end

	-- 현판: 앞으로 살짝 숙여 걸림
	local plaque = p({
		Name = "NamePlaque",
		Size = Vector3.new(6.4, 2.1, 0.25),
		CFrame = CFrame.new(g + Vector3.new(0, 11.35, -0.95)) * CFrame.Angles(math.rad(-9), 0, 0),
		Color = Color3.fromRGB(20, 17, 15),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	surfaceText(plaque, Enum.NormalId.Front, Config.Map.GateSign or "살 목 지", Color3.fromRGB(196, 184, 150), Enum.Font.Antique, 50)
	for _, e in { { 6.7, 0.22, 0, 1.13 }, { 6.7, 0.22, 0, -1.13 }, { 0.22, 2.4, 3.3, 0 }, { 0.22, 2.4, -3.3, 0 } } do
		p({
			Name = "PlaqueFrame",
			Size = Vector3.new(e[1], e[2], 0.34),
			CFrame = plaque.CFrame * CFrame.new(e[3], e[4], 0),
			Color = PILLAR,
			Material = Enum.Material.Wood,
			CanCollide = false,
			CastShadow = false,
		})
	end

	-- 금줄: 기둥 사이에 늘어뜨리고 흰 종이를 매닮
	sagRope(model, g + Vector3.new(-half, 9.7, -0.85), g + Vector3.new(half, 9.7, -0.85), 0.7, 7, function(i)
		return if i % 3 == 0 then BLOOD else PAPER
	end)
	-- 처마 끝에 매단 종이 등 (문 앞을 비춤)
	for _, side in { -1, 1 } do
		local body = CampBuilder.paperLantern(model, CFrame.new(g + Vector3.new(side * 8.2, 10.4, -3.9)), 0.55, 1.5, GATE_LAMP)
		Util.pointLight(body, Color3.fromRGB(255, 170, 95), Config.Map.GateLampRange, Config.Map.GateLampBrightness)
	end

	-- 문짝 둘: 낡은 널문에 쇠띠와 문고리, 부적
	local leafW = 5.72
	local hingeX = half - 0.75
	local leaves: { GateLeaf } = {}
	for _, side in { -1, 1 } do
		local hinge = CFrame.new(g + Vector3.new(side * hingeX, 4.95, 0.1))
		local leafCF = hinge * CFrame.new(-side * leafW / 2, 0, 0)
		local leaf = p({
			Name = "GateLeaf",
			Size = Vector3.new(leafW, 9.5, 0.4),
			CFrame = leafCF,
			Color = DOOR,
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
		})
		local function fixed(props: { [string]: any }): Part
			props.Anchored = false
			props.CanCollide = false
			props.CanQuery = false
			props.Massless = true
			local part = p(props)
			local w = Instance.new("WeldConstraint")
			w.Part0 = leaf
			w.Part1 = part
			w.Parent = part
			return part
		end
		for _, y in { -3.6, 0, 3.6 } do
			fixed({
				Name = "IronBand",
				Size = Vector3.new(leafW, 0.42, 0.52),
				CFrame = leafCF * CFrame.new(0, y, 0),
				Color = IRON,
				Material = Enum.Material.CorrodedMetal,
			})
		end
		-- 세로 널 틈
		for i = 1, 3 do
			fixed({
				Name = "PlankGap",
				Size = Vector3.new(0.07, 9.5, 0.43),
				CFrame = leafCF * CFrame.new(-leafW / 2 + i * leafW / 4, 0, 0),
				Color = Color3.fromRGB(18, 14, 12),
				Material = Enum.Material.Wood,
				CastShadow = false,
			})
		end
		-- 문고리 (안쪽 가장자리)
		fixed({
			Name = "RingPlate",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, 0.9, 0.9),
			CFrame = leafCF * CFrame.new(-side * (leafW / 2 - 0.9), 0.9, -0.24) * CFrame.Angles(0, math.rad(90), 0),
			Color = IRON,
			Material = Enum.Material.Metal,
		})
		fixed({
			Name = "Ring",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.1, 0.62, 0.62),
			CFrame = leafCF * CFrame.new(-side * (leafW / 2 - 0.9), 0.55, -0.34) * CFrame.Angles(0, math.rad(90), 0),
			Color = Color3.fromRGB(96, 78, 44),
			Material = Enum.Material.Metal,
		})
		-- 부적: 누런 종이에 붉은 글씨 자국
		for n, spec in { { -1.3, 2.0, 7 }, { 1.2, 1.4, -5 }, { 0.2, -1.9, 3 } } do
			local paper = leafCF * CFrame.new(spec[1] * (if side > 0 then 1 else -0.9), spec[2], -0.23) * CFrame.Angles(0, 0, math.rad(spec[3] * side))
			fixed({
				Name = "Talisman",
				Size = Vector3.new(0.85, 2.0, 0.04),
				CFrame = paper,
				Color = TALISMAN,
				Material = Enum.Material.Fabric,
				CastShadow = false,
			})
			fixed({
				Name = "TalismanInk",
				Size = Vector3.new(0.16, 1.4, 0.05),
				CFrame = paper * CFrame.new(0, -0.1, -0.01),
				Color = BLOOD,
				Material = Enum.Material.Fabric,
				CastShadow = false,
			})
			fixed({
				Name = "TalismanInk",
				Size = Vector3.new(0.6, 0.14, 0.05),
				CFrame = paper * CFrame.new(0, 0.62 - n * 0.12, -0.01),
				Color = BLOOD,
				Material = Enum.Material.Fabric,
				CastShadow = false,
			})
		end
		table.insert(leaves, { Part = leaf, Hinge = hinge, Side = side, Width = leafW })
	end
	-- 빗장
	local bar = p({
		Name = "CrossBar",
		Size = Vector3.new(9.6, 0.75, 0.55),
		Position = g + Vector3.new(0, 3.6, -0.5),
		Color = OLD_WOOD,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	for _, side in { -1, 1 } do
		p({
			Name = "BarHook",
			Size = Vector3.new(0.5, 1.2, 0.8),
			Position = g + Vector3.new(side * 3.6, 3.5, -0.5),
			Color = IRON,
			Material = Enum.Material.CorrodedMetal,
			CanCollide = false,
		}).Parent =
			bar
	end
	local blocker = p({ Name = "GatePanel", Size = Vector3.new(12, 10, 1), Position = g + Vector3.new(0, 5, 0), Transparency = 1, CanQuery = false })

	-- 장승 한 쌍: 문 앞 양옆에서 캠프 쪽을 노려봄
	jangseung(model, g + Vector3.new(-11.5, 0, -4.5), Vector3.new(0.25, 0, -1), "天\n下\n大\n將\n軍", 3)
	jangseung(model, g + Vector3.new(11.5, 0, -4.5), Vector3.new(-0.25, 0, -1), "地\n下\n女\n將\n軍", -4)

	return { Leaves = leaves, Bar = bar, Blocker = blocker, OpenAngle = 100 }
end

-- 스캔한 대문 메시(Assets 의 "Gate")를 세웠을 때 그 둘레에 붙이는 것들: 돌담 연장, 기둥 충돌, 금줄, 등, 장승.
-- height = 메시 전체 높이(스터드). 문짝이 없는 문이라 가운데 칸을 가로막대와 금줄로 막아 두고, 열릴 때 그것이 사라짐
function CampBuilder.gateForMesh(parent: Instance, g: Vector3, height: number): Gate
	local k = height / 25.37 -- 메시 단위 → 스터드
	local rng = Random.new(77)
	local model = Instance.new("Model")
	model.Name = "VillageGate"
	model.Parent = parent
	local function p(props: { [string]: any }): Part
		props.Parent = props.Parent or model
		return Util.part(props)
	end
	local inner, outer = 3.75 * k, 10.4 * k -- 기둥 중심 (가운데 칸 / 바깥)
	local front = -2.6 * k -- 앞줄 기둥의 앞면
	stoneWalls(model, g, rng, 20.2 * k)
	-- 기둥과 양옆 담은 메시라 충돌이 없으므로 보이지 않는 벽으로 막음
	for _, x in { -outer, -inner, inner, outer } do
		p({ Name = "PillarBlock", Size = Vector3.new(1.9 * k, 13 * k, 5 * k), Position = g + Vector3.new(x, 6.5 * k, 0), Transparency = 1, CanQuery = false })
	end
	for _, side in { -1, 1 } do
		p({
			Name = "SideBlock",
			Size = Vector3.new(outer - inner, 13 * k, 1),
			Position = g + Vector3.new(side * (inner + outer) / 2, 6.5 * k, 0),
			Transparency = 1,
			CanQuery = false,
		})
		p({
			Name = "WallBlock",
			Size = Vector3.new(11 * k, 9 * k, 2.4 * k),
			Position = g + Vector3.new(side * (outer + 5.5 * k), 4.5 * k, 0),
			Transparency = 1,
			CanQuery = false,
		})
		-- 옆 칸은 금줄로 막혀 있음 (늘 그대로)
		for _, y in { 3.4, 6.4 } do
			sagRope(model, g + Vector3.new(side * inner, y, front), g + Vector3.new(side * outer, y, front), 0.5, 5, function(i)
				return if i % 3 == 0 then BLOOD else PAPER
			end)
		end
		-- 가운데 기둥 앞에 건 종이 등
		local body = CampBuilder.paperLantern(model, CFrame.new(g + Vector3.new(side * inner, 9.2 * k, front - 1.1)), 0.55, 1.5, GATE_LAMP)
		Util.pointLight(body, Color3.fromRGB(255, 170, 95), Config.Map.GateLampRange, Config.Map.GateLampBrightness)
	end
	-- 기둥마다 부적 (조금씩 삐뚤게)
	for i, x in { -outer, -inner, inner, outer } do
		pillarTalisman(
			model,
			CFrame.new(g + Vector3.new(x, 6.2 + (i % 2) * 0.7, -3.3 * k)) * CFrame.Angles(0, 0, math.rad((i - 2.5) * 3)),
			Config.Map.TalismanText
		)
	end
	-- 가운데 칸: 가로막대 + 부적을 매단 금줄. 봉인이 끝나면 사라짐
	local bar = p({
		Name = "CrossBar",
		Size = Vector3.new(inner * 2 + 1.2, 0.6, 0.6),
		Position = g + Vector3.new(0, 3.4, front - 0.2),
		Color = OLD_WOOD,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	for _, y in { 5.6, 8.2 } do
		sagRope(bar, g + Vector3.new(-inner, y, front), g + Vector3.new(inner, y, front), 0.6, 6, function(i)
			return if i % 2 == 0 then TALISMAN else PAPER
		end)
	end
	local blocker =
		p({ Name = "GatePanel", Size = Vector3.new(inner * 2, 13 * k, 1), Position = g + Vector3.new(0, 6.5 * k, 0), Transparency = 1, CanQuery = false })

	jangseung(model, g + Vector3.new(-15 * k, 0, -10.5 * k), Vector3.new(0.25, 0, -1), "天\n下\n大\n將\n軍", 3)
	jangseung(model, g + Vector3.new(15 * k, 0, -10.5 * k), Vector3.new(-0.25, 0, -1), "地\n下\n女\n將\n軍", -4)
	return { Leaves = {}, Bar = bar, Blocker = blocker, OpenAngle = 0 }
end

-- 문짝 각도 (0 = 닫힘, 1 = 활짝). 문짝에 용접된 장식은 따라 움직임
function CampBuilder.setGateOpen(gate: Gate, amount: number)
	for _, leaf in gate.Leaves do
		local angle = math.rad(gate.OpenAngle) * amount * leaf.Side
		leaf.Part.CFrame = leaf.Hinge * CFrame.Angles(0, angle, 0) * CFrame.new(-leaf.Side * leaf.Width / 2, 0, 0)
	end
end

export type Pavilion = { Board: BasePart, RoomLamp: BasePart, CeilingLamp: BasePart }

-- 로비 방: 네 기둥에 초가지붕을 얹은 원두막. frame = 방 중심(-Z 가 입구), size = 한 변
function CampBuilder.pavilion(model: Instance, frame: CFrame, size: number, color: Color3): Pavilion
	local half = size / 2
	local function p(props: { [string]: any }): Part
		props.Parent = model
		props.Material = props.Material or Enum.Material.Wood
		return Util.part(props)
	end
	local eave = 8.1 -- 도리 높이
	local rise = 3.2
	-- 주춧돌과 기둥
	for _, x in { -half, half } do
		for _, z in { -half, half } do
			p({
				Name = "PostBase",
				Size = Vector3.new(1.3, 0.5, 1.3),
				CFrame = frame * CFrame.new(x, 0.2, z),
				Color = Color3.fromRGB(50, 50, 52),
				Material = Enum.Material.Slate,
			})
			p({
				Name = "Post",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(eave, 0.75, 0.75),
				CFrame = frame * CFrame.new(x, eave / 2, z) * UP,
				Color = OLD_WOOD,
			})
		end
	end
	-- 기둥마다 부적 (기둥이 가늘어서 작게). 앞 기둥은 바깥에서, 뒤 기둥은 방 안에서 보임
	local n = 0
	for _, x in { -half, half } do
		for _, z in { -half, half } do
			n += 1
			pillarTalisman(
				model,
				frame * CFrame.new(x, 4.6 + (n % 2) * 0.5, z - 0.43) * CFrame.Angles(0, 0, math.rad((n - 2.5) * 3)),
				Config.Map.TalismanText,
				0.62
			)
		end
	end
	-- 도리 (네 변) 와 대들보
	for _, z in { -half, half } do
		p({ Name = "Beam", Size = Vector3.new(size + 1.6, 0.55, 0.55), CFrame = frame * CFrame.new(0, eave, z), Color = BEAM, CanCollide = false })
		p({ Name = "KingPost", Size = Vector3.new(0.5, rise, 0.5), CFrame = frame * CFrame.new(0, eave + rise / 2, z), Color = BEAM, CanCollide = false })
	end
	for _, x in { -half, 0, half } do
		p({ Name = "Beam", Size = Vector3.new(0.5, 0.5, size + 1.6), CFrame = frame * CFrame.new(x, eave, 0), Color = BEAM, CanCollide = false })
	end
	p({ Name = "Ridge", Size = Vector3.new(0.5, 0.5, size + 2.6), CFrame = frame * CFrame.new(0, eave + rise, 0), Color = BEAM, CanCollide = false })
	-- 초가지붕: 두 겹으로 덮고 처마 끝은 더 짙게
	local run = half + 1.5
	local len = math.sqrt(run * run + rise * rise)
	local pitch = math.atan2(rise, run)
	for _, side in { -1, 1 } do
		local cf = frame * CFrame.new(side * run / 2, eave + rise / 2 + 0.35, 0) * CFrame.Angles(0, 0, -side * pitch)
		p({ Name = "Thatch", Size = Vector3.new(len + 0.4, 0.7, size + 3), CFrame = cf, Color = THATCH, Material = Enum.Material.Grass, CanCollide = false })
		p({
			Name = "ThatchEave",
			Size = Vector3.new(1.6, 0.9, size + 3.3),
			CFrame = cf * CFrame.new(side * (len / 2 - 0.5), -0.05, 0),
			Color = THATCH_DARK,
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		-- 지붕을 누르는 새끼줄
		for _, z in { -size / 3, 0, size / 3 } do
			p({
				Name = "ThatchRope",
				Size = Vector3.new(len + 0.5, 0.14, 0.14),
				CFrame = cf * CFrame.new(0, 0.4, z),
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
		Size = Vector3.new(size + 3.2, 1.1, 1.1),
		CFrame = frame * CFrame.new(0, eave + rise + 0.75, 0) * CFrame.Angles(0, math.rad(90), 0),
		Color = THATCH_DARK,
		Material = Enum.Material.Grass,
		CanCollide = false,
	})
	-- 입구 박공 앞에 내건 숫자 판자 (처마보다 앞으로 나와 있어 멀리서도 보임)
	local board = p({
		Name = "NumberBoard",
		Size = Vector3.new(3.6, 2.9, 0.3),
		CFrame = frame * CFrame.new(0, eave + 1.6, -half - 1.75),
		Color = Color3.fromRGB(26, 21, 17),
		CanCollide = false,
	})
	for _, x in { -1.95, 1.95 } do
		p({
			Name = "BoardFrame",
			Size = Vector3.new(0.25, 2.9, 0.4),
			CFrame = board.CFrame * CFrame.new(x, 0, 0),
			Color = PILLAR,
			CanCollide = false,
			CastShadow = false,
		})
	end
	-- 입구에 걸친 금줄 (머리 위): 방 색 천과 흰 종이
	local a = frame:PointToWorldSpace(Vector3.new(-half, eave - 0.5, -half - 0.1))
	local b = frame:PointToWorldSpace(Vector3.new(half, eave - 0.5, -half - 0.1))
	sagRope(model, a, b, 0.8, 7, function(i)
		return if i % 2 == 0 then PAPER else color
	end)
	-- 입구 기둥 옆의 방 색 등, 방 한가운데의 큰 등
	local roomLamp = CampBuilder.paperLantern(model, frame * CFrame.new(half - 1.3, eave - 1.9, -half - 0.1), 0.5, 1.3, color)
	local ceilingLamp = CampBuilder.paperLantern(model, frame * CFrame.new(0, eave - 1.3, 0), 0.75, 1.7, Color3.fromRGB(255, 208, 146))
	return { Board = board, RoomLamp = roomLamp, CeilingLamp = ceilingLamp }
end

return CampBuilder
