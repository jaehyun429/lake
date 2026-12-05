"""새 물가 두 곳(가라앉은 나룻배, 쓰러진 고목)의 이름을 모든 언어 파일에 넣는다."""
import json, pathlib
K = ["가라앉은 나룻배", "쓰러진 고목"]
T = {
"en": ["the Sunken Boat", "the Fallen Tree"],
"ja": ["沈んだ小舟", "倒れた古木"],
"zhs": ["沉没的小船", "倒下的古树"],
"zht": ["沉沒的小船", "倒下的古樹"],
"es": ["el Bote Hundido", "el Árbol Caído"],
"pt": ["o Barco Afundado", "a Árvore Caída"],
"fr": ["la Barque engloutie", "l'Arbre tombé"],
"de": ["das versunkene Boot", "der umgestürzte Baum"],
"it": ["la Barca affondata", "l'Albero caduto"],
"pl": ["Zatopiona łódź", "Zwalone drzewo"],
"ru": ["Затонувшая лодка", "Поваленное дерево"],
"tr": ["Batık Kayık", "Devrilmiş Ağaç"],
"ar": ["القارب الغارق", "الشجرة الساقطة"],
"id": ["Perahu Karam", "Pohon Tumbang"],
"th": ["เรือจม", "ต้นไม้ล้ม"],
"vi": ["Con thuyền chìm", "Cây cổ thụ đổ"],
}
loc = pathlib.Path(__file__).resolve().parents[2] / "src/shared/Locale"
for lang, vals in T.items():
    assert len(vals) == len(K), lang
    p = loc / f"{lang}.json"
    d = json.loads(p.read_text())
    for k, v in zip(K, vals):
        d["Strings"][k] = v
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
print("added", len(K), "strings in", len(T), "languages")
