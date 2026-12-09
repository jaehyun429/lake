--!strict
-- 살목지(Dead Lake) 설정값. 밸런스 조정은 여기서만 하세요.
-- 컨셉: 1인칭. 랜턴을 켜면 덫이 보이지만 귀신에게 발각된다. 호수에서 물을 길어 제단을 채우면 귀신이 봉인되고 출구가 열린다.

local Config = {}

-- 진행: 라운드·대기·제한시간 없음. 들어오면 바로 캠프에서 시작, 호수 주변 항아리 3개를 채우면 귀신 봉인 → 문 열림 → 탈출.
Config.Round = {
	EscapeTime = 90, -- 봉인 후 문이 열려 있는 시간. 0 이면 제한 없음
	EndingTime = 8, -- 실패했을 때 결과 화면 시간 (초). 지나면 맵을 되돌리고 전원 캠프에서 다시 시작
	WinEndingTime = 20, -- 탈출에 성공했을 때 결과 화면 시간 (초). 후일담 쪽지를 읽을 시간
	MinPlayers = 1,
	StartAtLake = true, -- 게임을 호숫가(낡은 선착장 앞)에서 시작. false 면 캠프 모닥불 옆
	StartGrace = 10, -- 시작(합류) 후 이 시간 동안은 귀신이 그 사람을 알아채지 못함 (초). 0 이면 끔
	StartClearRadius = 26, -- 시작 지점 둘레 이 거리 안에는 덫을 놓지 않음 (시작하자마자 밟지 않게)
	FirstNoteAuto = true, -- true: 첫 쪽지는 찾지 않아도 처음부터 가진 것으로 치고(1/5 에서 시작) 시작하자마자 화면에 펼쳐 보여 줌. 나머지 4장만 찾으면 됨. false: 전처럼 출발 자리 앞에 놓임
	FirstNoteDelay = 2.5, -- 시작하고 몇 초 뒤에 첫 쪽지를 펼치는지
	FirstNoteHold = 40, -- 첫 쪽지를 읽는 동안 안내 문구를 미뤄 두는 시간의 한도 (초). 쪽지를 닫으면 바로 풀려 차례로 뜸
	FirstNoteAhead = 5, -- 첫 쪽지를 출발 자리에서 호수 쪽으로 얼마나 앞에 두는지 (스터드). 걸어 나가는 길 한가운데
	StartDistance = 9, -- 호숫가에서 시작할 때 물가 모래밭 끝에서 얼마나 떨어져 서는지
	BucketsPerJar = 3, -- 항아리 하나를 채우는 데 필요한 양동이 수
}

-- 로비: 공개 서버는 로비 역할만 함. 캠프 모닥불 둘레의 방(멍석)에 올라선 사람들이 한 팀이 되어,
-- 초읽기 뒤 그 팀만의 전용 서버로 이동해 게임을 시작함. 판이 끝나면 로비 서버로 돌아옴.
-- (Studio 테스트나 서버 이동 실패 시에는 이동 없이 그 서버에서 바로 시작)
Config.Lobby = {
	Enabled = true, -- false 면 방에 모이지 않고 들어오는 대로 바로 시작 (빠른 테스트용)
	Rooms = 4, -- 방 수 (최대 4). 캠프 양옆에 둘씩
	MaxPlayers = 4, -- 방장이 고를 수 있는 최대 인원
	Countdown = 5, -- 정한 인원이 다 모인 뒤 출발까지 (초)
	RoomSize = 12, -- 방 한 변 길이 (스터드)
	IntroTime = 6.5, -- 처음 들어왔을 때 호수를 비추며 제목을 띄워 두는 시간 (초). 그동안 조명이 다 켜짐. 0 이면 끔
	IntroText = "살 목 지",
	BoundaryRadius = 46, -- 로비에서 돌아다닐 수 있는 범위 (캠프 중심에서). 금줄 울타리 밖(호수 쪽)으로는 못 나감
	LampBrightness = 3, -- 방마다 위에 매단 등의 밝기 (로비에서는 랜턴을 주지 않음)
	LampRange = 26, -- 등 빛이 닿는 거리
	ArriveTimeout = 12, -- 전용 서버에서 팀원이 다 도착하기를 기다리는 최대 시간 (초)
	HintText = "캠프 양옆의 방(1~4번)에 들어가세요. 먼저 들어간 사람이 인원을 정합니다",
	-- 로비 캠프에 세운 나무 게시판. 마지막 단계는 일부러 적지 않고 암시만 함 (쪽지를 읽으며 알아내게)
	Guide = {
		Offset = Vector3.new(10, 0, -17), -- 캠프 중심에서 표지판까지 (모닥불 쪽을 바라봄). 등불 기둥이 (-12,-10) 에 있으니 피할 것
		Title = "살목지에서 살아 나가는 법",
		Lines = {
			"물가의 푸르게 빛나는 자리에서 물을 길어, 사당의 항아리 세 개를 채울 것.",
			"랜턴을 켜면 덫이 보이지만, 그 여자가 곧바로 찾아온다.",
			"쫓기면 랜턴을 끄고 달려라. 발목을 잡히면 스페이스바 연타.",
			"길가의 나무 상자에 숨을 수 있다. 다만 그 여자가 보는 앞에서 숨으면 상자를 뜯고 끌어낸다.",
		},
		Hint = "항아리를 다 채워도 끝이 아니다.\n그 다음은... 떨어진 쪽지들을 읽어라.", -- 누군가 붉은 글씨로 덧써 놓은 말
	},
	-- 표지판 뒷면: 만든 사람들. 대문 모델(CC BY 4.0)은 만든 사람을 밝혀야 하므로 그 줄은 지우지 말 것
	Credits = {
		Title = "만든 사람들",
		Lines = {
			"살목지 팀",
			"대문 모델: HoangHiepVu (CC BY 4.0)",
		},
	},
}

-- 명예의 전당: 가장 빨리 탈출한 사람들 (난이도별). 로비에 나무판으로 세움
Config.Hall = {
	Enabled = true,
	Offset = Vector3.new(-11, 0, 17), -- 캠프 중심에서 판까지 (모닥불 쪽을 바라봄). 문으로 가는 길(x=0) 옆
	Title = "명예의 전당",
	Sub = "가장 빨리 탈출한 사람들",
	Rows = 8, -- 나무판에 난이도마다 적는 줄 수
	LookupsPerRefresh = 12, -- 한 번 갱신할 때 난이도마다 새로 읽는 팀 명단 수의 한도 (저장소 요청 한도를 넘지 않게)
	MergeRuns = true, -- true: 같은 판은 한 줄로 묶어 팀원을 나란히 적음. 팀의 시간은 가장 먼저 탈출한 사람의 시간이고 팀원 모두 그 시간으로 올라감. false: 사람마다 한 줄씩
	TeamSettleTime = 900, -- 기록이 올라온 뒤 이 시간(초) 동안은 팀 명단을 다시 읽음 (팀원이 뒤이어 탈출하면 명단이 늘어나므로)
	DetailRows = 20, -- 자세히 보기 창에 난이도마다 보여 주는 줄 수
	Refresh = 60, -- 판을 다시 읽어 오는 간격 (초)
	MinTime = 60, -- 이보다 빠른 기록은 올리지 않음 (초). 비정상 기록 방지
}

-- 난이도: 방장이 인원과 함께 고름. 기본 수치(아래 Ghost·Awareness·Round·Traps)에 곱하거나 바꿔 끼움
Config.Difficulty = {
	Default = "Normal",
	Order = { "Easy", "Normal", "Hard" },
	Levels = {
		Easy = {
			Name = "쉬움",
			GhostSpeed = 0.96, -- 귀신 추격 속도 배율 (기본 17 에 곱함. 걷기 14, 달리기 21)
			Awareness = 0.75, -- 발각 게이지가 차는 속도 배율
			Lives = 3, -- 스스로 뿌리칠 수 있는 횟수
			Mash = 8, -- 뿌리치는 데 필요한 연타 수
			GrabTime = 5, -- 붙잡힌 뒤 끌려가기까지 (초)
			BucketsPerJar = 2, -- 항아리 하나에 필요한 양동이 수
			Traps = 0.7, -- 덫 개수 배율
			HideRange = 12, -- 상자에 숨는 순간 귀신이 이 거리 안에 있으면 들킴 (스터드). 귀신이 빠른 난이도일수록 달려서 벌릴 수 있는 거리가 짧으므로 작게
		},
		Normal = { Name = "중간", GhostSpeed = 1.06, Awareness = 1, Lives = 2, Mash = 10, GrabTime = 4, BucketsPerJar = 3, Traps = 1, HideRange = 12 },
		Hard = { Name = "어려움", GhostSpeed = 1.15, Awareness = 1.35, Lives = 2, Mash = 13, GrabTime = 3.5, BucketsPerJar = 3, Traps = 1.4, HideRange = 8 },
	},
}

Config.Player = {
	WalkSpeed = 14,
	SprintSpeed = 21,
	CarrySpeedMult = 0.7, -- 양동이 들면 70%
	TrapSlowTime = 3.0, -- 덫 밟은 뒤 발이 묶이는 시간(초)
	SprintStaminaTime = 4.5, -- 쉬지 않고 달릴 수 있는 시간(초)
	SprintRegenTime = 7.0, -- 0 에서 가득 차는 데 걸리는 시간(초)
	SprintMinToStart = 0.25, -- 바닥난 뒤 다시 달리려면 이만큼(비율) 회복돼야 함
}

