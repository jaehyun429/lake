# 살목지 (Dead Lake) — Roblox 1인칭 협동 공포게임

> **호수의 물을 길어 항아리 세 개를 채우고, 돌탑 밑의 배냇저고리를 찾아 호수 가운데 버드나무 뿌리에 묶으면 귀신이 봉인되고 출구가 열린다.**
> 랜턴을 켜면 덫이 보이지만 귀신에게 발각된다. 끄면 안전하지만 덫이 안 보인다. 껐다 켰다 하며 물을 나르는 게임.

Rojo 프로젝트입니다. 맵·귀신·덫·UI 전부 스크립트로 생성되므로 Studio에 동기화하고 **Play**만 누르면 됩니다.

## Studio(Team Create "Dead Lake")에 넣기

1. 터미널에서 이 폴더로 이동해 서버 실행:
   ```bash
   cd ~/Desktop/Deadlake
   rojo serve
   ```
2. Roblox Studio에서 Dead Lake 플레이스를 연다 → 상단 **Plugins** 탭 → **Rojo** → **Connect** (localhost:34872).
3. 변경 확인 창이 뜨면 **Accept**. (Lighting 속성, Players.CharacterAutoLoads=false 가 함께 들어갑니다.)
4. **Play** (F5). 서버가 시작되면 지형·호수·버드나무·캠프·물가·사당 3곳·출구가 자동 생성되고, 플레이어가 들어오면 바로 시작됩니다 (대기·라운드·제한시간 없음).
   - 편집 모드에서 맵을 미리 보고 싶으면 명령줄(View → Command Bar)에:
     `require(game.ServerScriptService.DeadLake.MapBuilder).build()`
5. 코드를 고치면 `rojo serve`가 켜져 있는 동안 Studio에 즉시 반영됩니다. 다른 팀원은 Team Create로 그 결과를 봅니다.

Rojo 연결이 안 되면 `rojo build -o Deadlake.rbxl` 로 만든 파일을 Studio에서 열어 확인할 수 있습니다.

> 주의: 서버가 시작될 때 Workspace의 기본 `Baseplate`/`SpawnLocation`을 지우고, 호수 중심 기준 760×760 영역의 Terrain을 다시 채웁니다. (Play 세션 안에서만 일어나며 편집 중인 플레이스는 건드리지 않습니다.)

## 조작

| 입력 | 동작 |
|---|---|
| F (또는 랜턴 클릭) | 랜턴 켜기/끄기 |
| E (물가 마커 앞) | 물 긷기 시작 / 중단 |
| E 길게 (항아리 앞) | 물 붓기 |
| E (낡은 종이 앞, 랜턴 켠 채) | 쪽지 읽기 / 닫기 |
| G | 들고 있는 양동이 버리기 (귀신에게 쫓길 때 속도 회복) |
| Shift | 달리기 (소음 → 가까이 있으면 발각) |
| E 연타 (붙잡혔을 때) | 뿌리치기 |
| E 길게 (잡힌 팀원 옆) | 구조하기 |
| ← → (관전 중) | 관전 대상 전환 |
| U (관리자) | 테스트: 진행 중인 판을 봉인 장면부터 탈출 단계로 건너뜀 (원령 시험용) |
| P (관리자) | 테스트용 관리자 모드: 내 화면만 대낮처럼 밝게, 귀신이 나를 무시, 덫에 안 걸리고 빨갛게 표시, 이동 2배속, 스태미나 무한. Studio 안·플레이스 소유자·`Config.Admin.Users` 만 가능 |

휴대폰·태블릿은 점프 버튼 둘레에 랜턴/달리기/버리기 버튼이 뜨고, 붙잡히면 큰 뿌리치기 버튼이 뜹니다(`src/client/TouchControls.luau`). HUD 는 작은 화면에서 자동으로 줄어듭니다. 컴퓨터에서 시험하려면 `Config.Touch.Force = true`. 카메라는 1인칭 고정입니다.

## 핵심 루프

