"""상점(마켓)·명예의 전당 자세히 보기에서 새로 생긴 문구를 모든 언어 파일에 추가한다. 번역은 tools/locale/shop/<언어>.json (keys.json 과 같은 순서). 여러 번 돌려도 같은 결과."""
import json, pathlib
here = pathlib.Path(__file__).resolve().parent / "shop"
loc = pathlib.Path(__file__).resolve().parents[2] / "src/shared/Locale"
K = json.loads((here / "keys.json").read_text())
n = 0
for p in sorted(loc.glob("*.json")):
    vals = json.loads((here / p.name).read_text())
    assert len(vals) == len(K), p.name
    d = json.loads(p.read_text())
    for k, v in zip(K, vals):
        d["Strings"][k] = v
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
    n += 1
print("added", len(K), "strings to", n, "languages")