-- 랜턴 (F 로 켜고 끄기)
Config.Lantern = {
	Size = 0.6, -- 손에 든 랜턴의 크기 (1 = 원래 크기). 1인칭 화면을 너무 가려서 줄임
	-- 앞쪽 원뿔 빛 (공포게임 손전등 구도: 화면 가운데 동그라미만 밝음). 카메라 방향을 따라감
	Range = 48, -- 앞으로 뻗는 거리 (덫이 보이는 거리)
	Angle = 66, -- 원뿔 각도(도). 작을수록 동그라미가 좁음
	Brightness = 4.5,
	-- 발밑 약한 빛 (켰을 때만). 0 이면 앞쪽만 보임
	NearRange = 12,
	NearBrightness = 0.9,
	OffGlow = 0.0, -- 껐을 때 빛 (0 = 완전 암흑)
	StartOn = false,
	ScreenVignette = 0.2, -- 켰을 때 화면 가장자리 어둡기(0~1). 가운데 동그라미 느낌
}

-- 물 긷기
Config.Fill = {
	Time = 6,
	MoveTolerance = 4,
	Range = 9,
	DecayPerSecond = 0.05,
	NoiseTime = 2.5, -- 이만큼(초) 계속 길으면 귀신이 물소리를 듣고 그 물가로 살피러 옴 (아주 크게 하면 사실상 꺼짐)
	ThoughtRange = 13, -- 물 긷는 자리에 이만큼 가까이 가면 "여기에선 물을 떠도 될 것 같다..." 가 뜸 (스터드)
	SpotSize = 2.8, -- 물 긷는 자리(둥근 물웅덩이)의 지름 (스터드)
	SpotLight = 0.25, -- 그 자리에서 번지는 푸른 빛 세기 (은은하게)
	SpotRange = 9, -- 그 빛이 닿는 거리
	RippleTime = 2.6, -- 물결 고리 하나가 가운데서 가장자리까지 퍼지는 시간 (초)
	SplashEvery = 1.1, -- 긷는 동안 첨벙 소리가 나는 간격 (초)
}

-- 발각(Awareness): 귀신이 플레이어를 알아채는 정도 0~1. 1이 되면 사냥 시작.
Config.Awareness = {
	LanternRate = 0.35, -- 랜턴 켠 채로 귀신 가시 범위 안에 있을 때 초당 증가 (거리 보정)
	LanternNear = 40, -- 이 거리 안이면 100% 속도
	LanternFar = 170, -- 이 거리 밖이면 랜턴을 켜도 안 보임
	SprintRate = 0.5, -- 랜턴 꺼도 달리면 소음: 이 거리 안이면 증가
	SprintRange = 32,
	FillRate = 0.06, -- 물 긷는 소리
	FillRange = 110,
	SwimRate = 0.3, -- 물에 들어가면
	SwimRange = 70,
	DecayPerSecond = 0.15,
}

-- 귀신 (사냥꾼)
Config.Ghost = {
	HuntSpeed = 17, -- 걷기(14)보다 빠르고 달리기(21)보다 느림. 양동이 들면 못 도망침 → 버려야 함
	ReturnSpeed = 11,
	SearchTime = 6, -- 마지막 목격 지점에서 두리번거리는 시간
	InvestigateSpeed = 9, -- 물소리를 듣고 살피러 갈 때 속도 (걷기 14 보다 느림: 다 긷고 자리를 뜰 시간은 있음)
	GiveUpTime = 5, -- 안전지대 앞에서 기다리다 포기하는 시간
	CatchRange = 4.5,
	HearRange = 22, -- 랜턴 꺼도 이 거리 안이면 들킴 (숨소리·발소리). 물 긷고 랜턴만 끄고 서 있어도 코앞이면 알아챔
	SeeRange = 120, -- 사냥 중 랜턴 켠 플레이어를 보는 거리
	TrackRange = 34, -- 쫓는 중에는 랜턴을 꺼도 이 거리 안이면 계속 쫓아옴. 따돌리려면 랜턴을 끄고 이보다 멀어져야 함 (0 이면 끔)
	StunTime = 4, -- 뿌리쳤을 때 귀신이 쓰러져 있는 시간
	KnockbackSpeed = 22, -- 뿌리쳐진 순간 뒤로 튕겨나가는 속도 (스터드/초, 점점 줄어듦)
	KnockbackTime = 0.45, -- 튕겨나가는 시간. 거리 ≈ 속도 × 시간 ÷ 2
	GrabEscapeTime = 4,
	MashRequired = 10,
	Lives = 2, -- 한 판에 스스로 뿌리칠 수 있는 횟수. 다 쓰면 붙잡혔을 때 팀원 구조만 가능 (팀원 구조는 횟수를 안 씀)
	RescueHoldTime = 0.6, -- 팀원이 구조하려고 E 를 누르고 있어야 하는 시간 (초)
	RescuePauseMax = 2, -- 구조하려고 누르는 동안 끌려가는 시간이 멈추는데, 한 번 붙잡힐 때 멈출 수 있는 시간의 한도 (초). 눌렀다 뗐다 하며 귀신을 묶어 두지 못하게
	RescueMax = 2, -- 한 사람이 한 판에 구조받을 수 있는 횟수. 다 쓰면 붙잡혀도 팀원이 구조할 수 없음 (0 이면 제한 없음)
	RescueRange = 14, -- 구조할 수 있는 거리 (스터드)
	NoLivesExtraTime = 3, -- 부적을 다 써서 스스로 못 뿌리치는 사람은 끌려가기까지 이만큼(초) 더 버팀 (팀원이 올 시간)
	ImmunityAfterEscape = 6,
	DragTime = 3,
	-- 들키기 전: 물 위를 천천히 걸어 호수 가운데 둘레를 계속 돎
	LurkRadius = 32, -- 호수 중심에서 도는 원의 반지름 (호수 반지름 92, 가운데 섬 10)
	LurkSpeed = 2.4, -- 걷는 속도 (스터드/초). 한 바퀴 ≈ 2π × 반지름 ÷ 속도 초
	LurkHeight = -0.4, -- 발 높이 (수면 기준). 0 이면 수면 바로 위, 음수면 그만큼 잠김
	SubmergeMin = 25,
	SubmergeMax = 50,
}

-- 마지막 단계: 항아리를 다 채우면 귀신이 느려짐 → 서쪽 돌탑 둘레를 파서 배냇저고리를 찾으면 귀신이 폭주 →
-- 호수 가운데 버드나무 뿌리에 묶으면 봉인
Config.Relic = {
	CalmSpeedMult = 0.55, -- 항아리를 다 채운 뒤 귀신 속도 배율 (느려짐)
	FrenzySpeedMult = 1.07, -- 배냇저고리를 찾은 뒤 귀신 속도 배율. 랜턴을 꺼도 쫓아옴
	DigSpots = 5, -- 돌탑 둘레 흙무더기 수 (그중 하나에 묻혀 있음)
	DigRadius = { 8, 13 }, -- 돌탑 중심에서 흙무더기까지 거리 범위
	DigTime = 3, -- 한 곳을 파는 시간 (초, 누르고 있기)
	TieTime = 2.5, -- 뿌리에 묶는 시간 (초, 누르고 있기)
	TieRange = 14, -- 버드나무에서 이 거리 안이면 묶을 수 있음
	-- 다음 할 일은 쪽지에 적혀 있음. 그 쪽지를 읽은 팀은 HintDelay 뒤 바로 안내가 뜨고,
	-- 안 읽은 팀은 HalfHintTime 뒤 흐릿한 힌트 → 다시 그만큼 뒤 직접 안내 (기다리는 중에 읽으면 바로 뜸)
	HintDelay = 6,
	DigNote = 4, -- "옷을 돌탑 밑에 묻었다"가 적힌 쪽지 번호
	DigHalfHintTime = 40,
	FrenzyRemind = 18, -- 폭주 중 "버드나무에 저고리를 묶어야 한다"는 알림을 되풀이하는 간격 (초)
}

-- 처음 시작할 때 차례로 뜨는 안내. Time = 시작 후 몇 초에 뜨는지
Config.Tutorial = {
	{
		Time = 11,
		Text = "물은 아무 데서나 뜰 수 없습니다. 호수 둘레에 푸르게 빛나는 자리가 다섯 곳 있습니다. 거기서 [E] 를 누르고 가만히 서 있으면 양동이가 찹니다.",
	},
	{
		Time = 19,
		Text = "찬 양동이를 사당의 항아리 앞으로 가져가 [E] 를 길게 눌러 부으세요. 항아리 하나를 채우려면 여러 번 날라야 합니다.",
	},
	{ Time = 27, Text = "곳곳에 낡은 쪽지가 떨어져 있습니다. 랜턴을 켜고 읽으면 이 호수의 사연을 알 수 있습니다." },
	{ Time = 35, Text = "발목을 잡히면 스페이스바를 연타해 뿌리치세요. 스스로 뿌리칠 수 있는 횟수는 정해져 있습니다." },
	{
		Time = 43,
		Text = "귀신이 쫓아오면 랜턴을 끄는 것만으로는 숨을 수 없습니다. 랜턴을 끄고 달려서 멀리 떨어져야 놓칩니다.",
	},
	{
		Time = 51,
		Text = "길가의 나무 상자에 숨을 수 있습니다. 하지만 귀신이 보는 앞에서 숨으면 상자를 뜯고 끌어냅니다. 따돌린 뒤에 숨으세요.",
	},
}