0. 라운드·대기 없음. 들어오면 바로 캠프에서 시작하고, 진행 중에 들어온 사람도 바로 캠프에 합류한다. 끝나면 결과 화면 8초 뒤 맵을 되돌리고 전원 캠프에서 다시 시작.
0. **로비**: 공개 서버는 로비 역할만 한다. 들어오면 살목지 캠프에 서고, 캠프 양옆에 금줄로 둘러친 **방 4곳**(문기둥의 큰 숫자 1~4, 방마다 다른 색 등과 천)이 있다. 방에 가장 먼저 들어간 사람이 **인원(1~4명)과 난이도(쉬움·중간·어려움)** 를 정하고(화면의 버튼을 고른 뒤 "이대로 정하기", [R] 로 다시 정하기), 그 인원이 다 모이면 5초 뒤 그 팀만의 전용 서버로 이동해 게임을 시작한다. 판이 끝나면 로비 서버로 돌아온다. Studio 에서는 서버 이동이 안 되므로 그 자리에서 바로 시작한다. (`Lobby.Enabled = false` 면 방 없이 바로 시작)
1. 게임이 시작되면 로비의 방·울타리는 사라지고, **호숫가(낡은 선착장 앞)** 에서 호수를 바라보며 출발. 랜턴은 꺼진 상태. (`Round.StartAtLake = false` 면 캠프에서 출발)
2. 호수 물가 5곳 중 하나에서 E 로 6초간 물을 긷는다. 귀신은 호수 가운데 버드나무 옆에 잠겨 있다 → **물가에서는 랜턴을 꺼야** 발각 게이지가 안 찬다. 긷는 동안 첨벙 소리가 나고, 2.5초쯤 계속 길으면 귀신이 **물소리를 듣고 그 물가로 살피러 온다**(걷기보다 느리게, `Fill.NoiseTime`·`Ghost.InvestigateSpeed`). 다 길었으면 랜턴을 끈 채 바로 자리를 떠야 한다.
3. 양동이를 들고(속도 70%) 호수 주변 **사당 3곳**(건너편 제단: 돌 제단상·비석·금줄 두른 돌기둥·석등 / 서쪽 돌탑: 돌탑 무리와 색 바랜 천 장대 / 동쪽 무너진 사당: 기와지붕이 반쯤 내려앉은 사당) 중 비어 있는 항아리로 길을 따라간다. 길 위에는 매 판 랜덤한 위치에 **덫**이 있다. 평소에는 빛나지 않아 거의 안 보이고, 내 랜턴 빛이 닿는 동안에만 황금빛으로 빛나고 반짝인다(`Traps.LanternOnly`, `Traps.Glow`, `Traps.Sparkle`). 빛을 치우면 다시 어두워진다.
4. 덫을 밟으면 3초간 발이 묶이고 쇳소리에 귀신이 그 자리로 달려온다(속도 17 = 걷기보다 빠르고 달리기보다 느림). 양동이를 들고는 못 도망치므로 **G 로 버리고** 랜턴을 끈 채 달려서 거리를 벌린다.
5. 귀신은 랜턴 불빛(120스터드), 22스터드 안의 기척, 32스터드 안의 달리기 소음, 물에 들어간 플레이어를 감지한다. 한번 쫓기 시작하면 랜턴을 꺼도 34스터드 안에서는 계속 쫓아온다(`Ghost.TrackRange`). 따돌리려면 랜턴을 끄고 달려서 그보다 멀어지거나, 뿌리친 뒤 귀신이 쓰러져 있는 4초 동안 벌리거나, 캠프로 들어간다. 놓치면 마지막 목격 지점을 6초 뒤지고 호수로 돌아간다. 캠프 안전지대 안으로는 못 들어온다.
5-1. **숨는 나무 상자**(길가 6곳, `Config.Hut`): 사람이 숨으면 밖에서는 뚜껑이 아주 살짝만 들려 보이고(`LidTiltOutside`), 숨은 사람 자신의 화면에서만 내다볼 만큼 들린다(`LidTilt`, 클라이언트 `HideView`). 관처럼 낮고 옆으로 긴 궤짝. 앞에서 E 로 들어가 누워 숨고 다시 E 로 나온다. 한 상자에 한 명. 비어 있을 때는 닫혀 있고, 사람이 들어가 누우면 몸이 상자보다 커서 뚜껑 앞쪽이 살짝 들리며 그 틈으로 밖이 보인다. 숨어 있으면 귀신이 코앞까지 와도 모른다. 다만 **귀신이 보는 앞에서 숨으면**(숨는 순간 귀신이 12스터드 안, 어려움은 8스터드, `Difficulty.Levels` 의 `HideRange`) 귀신이 기어와 틈에 얼굴을 들이밀고 노려본 뒤, 상자를 세 번 잡아 흔들어 뚜껑과 앞판을 뜯어내고 끌어낸다(그 뒤는 보통 붙잡힘과 같음). 부서진 상자는 그 판에 다시 못 쓴다. 숨는 순간 랜턴은 꺼지고 손에서 내려놓으며, 안에서는 켤 수 없다(나오면 꺼진 채로 다시 든다). 따돌린 뒤 숨었더라도 상자가 가까우면 귀신이 와서 4초쯤 틈으로 들여다보며 상자를 한 번 흔든다(그동안 나오면 들킴). 폭주 중에는 숨어도 소용없다.
6. 붙잡히면 4초 안에 스페이스바(또는 E) 10회 연타 또는 팀원 구조(1.5초 홀드). 실패하면 호수로 끌려가 탈락(관전). 스스로 뿌리칠 수 있는 건 한 판에 2번까지(왼쪽 아래 하트 ❤️)이고, 다 쓰면 팀원 구조만 가능. 팀원 구조는 횟수를 쓰지 않음.
7. 항아리 세 개(각각 양동이 3번)를 모두 채우면 귀신이 **느려진다**. 무엇을 해야 하는지는 쪽지에 적혀 있다: 4번 쪽지(돌탑)를 읽은 팀은 6초 뒤 바로 안내가 뜨고, 안 읽은 팀은 40초 뒤 흐릿한 힌트 → 80초 뒤 직접 안내(`Relic.DigNote`, `DigHalfHintTime`). 버드나무에 묶는 단계도 5번 쪽지(선착장) 기준으로 같은 방식(25초·50초). 서쪽 돌탑 둘레의 흙무더기 5곳 중 하나에서 **배냇저고리**를 파낸다.
8. 파내는 순간 귀신이 **폭주**: 랜턴을 꺼도 쫓아오고 더 빠르다(안전지대만 예외). 이때부터 화면 위의 할 일이 붉게 깜빡이며 "호수 가운데 버드나무에 배냇저고리를 묶어 봉인하라"고 알리고, 묶을 때까지 같은 알림이 되풀이된다(`Relic.FrenzyRemind`). 상자에 숨으려 하면 숨어도 소용없다고 알려 준다. 옷을 든 사람이 호수를 헤엄쳐 가운데 버드나무 뿌리에 묶으면(누르고 있기) **봉인**. 든 사람이 끌려가면 옷은 마지막으로 서 있던 자리에 떨어져 다른 사람이 주울 수 있다.
9. **봉인**(귀신이 호수 중심으로 끌려가 가라앉음) → 캠프 출구 문이 열리고 90초 안에 1명 이상 나가면 승리. 전원 사망이면 실패.
5-3. **랜턴을 켤 때의 깜짝 장면**(`Config.LanternScare`): **지금은 꺼 둠(`Enabled = false`).** 판 도중 랜턴을 켜는 순간, 낮은 확률(`Chance`)로 원령이 코앞에 나타나 덮쳐 왔다가 사라진다. 그 사람 화면에서만 보이고 피해는 없다. 판 초반(`StartGrace`), 한 번 나온 뒤 한동안(`Cooldown`), 귀신이 가까이 있을 때(`MaxThreat`), 상자 안에서는 나오지 않는다. `TestAlways = true` 로 두면 켤 때마다 나와서 확인하기 쉽다(게시 전에 false). 서버 `LanternScare`, 화면 `SpiritFlash`. 원령 메시(`Spirit`)가 없으면 파트로 만든 형체가 나온다.
5-2. **탈출 단계의 원령들**(`Config.Spirits`): 그 여자가 봉인되어 문이 열리면, 붙들려 있던 원령들이 풀려나 달아나는 사람 둘레의 땅에서 솟아 쫓아온다(주로 문으로 가는 길 앞쪽에서 나와 길을 막음). 처음에 셋이 한꺼번에 솟고, 시간이 갈수록 더 자주·더 많이·더 빨리 나온다. 걷기보다 느려서 하나하나는 피할 수 있지만, 닿으면 몸에 달라붙어 한 마리마다 12%씩 느려지고 **다섯이 붙으면 부적이 몇 장 남았든 끌려간다**. 붙은 원령은 스페이스(휴대폰은 뿌리치기 버튼) 연타 5번에 한 마리씩 떼어낸다. 관리자 모드(P)인 사람은 쫓지 않는다. 생김새는 `Assets` 에 이름에 `Spirit` 이 들어간 모델이 있으면 그것을(두 손을 땅에 대고 몸을 끌어당기듯 꿈틀거리며 기어 옴), 없으면 파트로 만든 임시 모습(떠서 옴)을 쓴다. **U**(Studio 안·관리자만): 봉인 장면부터 탈출 단계로 바로 건너뛰어 시험.

