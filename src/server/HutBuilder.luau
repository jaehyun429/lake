-- 숨는 나무 상자(궤짝): 사람 하나가 서서 들어가는 큰 널빤지 상자. 앞판 널 사이가 벌어져 있어 안에서 밖이 내다보이고,
-- 눈높이에는 넓은 틈이 있음. 앞의 단추로만 들어가고 나옴 (HutSystem). 귀신에게 들키면 앞판이 뜯겨 나감. 파트로만 만듦.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)

local H = Config.Hut
local HutBuilder = {}

local PLANK = Color3.fromRGB(66, 52, 38)
local PLANK_DARK = Color3.fromRGB(50, 40, 30)
local POST = Color3.fromRGB(42, 33, 25)
local IRON = Color3.fromRGB(30, 30, 32)

export type DoorPiece = { Part: BasePart, Offset: CFrame }
export type Hut = {
	Index: number,
	Model: Model,
	Frame: CFrame, -- 상자 중심(땅 높이). LookVector 가 앞판 쪽
	HalfW: number,
	HalfD: number,
	Center: Vector3,
	DoorPos: Vector3, -- 앞판 가운데 (땅 높이)
	Front: Vector3, -- 앞판 앞
	WindowPos: Vector3, -- 눈높이 틈 한가운데 (앞판 바깥 면)
	Stand: Vector3, -- 귀신이 앞판 앞에 와서 얼굴을 들이미는 자리 (땅)
	PullOut: Vector3, -- 끌려 나온 사람이 떨어지는 자리
	Inside: CFrame, -- 숨은 사람이 서는 자리 (앞을 바라봄)
	Out: CFrame, -- 나올 때 서는 자리
	Lattice: { DoorPiece }, -- 앞판 널 (Offset = 제자리). 귀신이 뜯어냄
	Prompt: ProximityPrompt,
}

-- 앞판 널을 흔들거나(shake) 치움(visible = false: 뜯겨 나감)
function HutBuilder.setLattice(hut: Hut, shake: number, visible: boolean)
	for _, piece in hut.Lattice do
		local jitter = CFrame.identity
		if shake > 0 then
			jitter = CFrame.new((math.random() - 0.5) * 0.1 * shake, (math.random() - 0.5) * 0.06 * shake, (math.random() - 0.5) * 0.3 * shake)
				* CFrame.Angles((math.random() - 0.5) * 0.1 * shake, 0, (math.random() - 0.5) * 0.06 * shake)
		end
		piece.Part.CFrame = piece.Offset * jitter
		piece.Part.Transparency = if visible then 0 else 1
		piece.Part.CanCollide = visible
	end
end

function HutBuilder.build(parent: Instance, index: number, position: Vector3, face: Vector3): Hut
	local model = Instance.new("Model")
	model.Name = "Crate" .. index
	model.Parent = parent
	local ground = Vector3.new(position.X, 0, position.Z)
	local dir = Vector3.new(face.X, 0, face.Z).Unit
	local frame = CFrame.lookAt(ground, ground + dir)
	local hw, hd = H.Width / 2, H.Depth / 2
	local top = H.Height
	local t = 0.3 -- 널 두께

	local function p(props: { [string]: any }): Part
		props.Parent = model
		props.Material = props.Material or Enum.Material.WoodPlanks
		if props.CanQuery == nil then
			props.CanQuery = false -- 귀신의 지면 검사나 다른 광선에 걸리지 않게
		end
		return Util.part(props)
	end

	-- 바닥, 뒤판, 옆판, 뚜껑
	p({ Name = "Floor", Size = Vector3.new(H.Width, t, H.Depth), CFrame = frame * CFrame.new(0, t / 2, 0), Color = PLANK_DARK, CanQuery = true })
	p({ Name = "Back", Size = Vector3.new(H.Width, top, t), CFrame = frame * CFrame.new(0, top / 2, hd - t / 2), Color = PLANK })
	for _, side in { -1, 1 } do
		p({ Name = "Side", Size = Vector3.new(t, top, H.Depth), CFrame = frame * CFrame.new(side * (hw - t / 2), top / 2, 0), Color = PLANK })
		-- 옆판에 엇댄 버팀목
		p({
			Name = "Brace",
			Size = Vector3.new(0.12, 0.5, math.sqrt(top * top + H.Depth * H.Depth) - 0.6),
			CFrame = frame * CFrame.new(side * (hw + 0.06), top / 2, 0) * CFrame.Angles(math.atan2(top, H.Depth) * side, 0, 0),
			Color = POST,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	p({
		Name = "Lid",
		Size = Vector3.new(H.Width + 0.5, t, H.Depth + 0.5),
		CFrame = frame * CFrame.new(0, top + t / 2, 0) * CFrame.Angles(0, math.rad(3), 0),
		Color = PLANK_DARK,
	})
	-- 네 귀퉁이 각목과 쇠 띠
	for _, x in { -hw, hw } do
		for _, z in { -hd, hd } do
			p({
				Name = "Post",
				Size = Vector3.new(0.5, top + 0.2, 0.5),
				CFrame = frame * CFrame.new(x, (top + 0.2) / 2, z),
				Color = POST,
				Material = Enum.Material.Wood,
			})
		end
	end
	for _, y in { 0.9, top - 0.9 } do
		for _, side in { -1, 1 } do
			p({
				Name = "Band",
				Size = Vector3.new(0.08, 0.3, H.Depth + 0.1),
				CFrame = frame * CFrame.new(side * (hw + 0.14), y, 0),
				Color = IRON,
				Material = Enum.Material.Metal,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end

	-- 앞판: 가로 널 사이가 벌어져 있고, 눈높이(H.SlitCenter)에는 넓은 틈. 귀신이 뜯어낼 수 있음
	local zf = -hd + t / 2
	local lattice: { DoorPiece } = {}
	local s0, s1 = H.SlitCenter - H.SlitHeight / 2, H.SlitCenter + H.SlitHeight / 2
	local function planks(y0: number, y1: number, count: number)
		local gap = 0.14
		local h = (y1 - y0 - gap * (count - 1)) / count
		for i = 1, count do
			local y = y0 + (i - 0.5) * h + (i - 1) * gap
			local tilt = math.rad(((index * 7 + i * 13 + math.floor(y0)) % 5 - 2) * 0.5) -- 널마다 살짝 비뚤게
			local cf = frame * CFrame.new(0, y, zf) * CFrame.Angles(0, 0, tilt)
			local part =
				p({ Name = "FrontPlank", Size = Vector3.new(H.Width - 0.5, h, t * 0.8), CFrame = cf, Color = if i % 2 == 0 then PLANK else PLANK_DARK })
			table.insert(lattice, { Part = part, Offset = cf })
		end
	end
	planks(t, s0, 4)
	planks(s1, top, 2)

	-- 숨기 / 나가기 단추
	local anchor = p({
		Name = "PromptAnchor",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = frame * CFrame.new(0, 3, zf),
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

	local inside = frame:PointToWorldSpace(Vector3.new(0, t + 3, 0.2))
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
		WindowPos = frame:PointToWorldSpace(Vector3.new(0, H.SlitCenter, -hd)),
		Stand = frame:PointToWorldSpace(Vector3.new(0, 0, -hd - H.FaceDistance)),
		PullOut = frame:PointToWorldSpace(Vector3.new(0, 2.5, -hd - H.FaceDistance - 4.6)),
		Inside = CFrame.lookAt(inside, inside + dir),
		Out = CFrame.lookAt(out, out + dir),
		Lattice = lattice,
		Prompt = prompt,
	}
end

return HutBuilder