-- 덫 (매 라운드 위치 랜덤)
Config.Traps = {
	Base = 12, -- 개수 = Base + PerPlayer * 인원
	PerPlayer = 3,
	PathSpread = 5, -- 길 중심선에서 좌우 퍼짐
	MinSpacing = 9,
	RearmTime = 40, -- 다시 벌어지기까지
	Visible = true, -- false 면 완전 투명 (아예 안 보임)
	LanternOnly = true, -- true: 내 랜턴 빛이 닿는 동안에만 황금빛으로 빛남 (랜턴을 끄거나 다른 곳을 비추면 다시 어두워짐). false: 항상 빛남
	Glow = 0.8, -- 황금빛 세기 (0 이면 빛 없음)
	GlowRange = 7, -- 그 빛이 닿는 거리
	Sparkle = 9, -- 초당 반짝이 불티 수 (0 이면 끔)
}

Config.Map = {
	LakeCenter = Vector3.new(0, 0, 0),
	LakeRadius = 92,
	WaterLevel = -2,
	BeachWidth = 12, -- 물가 완만한 모래 경사 폭 (호수 밖)
	CampCenter = Vector3.new(0, 0, 150), -- 출발점·안전지대·출구
	SafeRadius = 28,
	SafeTime = 0, -- 모닥불이 한 사람을 지켜 주는 시간 (초). 0 = 보호 없음: 귀신이 캠프 안까지 쫓아와 잡음. 25 처럼 넣으면 그 시간 동안만 지켜 줌 (머무는 동안 줄어듦)
	SafeRecharge = 75, -- 캠프를 떠나 있을 때, 다 쓴 시간이 가득 다시 차는 데 걸리는 시간 (초)
	SafeWarnTime = 8, -- 남은 시간이 이만큼이면 미리 알림 (초)
	GatePosition = Vector3.new(0, 0, 195),
	RidgeRadius = 204, -- 호수 분지를 두른 바위 절벽의 안쪽 반지름 (호수 중심에서). 이 밖으로는 못 나가고 출구 문으로만 나감
	GateSign = "살 목 지", -- 출구 문 현판 글씨
	GateOpenTime = 3.5, -- 문짝이 열리는 데 걸리는 시간 (초)
	TalismanText = "殺木池", -- 출구 문 기둥과 로비 방 기둥에 붙인 부적의 붉은 한자 (세로로 한 자씩)
	GateLampBrightness = 0.35, -- 출구 문에 건 등의 밝기 (0 이면 꺼짐)
	GateLampRange = 15, -- 그 빛이 닿는 거리
	-- 채워야 하는 항아리(사당) 3곳. 호수 주변에 흩어져 있고 길로 이어짐. 전부 채우면 봉인.
	-- Kind: Altar(돌 제단상·비석·금줄 기둥·석등) / Cairn(돌탑 여러 개·천 장대) / Ruin(기와지붕 반쯤 내려앉은 사당)
	Shrines = {
		{ Name = "건너편 제단", Position = Vector3.new(0, 0, -168), Kind = "Altar" },
		{ Name = "서쪽 돌탑", Position = Vector3.new(-160, 0, -40), Kind = "Cairn" },
		{ Name = "동쪽 무너진 사당", Position = Vector3.new(160, 0, 10), Kind = "Ruin" },
	},
	-- 물을 뜰 수 있는 지점 5곳. FillMult: 긷는 속도 (선착장은 귀신 코앞이라 빠름). Direction: 호수 중심에서 본 방향
	-- Kind: Pier(선착장) / Reeds(갈대밭) / Rocks(바위) / Boat(가라앉은 나룻배) / Log(물로 쓰러진 고목). 줄을 지우면 그 물가가 없어짐
	Stations = {
		{ Name = "낡은 선착장", Kind = "Pier", Direction = Vector3.new(0, 0, 1), FillMult = 1.4 },
		{ Name = "갈대밭 물가", Kind = "Reeds", Direction = Vector3.new(-0.8, 0, 0.6), FillMult = 1.0 },
		{ Name = "검은 바위", Kind = "Rocks", Direction = Vector3.new(0.95, 0, -0.31), FillMult = 0.9 },
		{ Name = "가라앉은 나룻배", Kind = "Boat", Direction = Vector3.new(-0.71, 0, -0.71), FillMult = 1.0 }, -- 호수 건너편 서쪽 (서쪽 돌탑과 건너편 제단 사이)
		{ Name = "쓰러진 고목", Kind = "Log", Direction = Vector3.new(0.57, 0, -0.82), FillMult = 1.0 }, -- 호수 건너편 동쪽 (건너편 제단과 동쪽 사당 사이)
	},
}

-- 숨는 나무 상자(관처럼 낮고 긴 궤짝): 앞의 단추로 들어가 누워 숨음 (한 상자에 한 명). 숨어 있으면 귀신이 코앞에 와도 모르지만,
-- 귀신이 보는 앞에서 숨으면 틈으로 얼굴을 들이밀고 뚜껑을 뜯어내 끌어냄. 안에서 랜턴을 켜 두어도 들킴. 부서진 상자는 그 판에 다시 못 씀.
Config.Hut = {
	-- Position = 상자 자리, Face = 앞판이 향하는 쪽 (길을 바라보게). 길에서 조금 벗어난 곳
	Sites = {
		{ Position = Vector3.new(-62, 0, 116), Face = Vector3.new(0.72, 0, -0.7) }, -- 캠프와 갈대밭 물가 사이
		{ Position = Vector3.new(42, 0, 100), Face = Vector3.new(-1, 0, 0.2) }, -- 캠프와 검은 바위 사이
		{ Position = Vector3.new(-133, 0, 19), Face = Vector3.new(0.8, 0, -0.59) }, -- 갈대밭 물가와 서쪽 돌탑 사이
		{ Position = Vector3.new(-92, 0, -120), Face = Vector3.new(0.61, 0, 0.79) }, -- 서쪽 돌탑과 건너편 제단 사이
		{ Position = Vector3.new(94, 0, -93), Face = Vector3.new(-0.71, 0, 0.7) }, -- 건너편 제단과 동쪽 사당 사이
		{ Position = Vector3.new(138, 0, -22), Face = Vector3.new(-0.58, 0, 0.81) }, -- 검은 바위와 동쪽 사당 사이
	},
	-- 관처럼 낮고 옆으로 긴 상자. 평소에는 닫혀 있고, 사람이 누워 숨으면 뚜껑이 살짝 들려 그 틈으로 밖을 봄
	Width = 11, -- 상자 길이 (스터드)
	Depth = 5.4, -- 앞뒤 폭
	Height = 4.4, -- 옆판·뒤판 높이
	FrontHeight = 3.3, -- 앞판 높이. 이 위부터 뚜껑까지가 틈
	BedHeight = 1.9, -- 안쪽 바닥 높이. 누운 사람의 눈이 틈 가까이 오게 돋움 (틈이 눈보다 너무 위면 키움)
	LidTilt = 22, -- 숨은 사람 자신의 화면에서 뚜껑 앞쪽이 들리는 각도 (도). 클수록 내다보는 틈이 넓음
	LidTiltOutside = 4, -- 밖에서 보는 사람들에게 보이는 각도: 아주 살짝만 들림 (누가 숨었는지 티가 덜 남). 비어 있을 때는 닫혀 있음
	FaceDistance = 0.9, -- 귀신 얼굴이 앞판에서 떨어진 거리. 얼굴이 상자를 뚫고 들어오면 키우고, 멀면 줄임
	BareRadius = 14, -- 상자 둘레(앞쪽으로 치우침) 이만큼은 풀잎이 안 나는 맨땅으로 바꿈. 0 이면 안 바꿈
	HideGrass = true, -- 숨어 있는 동안 내 화면에서만 풀(Assets/Grass 로 심은 것)을 안 보이게 함
	Clear = 10, -- 상자 둘레 이 거리 안에는 나무·풀을 심지 않음
	PromptRange = 10, -- 숨기/나가기 단추가 뜨는 거리
	-- 어두워서 상자를 못 찾는 일이 없게: 상자 앞 위쪽에 보이지 않는 희미한 빛을 두고, 널 색도 조금 밝게
	GlowBrightness = 0.55, -- 그 빛의 밝기 (0 이면 끔)
	GlowRange = 16, -- 빛이 닿는 거리
	GlowColor = Color3.fromRGB(190, 200, 215), -- 달빛 같은 푸르스름한 흰빛
	WoodBright = 1.35, -- 널 색을 이만큼 밝게 (1 = 원래 색)
	SpotRange = 12, -- (난이도별 값으로 덮어씀: Difficulty.Levels 의 HideRange) 들어가는 순간 귀신이 이 거리 안에 있으면 들킴 (쫓는 중이거나 둘레를 뒤지는 중일 때). 이보다 멀면 쫓기던 중이라도 숨을 수 있음. 크게 할수록 숨기 어려움
	PeekRange = 50, -- 놓친 사람이 숨은 집이 이 거리 안이면 귀신이 그 상자까지 와서 틈으로 들여다봄
	PeekTime = 4, -- 틈에 얼굴을 들이밀고 들여다보는 시간 (초). 그동안 랜턴을 켜거나 나오면 들킴
	SnapTime = 1.0, -- 상자 앞에 도착한 뒤 이만큼 지나 알아챈 티를 냄 (고개가 뚝 꺾이며 얼굴을 확 들이댐). Gait.FoundPause + FoundFirst 와 맞출 것
	StareTime = 2.4, -- 앞판을 뜯기 전에 얼굴을 들이밀고 노려보는 시간 (초)
	BreakTime = 4.4, -- 상자 앞에 도착해서 앞판이 뜯겨 나가기까지 (초, 노려보는 시간 포함)
	Knocks = 3, -- 그동안 앞판을 잡아 흔드는 횟수
	LungeTime = 1.1, -- 뚜껑을 뜯은 뒤 상자 안으로 덮쳐 얼굴을 들이대고 있는 시간 (초). 그 뒤 끌어냄
	LungeIn = 1.8, -- 그때 앞으로 덮치는 거리 (스터드)
	PullTime = 0.7, -- 앞판이 뜯긴 뒤 끌려 나오는 시간 (초)
}