## 결정 사항 (초기값) — 전부 `src/shared/Config.luau`

| 항목 | 현재 값 | Config |
|---|---|---|
| 진행 | 대기·제한시간 없음, 들어오면 바로 시작, 솔로 허용. 탈출 90초, 결과 화면 8초 | `Round` |
| 목표 | 항아리 3개 × 양동이 3개 (위치는 `Map.Shrines`) | `Round.BucketsPerJar` |
| 난이도 | 쉬움: 귀신 속도 90%·발각 75%·뿌리치기 3번(연타 8, 5초)·항아리당 2번·덫 70% / 중간: 기본값 / 어려움: 귀신 속도 110%·발각 135%·뿌리치기 1번(연타 13, 3.5초)·덫 140% | `Difficulty` |
| 마지막 단계 | 항아리를 다 채우면 귀신 속도 55% → 돌탑 흙무더기에서 배냇저고리 → 귀신 폭주(속도 110%, 숨을 수 없음) → 버드나무 뿌리에 묶으면 봉인 | `Relic` |
| 처음 안내 | 시작 후 10·20·30초에 한 줄씩(물 긷기·쪽지·뿌리치기), 화면 위에 지금 할 일 한 줄 | `Tutorial` |
| 물 긷기 | 6초, 시작 지점 4스터드 안에서는 유지, 중단 시 초당 5% 감소 | `Fill` |
| 물가 | 선착장 1.4× (귀신 코앞, 빠름, 캠프 옆) / 갈대밭 1.0× (서쪽 돌탑 쪽) / 검은 바위 0.9× (동쪽 사당 쪽) / 가라앉은 나룻배 1.0× (건너편 서쪽) / 쓰러진 고목 1.0× (건너편 동쪽) | `Map.Stations` |
| 랜턴 | 카메라 방향 원뿔 빛(66°, 48스터드) + 발밑 약한 빛. 켜면 화면 가장자리가 어두워져 가운데 동그라미만 밝음. 시작은 꺼짐 | `Lantern` |
| 달리기 스태미나 | 5초 지속, 7초에 완전 회복, 바닥나면 25% 찰 때까지 못 달림. 핫바 위 흰 줄이 양쪽에서 줄어듦 | `Player.Sprint*` |
| 지형 | 땅은 전부 평평(0), 물가만 12스터드 폭 완만한 모래 경사. 길·제단 바닥·안전지대 돌은 땅과 거의 같은 높이(0.1~0.25)라 걸리지 않음. 수면 가장자리에 물거품 띠 | `Map.BeachWidth` |
| 발각 | 랜턴: 40스터드 안 0.35/s → 170스터드에서 0. 달리기 0.5/s(32 안), 긷기 0.06/s, 수영 0.3/s. 감소 0.15/s | `Awareness` |
| 귀신 | 추격 17, 복귀 11, 수색 6초, 포착 4.5, 경직 4초, 끌려감 3초 | `Ghost` |
| 덫 | 12 + 3×인원, 길 중심선 ±5, 간격 9, 40초 후 재장전, 3초 속박 | `Traps`, `Player.TrapSlowTime` |
| 맵 | 호수 반경 92, 캠프 z=+150(안전지대 28), 사당 (0,−168)/(−160,−40)/(160,10), 출구 z=+195 | `Map` |

