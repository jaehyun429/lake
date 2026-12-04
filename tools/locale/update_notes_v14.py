"""쪽지 1·3·4·5 번의 본문이 바뀌어(게시본 v14) 각 언어의 본문도 새 내용으로 바꾼다. 번역은 tools/locale/notes_v14/bodies.json. 여러 번 돌려도 같은 결과.
2번 쪽지는 뜻이 그대로라 손대지 않는다."""
import json, pathlib
here = pathlib.Path(__file__).resolve().parent / "notes_v14"
loc = pathlib.Path(__file__).resolve().parents[2] / "src/shared/Locale"
T = json.loads((here / "bodies.json").read_text())
for lang, bodies in T.items():
    p = loc / f"{lang}.json"
    d = json.loads(p.read_text())
    for idx, body in zip((0, 2, 3, 4), bodies):
        d["Notes"][idx]["Body"] = body
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
print("updated notes in", len(T), "languages")