-- 효과음·환경음. Roblox 가 라이선스한 공개 라이브러리(ProSoundEffects / APMOfficial) 소리라 누구나 쓸 수 있음.
-- 마음에 안 드는 소리는 Studio Toolbox → Audio 에서 골라 ID 만 바꾸면 됨.
local function id(n: number): string
	return "rbxassetid://" .. n
end
Config.Sounds = {
	-- 일회성 효과음
	Splash = id(9120585252), -- 큰 물보라 (귀신이 솟을 때, 물 쏟을 때)
	Fill = id(9117823374), -- 양동이에 물이 찼을 때
	Pour = id(9120575856), -- 항아리에 붓기
	Grab = id(9113980319), -- 붙잡힘: 괴물 으르렁
	Scream = id(9114397739), -- 여자 비명 (붙잡힐 때, 봉인될 때)
	TrapSnap = id(9116723292), -- 덫 쇳소리
	Click = id(9114480271), -- 랜턴 딸깍
	Gate = id(9120877884), -- 출구 문 삐걱
	JarHit = id(9126082854), -- 항아리가 가득 찼을 때: 날카롭게 터지는 번개 소리 (Synth Thunder Cracks Individual Explosion, 후보 4번)
	-- 골라 들어 볼 후보들 (관리자 모드에서 K 를 누를 때마다 다음 것이 남). 마음에 드는 번호의 ID 를 위 JarHit 에 넣으면 됨
	JarHitChoices = {
		id(9120016256), -- 1: 큰 번개 3
		id(9120016021), -- 2: 큰 번개 2
		id(9120016037), -- 3: 큰 번개 1 (조금 김)
		id(9126082854), -- 4: 날카롭게 터지는 번개 (짧음)
		id(9126083062), -- 5: 터지는 번개 (조금 김)
		id(9119841134), -- 6: 구르는 천둥 (짧음)
	},
	Stinger = id(9114394277), -- 귀신이 나를 발견했을 때: 여자가 흐느끼는 소리 한 번
	Bell = id(9125597663), -- 봉인: 절 종소리
	Rumble = id(9112824733), -- 봉인: 낮은 울림
	Win = id(9042971851), -- 탈출 성공
	Paper = id(9113721446), -- 쪽지 펼치는 소리
	GhostLaugh = id(9114572131), -- 숨은 사람을 알아챘을 때: 숨 섞인 섬뜩한 웃음 (Ghost Giggle Breathy Creepy Possessed 18). 다른 후보: 9114572004, 9114571613, 9114571779
	DoorCreak = id(9120839010), -- 상자에 드나들 때 널이 삐걱거리는 소리
	DoorRattle = id(9118062102), -- 귀신이 상자를 흔들어 보는 소리
	DoorBangs = { id(9114129572), id(9114129182), id(9114129185) }, -- 귀신이 앞판을 잡아 흔드는 소리 (매번 이 중 하나)
	DoorBreak = id(9120957463), -- 앞판이 뜯겨 나가는 소리
	-- 계속 도는 소리
	Night = id(9112881910), -- 늪 벌레 소리
	Rain = id(9112854440), -- 나뭇잎에 떨어지는 비
	Bgm = id(1842083590), -- 배경 음악: 어둡고 눅눅한 질감
	Lake = id(9116203162), -- 호숫가 물결 (물가에 가까울수록 큼)
	Drone = id(9114353539), -- 불길한 저음 (위협이 높을수록 큼)
	Chase = id(9114353372), -- 쫓길 때: 깊게 울리는 불길한 저음 (쿵쿵거리는 타격음 없는 것)
	Heartbeat = id(9043365842), -- 심장박동 (96BPM 루프)
	GhostLoop = id(9125440168), -- 귀신 몸에서 나는 속삭임 (가까이 오면 들림)
	Sob = id(9114394297), -- 귀신이 기어올 때 흐느끼는 소리 (Female Crying 2, 15초 반복)
	-- 귀신이 기어올 때 손발이 진흙을 짚는 소리 (Mud Puddle Splash Shallow Water Impacts). 짚을 때마다 이 중 하나가 남
	CrawlSteps = {
		id(9125703162),
		id(9125702803),
		id(9125702439),
		id(9125703168),
		id(9125702687),
		id(9125702697),
	},
	-- 가끔 멀리서 들리는 소리 (부엉이, 나뭇가지, 바람)
	Distant = {
		id(9117181540),
		id(9117181875),
		id(9120258937),
		id(9119232293),
		id(9120697823),
		id(9120698168),
		id(9120015808), -- 천둥
	},
}

-- 소리 크기 (0 이면 꺼짐)
Config.Audio = {
	NightVolume = 0.15,
	RainVolume = 0.4,
	BgmVolume = 0.3,
	LakeVolume = 0.5, -- 물가에 섰을 때 최대
	LakeFalloff = 60, -- 물가에서 이만큼 멀어지면 안 들림
	DroneVolume = 0.6, -- 위협 최대일 때
	ChaseVolume = 0.7,
	StingerVolume = 1, -- 귀신이 나를 발견했을 때 흐느낌
	StingerTeamVolume = 0.3, -- 팀원이 발견됐을 때 나에게 들리는 크기 (0 이면 안 들림)
	HeartbeatVolume = 0.5,
	GhostLoopVolume = 1.2,
	GhostLaughVolume = 1, -- 숨은 사람을 알아챘을 때 웃음소리 크기
	GhostLoopRange = 75, -- 귀신 속삭임이 들리는 거리
	-- 귀신이 물 밖으로 나와 기어올 때 나는 소리. 귀신 몸에서 나므로 가까울수록 크고 Range 밖에서는 안 들림
	CrawlStepVolume = 1.8, -- 손발 짚는 소리 크기 (바로 옆에서)
	CrawlStepRange = 90, -- 짚는 소리가 들리는 거리 (스터드)
	CrawlStepGap = 0.14, -- 짚는 소리 사이 최소 간격 (초). 작을수록 다급하게 들림
	SobVolume = 1.1, -- 흐느끼는 소리 크기 (바로 옆에서)
	SobRange = 80, -- 흐느낌이 들리는 거리 (스터드)
	CrawlNear = 8, -- 이 거리 안에서는 가장 크게 들림
	DistantVolume = 0.5,
	DistantInterval = { 18, 45 }, -- 멀리서 들리는 소리 간격 (초)
	DistantRange = { 55, 110 }, -- 플레이어로부터 거리
}

-- 식생: ReplicatedStorage.DeadLake.Assets 아래 Trees / Bushes / Grass / Rocks / Reeds 폴더에 모델을 넣으면 자동으로 흩뿌림.
-- 폴더에 여러 모델을 넣으면 섞어서 씀. 비어 있으면 그 종류는 건너뜀. 렉이 걸리면 Count 를 줄이기.
-- Count = 개수, Height = 높이 범위(스터드), Radius = 호수 중심에서의 거리 범위, Cluster = 한 무리에 몇 개, PathClear = 길에서 띄우는 거리
Config.Foliage = {
	Seed = 20261130, -- 바꾸면 배치가 달라짐
	GroundPatches = 170, -- 낙엽 풀·진흙·맨땅 얼룩 개수
	Trees = {
		Count = 300,
		Height = { 26, 46 },
		Radius = { 122, 345 },
		Cluster = { 1, 3 },
		ClusterSpread = 16,
		PathClear = 9,
		ShrineClear = 26,
		CampClear = 46,
		TrunkRadius = 1.3,
		Sink = 0.03,
	},
	Rocks = { Count = 120, Height = { 1.2, 5 }, Radius = { 106, 340 }, Cluster = { 1, 4 }, ClusterSpread = 7, PathClear = 6, Tilt = 10, Sink = 0.2 },
	Bushes = { Count = 450, Height = { 2.5, 6 }, Radius = { 108, 340 }, Cluster = { 2, 6 }, ClusterSpread = 9, PathClear = 5, Tilt = 6, Sink = 0.05 },
	Reeds = {
		Count = 260,
		Height = { 4, 8 },
		Radius = { 88, 106 },
		Cluster = { 4, 9 },
		ClusterSpread = 6,
		PathClear = 5,
		AllowWater = true,
		NoShadow = true,
		Tilt = 5,
		Sink = 0.12,
		ShrineClear = 0,
	},
	Grass = {
		Count = 1500,
		Height = { 1.2, 3.2 },
		Radius = { 106, 300 },
		Cluster = { 4, 10 },
		ClusterSpread = 7,
		PathClear = 2.5,
		NoShadow = true,
		Tilt = 4,
		Sink = 0.08,
		CampClear = 30,
		ShrineClear = 9,
	},
}