| 소리 | 어둡고 눅눅한 배경 음악 + 빗소리 + 늪 벌레, 물가에 가까우면 물결 소리, 위협이 오르면 저음·심장박동, 쫓기면 추격 음악, 귀신 75스터드 안에서 속삭임, 18~45초마다 멀리서 부엉이·나뭇가지·바람·천둥. 소리 ID 는 Roblox 공개 라이브러리 | `Sounds`, `Audio` |
| 화면 | Future 조명(실시간 그림자), 블룸·피사계 심도, 지형 풀(바람에 흔들림), 낙엽 풀·진흙·맨땅 얼룩, 맵 바깥 언덕. 비·랜턴 불빛 속 물안개·호숫가 안개 | `default.project.json`, `Foliage`, `Weather` |
| 쪽지 | 5장(캠프·제단·무너진 사당·돌탑·선착장). 첫 장(캠프)은 찾을 필요 없이 시작 2.5초 뒤 화면에 바로 펼쳐지고(읽는 동안 안내 문구는 미뤄졌다가 닫으면 차례로 뜸) 처음부터 찾은 것으로 침(`Round.FirstNoteAuto`), 나머지 4장만 찾으면 됨. 랜턴을 켜야 읽혀서 읽는 동안 발각 게이지가 참. 읽은 수는 팀 공유(왼쪽 아래 "쪽지 n/5"), 판이 끝나면 초기화. 문구는 Config 에서 글만 고치면 됨 | `Notes` |
| 귀신 몸짓 | 물귀신이라 네 발로 기어 옴: 손과 발을 땅에 짚어 두고 몸이 지나가면 옮겨 짚음(왼손+오른발, 오른손+왼발이 짝), 팔꿈치·무릎은 거미처럼 위로 꺾임, 고개를 들고 목은 옆으로 꺾인 채 가끔 경련. 들키기 전에는 서서 물 위를 천천히 걸어 호수 가운데 둘레를 계속 돎(`Ghost.LurkRadius`·`LurkSpeed`). 뿌리쳐지면 뒤로 튕겨나가 옆으로 쓰러져 있다가, 몸을 뚝뚝 뒤틀며 다시 일어나 기어 옴 | `Gait` |
| 귀신 연출 | 붙잡히면 발목을 잡혀 넘어지고, 누운 채 내 다리 너머로 발목을 쥔 귀신 얼굴을 봄(뿌리치거나 끌려갈 때까지), 쫓기는 중 귀신이 40스터드 안이면 랜턴 깜빡임, 끝내 못 벗어나면 귀신이 똑바로 일어서서 한 손으로 들어 올리고 얼굴을 마주 보며 지긋이 쳐다본 뒤(2.4초) 호수로 끌고 가며 암전 + "호수가 당신을 삼켰다..." | `Scare` |

