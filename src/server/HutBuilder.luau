-- 숨는 나무 상자: 관처럼 낮고 옆으로 긴 널빤지 상자. 사람 하나가 누워서 들어감. 뚜껑이 앞쪽으로 살짝 들려 있어
-- 그 틈으로 안에서 밖이 내다보임. 앞의 단추로만 들어가고 나옴 (HutSystem). 귀신에게 들키면 뚜껑과 앞판이 뜯겨 나감. 파트로만 만듦.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)

local H = Config.Hut
local HutBuilder = {}

local function wood(r: number, g: number, b: number): Color3
	local k = H.WoodBright
	return Color3.fromRGB(math.min(255, r * k), math.min(255, g * k), math.min(255, b * k))
end
local PLANK = wood(66, 52, 38)
local PLANK_DARK = wood(50, 40, 30)
local POST = wood(42, 33, 25)
local IRON = Color3.fromRGB(30, 30, 32)

export type DoorPiece = { Part: BasePart, Offset: CFrame, OnLid: boolean? } -- OnLid: 뚜껑에 붙은 조각 (Offset 이 뚜껑 경첩 기준)
export type Hut = {
	Index: number,
	Model: Model,
	Frame: CFrame, -- 상자 중심(땅 높이). LookVector 가 앞판 쪽
	HalfW: number,
	HalfD: number,
	Center: Vector3,
	DoorPos: Vector3, -- 앞판 가운데 (땅 높이)
	Front: Vector3, -- 앞판 앞
	WindowPos: Vector3, -- 뚜껑 틈 한가운데 (앞판 바깥 면, 누운 사람의 머리 앞)
	Stand: Vector3, -- 귀신이 앞판 앞에 와서 얼굴을 들이미는 자리 (땅)
	PullOut: Vector3, -- 끌려 나온 사람이 떨어지는 자리
	Inside: CFrame, -- 숨은 사람이 눕는 자리 (하늘을 보고 누움)
	Out: CFrame, -- 나올 때 서는 자리
	Lattice: { DoorPiece }, -- 뚜껑과 앞판 널 (Offset = 제자리). 귀신이 뜯어냄
	LidHinge: CFrame, -- 뚜껑이 걸친 뒤판 위 끝
	Prompt: ProximityPrompt,
}

-- 뚜껑과 앞판을 놓음. shake = 덜컹거림 세기, visible = false 면 뜯겨 나간 것, lift = 뚜껑이 들린 정도 (0 닫힘 ~ 1 안에 사람이 있어 들림)
function HutBuilder.setLattice(hut: Hut, shake: number, visible: boolean, lift: number)
	-- 밖에서 보이는 각도 (LidTiltOutside). 숨은 사람 자신의 화면에서는 클라이언트(HideView)가 LidTilt 만큼 더 들어 올림
	local lid = hut.LidHinge * CFrame.Angles(math.rad(H.LidTiltOutside) * lift, 0, 0)
	for _, piece in hut.Lattice do
		local jitter = CFrame.identity
		if shake > 0 then
			jitter = CFrame.new((math.random() - 0.5) * 0.1 * shake, (math.random() - 0.5) * 0.06 * shake, (math.random() - 0.5) * 0.3 * shake)
				* CFrame.Angles((math.random() - 0.5) * 0.1 * shake, 0, (math.random() - 0.5) * 0.06 * shake)
		end
		piece.Part.CFrame = (if piece.OnLid then lid * piece.Offset else piece.Offset) * jitter
		piece.Part.Transparency = if visible then 0 else 1
		piece.Part.CanCollide = visible
	end
end