-- 화면 표시
Config.Hud = {
	ShowAwareness = false, -- 발각 게이지를 보일지. 숨겨도 수치는 그대로 차고 있음
	AwarenessHint = 0.7, -- 발각 수치가 이 이상이면 화면 아래에 자막이 뜸 (1 보다 크면 안 뜸)
	AwarenessHintText = "귀신이 쫓고 있는 것 같다..",
}

-- 터치 기기(휴대폰·태블릿) 화면 버튼
Config.Touch = {
	Force = false, -- 시험용: true 면 컴퓨터에서도 화면 버튼이 뜸
}

-- 부활 아이템 (로벅스 개발자 상품). Creator Hub 에서 상품을 만들고 그 ID 를 넣으면 켜짐. 0 이면 꺼짐
Config.Revive = {
	ProductId = 3739499349, -- 개발자 상품 "부활" (29로벅스). 0 이면 부활 기능 전체가 꺼짐
	RewardedAds = true, -- 부활만 광고 보상으로 제공. 광고 가능 여부는 플레이어마다 확인
	AdTime = 120, -- 광고 및 보상 영수증을 기다리는 최대 시간
	MaxPerRun = 1, -- 한 사람이 한 판에 되살아날 수 있는 횟수
	OfferTime = 20, -- 쓰러진 뒤 부활 안내가 떠 있는 시간 (초). 전원이 쓰러졌을 때는 이 시간 동안 패배 판정을 미룸
	BuyTime = 60, -- 결제 창을 연 사람은 이 시간까지 기다려 줌 (초). 결제하는 사이에 판이 끝나 부활을 못 하는 일이 없게
	BuyHolds = 2, -- 한 번 쓰러졌을 때 그렇게 기다려 주는 횟수 (결제 창을 열었다 닫으며 판을 끝없이 붙잡지 못하게)
	Lives = 1, -- 되살아났을 때 하트 수
}

-- 이동 핵 검사 (속도·순간이동). 서버가 위치를 보고, 낼 수 있는 속도보다 훨씬 멀리 움직였으면 원래 자리로 되돌림
Config.AntiCheat = {
	Enabled = true,
	Interval = 0.5, -- 검사 간격 (초)
	SpeedSlack = 2, -- 달리기 속도의 몇 배부터 잡을지. 2 = 달리기의 두 배보다 빠를 때만 (확실히 핵일 때만 잡고, 렉·내리막은 봐줌)
	Burst = 3, -- 렉으로 위치가 몰려 올 때를 봐주려고 모아 두는 이동 거리 (초 단위. 이만큼의 순간 이동까지는 안 걸림)
	Slack = 6, -- 추가로 봐주는 거리 (스터드)
	Grace = 3, -- 막 세워졌거나 서버가 옮긴 직후 검사를 쉬는 시간 (초)
	VoidStrikes = 3, -- 한 판에 이만큼 걸리면 그 판의 탈출 기록을 명예의 전당에 올리지 않음
	-- 비행: 발밑에 땅(물 포함)이 없는 채로 오래 떠 있으면 마지막으로 땅에 있던 자리로 되돌림
	FlyHeight = 18, -- 발밑으로 이만큼 안에 아무것도 없으면 떠 있는 것으로 봄 (스터드). 호수에서 헤엄치는 중에는 검사하지 않음
	FlyTime = 2.5, -- 이 시간 넘게 계속 떠 있으면 잡음 (초). 높은 데서 떨어지는 것은 이보다 짧음
}

-- 배지. Creator Hub 에서 배지를 만들고 그 ID 를 넣으면 지급됨. 0 이면 건너뜀
Config.Badges = {
	FirstEscape = 0, -- 처음 탈출
	HardEscape = 0, -- 어려움 난이도로 탈출
	SoloEscape = 0, -- 혼자 시작해서 탈출
	AllNotes = 0, -- 쪽지를 전부 읽고 탈출
}

-- 번역: 접속한 사람의 로블록스 언어에 맞춰 화면 글자를 바꿈 (Shared/Locale 의 언어 파일). 한국어는 원문 그대로
Config.Locale = {
	Force = "", -- 시험용: "en", "ja", "zh-cn" 등을 넣으면 내 언어 설정과 상관없이 그 언어로 보임. 비우면 자동
}

-- 붉은 달 (내 화면에서만). 진짜 달은 숨기고 호수 건너편 하늘에 띄움
Config.Moon = {
	Enabled = true,
	Color = Color3.fromRGB(255, 70, 50), -- 달 그림에 곱하는 색 (흰색이면 원래 달)
	AngularSize = 9, -- 보이는 크기 (도). 클수록 큼
	Direction = Vector3.new(0.28, 0.46, -0.84), -- 달이 떠 있는 방향 (캠프에서 호수를 볼 때 건너편 위)
	Distance = 1600, -- 카메라에서 달까지 (스터드). 지형보다 멀어야 산 뒤로 가려짐
	Brightness = 1.6,
	Tint = 0.45, -- 주변(달빛·공기)에 붉은 기를 섞는 정도 0~1. 0 이면 원래 푸른 밤
}

-- 날씨·공기 연출 (내 화면에서만)
Config.Weather = {
	Rain = 550, -- 초당 빗방울 수 (0 이면 비 안 옴)
	RainSpeed = 75,
	Dust = 10, -- 랜턴 불빛 속에 떠다니는 물안개 입자 (0 이면 끔)
	LakeMist = 18, -- 호숫가에 깔리는 안개 덩어리 수 (0 이면 끔)
}

-- 쪽지: 맵에 놓인 기록. 랜턴을 켜야 읽힘. 순서대로 읽으면 귀신의 사연이 이어짐.
-- 글만 고치면 됨: Title = 종이 위 제목, Body = 본문(줄바꿈은 \n), Place = 놓이는 곳
-- Place: "Camp"(캠프) / "Altar"(건너편 제단) / "Ruin"(동쪽 무너진 사당) / "Cairn"(서쪽 돌탑) / "Pier"(낡은 선착장)
Config.Notes = {
	{
		Place = "Camp",
		Title = "누군가의 메모",
		Body = [==[이 글을 보는 사람에게.

불은 최대한 키지 마라.
그 여자는 불빛을 보면 쫓아온다.

쫓기면 길가의 나무 궤짝에 숨어라.
다만 그 여자가 보는 앞에서 숨으면 끝이다.

긴 글을 쓰기엔 시간이 없다.
호수 둘레에 옛 기록이 더 있으니. 찾아서 읽어라.

여자를 성불시켜야 탈출할 수 있다.]==],
	},
	{
		Place = "Altar",
		Title = "마을 기록 — 가뭄",
		Body = [==[석 달째 비가 오지 않았다. 논이 갈라지고 우물이 말랐다.

무당이 이르기를, 호수의 주인이 노하였으니 제물을 바쳐야 한다 하였다.
제물은 마을에서 가장 어린 것으로 정하였다.

아무도 반대하지 않았다. 제 자식이 아니었으므로.]==],
	},
	{
		Place = "Ruin",
		Title = "찢긴 종이 — 여자의 글씨",
		Body = [==[횃불이 마당을 채웠다. 마을 사람들이 내 아기를 데려가려한다.

아이를 안고 뒷문으로 뛰었으나 여럿이 발목을 붙들었다.
뿌리치다 뼈가 꺾여 걸을 수 없게 되었다.

그들이 아이를 물가로 데려갔다. 나는 기어서 따라갔다.
물가에 닿았을 때는 물결뿐이었다.

내 아가를 찾아야해
<font color="#B82020">어디있니? 어디있니? 어디있니? 어디있니? 어디있니? 어디있니?
어디있니? 어디있니? 어디있니? 어디있니? 어디있니? 어디있니?</font>]==],
	},
	{
		Place = "Cairn",
		Title = "돌 밑에 접힌 종이",
		Body = [==[어느 아침, 못 한가운데 버드나무 밑에 그 여자가 떠 있었다.
손에는 배냇저고리 한벌이 쥐어져 있었다.

아이 옷 한 벌이 남아 돌탑 밑에 묻어주었다.
이름은 끝내 불러 주지 못했다.]==],
	},
	{
		Place = "Pier",
		Title = "마을 기록 — 마지막 장",
		Body = [==[물가에서 아이들이 사라진다.
건져 올린 아이마다 발목에 붉게 손자국이 있었다.

그것이 제 아이를 찾는 것이다. 호수로 데려간다.

스님이 이르기를, 못의 물을 길어 항아리 셋을 채우면 그것이 잠시 잠잠해진다 하였다.
잠잠해질 뿐이다. 달래려면 못 한가운데에서 아이의 것을 돌려주어야 한다.
하지만 아무도 못 한가운데까지 가려 하지 않았다.]==],
	},
}