### 첫 플레이 테스트 체크리스트
- 랜턴 없이 덫이 정말 안 보이는가? (너무 잘 보이면 `Lighting` 더 어둡게, 너무 안 보이면 `Lantern.Range` ↑)
- 랜턴을 끄고 달릴 때 길·나룻배·나무 윤곽이 보이는가? (밤이라 태양광이 없어 `default.project.json` 의 Lighting.OutdoorAmbient / Ambient / ExposureCompensation 이 실제 밝기. Rojo Connect 후 Accept 해야 Studio Lighting 에 반영됨)
- 랜턴 원뿔이 너무 좁거나 넓으면 `Lantern.Angle`, 가장자리 어둡기는 `Lantern.ScreenVignette`
- 물가에서 "랜턴 끄고 긷기"를 스스로 알아내는가?
- 귀신에게 쫓길 때 "양동이 버리기 vs 버티기" 선택이 생기는가?
- 억울한 죽음: 덫 밟고 3초 속박 + 추격 속도 조합이 너무 가혹하면 `TrapSlowTime` ↓ 또는 `HuntSpeed` ↓
- 한 판 길이가 적당한가? 양동이 9번이 너무 길면 `Round.BucketsPerJar` 를 2 로

## 외부 메시 넣기 (Meshy 모델)

`assets/import/` 에 로블록스 한도(메시당 2만 삼각형)에 맞게 줄인 OBJ + 텍스처가 있습니다.

| 파일 | 쓰이는 곳 | 삼각형 |
|---|---|---|
| `DeadTree.obj` | 호수 가운데 고목 + 숲 나무 일부 | 18,000 |
| `WraithRig.fbx` | **귀신 몸 + 리그 + 달리기 애니메이션** (Mixamo 뼈 48개, 스킨 메시) | 9,310 |
| `Wraith.obj` | 귀신 몸 정적 버전 (리그 임포트가 안 될 때 대체) | 18,000 |
| `Bucket.obj` | 들고 다니는 양동이 + 물가 소품 | 8,000 |
| `Jar.obj` | 사당 항아리 3개 (물 붓는 곳) | 9,500 |
| `Shrine.obj` | 동쪽 무너진 사당 건물 (있으면 파트로 지은 사당 대신 사용) | 18,000 |
| `Pagoda.obj` | 서쪽 돌탑의 큰 석탑 (있으면 파트 돌탑 대신 사용, 둘레 작은 돌탑은 그대로) | 17,640 |
| `Basin.obj` | 건너편 제단의 돌 수반 (있으면 그 제단은 항아리 대신 수반에 물을 부음) | 13,720 |
| `Gate.obj` | 출구 대문 (실제 한국식 대문 스캔. 있으면 파트로 지은 문 대신 사용. 이름은 `Gate`) | 19,110 |
| `Spirit.obj` (같은 것을 `Spirit.glb`·`Spirit.fbx` 로도 둠: OBJ 가 안 열리면 GLB 로) | 탈출 단계의 원령 (얼굴 없는 검은 형체). 몸통 `Body` 와 두 팔 `ArmL`·`ArmR`, 어깨 자리를 표시하는 작은 조각 `PivotL`·`PivotR` 로 나뉘어 있음: 가져온 모델을 통째로 `Assets` 에 넣을 것 (이름에 `Spirit`). 있으면 파트로 만든 임시 모습 대신 사용. 가는 가닥·옷 주름을 덜어 낸 것 (`tools/mesh/spirit_split.py`) | 7,300 |

1. Studio 상단 **Home → Import 3D** 로 `.obj` 를 하나씩 가져옵니다 (텍스처는 같은 폴더의 `.png` 를 자동으로 읽음).
2. Workspace 에 들어온 모델을 **ReplicatedStorage → DeadLake → Assets** 로 드래그합니다. 이름은 파일명 그대로면 됩니다.
3. Play 하면 코드가 자동으로 찾아 씁니다. 없는 것은 기존 파트 외형으로 나옵니다.
   크기·방향은 `Config.Assets` 에서 조정 (`WraithFacing`: 귀신이 뒤로 달리면 180, `ShrineYaw`: 사당이 호수를 등지면 180).

### 나무·수풀·바위 (식생)

맵의 숲은 `ReplicatedStorage → DeadLake → Assets` 아래 폴더에 넣은 모델을 코드가 흩뿌려서 만듭니다. 폴더 이름만 맞으면 됩니다.

| 폴더 | 넣을 것 | 기본 개수 |
|---|---|---|
| `Trees` | 나무 (여러 종류를 넣으면 섞어 씀) | 300 |
| `Bushes` | 덤불·고사리·관목 | 450 |
| `Grass` | 풀 무더기·잡초 | 1500 |
| `Rocks` | 바위·돌 | 120 |
| `Reeds` | 갈대·부들 (물가 둘레에만 심김) | 260 |