function HutBuilder.build(parent: Instance, index: number, position: Vector3, face: Vector3): Hut
	local model = Instance.new("Model")
	model.Name = "Crate" .. index
	model.Parent = parent
	-- 지형 표면 높이에 맞춰 놓음 (지형이 0 보다 조금 솟아 있어 상자가 땅에 박혀 보였음)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local hit = workspace:Raycast(Vector3.new(position.X, 60, position.Z), Vector3.new(0, -140, 0), params)
	local ground = Vector3.new(position.X, (if hit then hit.Position.Y else 0) + 0.15, position.Z)
	local dir = Vector3.new(face.X, 0, face.Z).Unit
	local frame = CFrame.lookAt(ground, ground + dir)
	-- 상자 둘레(특히 앞쪽)는 풀이 자라지 않는 맨땅으로: 지형의 풀잎이 틈으로 내다보는 시야를 가리지 않게
	if H.BareRadius > 0 then
		local c = ground + dir * (H.BareRadius * 0.35)
		local r = H.BareRadius
		local region = Region3.new(c - Vector3.new(r, 6, r), c + Vector3.new(r, 3, r)):ExpandToGrid(4)
		workspace.Terrain:ReplaceMaterial(region, 4, Enum.Material.Grass, Enum.Material.Ground)
	end
	local hw, hd = H.Width / 2, H.Depth / 2
	local top = H.Height -- 옆판·뒤판 높이
	local t = 0.3 -- 널 두께
	local bed = H.BedHeight -- 안쪽 바닥 높이 (누운 사람의 눈이 틈 가까이 오게 돋움)
	local headX = 1 -- 누운 사람의 머리 위치 (상자 가운데에서 옆으로)

	local function p(props: { [string]: any }): Part
		props.Parent = model
		props.Material = props.Material or Enum.Material.WoodPlanks
		if props.CanQuery == nil then
			props.CanQuery = false -- 귀신의 지면 검사나 다른 광선에 걸리지 않게
		end
		return Util.part(props)
	end

	-- 받침목 둘, 바닥, 뒤판, 옆판
	for _, x in { -hw + 1.2, hw - 1.2 } do
		p({ Name = "Skid", Size = Vector3.new(0.6, 0.4, H.Depth + 0.4), CFrame = frame * CFrame.new(x, 0.2, 0), Color = POST, Material = Enum.Material.Wood })
	end
	p({
		Name = "Floor",
		Size = Vector3.new(H.Width, bed - 0.4, H.Depth),
		CFrame = frame * CFrame.new(0, 0.4 + (bed - 0.4) / 2, 0),
		Color = PLANK_DARK,
		CanQuery = true,
	})
	p({ Name = "Back", Size = Vector3.new(H.Width, top - 0.4, t), CFrame = frame * CFrame.new(0, 0.4 + (top - 0.4) / 2, hd - t / 2), Color = PLANK })
	for _, side in { -1, 1 } do
		p({
			Name = "Side",
			Size = Vector3.new(t, top - 0.4, H.Depth),
			CFrame = frame * CFrame.new(side * (hw - t / 2), 0.4 + (top - 0.4) / 2, 0),
			Color = PLANK,
		})
	end
	-- 모서리 각목과 쇠 띠
	for _, x in { -hw, hw } do
		for _, z in { -hd, hd } do
			p({
				Name = "Post",
				Size = Vector3.new(0.4, top - 0.3, 0.4),
				CFrame = frame * CFrame.new(x, 0.4 + (top - 0.3) / 2, z),
				Color = POST,
				Material = Enum.Material.Wood,
			})
		end
	end
	for _, x in { -hw * 0.5, hw * 0.5 } do
		p({
			Name = "Band",
			Size = Vector3.new(0.35, top - 0.5, 0.08),
			CFrame = frame * CFrame.new(x, 0.4 + (top - 0.5) / 2, hd + 0.05),
			Color = IRON,
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
		})
	end

	-- 귀신이 뜯어낼 수 있는 것: 앞판 널 둘(낮음)과 뚜껑
	local zf = -hd + t / 2
	local lattice: { DoorPiece } = {}
	local function piece(name: string, size: Vector3, cf: CFrame, color: Color3)
		local part = p({ Name = name, Size = size, CFrame = cf, Color = color })
		table.insert(lattice, { Part = part, Offset = cf })
	end
	local fh = H.FrontHeight
	local ph = (fh - 0.4 - 0.1) / 2
	piece("FrontPlank", Vector3.new(H.Width - 0.3, ph, t * 0.8), frame * CFrame.new(0, 0.4 + ph / 2, zf) * CFrame.Angles(0, 0, math.rad(0.6)), PLANK_DARK)
	piece(
		"FrontPlank",
		Vector3.new(H.Width - 0.3, ph, t * 0.8),
		frame * CFrame.new(0, 0.4 + ph + 0.1 + ph / 2, zf) * CFrame.Angles(0, 0, math.rad(-0.8)),
		PLANK
	)
	-- 뚜껑: 평소에는 닫혀 있고, 사람이 들어가 누우면 몸이 상자보다 커서 앞쪽이 들림 (LidTilt). 뚜껑 앞 끝에는 아래로 내린 턱이 있어
	-- 닫혔을 때 앞판 위를 가림. 들리면 앞판과 턱 사이가 틈
	local tilt = math.rad(H.LidTilt)
	local hinge = frame * CFrame.new(0, top, hd) * CFrame.Angles(0, math.rad(1.5), 0)
	model:SetAttribute("LidHinge", hinge)
	local lidLen = H.Depth + 0.4
	local lipH = top - fh
	local function lidPiece(name: string, size: Vector3, offset: CFrame, color: Color3)
		local part = p({ Name = name, Size = size, CFrame = hinge * offset, Color = color })
		part:SetAttribute("LidOffset", offset) -- 숨은 사람의 화면에서 뚜껑을 더 들어 올릴 때 씀 (HideView)
		table.insert(lattice, { Part = part, Offset = offset, OnLid = true })
	end
	lidPiece("Lid", Vector3.new(H.Width + 0.4, t, lidLen), CFrame.new(0, t / 2, -lidLen / 2), PLANK_DARK)
	lidPiece("LidLip", Vector3.new(H.Width + 0.4, lipH, t * 0.8), CFrame.new(0, -lipH / 2, -lidLen + t * 0.4), PLANK)
	for _, x in { -hw * 0.55, hw * 0.55 } do
		lidPiece("LidBatten", Vector3.new(0.5, 0.14, H.Depth), CFrame.new(x, t + 0.07, -lidLen / 2), POST)
	end

	-- 숨기 / 나가기 단추
	local anchor = p({
		Name = "PromptAnchor",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = frame * CFrame.new(0, H.FrontHeight * 0.6, zf),
		Transparency = 1,
		CanCollide = false,
		CastShadow = false,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "숨기"
	prompt.ObjectText = "나무 상자"
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = H.PromptRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	-- 상자를 알아볼 수 있게 앞 위쪽에서 비추는 희미한 빛 (보이지 않는 파트에 달림)
	if H.GlowBrightness > 0 then
		local glow = p({
			Name = "Glow",
			Size = Vector3.new(0.4, 0.4, 0.4),
			CFrame = frame * CFrame.new(0, top + 2.5, -hd - 3),
			Transparency = 1,
			CanCollide = false,
			CastShadow = false,
		})
		Util.pointLight(glow, H.GlowColor, H.GlowRange, H.GlowBrightness)
	end

	-- 누운 자리: 하늘을 보고, 머리는 상자 오른쪽(headX)
	local along = frame.RightVector
	local lie = frame:PointToWorldSpace(Vector3.new(headX - 1.5, bed + 1, 0.15))
	local slitY = (fh + fh + lidLen * math.sin(tilt)) / 2 -- 앞판 위 끝과, 들린 뚜껑 턱 아래 끝의 가운데
	local out = frame:PointToWorldSpace(Vector3.new(0, 3, -hd - 3.4))
	return {
		Index = index,
		Model = model,
		Frame = frame,
		HalfW = hw,
		HalfD = hd,
		Center = ground,
		DoorPos = frame:PointToWorldSpace(Vector3.new(0, 0, -hd)),
		Front = frame:PointToWorldSpace(Vector3.new(0, 0, -hd - 4.2)),
		WindowPos = frame:PointToWorldSpace(Vector3.new(headX, slitY, -hd)),
		Stand = frame:PointToWorldSpace(Vector3.new(headX, 0, -hd - H.FaceDistance)),
		PullOut = frame:PointToWorldSpace(Vector3.new(headX, 2.5, -hd - H.FaceDistance - 4.6)),
		Inside = CFrame.fromMatrix(lie, Vector3.yAxis:Cross(along), along),
		Out = CFrame.lookAt(out, out + dir),
		Lattice = lattice,
		LidHinge = hinge,
		Prompt = prompt,
	}
end

return HutBuilder