-- 귀신이 움직일 때의 몸짓. 물귀신이라 엎드려 기어 옴 (가만히 있을 때는 서 있음)
Config.Gait = {
	Style = "Crawl", -- "Crawl" = 엎드려 기어 옴 / "Run" = 서서 달림
	HeadTilt = 30, -- 목을 옆으로 꺾는 각도
	TwitchInterval = { 0.5, 1.8 }, -- 목이 반대쪽으로 홱 꺾이는 경련 간격 (초)
	-- Crawl: 손과 발을 땅에 짚고 거미처럼 기어 옴
	Pitch = 96, -- 몸을 앞으로 눕히는 각도 (90 = 수평, 그보다 크면 가슴이 엉덩이보다 낮음)
	HipHeight = 2.6, -- 엎드렸을 때 엉덩이 높이 (스터드)
	BodyBack = 4.5, -- 엎드린 몸을 뒤로 빼는 거리 (머리·손이 귀신 위치 바로 앞에 오게)
	Arch = 8, -- 가슴을 들어 올리는 각도
	HeadUp = 75, -- 고개를 들어 앞을 보는 각도
	Slither = 6, -- 몸통이 좌우로 뒤틀리는 각도
	-- 숨은 상자 앞에서: 얼굴을 뚜껑 틈 높이에 맞추고 두 손으로 앞판 위 끝을 짚음 (틈이 기는 머리보다 높으면 그만큼 몸을 일으킴)
	RearHip = 2.6, -- 그때 엉덩이 높이
	-- 모르고 들여다볼 때: 고개를 좌우로 천천히 돌리며 두리번거림
	SearchLook = 38, -- 좌우로 돌리는 각도
	SearchLookSpeed = 1.5, -- 돌리는 빠르기
	-- 안에 있는 것을 알아챘을 때: 멈칫(FoundPause) → 고개가 한쪽으로 뚝(FoundFirst 동안) → 반대쪽으로 크게 뚝 꺾인 채 굳음
	FoundPause = 0.45,
	FoundFirst = 0.55,
	FoundTilt = 68, -- 마지막에 꺾이는 각도
	RearHandSide = 1.6, -- 두 손을 틈 가운데에서 옆으로 얼마나 벌려 짚는지
	RearHandDrop = 0.5, -- 두 손을 틈 가운데보다 얼마나 아래에 짚는지 (앞판 위 끝)
	SlitherLength = 6, -- 몇 스터드 갈 때마다 한 번 뒤틀리는지
	HandSide = 2.2, -- 손을 어깨에서 옆으로 얼마나 벌려 짚는지
	HandForward = 1.6, -- 손을 어깨보다 얼마나 앞에 짚는지
	FootSide = 3.4, -- 발을 골반에서 옆으로 얼마나 벌려 짚는지 (클수록 다리가 거미처럼 벌어짐)
	FootBack = 1.5, -- 발을 골반보다 얼마나 뒤에 짚는지
	StepDistance = 2.2, -- 짚은 자리에서 이만큼 멀어지면 손발을 옮겨 짚음
	StepTime = 0.13, -- 한 번 옮겨 짚는 데 걸리는 시간 (초)
	StepLift = 0.9, -- 옮길 때 손발을 드는 높이
	-- 뿌리쳐졌을 때: 튕겨나가 옆으로 쓰러져 가만히 있다가, 몸을 기괴하게 뒤틀며 다시 일어나 기어 옴
	CollapseHeight = 0.9, -- 쓰러졌을 때 엉덩이 높이
	CollapseRoll = 55, -- 옆으로 쓰러지는 각도
	TwistTime = 1.4, -- 쓰러져 있는 시간 중 마지막 몇 초 동안 몸을 뒤트는지
	TwistAngle = 45, -- 뒤틀 때 몸통이 꺾이는 각도
	TwistFps = 9, -- 뒤트는 동작을 초당 몇 장으로 끊을지 (뚝뚝 끊겨야 기괴함)
	-- Wander: 들키기 전 물 위를 서서 어슬렁거릴 때
	WanderStride = 0.45, -- 달리기 동작을 얼마나 줄여서 걸음으로 쓸지 (작을수록 보폭·무릎이 작음)
	WanderCycle = 7, -- 몇 스터드에 두 걸음을 떼는지 (작을수록 발이 빨리 움직임)
	WanderSlump = 14, -- 상체와 고개를 앞으로 떨구는 각도
	-- Run
	RunSpeed = 0.8, -- 다리 움직임 속도 배율
	StepFps = 12, -- 초당 몇 장으로 끊어 보일지 (스톱모션처럼 뚝뚝 끊김. 0 이면 부드럽게)
	Lean = 24, -- 상체를 앞으로 꺾는 각도
	ArmsReach = 0.85, -- 팔을 휘젓는 대신 앞으로 뻗는 정도
}

-- 쫓길 때 화면 연출 (내 화면에서만). 귀신이 가까울수록 세짐. 각 값을 0 으로 두면 그 효과만 꺼짐
Config.Chase = {
	Fov = 9, -- 시야각이 넓어지는 정도 (달아나는 속도감·왜곡)
	Sway = 0.5, -- 화면이 미묘하게 떨리는 각도 (도). 방향이 계속 돌아 모든 쪽으로 고르게 흔들림
	SwaySpeed = 5, -- 떨림이 도는 빠르기 (클수록 잘게 떨림)
	Desaturate = 0.45, -- 색이 빠지는 정도
	Contrast = 0.22, -- 명암이 세지는 정도
	Tint = 0.22, -- 화면이 붉게 물드는 정도
	Blur = 5, -- 심장이 뛸 때마다 화면이 흐려지는 정도
	RedEdge = 0.55, -- 화면 가장자리에 심장박동에 맞춰 번지는 붉은 기운 (0~1)
	GhostGlow = 1.4, -- 쫓아오는 귀신 얼굴에 맺히는 붉은 빛 세기 (어둠 속에서 다가오는 게 보임)
	NearbyAmount = 0.35, -- 내가 아니라 팀원이 쫓길 때, 귀신이 근처에 있으면 받는 효과 비율
	FarDistance = 80, -- 쫓길 때 이 거리에서 효과가 가장 약하고, 가까울수록 세짐
}

-- 귀신 연출 (내 화면에서만)
-- 엔딩: 배냇저고리를 묶으면 그 여자가 스러져 사라지는 장면이 모두에게 나오고, 탈출에 성공하면 결과 화면에 후일담 쪽지가 뜸
Config.Ending = {
	SealTime = 7, -- 봉인된 뒤 출구 문이 열리기까지 (초). 이 동안 소멸 장면이 나옴
	DissolveStart = 2.2, -- 장면이 시작되고 몸이 흐려지기 시작할 때까지 (초)
	DissolveTime = 3.2, -- 완전히 사라질 때까지 걸리는 시간 (초)
	CamDistance = 15, -- 그 여자를 바라보는 카메라 거리 (스터드)
	CamFov = 50, -- 장면의 시야각
	Light = 5, -- 몸에서 번지는 푸른 빛의 가장 밝을 때 세기
	DragSpeed = 12, -- 봉인된 그 여자가 호수 가운데로 끌려가는 속도
	EpilogueTitle = "후일담",
	EpilogueBody = "그날 밤 이후, 살목지에서는 더 이상 아이가 사라지지 않았다.\n\n못 한가운데 버드나무에는 누군가 묶어 둔 낡은 배냇저고리가 아직 걸려 있다.\n비가 오는 밤이면 물가에서 자장가 같은 소리가 들린다고 한다.\n\n그 여자는 마침내 아이를 찾았다.\n그러니 부디, 그 옷은 풀지 말 것.",
}

