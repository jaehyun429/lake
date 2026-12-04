"""번역 점검: (1) 코드의 한국어 문구가 전부 번역되는지 — 번역 엔진(Locale)을 luau 로 실제로 돌려 봄
(2) 각 언어 파일이 영어 파일과 같은 키를 갖고, {1} {2} 자리 표시가 맞는지.
사용: python3 tools/locale/check.py   (luau CLI 필요)"""
import json, pathlib, re, subprocess, sys, glob
root = pathlib.Path(__file__).resolve().parents[2]
loc = root / "src/shared/Locale"
en = json.loads((loc / "en.json").read_text())
bad = 0
# (2) 언어 파일 비교
for f in sorted(loc.glob("*.json")):
    d = json.loads(f.read_text())
    miss = [k for k in en["Strings"] if k not in d["Strings"]]
    extra = [k for k in d["Strings"] if k not in en["Strings"]]
    ph = []
    for k, v in d["Strings"].items():
        if k in en["Strings"]:
            n = len(re.findall(r"%[sd]", k))
            want = set(str(i) for i in range(1, n + 1))
            got = set(re.findall(r"\{(\d+)\}", v))
            if want != got: ph.append(k)
            if k.count("\n") != v.count("\n") and "\n" in k and v.count("\n") == 0: ph.append(k + " (줄바꿈)")
            if re.search(r"[가-힣]", v): ph.append(k + " (한글 남음)")
    notes_ok = len(d.get("Notes", [])) == 5 and all(n.get("Title") and n.get("Body") for n in d["Notes"]) and d.get("Intro")
    if miss or extra or ph or not notes_ok:
        bad += 1
        print(f.name, "빠짐", len(miss), miss[:3], "남는 키", len(extra), extra[:3], "자리표시", ph[:5], "쪽지/제목", notes_ok)
    else:
        print(f.name, "OK", len(d["Strings"]))
# (1) 코드 문구 → 엔진
skip_files = ("Assets.luau", "Foliage.luau", "Main.server.luau", "Locale")
skip_text = {"붉은", "푸른", "누런", "흰", "살 목 지", "탈출"}  # "탈출" = 플레이어 목록의 기록 이름(로블록스 기본 화면이라 번역 안 됨)
lits = []
for f in sorted(glob.glob(str(root / "src/**/*.luau"), recursive=True)):
    if any(s in f for s in skip_files): continue
    for line in open(f):
        if line.strip().startswith("--"): continue
        code = re.sub(r"\s--\s.*$", "", line.rstrip("\n"))
        if "warn(" in code or "print(" in code or "FindFirstChild(" in code: continue
        for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', code):
            t = m.group(1)
            if re.search(r"[가-힣]", t) and t not in skip_text and not (f.endswith("Config.luau") and ("Body = " in code or ("Title = " in code and "살목지에서" not in t))):
                lits.append(t)
def lua_str(t): return '"' + t + '"'
tests = []
for t in lits:
    if t.endswith(" ") or t.startswith(("은(는)",)):   # 이어 붙이는 조각: 붙인 모양으로 시험
        if t == "탈출 성공! ": t = "탈출 성공! %d명이 살아서 돌아왔습니다."
        elif t == "실패... ": t = "실패... 모두 살목지에 삼켜졌습니다."
        elif t == "귀신: ": continue
        else: t = "서쪽 돌탑" + t
    tests.append(t)
tests += ["1.  물가의 푸르게 빛나는 자리에서 물을 길어, 사당의 항아리 세 개를 채울 것.", "2 / 3 · 중간", "2 / 3 · 어려움\\n4", "3명"]
def table(d):
    return "{" + ",".join("[" + json.dumps(k, ensure_ascii=False) + "]=" + json.dumps(v, ensure_ascii=False) for k, v in d.items()) + "}"
engine = (loc / "init.luau").read_text()
engine = re.sub(r"^type .*$", "", engine, flags=re.M)
lua = "local script = {} function script:FindFirstChild(n) return self[n] end script.en = 'en'\n"
lua += "local __en = {Intro=%s, Strings=%s, Notes={}}\n" % (json.dumps(en["Intro"]), table(en["Strings"]))
lua += "local require = function(m) return __en end\nlocal Locale = (function()\n" + engine + "\nend)()\nLocale.set('en-us')\nlocal fails = 0\n"
lua += r"""
local function try(fmt)
	local text = string.gsub(fmt, "%%s", "철수")
	text = string.gsub(text, "%%d", "7")
	text = string.gsub(text, "%%%%", "%%")
	local out = Locale.t(text)
	local rest = string.gsub(out, "철수", "")
	if out == text or string.find(rest, "[\234-\237]") then
		fails += 1
		print("번역 안 됨: " .. text .. "  →  " .. out)
	end
end
"""
for t in tests: lua += "try(" + lua_str(t) + ")\n"
lua += "print('문구 " + str(len(tests)) + "개 중 실패 ' .. fails)\n"
lua += r"""
print(Locale.t("철수님이 서쪽 돌탑을(를) 채웠습니다. (2 / 3)"))
print(Locale.t("탈출 성공! 3명이 살아서 돌아왔습니다."))
print(Locale.t("2 / 3 · 중간\n4"))
print(Locale.t("물 긷는 중 37% - 가만히 서 있으세요"))
print(Locale.t("뿌리쳤다! 랜턴을 끄고 도망치세요. (남은 하트 없음)"))
"""
tmp = pathlib.Path("/tmp/deadlake_locale_test.luau"); tmp.write_text(lua)
r = subprocess.run(["luau", str(tmp)], capture_output=True, text=True)
print(r.stdout[-3000:], r.stderr[-1500:])
sys.exit(1 if bad or "실패 0" not in r.stdout else 0)