1. Studio 에서 `Assets` 안에 위 이름의 **Folder** 를 만듭니다.
2. Toolbox(Creator Store)에서 고른 모델이나 Meshy 메시를 해당 폴더에 넣습니다. 한 폴더에 3~6종이면 충분합니다.
3. Play 하면 크기·방향·기울기를 제각각으로 해서 배치합니다. 길·캠프·사당 주변은 비워 둡니다.

`Trees` 폴더가 비어 있으면 예전의 파트 나무가 나옵니다. 개수·크기는 `Config.Foliage`, 렉이 걸리면 `Count` 를 줄이세요.

### 귀신 리그 + 달리기 애니메이션 (`WraithRig.fbx`)

1. **Home → Import 3D** 로 `assets/import/WraithRig.fbx` 를 엽니다. 미리보기 창에서 리그·메시·텍스처가 보이면 **Rig General → Rig Type: Custom** 으로 두고 Import.
   (파일 안에 텍스처가 들어 있어 따로 지정할 필요 없습니다. 안 보이면 같은 폴더의 `Wraith.png` 를 MeshPart 의 TextureID 로 넣으세요.)
2. Workspace 에 `Wraith` 모델(MeshPart `WraithMesh` + Bone 들)이 생깁니다. 임포터 창에 **Animations** 항목이 있으면 켜서 같이 가져오세요.
   없으면 **Avatar → Animation Editor** 를 열고 그 모델을 선택 → **⋯ → Import → From FBX Animation** → 같은 `WraithRig.fbx` 선택 → 이름 `Run` 으로 **Save**.
   모델 안에 `AnimSaves/Run`(KeyframeSequence) 이 생깁니다. 코드는 모델 안의 KeyframeSequence 를 자동으로 찾아 재생합니다.
3. 모델을 **ReplicatedStorage → DeadLake → Assets** 로 옮깁니다. 크기는 코드가 `Config.Assets.WraithHeight` 로 맞추고, 뒤로 달리면 `WraithFacing` 을 180 으로.
   **달리기 동작은 따로 가져올 필요 없습니다.** Studio 애니메이션 임포트는 뼈 축이 어긋나 귀신이 누워서 달리는 문제가 있어,
   기본값(`Config.Assets.WraithAnimation = "Baked"`)에서는 코드가 뼈를 직접 움직입니다. 2번의 애니메이션 가져오기는 건너뛰어도 됩니다.
4. (`WraithAnimation = "Keyframe"` 일 때만) 애니메이션을 퍼블리시해서 쓰고 싶으면 그 ID 를 `Config.Assets.WraithRunAnimationId` 에 넣으면 그쪽을 우선 사용합니다.

리그 변환은 `tools/mesh/rig_decimate.py` (Blender 의 bpy 모듈)로 했습니다: 원본 10만 삼각형 → 9,310, 스킨 가중치·UV 유지, 정점당 뼈 4개 제한. 다른 세 모델(나무·양동이·항아리)은 움직이는 부분이 없어 리그가 필요 없습니다.

## 파일 구조