-- 탈출 단계의 원령들: 그 여자가 봉인되면 붙들려 있던 원령들이 풀려나, 달아나는 사람 둘레의 땅에서 솟아 쫓아옴.
-- 닿으면 몸에 달라붙어 느려지고, MaxAttached 마리가 붙으면 부적이 몇 장이든 끌려감. 스페이스 연타로 한 마리씩 떼어냄
Config.Spirits = {
	MeshFlat = true, -- 메시 원령의 텍스처를 떼고 한 가지 어두운 색으로 칠함 (텍스처의 자잘한 무늬가 지저분해 보여서). false 면 가져온 텍스처 그대로
	MeshColor = Color3.fromRGB(16, 16, 19),
	Enabled = true, -- false 면 탈출 단계에 원령이 나오지 않음 (U 테스트 키도 꺼짐)
	Delay = 2, -- 문이 열린 뒤 첫 원령들이 솟기까지 (초)
	StartPerPlayer = 3, -- 처음에 한 사람 둘레에 한꺼번에 솟는 수
	MaxPerPlayer = 7, -- 한 사람을 동시에 쫓는(붙은 것 포함) 수의 한도
	MoreEvery = 6, -- 이 시간(초)마다 한도가 하나씩 늘어 MaxPerPlayer 까지
	MaxTotal = 20, -- 맵 전체 한도 (여럿이 할 때 서버가 무거워지지 않게)
	SpawnEvery = 2.4, -- 한 사람 둘레에 새로 솟는 간격 (초)
	SpawnFaster = 0.05, -- 1초 지날 때마다 간격이 줄어드는 정도
	SpawnMin = 1.1, -- 간격의 하한
	SpawnRange = { 20, 34 }, -- 그 사람에게서 이만큼 떨어진 곳에 솟음 (스터드)
	AheadChance = 0.7, -- 문으로 가는 길 앞쪽에 솟을 확률 (나머지는 아무 방향)
	AheadSpread = 55, -- 앞쪽일 때 좌우로 벌어지는 각도
	RiseTime = 1.1, -- 땅에서 솟아 움직이기 시작할 때까지 (초). 이 동안은 피할 틈
	Speed = 10.5, -- 쫓아오는 속도 (걷기 14, 달리기 21)
	SpeedGrow = 0.08, -- 1초 지날 때마다 빨라지는 정도
	SpeedMax = 13.5, -- 속도의 상한 (걷기보다는 느림)
	Lifetime = 14, -- 이만큼 쫓고도 못 잡으면 스러짐 (초)
	AttachRange = 3.2, -- 이 거리 안에 들면 달라붙음
	MaxAttached = 5, -- 이만큼 붙으면 끌려감
	SlowPer = 0.12, -- 한 마리 붙을 때마다 줄어드는 이동 속도 비율
	MashPer = 5, -- 한 마리 떼어내는 데 필요한 연타 수
	TakeTime = 1.4, -- 끌려 들어가는 시간 (초)
	FadeTime = 0.7, -- 떨어져 나가 스러지는 시간 (초)
	-- 생김새. Assets 에 이름에 Spirit 이 들어간 모델을 넣으면 그것을 쓰고, 없으면 파트로 만든 임시 모습
	Height = 6.2, -- 임시 모습의 키 (스터드). 사람은 5 남짓
	MeshHeight = 3.4, -- 메시의 크기 (세웠을 때 높이, 스터드). 앞뒤 길이는 이것의 1.4배쯤
	-- 메시는 날아드는 자세로 만들어져 있어, 앞으로 기울여 두 손이 땅에 닿게 한 뒤 팔로 몸을 끌어당기듯 꿈틀거리며 기어오게 함
	CrawlPitch = 28, -- 앞으로 기울이는 각도. 손이 땅에 묻히면 줄이고, 뜨면 늘림
	CrawlLift = 0.08, -- 기울인 뒤 들어 올리는 높이 (MeshHeight 에 대한 비율). 손이 땅에 묻히면 늘림
	CrawlBeat = 0.85, -- 한 번 끌어당기는 데 걸리는 시간 (초)
	CrawlSurge = 0.75, -- 끌어당길 때 확 나아갔다 멈칫하는 정도 (0 = 일정한 속도, 1 = 멈췄다 튀어나감)
	CrawlRoll = 9, -- 좌우로 뒤뚱거리는 각도
	ArmSwing = 24, -- 두 팔이 어깨를 축으로 오르내리는 각도 (메시가 몸통·팔로 나뉘어 있을 때)
	ArmSpread = 6, -- 팔이 좌우로 벌어졌다 모이는 각도
	CrawlDip = 0.3, -- 당길 때마다 몸이 내려앉는 높이 (스터드)
	MeshClingDistance = 2.7, -- 메시가 달라붙었을 때 몸에서 떨어진 거리 (손이 다리에 닿는 거리)
	MeshYaw = 0, -- (몸통·팔로 나뉘지 않은 한 덩어리 메시일 때만 씀) 메시의 앞이 어느 쪽인지. 옆을 보면 90 을 더하거나 빼고, 등을 보이면 180 을 더함
	MeshFrontTrim = 8.7, -- 몸통·팔로 나뉜 메시는 조각 위치로 앞을 알아냄. 그때의 보정 각도 (조금 비스듬히 오면 이 값을 조절. 음수도 됨)
	Transparency = 0.08, -- 몸의 투명도 (0 불투명 ~ 1 안 보임). 검은 형체라 거의 불투명하게
	Hover = 0.3, -- 땅에서 뜬 높이
	ClingDistance = 1.7, -- 달라붙었을 때 몸에서 떨어진 거리
	ClingSink = 0.45, -- 달라붙었을 때 몸이 땅에 잠긴 비율 (허리 아래를 붙드는 높이로)
	-- 임시 모습의 색: 얼굴 없는 검은 형체 (봉인한 그 여자와 헷갈리지 않게 흰 소복·긴 머리 느낌을 피함)
	Cloth = Color3.fromRGB(16, 16, 19),
	ClothDark = Color3.fromRGB(7, 7, 9),
	Skin = Color3.fromRGB(12, 12, 14),
	Hair = Color3.fromRGB(5, 5, 6),
	Glow = Color3.fromRGB(170, 195, 255), -- 발밑에 번지는 차가운 빛. 검은 몸이 밤에 묻히지 않고 윤곽으로 보이게 함
	GlowRange = 11,
	GlowBrightness = 1.3,
}

-- 놀래키기 (마켓 유료 상품): 팀원 전원의 화면에 귀신 얼굴을 갑자기 띄우는 장난 (잡히거나 하트가 줄지는 않음)
Config.Prank = {
	Enabled = true,
	ProductId = 3739303197, -- Creator Hub 에서 만든 개발자 상품 ID. 0 이면 마켓에 올라가지 않음
	Price = 19, -- 가격을 불러오기 전에 잠깐 보이는 값 (실제 가격은 로블록스에 등록한 값)
	FaceTime = 1.1, -- 장면이 이어지는 시간 (초)
	GrabVolume = 1, -- 으르렁 소리 크기 (붙잡힐 때 나는 소리)
	ScreamVolume = 1, -- 비명 소리 크기
	PushIn = 1.2, -- 장면 동안 카메라가 귀신 쪽으로 다가가는 거리 (붙잡힘 장면과 같은 구도에서)
	-- 아래 셋은 리그 귀신이 없을 때 대신 쓰는 장면(얼굴을 정면에서 가까이)의 값
	Distance = 2.0, -- 얼굴에서 카메라까지 처음 거리 (작을수록 얼굴이 크게)
	Close = 1.4, -- 끝날 때 거리 (확 다가옴)
	Fov = 52, -- 시야각
	Light = 2.2, -- 얼굴을 비추는 빛 세기
	Shake = 9, -- 화면 흔들림 세기
}

-- 랜턴을 켜는 순간, 낮은 확률로 원령이 코앞에 나타나 덮쳐 오는 깜짝 장면 (그 사람 화면에서만 보이고 피해는 없음)
Config.LanternScare = {
	Enabled = false, -- 꺼 둠: 화면을 가리는 것이 너무 많아 빼기로 함 (원령은 봉인 뒤 탈출 단계에만 나옴)
	TestAlways = false, -- true 면 랜턴을 켤 때마다 무조건 나옴 (확인용. 게시 전에 false 로)
	Chance = 0.08, -- 랜턴을 한 번 켤 때 나올 확률 (0~1)
	Cooldown = 150, -- 한 번 나온 뒤 같은 사람에게 다시 나올 수 있기까지 (초)
	StartGrace = 45, -- 판이 시작되고 이만큼은 나오지 않음 (초)
	MaxThreat = 0.25, -- 귀신 위협값이 이보다 높으면(귀신이 가까이 있거나 쫓기는 중) 나오지 않음
	Height = 5, -- 나타난 원령의 키 (스터드)
	HeadAbove = 0.8, -- 원령의 머리 꼭대기가 내 눈높이보다 얼마나 위에 오는지
	Distance = 11, -- 처음 나타나는 거리
	Close = 5.4, -- 덮쳐 왔을 때의 거리 (원령의 몸 중심까지. 뻗은 두 손은 이보다 4스터드쯤 앞에 있어, 이보다 줄이면 손이 내 뒤로 넘어가 머리만 보임)
	Time = 0.32, -- 덮쳐 오는 데 걸리는 시간 (초)
	Hold = 0.75, -- 코앞에 머무는 시간 (초). 그 뒤 사라짐
	Lean = 10, -- 덮쳐 오며 내 쪽으로 숙이는 각도
	Jitter = 3, -- 부들부들 떠는 각도 (크면 형체를 알아보기 어려움)
	Shake = 4, -- 화면 흔들림 세기
	Light = 1.5, -- 원령을 비추는 빛 세기 (랜턴이 막 켜진 순간에도 보이게)
	LightColor = Color3.fromRGB(215, 205, 190), -- 랜턴 불빛에 가까운 색 (푸르면 몸이 보랏빛으로 뜸)
	Color = Color3.fromRGB(20, 20, 23), -- 깜짝 장면에서의 몸 색 (검은 형체. 윤곽이 안 보이면 조금 밝게)
	Transparency = 0, -- 몸의 투명도 (0 = 비치지 않음)
	Fade = 0.5, -- 머문 뒤 흔들리며 옅어져 사라지는 시간 (초)
	FadeShake = 7, -- 사라지며 떠는 각도
	FadeSway = 0.35, -- 사라지며 좌우로 흔들리는 폭 (스터드)
	GrowlVolume = 1.2, -- 으르렁 소리 크기 (0 이면 끔)
	CryVolume = 1, -- 흐느낌 소리 크기
}

