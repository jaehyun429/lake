-- 탈출 단계의 원령들: 그 여자가 봉인되면 붙들려 있던 원령들이 풀려나, 달아나는 사람 둘레의 땅에서 솟아 쫓아옴.
-- 닿으면 몸에 달라붙어 느려지고(한 마리마다 SlowPer), MaxAttached 마리가 붙으면 부적이 몇 장 남았든 호수로 끌려감.
-- 붙은 원령은 뿌리치기(스페이스 연타)로 한 마리씩 떼어냄. 숫자는 Config.Spirits
-- 생김새: ReplicatedStorage.DeadLake.Assets 에 이름에 Spirit 이 들어간 모델이 있으면 그것을, 없으면 파트로 만든 임시 모습을 씀
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.DeadLake.Shared.Config)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)
local PlayerState = require(script.Parent.PlayerState)
local Assets = require(script.Parent.Assets)

local S = Config.Spirits
local M = Config.Map
local gs = ReplicatedStorage.DeadLake.GameState

type Spirit = {
	Model: Model,
	Root: BasePart,
	Pos: Vector3, -- 발밑 (땅 높이)
	Look: Vector3,
	State: string, -- Rising | Chasing | Clinging | Fading
	Timer: number,
	Target: Player?, -- 쫓는 사람, 또는 달라붙은 사람
	Slot: number, -- 달라붙은 자리 (몸 둘레 몇 번째)
	Seed: number,
	Height: number, -- 몸의 높이 (메시와 임시 모습이 다름)
	Mesh: boolean, -- 메시 원령 (기어서 옴). 임시 모습은 떠서 옴
	Ground: number, -- 마지막으로 잰 땅 높이
	GroundAt: number,
}

local SpiritSystem = {}
local spirits: { Spirit } = {}
local folder: Folder? = nil
local nextSpawn: { [Player]: number } = {}
local mash: { [Player]: number } = {}
local lastMash: { [Player]: number } = {}
local warned: { [Player]: boolean } = {}
local taking: { [Player]: boolean } = {}
local rng = Random.new()
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace.Terrain }
rayParams.IgnoreWater = true
local ctx: { onTaken: (Player) -> () }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 60, z), Vector3.new(0, -140, 0), rayParams)
	-- 물 위에서는 물 위에 떠서 옴
	return math.max(if hit then hit.Position.Y else 0, M.WaterLevel)
end

---------------------------------------------------------------- 생김새
local function setLook(model: Model, alpha: number)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "SpiritRoot" and string.sub(d.Name, 1, 5) ~= "Pivot" then
			d.Transparency = alpha
		end
	end
end