```
default.project.json         Rojo 트리 (Remotes, GameState, Lighting 설정 포함)
src/shared/Config.luau       모든 밸런스 숫자
src/server/Main.server.luau  서버 진입점
src/server/MapBuilder.luau   지형·호수·버드나무·캠프·사당 3곳·물가·출구·숲 생성
src/server/ShrineBuilder.luau 사당 외형 3종(제단/돌탑/무너진 사당)을 파트로 생성. 종류는 Config.Map.Shrines[].Kind
src/server/GhostBuilder.luau 귀신 본체 / 파문 / 물보라
src/server/RoundManager.luau 진행 상태(시작/봉인/탈출/종료), 스폰·합류, 항아리 채움, 승패 판정, 출구 문
src/server/LobbySystem.luau  로비의 방 4곳(금줄 울타리·숫자 문·색등), 방장이 정한 인원이 모이면 초읽기 뒤 출발 (전용 서버 이동은 RoundManager.launchParty)
src/server/TreeBuilder.luau  숲 나무(파트): 소나무·참나무·고사목을 매번 다른 모양으로. Assets/Trees 에 모델이 없을 때 숲을 채움
src/server/CampBuilder.luau  출구 문(기와지붕 문·돌담·금줄·장승, 문짝이 바깥으로 열림)과 로비 방의 초가 원두막
src/server/StatsSystem.luau  탈출 기록 저장(DataStore), 플레이어 목록의 "탈출" 숫자, 배지
src/server/ReviveSystem.luau 부활 아이템(개발자 상품 결제 → 부활권 → 되살리기)
src/server/RelicSystem.luau  배냇저고리: 돌탑 흙무더기 파기, 들고 다니기·떨어뜨리기·줍기, 버드나무 뿌리에 묶기
src/server/WaterSystem.luau  물 긷기 게이지, 양동이 운반/버리기, 항아리에 붓기
src/server/GhostSystem.luau  발각 게이지, 사냥꾼 AI(추격/수색/복귀/경직/봉인), 붙잡기, 탈출/구조, 끌려감
src/server/TrapSystem.luau   덫 랜덤 배치, 밟기 감지, 귀신 호출, 재장전
src/server/LanternSystem.luau 랜턴 Tool 지급, 켜기/끄기
src/server/Foliage.luau      Assets 의 Trees/Bushes/Grass/Rocks/Reeds 모델을 맵에 흩뿌림
src/client/BloodMoon.luau    붉은 달 (진짜 달을 숨기고 호수 건너편 하늘에 띄움)
src/client/TouchControls.luau 터치 기기용 화면 버튼 (점프 버튼 둘레에 배치)
src/client/Weather.luau      비, 랜턴 불빛 속 물안개, 호숫가 안개
src/server/NoteSystem.luau   쪽지 배치, 읽기(랜턴 필요), 팀 공유 진행도
src/server/SpiritSystem.luau 탈출 단계의 원령들 (솟기·쫓기·달라붙기·끌고 가기, 임시 모습)
src/server/AdminSystem.luau  관리자(테스트) 모드 허용 판정 (P 키 → Admin 속성)
src/server/Net.luau          RemoteEvent 래퍼 / PlayerState.luau 상태 헬퍼 / Util.luau 파트 유틸
src/client/Main.client.luau  입력(달리기·연타), 서버 메시지 처리
src/client/HUD.luau          타이머·양동이·배너·게이지·연타·결과 UI
src/client/Effects.luau      비네트·심장박동·흔들림
src/client/Ambience.luau     밤 풀벌레·호숫가 물결·위협 저음·추격 음악·멀리서 들리는 소리
src/client/Spectate.luau     관전 카메라
src/client/WraithAnimator.luau 귀신 리그 달리기 동작을 코드로 직접 재생 (데이터: src/shared/WraithAnim.luau ← tools/mesh/bake_anim.py)
tools/check.sh               luau-analyze + stylua + rojo build
tools/preview/               Studio 없이 파트 모델을 luau+Blender 로 렌더해 보는 도구
tools/mesh/                  Meshy FBX → 로블록스용 OBJ/FBX 변환 (삼각형 감소, 리그 유지)
```

상태는 Attribute 로 복제됩니다: `ReplicatedStorage.DeadLake.GameState` (Phase, TimeLeft, Buckets, Target, Result, Reason), `Player` (Status, Carrying, Fill, Filling, Awareness, Threat, Sprinting, LanternOn).

## 출시 전 점검

### 기록·배지·부활 (코드는 들어가 있고, ID 만 넣으면 켜짐)

- **탈출 기록**: 탈출 횟수·난이도별 탈출·판 수를 저장하고, 플레이어 목록에 "탈출" 숫자가 보임 (`src/server/StatsSystem.luau`). Studio 에서 저장을 시험하려면 Game Settings → Security → *Enable Studio Access to API Services* 를 켬. 꺼져 있어도 게임은 돌아가고 그 접속 동안만 기억함.
- **배지**: Creator Hub 에서 배지를 만들고 ID 를 `Config.Badges` 에 넣음 — `FirstEscape`(처음 탈출) / `HardEscape`(어려움 탈출) / `SoloEscape`(혼자 탈출) / `AllNotes`(쪽지 다 읽고 탈출). 0 이면 건너뜀.
- **부활 아이템**: Creator Hub 에서 개발자 상품을 만들고 ID 를 `Config.Revive.ProductId` 에 넣으면 켜짐(0 이면 꺼짐). 쓰러지면 20초 동안 "부활하기 [V]" 가 뜨고, 결제하면 캠프 안전지대에서 하트 1개로 되살아남. 한 판에 한 번. 결제했는데 못 쓴 경우(판이 끝남 등)는 부활권으로 남아 다음에 씀. 전원이 쓰러져도 부활 안내가 떠 있는 동안은 패배 판정을 미룸.

### Roblox 사이트·Studio 에서 직접 할 일

- [ ] **게시는 Rojo 가 연결된 Studio 에서** (메시 모델이 Studio 의 `Assets` 폴더에만 있어서 `rojo build` 파일로는 안 됨)
- [ ] 게시 전 `Config.Locale.Force = ""`, `Config.Admin.Users` 확인
- [ ] 게임 설정: 서버 최대 인원(로비 서버 기준 12~16명 권장), 아바타 종류
- [ ] 아이콘·썸네일(`assets/store/` 에 만들어 둠 — 아이콘 512×512, 썸네일 1920×1080, 글자 없는 판도 있음. 게임 모델로 다시 만들려면 `tools/art/`), 제목·설명(한국어/영어), 장르
- [ ] **연령 등급 설문** — 공포, 피 표현(부적), 끌려가는 장면이 있음
- [ ] `Config.Sounds` 의 소리가 게시된 게임에서 실제로 나는지 (다른 사람의 비공개 오디오는 게시 후 안 나옴)
- [ ] 그룹 이름으로 게시한다면 Import 3D 로 올린 메시가 그 그룹 소유인지
- [ ] 게임 설명란에 출처 표기: `Gate model: HoangHiepVu (CC BY 4.0)` (게임 안에는 로비 표지판 뒷면에 있음, `Config.Lobby.Credits`)

