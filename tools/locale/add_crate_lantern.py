"""상자 안에서는 랜턴을 들 수 없게 되며 바뀐 문구를 모든 언어 파일에 넣고, 안 쓰게 된 문구는 지운다."""
import json, pathlib
OLD = ["랜턴 불빛이 틈새로 새어 나간다. 랜턴을 꺼라!", "숨었다. 랜턴을 끄고 숨을 죽여라."]
K = ["숨었다. 숨을 죽여라.", "상자 안에서는 랜턴을 켤 수 없다."]
T = {
"en": ["You're hidden. Hold your breath.", "You can't light the lantern inside the crate."],
"ja": ["隠れた。息をひそめろ。", "箱の中ではランタンをつけられない。"],
"zhs": ["躲好了。屏住呼吸。", "在箱子里不能点提灯。"],
"zht": ["躲好了。屏住呼吸。", "在箱子裡不能點提燈。"],
"es": ["Estás escondido. Contén la respiración.", "No puedes encender el farol dentro del cajón."],
"pt": ["Você se escondeu. Prenda a respiração.", "Não dá para acender a lanterna dentro do caixote."],
"fr": ["Vous êtes caché. Retenez votre souffle.", "Impossible d'allumer la lanterne dans la caisse."],
"de": ["Du bist versteckt. Halt den Atem an.", "In der Kiste kannst du die Laterne nicht anzünden."],
"it": ["Sei nascosto. Trattieni il respiro.", "Non puoi accendere la lanterna dentro la cassa."],
"pl": ["Jesteś w ukryciu. Wstrzymaj oddech.", "W skrzyni nie można zapalić latarni."],
"ru": ["Ты спрятался. Затаи дыхание.", "В ящике нельзя зажечь фонарь."],
"tr": ["Saklandın. Nefesini tut.", "Sandığın içinde feneri yakamazsın."],
"ar": ["أنت مختبئ. احبس أنفاسك.", "لا يمكنك إشعال الفانوس داخل الصندوق."],
"id": ["Kamu bersembunyi. Tahan napas.", "Lentera tidak bisa dinyalakan di dalam peti."],
"th": ["ซ่อนตัวแล้ว กลั้นหายใจไว้", "จุดตะเกียงในลังไม่ได้"],
"vi": ["Bạn đã trốn. Nín thở.", "Không thể thắp đèn trong thùng."],
}
loc = pathlib.Path(__file__).resolve().parents[2] / "src/shared/Locale"
for lang, vals in T.items():
    assert len(vals) == len(K), lang
    p = loc / f"{lang}.json"
    d = json.loads(p.read_text())
    for k in OLD:
        d["Strings"].pop(k, None)
    for k, v in zip(K, vals):
        d["Strings"][k] = v
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
print("replaced", len(K), "strings in", len(T), "languages")