-- 임시 모습 (메시가 없을 때): 누더기를 뒤집어쓴 창백한 형체. 고개를 떨구고 두 팔을 앞으로 뻗음
local function buildFallback(model: Model, root: BasePart)
	local function p(name: string, size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
		local part = Util.part({
			Name = name,
			Size = size,
			CFrame = root.CFrame * cf,
			Color = color,
			Material = Enum.Material.Fabric,
			Shape = shape or Enum.PartType.Block,
			Anchored = false,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			Massless = true,
			CastShadow = false,
			Parent = model,
		})
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = part
		w.Parent = part
		return part
	end
	local h = S.Height
	local lean = CFrame.Angles(math.rad(-16), 0, 0)
	-- 아래로 갈수록 해진 치맛자락 (발은 없음: 땅 위를 미끄러져 옴)
	p("Skirt", Vector3.new(h * 0.34, h * 0.42, h * 0.26), CFrame.new(0, h * 0.24, 0) * lean, S.ClothDark)
	p("SkirtRag", Vector3.new(h * 0.26, h * 0.2, h * 0.3), CFrame.new(0, h * 0.1, h * 0.03) * CFrame.Angles(math.rad(-8), math.rad(20), 0), S.ClothDark)
	p("Torso", Vector3.new(h * 0.27, h * 0.3, h * 0.17), CFrame.new(0, h * 0.58, -h * 0.05) * lean, S.Cloth)
	p("Shoulders", Vector3.new(h * 0.36, h * 0.09, h * 0.18), CFrame.new(0, h * 0.72, -h * 0.08) * lean, S.Cloth)
	-- 앞으로 떨군 머리와 얼굴을 덮은 머리카락
	p("Head", Vector3.new(h * 0.17, h * 0.17, h * 0.17), CFrame.new(0, h * 0.83, -h * 0.15), S.Skin, Enum.PartType.Ball)
	p("Hair", Vector3.new(h * 0.2, h * 0.3, h * 0.13), CFrame.new(0, h * 0.74, -h * 0.07) * CFrame.Angles(math.rad(-24), 0, 0), S.Hair)
	p("HairFront", Vector3.new(h * 0.15, h * 0.2, h * 0.04), CFrame.new(0, h * 0.78, -h * 0.235) * CFrame.Angles(math.rad(-10), 0, 0), S.Hair)
	-- 앞으로 뻗은 두 팔과 손
	for _, side in { -1, 1 } do
		local arm = CFrame.new(side * h * 0.17, h * 0.66, -h * 0.26) * CFrame.Angles(math.rad(-12), math.rad(side * -8), 0)
		p("Arm", Vector3.new(h * 0.065, h * 0.065, h * 0.42), arm, S.Skin)
		p("Hand", Vector3.new(h * 0.09, h * 0.05, h * 0.12), arm * CFrame.new(0, -h * 0.01, -h * 0.25) * CFrame.Angles(math.rad(-25), 0, 0), S.Skin)
	end
end

-- 메시를 루트 위에 세움: 앞(두 팔을 뻗은 쪽)이 루트가 보는 쪽을 향하게 돌리고, 발밑 가운데를 루트에 맞춤.
-- 가져온 형식(OBJ·GLB·FBX)이나 모델의 기준축에 따라 방향이 달라지므로, 조각의 실제 위치로 앞을 알아냄:
-- 몸통(Body)에서 두 팔(ArmL·ArmR)의 가운데로 가는 쪽이 앞. 조각이 나뉘어 있지 않으면 MeshYaw 를 씀
local orientLogged = false
local function orient(mesh: Model, root: BasePart)
	local body = mesh:FindFirstChild("Body", true)
	local armL = mesh:FindFirstChild("ArmL", true)
	local armR = mesh:FindFirstChild("ArmR", true)
	local front: Vector3? = nil
	if body and armL and armR and body:IsA("BasePart") and armL:IsA("BasePart") and armR:IsA("BasePart") then
		local d = flat((armL.Position + armR.Position) / 2 - body.Position)
		local r = flat(armR.Position - armL.Position)
		if d.Magnitude > 1e-3 then
			d = d.Unit
			r -= d * r:Dot(d)
			-- 팔 가운데가 왼팔 쪽으로 조금 치우쳐 있어, 그만큼(메시에서 잰 값) 오른팔 쪽으로 돌려 바로잡음
			local trim = math.rad(S.MeshFrontTrim)
			front = if r.Magnitude > 1e-3 then (d * math.cos(trim) + r.Unit * math.sin(trim)).Unit else d
		end
	end
	if not front then
		front = flat((mesh:GetPivot() * CFrame.Angles(0, -math.rad(S.MeshYaw), 0)).LookVector)
		front = if front.Magnitude > 1e-3 then front.Unit else Vector3.zAxis
	end
	if not orientLogged then
		-- 방향이 틀어졌을 때 원인을 찾기 위한 기록 (서버 출력에 한 번)
		orientLogged = true
		local names = {}
		for _, d in mesh:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(names, `{d.Name}({math.round(d.Position.X * 10) / 10},{math.round(d.Position.Y * 10) / 10},{math.round(d.Position.Z * 10) / 10})`)
			end
		end
		local _, rot = mesh:GetPivot():ToOrientation()
		print(
			`[DeadLake] 원령 메시 방향: {if body and armL and armR then "조각 위치로 판정" else "조각 없음 → MeshYaw 사용"}, 앞=({math.round(
				front.X * 100
			) / 100},{math.round(front.Z * 100) / 100}), 기준축 회전={math.round(math.deg(rot))}도, 조각: {table.concat(names, " ")}`
		)
	end
	local look = flat(root.CFrame.LookVector)
	look = if look.Magnitude > 1e-3 then look.Unit else -Vector3.zAxis
	local turn = math.atan2(look.X, look.Z) - math.atan2(front.X, front.Z)
	mesh:PivotTo(CFrame.Angles(0, turn, 0) * mesh:GetPivot())
	-- 조각들의 실제 범위 (세계 좌표)
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, d in mesh:GetDescendants() do
		if d:IsA("BasePart") then
			local h = d.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local c = d.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
						lo = lo:Min(c)
						hi = hi:Max(c)
					end
				end
			end
		end
	end
	local p = root.Position
	mesh:PivotTo(mesh:GetPivot() + Vector3.new(p.X - (lo.X + hi.X) / 2, p.Y - lo.Y, p.Z - (lo.Z + hi.Z) / 2))
end

local function build(pos: Vector3, into: Instance?): Spirit?
	local parent = into or folder
	if not parent then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "Spirit"
	local root = Util.part({
		Name = "SpiritRoot",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(pos),
		Transparency = 1,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = root
	local mesh = Assets.spawn("Spirit", model, { Height = S.MeshHeight, CanCollide = false, CanQuery = false, Anchored = false, Massless = true })
	if mesh then
		-- 메시: 발밑을 루트에 맞추고 통째로 붙임
		orient(mesh, root)
		Assets.weldTo(mesh, root)
		-- 몸통·두 팔로 나뉜 메시면 팔은 어깨에 관절로 붙임 (클라이언트의 SpiritAnimator 가 번갈아 휘저음).
		-- 어깨 자리는 메시에 함께 들어 있는 작은 표시 조각(PivotL/PivotR)의 위치
		for _, side in { "L", "R" } do
			local arm = mesh:FindFirstChild("Arm" .. side, true)
			local pivot = mesh:FindFirstChild("Pivot" .. side, true)
			if pivot and pivot:IsA("BasePart") then
				pivot.Transparency = 1
			end
			if arm and arm:IsA("BasePart") and pivot and pivot:IsA("BasePart") then
				local weld = arm:FindFirstChildOfClass("WeldConstraint")
				if weld then
					weld:Destroy()
				end
				local at = CFrame.new(pivot.Position) * root.CFrame.Rotation
				local motor = Instance.new("Motor6D")
				motor.Name = "Shoulder" .. side
				motor.Part0 = root
				motor.Part1 = arm
				motor.C0 = root.CFrame:ToObjectSpace(at)
				motor.C1 = arm.CFrame:ToObjectSpace(at)
				motor.Parent = root
			end
		end
		for _, d in mesh:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
				d.CanTouch = false
				if S.MeshFlat then
					d.Color = S.MeshColor
					d.Material = Enum.Material.SmoothPlastic
					if d:IsA("MeshPart") then
						d.TextureID = ""
					end
					for _, c in d:GetChildren() do
						if c:IsA("SurfaceAppearance") or c:IsA("Decal") then
							c:Destroy()
						end
					end
				end
			end
		end
	else
		buildFallback(model, root)
	end
	-- 몸에서 번지는 차가운 빛 (어두운 데서도 다가오는 것이 보임)
	local light = Instance.new("PointLight")
	light.Color = S.Glow
	light.Range = S.GlowRange
	light.Brightness = S.GlowBrightness
	light.Shadows = false
	light.Parent = root
	setLook(model, 1)
	local seed = rng:NextNumber(0, 100)
	model:SetAttribute("Seed", seed)
	model.Parent = parent
	return {
		Model = model,
		Root = root,
		Pos = pos,
		Look = Vector3.zAxis,
		State = "Rising",
		Timer = 0,
		Target = nil,
		Slot = 0,
		Seed = seed,
		Height = if mesh then S.MeshHeight else S.Height,
		Mesh = mesh ~= nil,
		Ground = pos.Y,
		GroundAt = 0,
	}
end

local function fade(spirit: Spirit)
	if spirit.State ~= "Fading" then
		spirit.State = "Fading"
		spirit.Timer = 0
		spirit.Target = nil
	end
end

---------------------------------------------------------------- 사람 쪽
local function attached(player: Player): number
	local n = 0
	for _, spirit in spirits do
		if spirit.State == "Clinging" and spirit.Target == player then
			n += 1
		end
	end
	return n
end

local function publish(player: Player)
	local n = attached(player)
	if player:GetAttribute("SpiritCount") ~= n then
		player:SetAttribute("SpiritCount", n)
	end
	local slow = if n > 0 then math.max(0.2, 1 - S.SlowPer * n) else nil
	if player:GetAttribute("SpiritSlow") ~= slow then
		player:SetAttribute("SpiritSlow", slow)
		PlayerState.applySpeed(player)
	end
	if n == 0 then
		mash[player] = nil
		if player:GetAttribute("SpiritMash") ~= 0 then
			player:SetAttribute("SpiritMash", 0)
		end
	end
end

local function clearPlayer(player: Player)
	nextSpawn[player] = nil
	warned[player] = nil
	for _, spirit in spirits do
		if spirit.Target == player then
			fade(spirit)
		end
	end
	publish(player)
end

-- 원령들에게 끌려감: 그 자리에서 호수 쪽 땅속으로 빨려 들어감
local function take(player: Player, root: BasePart, hum: Humanoid)
	taking[player] = true
	PlayerState.setStatus(player, "Dead")
	Net.notifyAll(string.format("%s님이 원령들에게 끌려갔습니다...", player.DisplayName), 4)
	Util.playAt(root.Position, Config.Sounds.Scream, 0.9, 0.85)
	Util.playAt(root.Position, Config.Sounds.Grab, 1, 0.8)
	root.Anchored = true
	hum.PlatformStand = true
	local toLake = flat(M.LakeCenter - root.Position)
	local dir = if toLake.Magnitude > 1 then toLake.Unit else Vector3.zAxis
	local char = player.Character
	local tw = Util.tween(root, S.TakeTime, { CFrame = root.CFrame + dir * 7 - Vector3.new(0, 8, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tw.Completed:Connect(function()
		taking[player] = nil
		clearPlayer(player)
		if hum.Parent then
			hum.Health = 0
		end
		task.delay(0.6, function()
			if char and player.Character == char then
				char:Destroy()
			end
		end)
	end)
	ctx.onTaken(player)
end

-- 달아나는 사람 둘레의 땅에서 하나 솟음. 주로 가는 길 앞쪽에서 나와 길을 막음
local function spawnNear(player: Player, root: BasePart)
	local toGate = flat(M.GatePosition - root.Position)
	local ahead = if toGate.Magnitude > 1 then toGate.Unit else Vector3.zAxis
	local angle = if rng:NextNumber() < S.AheadChance then rng:NextNumber(-S.AheadSpread, S.AheadSpread) else rng:NextNumber(-180, 180)
	local dir = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(ahead)
	local at = root.Position + dir * rng:NextNumber(S.SpawnRange[1], S.SpawnRange[2])
	-- 분지 밖(절벽 너머)에서는 나오지 않음
	local fromCenter = flat(at - M.LakeCenter)
	if fromCenter.Magnitude > M.RidgeRadius - 6 then
		at = M.LakeCenter + fromCenter.Unit * (M.RidgeRadius - 6)
	end
	local spirit = build(Vector3.new(at.X, groundY(at.X, at.Z), at.Z))
	if spirit then
		spirit.Target = player
		spirit.Look = flat(root.Position - at).Unit
		table.insert(spirits, spirit)
	end
end

local function place(spirit: Spirit, y: number, pitch: number, roll: number?)
	local look = if spirit.Look.Magnitude > 0.1 then spirit.Look.Unit else Vector3.zAxis
	local at = Vector3.new(spirit.Pos.X, y, spirit.Pos.Z)
	spirit.Root.CFrame = CFrame.lookAt(at, at + look) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll or 0))
end

-- 메시 원령이 기는 자세: 앞으로 기울여 손을 땅에 대고, 박자에 맞춰 뒤뚱거리며 내려앉음. beat = 끌어당기기 박자의 위상 (0~1)
local function placeCrawl(spirit: Spirit, groundY0: number, beat: number, strength: number)
	local pull = math.sin(beat * math.pi * 2)
	local side = math.sin(beat * math.pi) -- 한 번은 왼쪽, 한 번은 오른쪽 (두 박자에 한 바퀴. 팔 동작과 같은 박자)
	place(
		spirit,
		groundY0 + spirit.Height * S.CrawlLift - math.max(0, pull) * S.CrawlDip * strength,
		-S.CrawlPitch - pull * 4 * strength,
		side * S.CrawlRoll * strength
	)
end

local function count(player: Player): number
	local n = 0
	for _, spirit in spirits do
		if spirit.Target == player and spirit.State ~= "Fading" then
			n += 1
		end
	end
	return n
end

function SpiritSystem.update(dt: number)
	local start = gs:GetAttribute("SpiritStart") :: number?
	if not S.Enabled or not start then
		if folder then
			folder:Destroy()
			folder = nil
			table.clear(spirits)
			for _, player in Players:GetPlayers() do
				nextSpawn[player] = nil
				warned[player] = nil
				publish(player)
			end
		end
		return
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "Spirits"
		f.Parent = workspace
		folder = f
	end
	local now = workspace:GetServerTimeNow()
	local t = now - start
	-- 시간이 갈수록 더 자주, 더 많이, 더 빨리
	local stage = math.max(0, t - S.Delay)
	local every = math.max(S.SpawnMin, S.SpawnEvery - stage * S.SpawnFaster)
	local cap = math.min(S.MaxPerPlayer, S.StartPerPlayer + math.floor(stage / S.MoreEvery))
	local speed = math.min(S.SpeedMax, S.Speed + stage * S.SpeedGrow)

	local clock = os.clock()
	for _, player in Players:GetPlayers() do
		local root, hum = PlayerState.getRoot(player)
		if not root or not hum or not PlayerState.isAlive(player) or PlayerState.isAdmin(player) or taking[player] then
			if not taking[player] then
				clearPlayer(player)
			end
			continue
		end
		if t >= S.Delay and #spirits < S.MaxTotal and count(player) < cap and clock >= (nextSpawn[player] or 0) then
			-- 첫 무리는 한꺼번에
			local burst = if nextSpawn[player] then 1 else S.StartPerPlayer
			for _ = 1, burst do
				spawnNear(player, root)
			end
			nextSpawn[player] = clock + every
		end
	end

	for i = #spirits, 1, -1 do
		local spirit = spirits[i]
		spirit.Timer += dt
		local bob = math.sin(now * 2.2 + spirit.Seed) * 0.25
		if spirit.State == "Rising" then
			-- 땅속에서 서서히 솟음
			local a = math.clamp(spirit.Timer / S.RiseTime, 0, 1)
			setLook(spirit.Model, 1 - (1 - S.Transparency) * a)
			if spirit.Mesh then
				-- 땅을 헤집고 기어 나옴
				placeCrawl(spirit, spirit.Pos.Y - spirit.Height * (1 - a) * 0.9, now / S.CrawlBeat + spirit.Seed, a)
			else
				place(spirit, spirit.Pos.Y - spirit.Height * (1 - a) * 0.8, 0)
			end
			if a >= 1 then
				spirit.State = "Chasing"
				spirit.Timer = 0
			end
		elseif spirit.State == "Chasing" then
			local target = spirit.Target
			local root = target and PlayerState.getRoot(target)
			if not target or not root or not PlayerState.isAlive(target) or spirit.Timer > S.Lifetime then
				fade(spirit)
			else
				local to = flat(root.Position - spirit.Pos)
				local d = to.Magnitude
				-- 메시 원령은 팔로 몸을 끌어당기듯: 확 나아갔다 멈칫하기를 되풀이 (평균 속도는 같음)
				local beat = now / S.CrawlBeat + spirit.Seed -- 클라이언트의 팔 동작과 같은 박자 (서버 시각 기준)
				local pace = if spirit.Mesh then 1 + S.CrawlSurge * math.sin(beat * math.pi * 2) else 1
				if d > 0.05 then
					local dir = to.Unit
					spirit.Look = spirit.Look:Lerp(dir, math.min(1, dt * 5))
					local step = math.min(d, speed * pace * dt)
					local nx, nz = spirit.Pos.X + dir.X * step, spirit.Pos.Z + dir.Z * step
					if now - spirit.GroundAt > 0.12 then
						spirit.Ground = groundY(nx, nz)
						spirit.GroundAt = now
					end
					local ny = spirit.Pos.Y + math.clamp(spirit.Ground - spirit.Pos.Y, -dt * 16, dt * 16)
					spirit.Pos = Vector3.new(nx, ny, nz)
				end
				if spirit.Mesh then
					placeCrawl(spirit, spirit.Pos.Y, beat, 1)
				else
					place(spirit, spirit.Pos.Y + S.Hover + bob, -8)
				end
				if d <= S.AttachRange and math.abs(root.Position.Y - 3 - spirit.Pos.Y) < 9 then
					-- 달라붙음
					local n = attached(target)
					spirit.State = "Clinging"
					spirit.Model:SetAttribute("Cling", true)
					spirit.Timer = 0
					spirit.Slot = n
					publish(target)
					Util.playAt(root.Position, Config.Sounds.Grab, 0.55, 1.25)
					if not warned[target] then
						warned[target] = true
						Net.notify(target, "원령이 달라붙었다! 연타해서 떼어내라. 다섯이 붙으면 끌려간다!", 5)
					end
				end
			end
		elseif spirit.State == "Clinging" then
			local target = spirit.Target
			local root, hum = nil, nil
			if target then
				root, hum = PlayerState.getRoot(target)
			end
			if not target or not root or not hum or not PlayerState.isAlive(target) then
				fade(spirit)
				if target then
					publish(target)
				end
			else
				-- 등 뒤와 양옆에 매달려 끌려감
				local a = math.rad(180 + (spirit.Slot - (S.MaxAttached - 1) / 2) * 52)
				local off = root.CFrame:VectorToWorldSpace(Vector3.new(math.sin(a), 0, -math.cos(a)))
					* (if spirit.Mesh then S.MeshClingDistance else S.ClingDistance)
				local feet = root.Position - Vector3.new(0, 3, 0)
				spirit.Pos = feet + off
				spirit.Look = flat(root.Position - spirit.Pos)
				if spirit.Mesh then
					-- 땅에 엎드린 채 두 손으로 다리를 붙들고 버둥거림
					placeCrawl(spirit, feet.Y, (now / S.CrawlBeat + spirit.Seed) * 1.7, 0.6)
				else
					place(spirit, feet.Y - spirit.Height * S.ClingSink + bob * 0.4, -22)
				end
				if attached(target) >= S.MaxAttached and not taking[target] then
					take(target, root, hum)
				end
			end
		else
			-- 스러짐
			local a = math.clamp(spirit.Timer / S.FadeTime, 0, 1)
			setLook(spirit.Model, S.Transparency + (1 - S.Transparency) * a)
			-- 메시 원령은 땅속으로 가라앉으며, 임시 모습은 떠오르며 스러짐
			spirit.Root.CFrame += Vector3.new(0, if spirit.Mesh then -dt * 3 else dt * 2.5, 0)
			if a >= 1 then
				spirit.Model:Destroy()
				table.remove(spirits, i)
			end
		end
	end
end

-- 랜턴을 켰을 때 코앞에 나타나는 원령(LanternScare)용 본보기: 한 번 만들어 ReplicatedStorage 에 두면 각자의 화면에서 복제해 씀
function SpiritSystem.makeTemplate()
	local dl = ReplicatedStorage.DeadLake
	if dl:FindFirstChild("SpiritFlash") then
		return
	end
	local spirit = build(Vector3.zero, dl)
	if spirit then
		spirit.Model.Name = "SpiritFlash"
		spirit.Model:SetAttribute("Height", spirit.Height)
		setLook(spirit.Model, S.Transparency)
	end
end

function SpiritSystem.init(context: typeof(ctx))
	ctx = context
	SpiritSystem.makeTemplate()
	-- 붙은 원령 떼어내기: MashPer 번 누를 때마다 한 마리
	Net.on("SpiritMash", function(player)
		if not PlayerState.isAlive(player) or taking[player] or attached(player) == 0 then
			return
		end
		local clock = os.clock()
		if clock - (lastMash[player] or 0) < 0.06 then
			return
		end
		lastMash[player] = clock
		local n = (mash[player] or 0) + 1
		if n >= S.MashPer then
			n = 0
			-- 가장 나중에 붙은 것부터 떨어져 나감
			local last: Spirit? = nil
			for _, spirit in spirits do
				if spirit.State == "Clinging" and spirit.Target == player and (not last or spirit.Slot > last.Slot) then
					last = spirit
				end
			end
			if last then
				fade(last)
				Util.playAt(last.Root.Position, Config.Sounds.Splash, 0.35, 1.5)
			end
		end
		mash[player] = n
		publish(player)
		if attached(player) > 0 then
			player:SetAttribute("SpiritMash", n)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		clearPlayer(player)
		mash[player] = nil
		lastMash[player] = nil
		taking[player] = nil
	end)
end

return SpiritSystem