### 꼭 돌려 봐야 하는 것

게시해야만 볼 수 있는 것:
- [ ] 방에서 출발 → 전용 서버로 이동 → 판이 끝난 뒤 로비로 복귀 (Studio 에서는 같은 서버에서 시작함)
- [ ] 2~4명 동시 플레이, 기록 저장, 배지, 부활 결제(시험 결제)

Studio 에서 볼 수 있는 것:
- [ ] 출구 대문: 방향(`Assets.GateYaw`), 옆·안쪽 면, 금줄·가로막대·부적 위치, 밝기
- [ ] 바위 절벽과 플레이 범위(`Map.RidgeRadius`), 붉은 달과 붉은 기, 황금 덫
- [ ] 로비: 원두막·표지판(앞·뒤)·부적, 방 위 글씨
- [ ] 번역: `Config.Locale.Force = "en"` 등으로 글씨가 넘치지 않는지, 아랍어가 제대로 보이는지
- [ ] 휴대폰: 버튼 겹침, 방 고르기("방 설정" 버튼), 성능
- [ ] 난이도별 밸런스 (쫓길 때 34스터드 규칙, 시작 10초 유예)

## 번역 (다국어)

게임 코드는 전부 한국어 원문 그대로이고, 접속한 사람의 로블록스 언어에 맞춰 **화면에 뜨는 글자만** 바꿉니다 (HUD·알림·목표·쪽지·표지판·방 팻말·누르기 안내·도구 이름). 한국어 접속자는 아무것도 바뀌지 않고, 목록에 없는 언어는 영어로 나옵니다.

- 언어 파일: `src/shared/Locale/<언어>.json` — `Strings` 는 `{ "한국어 원문": "번역" }`. 원문의 `%s` `%d` 자리는 번역문에서 `{1}` `{2}` 로 씁니다. `Notes` 는 쪽지 5장, `Intro` 는 첫 화면 제목.
- 지원: 영어(en) · 일본어(ja) · 중국어 간체(zhs)/번체(zht) · 스페인어(es) · 포르투갈어(pt) · 프랑스어(fr) · 독일어(de) · 이탈리아어(it) · 러시아어(ru) · 인도네시아어(id) · 태국어(th) · 베트남어(vi) · 터키어(tr) · 폴란드어(pl) · 아랍어(ar)
- **문구를 고치거나 새로 넣었을 때**: `python3 tools/locale/check.py` 를 돌리면 번역이 빠진 한국어 문구와, 키·자리 표시가 안 맞는 언어 파일을 알려 줍니다. 영어 기준 파일은 `tools/locale/make_en.py` 에서 고쳐 다시 만듭니다.
- **Studio 에서 다른 언어로 보기**: `Config.Locale.Force = "en"` (또는 `"ja"`, `"zh-cn"` …) 로 두고 Play. 끝나면 `""` 로 되돌리기.
- 번역 엔진은 `src/shared/Locale/init.luau`, 화면에 적용하는 쪽은 `src/client/Localizer.luau`.

### 터치 기기용 문구

휴대폰·태블릿으로 접속하면 키보드 글쇠를 누르라는 말(`[F]`, `[E]`, 스페이스바 등)이 든 문구를 터치용으로 바꿔 보여 줍니다(글쇠 표시를 빼거나 화면 버튼 이름으로 바꿈. 한국어 포함 모든 언어). 문구는 `src/shared/Locale/Touch.luau` 에 있고, `python3 tools/locale/make_touch.py` 가 각 언어 파일의 번역에서 만들어 냅니다. 글쇠 안내가 든 문구를 새로 넣었으면 그 스크립트에 추가하고 다시 돌리세요.

## 외부 모델 출처 (저작자 표시 필요)

| 파일 | 원본 | 만든 사람 | 라이선스 | 바꾼 점 |
|---|---|---|---|---|
| `assets/import/Gate.obj` | "Korean Gate, Jardin d'Acclimatation, Paris" (Sketchfab, Objaverse 데이터셋으로 받음) | HoangHiepVu | CC BY 4.0 | 주변 풀·안내판·바닥을 잘라내고 삼각형을 줄임, 텍스처 3장을 한 장으로 합침 (`tools/mesh/scan_gate.py`) |

CC BY 는 게임을 공개할 때 만든 사람과 라이선스를 밝혀야 합니다 (게임 설명란 등).