Config.Scare = {
	-- 항아리가 가득 찰 때마다: 큰 소리와 함께 화면이 흔들림
	JarHitShake = 9, -- 흔들림 세기 (0 이면 끔)
	JarHitTime = 0.9, -- 흔들리는 시간 (초)
	JarHitVolume = 1.4, -- 소리 크기
	-- 붙잡힘 장면: 기어 온 귀신에게 발목을 잡혀 넘어지고, 누운 채 발치의 귀신 얼굴을 봄
	HoldForward = 4.6, -- 넘어진 내 몸 중심이 귀신 위치에서 얼마나 앞에 있는지 (발목이 귀신 손에 닿는 거리)
	HoldHeight = 1.3, -- 누운 몸의 높이
	GrabZoom = 12, -- 시야각을 얼마나 좁힐지 (클수록 확대)
	GrabFaceHeight = 4.5, -- (리그 없는 파트 귀신용) 몸통 중심에서 얼굴까지 높이
	ShotBack = 2.8, -- 카메라가 내 몸 중심에서 머리 쪽으로 얼마나 물러나는지 (클수록 내 다리가 길게 보임)
	ShotSide = 0.5, -- 옆으로 얼마나 비키는지
	ShotUp = 1.9, -- 내 몸보다 얼마나 위에서 보는지
	ShotPushIn = 0.7, -- 붙잡혀 있는 동안 서서히 다가가는 거리
	FaceLight = 1.2, -- 귀신 얼굴을 비추는 차가운 빛 세기 (랜턴이 꺼져 있어도 얼굴이 보이게, 0 이면 끔)
	FlickerThreat = 0.55, -- 위협값이 이 이상이면 랜턴이 깜빡이기 시작 (1 이면 끔)
	-- 끝내 못 벗어난 마지막 순간: 귀신이 똑바로 일어서서 한 손으로 나를 들어 올리고 지긋이 쳐다봄. 그 뒤 호수로 끌려가며 암전
	KillFaceTime = 2.4, -- 쳐다보는 시간 (초). 0 이면 이 장면 없이 바로 끌려감
	-- 숨은 상자의 뚜껑을 뜯은 직후: 귀신이 상자 안으로 덮쳐 얼굴을 코앞에 들이대는 장면의 카메라
	HutFaceDistance = 3.2, -- 얼굴에서 카메라까지 처음 거리
	HutFaceClose = 1.1, -- 끝날 때 거리 (확 다가옴. 작을수록 얼굴이 화면을 채움)
	HutFaceFov = 62,
	KillFaceHeight = 10.8, -- 귀신 발에서 얼굴까지 높이 (들어 올려진 내 눈높이가 여기에 맞춰짐)
	KillHoldForward = 3.4, -- 들어 올려진 내 몸이 귀신에게서 떨어진 거리 (귀신 팔이 닿는 거리)
	KillFaceDistance = 3.0, -- 얼굴에서 카메라까지 처음 거리
	KillFaceClose = 2.3, -- 끝날 때 거리 (아주 천천히 다가옴)
	KillFaceFov = 58, -- 시야각 (작을수록 얼굴이 크게, 크면 아래쪽의 손이 더 잘 보임)
	-- 내 목을 쥔 귀신 손: 내 화면에서는 손목이 카메라 앞·아래 이 지점에 오도록 팔꿈치를 꺾어 뻗음 (화면 아래 가운데에 손이 보임)
	KillHandAhead = 1.35, -- 카메라에서 앞으로
	KillHandDown = 0.62, -- 카메라에서 아래로 (크게 하면 화면 밖으로 내려감)
	KillHandSide = 0.05, -- 카메라에서 옆으로
	KillFaceLight = 1.8, -- 얼굴을 비추는 빛 세기
	KillHeadTilt = 12, -- 쳐다볼 때 고개를 옆으로 기울이는 각도
	DeathText = "호수가 당신을 삼켰다...",
	DeathHold = 2, -- 암전된 채 글씨가 떠 있는 시간
}

-- 관리자(테스트) 모드: P 키. 켠 사람 화면만 대낮처럼 밝아짐. Studio 안과 플레이스 소유자는 항상 허용.
Config.Admin = {
	Users = { "jaehyun429" }, -- 추가로 허용할 로블록스 사용자 이름 (@뒤의 고유 이름. 표시 이름은 안 됨)
	GroupRank = 254, -- 그룹 소유 플레이스일 때 이 등급 이상이면 허용
	SpeedMult = 2, -- 켜면 이동 속도 배율
	-- 켜면: 귀신이 무시(발각 안 됨, 쫓던 중이면 놓침), 덫에 안 걸림, 덫이 빨갛게 표시, 스태미나 안 닳음, 화면 밝음
}

-- 외부 메시 (Meshy 등). Studio 의 Import 3D 로 넣은 모델을 ReplicatedStorage.DeadLake.Assets 에 두면 자동 사용.
-- 이름에 DeadTree / Wraith / Bucket / Jar / Shrine 가 들어가면 됨. 없으면 파트로 만든 기본 외형을 씀.
Config.Assets = {
	TreeHeight = 28, -- 호수 가운데 고목 높이 (스터드)
	TreeYaw = 0, -- 고목 회전 (도)
	TreeCopies = 3, -- 고목 메시가 옆에서 보면 납작해서, 같은 나무를 이만큼 돌려 겹쳐 세움 (1 이면 하나만)
	TreeCopyShrink = 0.08, -- 겹칠 때마다 조금씩 작게 (똑같은 가지가 겹쳐 보이지 않게)
	ForestTreeHeight = { 16, 26 }, -- 숲 나무 높이 범위
	ForestMeshRatio = 0, -- (Assets/Trees 가 비었을 때만) 숲 나무 중 가운데 고목 메시로 세울 비율. 0 = 고목은 호수 가운데에만
	WraithHeight = 12.5, -- 귀신 키
	WraithFacing = 0, -- 귀신이 뒤로 달리면 180 으로
	-- 귀신 달리기 동작: "Baked" = 코드가 뼈를 직접 움직임(권장, Studio 애니메이션 임포트 불필요) /
	-- "Keyframe" = Studio 로 가져온 애니메이션 사용(누워서 달리면 Baked 로) / "None" = 동작 없이 미끄러짐
	WraithAnimation = "Baked",
	WraithRunAnimationId = "", -- Keyframe 일 때: 업로드한 애니메이션 ID. 비우면 모델 안의 KeyframeSequence 사용
	BucketHeight = 1.6, -- 들고 다니는 양동이 높이
	JarHeight = 4.2, -- 제단 항아리 높이
	ShrineHeight = 14, -- 동쪽 사당 건물(Meshy 메시) 높이. 메시가 없으면 파트로 지음
	ShrineYaw = 0, -- 사당 메시가 호수를 등지면 180 으로
	ShrineOffset = 5.5, -- 항아리에서 뒤로 몇 스터드 떨어뜨려 세울지
	PagodaHeight = 11, -- 서쪽 돌탑의 큰 석탑(Meshy 메시) 높이. 메시가 없으면 파트 돌탑
	PagodaOffset = 5, -- 항아리에서 뒤로 몇 스터드
	BasinHeight = 2.2, -- 건너편 제단의 돌 수반(Meshy 메시) 높이. 있으면 그 제단은 항아리 대신 수반에 물을 부음
	GateHeight = 28, -- 출구 대문(스캔 메시 "Gate") 전체 높이. 메시가 없으면 파트로 지은 문
	GateYaw = 180, -- 대문 현판이 캠프 반대쪽을 보면 0 으로
	GateTint = Color3.fromRGB(120, 120, 126), -- 대문 메시에 곱하는 색. 어두울수록 대문이 어두워짐 (255,255,255 = 원래 밝기)
	GateSink = 0.0465, -- 메시 높이 중 땅에 묻히는 비율 (기단 윗면이 땅 높이에 오게)
}

-- 전체 이동 빠르기 배율: 사람(걷기·달리기)과 귀신(추격·살피기·돌아가기), 탈출 단계 원령의 속도에 똑같이 곱함.
-- 서로의 빠르기 비율은 그대로라 난이도는 거의 같고, 움직임만 빨라 보임. 1 = 위에 적힌 숫자 그대로 (걷기 14, 달리기 21, 귀신 17)
Config.Pace = 1.25
do
	local pace = Config.Pace
	Config.Player.WalkSpeed *= pace
	Config.Player.SprintSpeed *= pace
	Config.Ghost.HuntSpeed *= pace
	Config.Ghost.ReturnSpeed *= pace
	Config.Ghost.InvestigateSpeed *= pace
	Config.Spirits.Speed *= pace
	Config.Spirits.SpeedGrow *= pace
	Config.Spirits.SpeedMax *= pace
end

return Config
