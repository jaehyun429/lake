-- 탈출 단계의 붉은 안개(원령의 물결): 호수 가운데서 고리 모양 띠가 차례로 퍼져 나옴. 서버(판정)와 클라이언트(그림)가 같은 식을 씀.
local Config = require(script.Parent.Config)

local T = Config.Tide
local TideMath = {}

export type Wave = { Outer: number, Inner: number, Index: number }

-- 탈출 단계가 시작된 뒤 t 초가 지났을 때 살아 있는 물결들 (Outer = 바깥 반지름, Inner = 안쪽 반지름)
function TideMath.waves(t: number): { Wave }
	local list = {}
	if t < T.Delay then
		return list
	end
	local last = math.min(T.MaxWaves - 1, math.floor((t - T.Delay) / T.Interval))
	for i = 0, last do
		local age = t - T.Delay - i * T.Interval
		local outer = age * (T.Speed + T.SpeedGrow * i)
		local inner = math.max(0, outer - (T.Width + T.WidthGrow * i))
		if inner < T.MaxRadius then
			table.insert(list, { Outer = math.min(outer, T.MaxRadius), Inner = inner, Index = i })
		end
	end
	return list
end

-- 호수 가운데서 dist 만큼 떨어진 자리가 지금 안개 속인가
function TideMath.inside(t: number, dist: number): boolean
	for _, w in TideMath.waves(t) do
		if dist <= w.Outer and dist >= w.Inner then
			return true
		end
	end
	return false
end

return TideMath
