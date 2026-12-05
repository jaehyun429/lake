-- 번역: 게임 코드는 전부 한국어 원문 그대로 두고, 화면에 뜨는 글자를 접속한 사람의 언어로 바꿔 줌.
-- 언어 파일(en.json 등)의 Strings 는 { [한국어 원문] = 번역 }. 원문에 %s %d 가 있으면 번역문의 {1} {2} 자리에 그 값이 들어감
-- (값이 다시 번역 대상이면 — 난이도 이름, 사당 이름 등 — 그것도 번역). Notes 는 쪽지 5장, Intro 는 첫 화면 제목.
-- 한국어 접속자는 아무것도 바뀌지 않음. 목록에 없는 언어는 영어로.
local Locale = {}

type LangData = { Intro: string?, Strings: { [string]: string }, Notes: { { Title: string, Body: string } } }
type Pattern = { Match: string, Template: string, Weight: number }

-- 로블록스 로케일 → 언어 파일 이름
local FILES: { [string]: string } = {
	en = "en",
	ja = "ja",
	["zh-cn"] = "zhs",
	["zh-hans"] = "zhs",
	["zh-tw"] = "zht",
	["zh-hk"] = "zht",
	["zh-hant"] = "zht",
	zh = "zhs",
	es = "es",
	pt = "pt",
	fr = "fr",
	de = "de",
	it = "it",
	ru = "ru",
	id = "id",
	th = "th",
	vi = "vi",
	tr = "tr",
	pl = "pl",
	ar = "ar",
}

local data: LangData? = nil
local patterns: { Pattern } = {}
local cache: { [string]: string } = {}
local cacheSize = 0

-- 한국어 서식 문자열을 루아 패턴으로: %s → (.-), %d → 숫자, 나머지는 글자 그대로
local function compile(key: string): (string, number)
	local out = { "^" }
	local i, weight = 1, 0
	while i <= #key do
		local c = string.sub(key, i, i)
		local nx = string.sub(key, i + 1, i + 1)
		if c == "%" and nx == "s" then
			table.insert(out, "(.-)")
			i += 2
		elseif c == "%" and nx == "d" then
			table.insert(out, "(%-?%d+)")
			i += 2
		elseif c == "%" and nx == "%" then
			table.insert(out, "%%")
			i += 2
			weight += 1
		else
			if string.find(c, "[%^%$%(%)%%%.%[%]%*%+%-%?]") then
				table.insert(out, "%" .. c)
			else
				table.insert(out, c)
			end
			i += 1
			weight += 1
		end
	end
	table.insert(out, "$")
	return table.concat(out), weight
end

-- 터치 기기용 문구 (키보드 글쇠 안내를 빼거나 화면 버튼 이름으로 바꾼 것): 언어 이름 → { 한국어 원문 = 그 언어의 터치용 문구 }
local function touchStrings(file: string): { [string]: string }?
	local module = script:FindFirstChild("Touch")
	if not module then
		return nil
	end
	local ok, all = pcall(require, module)
	if not ok or type(all) ~= "table" then
		return nil
	end
	return all[file] or all.en
end

-- 언어를 정함. localeId 예: "en-us", "ja-jp", "zh-cn". 한국어거나 파일이 없으면 번역 안 함.
-- touch = 터치 기기: 글쇠 안내가 든 문구를 터치용으로 바꿔 끼움 (한국어도 이 문구들만은 바뀜)
function Locale.set(localeId: string, touch: boolean?)
	data = nil
	patterns = {}
	cache = {}
	cacheSize = 0
	local id = string.lower(localeId)
	if string.sub(id, 1, 2) == "ko" then
		local strings = if touch then touchStrings("ko") else nil
		if not strings then
			return
		end
		data = { Intro = nil, Strings = strings, Notes = {} } :: any
	else
		local file = FILES[id] or FILES[string.sub(id, 1, 2)] or "en"
		local module = script:FindFirstChild(file) or script:FindFirstChild("en")
		if not module then
			return
		end
		local ok, loaded = pcall(require, module)
		if not ok or type(loaded) ~= "table" then
			warn("[DeadLake] 번역 파일을 읽지 못함:", file, loaded)
			return
		end
		data = loaded :: any
		local strings = if touch then touchStrings(if script:FindFirstChild(file) then file else "en") else nil
		if strings then
			-- 읽어 온 언어 표는 건드리지 않고 사본에 덮어씀
			local merged = table.clone((loaded :: LangData).Strings)
			for key, value in strings do
				merged[key] = value
			end
			data = { Intro = (loaded :: LangData).Intro, Strings = merged, Notes = (loaded :: LangData).Notes }
		end
	end
	for key, template in (data :: LangData).Strings do
		if string.find(key, "%%[sd]") then
			local match, weight = compile(key)
			table.insert(patterns, { Match = match, Template = template, Weight = weight })
		end
	end
	-- 글자가 많이 정해진 원문부터 맞춰 봄 (뭉뚱그린 서식이 먼저 걸리지 않게)
	table.sort(patterns, function(a, b)
		return a.Weight > b.Weight
	end)
end

function Locale.active(): boolean
	return data ~= nil
end

local function translate(text: string, depth: number): string
	local d = data
	if not d or text == "" then
		return text
	end
	-- 한글이 하나도 없으면 볼 것도 없음 (한글 음절의 UTF-8 첫 바이트는 0xEA~0xED)
	if not string.find(text, "[\234-\237]") then
		return text
	end
	local exact = d.Strings[text]
	if exact then
		return exact
	end
	local hit = cache[text]
	if hit then
		return hit
	end
	local result = text
	for _, p in patterns do
		local caps = { string.match(text, p.Match) }
		if #caps > 0 then
			result = string.gsub(p.Template, "{(%d+)}", function(n: string)
				local cap = caps[tonumber(n) :: number]
				if cap == nil then
					return ""
				end
				return if depth < 2 then translate(cap, depth + 1) else cap
			end)
			break
		end
	end
	if cacheSize > 400 then
		cache = {}
		cacheSize = 0
	end
	cache[text] = result
	cacheSize += 1
	return result
end

-- 한국어 글을 지금 언어로. 번역이 없으면 받은 그대로 돌려줌
function Locale.t(text: string): string
	return translate(text, 0)
end

-- 쪽지 한 장의 제목·본문 (번역이 없으면 nil)
function Locale.note(index: number): (string?, string?)
	local d = data
	local note = d and d.Notes[index]
	if note then
		return note.Title, note.Body
	end
	return nil, nil
end

-- 첫 화면 제목 (번역이 없으면 nil)
function Locale.intro(): string?
	return if data then data.Intro else nil
end

return Locale
