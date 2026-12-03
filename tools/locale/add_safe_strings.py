"""모닥불 보호 시간(캠프에 오래 머물면 안전하지 않게 됨) 알림 문구를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = ["모닥불의 기운이 약해진다... 곧 이곳도 안전하지 않다.", "모닥불의 기운이 다했다. 이제 이곳도 안전하지 않다!"]
T = {
"en": ["The campfire's protection is fading... Soon this place won't be safe.", "The campfire's protection is gone. This place is no longer safe!"],
"ja": ["焚き火の力が弱まっていく… ここももうすぐ安全ではなくなる。", "焚き火の力が尽きた。ここももう安全ではない!"],
"zhs": ["篝火的力量在减弱……这里很快也不安全了。", "篝火的力量耗尽了。这里也不再安全!"],
"zht": ["篝火的力量在減弱……這裡很快也不安全了。", "篝火的力量耗盡了。這裡也不再安全!"],
"es": ["La protección de la hoguera se debilita... Pronto este lugar no será seguro.", "La protección de la hoguera se ha agotado. ¡Este lugar ya no es seguro!"],
"pt": ["A proteção da fogueira está enfraquecendo... Logo este lugar não será seguro.", "A proteção da fogueira acabou. Este lugar não é mais seguro!"],
"fr": ["La protection du feu de camp faiblit... Bientôt cet endroit ne sera plus sûr.", "La protection du feu de camp est épuisée. Cet endroit n'est plus sûr !"],
"de": ["Der Schutz des Lagerfeuers schwindet... Bald ist es hier nicht mehr sicher.", "Der Schutz des Lagerfeuers ist erloschen. Hier ist es nicht mehr sicher!"],
"it": ["La protezione del falò si sta affievolendo... Presto questo posto non sarà sicuro.", "La protezione del falò è finita. Questo posto non è più sicuro!"],
"pl": ["Ochrona ogniska słabnie... Wkrótce nie będzie tu bezpiecznie.", "Ochrona ogniska wygasła. Tu już nie jest bezpiecznie!"],
"ru": ["Защита костра слабеет... Скоро здесь станет небезопасно.", "Защита костра иссякла. Здесь больше не безопасно!"],
"tr": ["Kamp ateşinin koruması zayıflıyor... Yakında burası güvenli olmayacak.", "Kamp ateşinin koruması tükendi. Burası artık güvenli değil!"],
"ar": ["حماية نار المخيم تضعف... قريبًا لن يكون هذا المكان آمنًا.", "انتهت حماية نار المخيم. هذا المكان لم يعد آمنًا!"],
"id": ["Perlindungan api unggun melemah... Sebentar lagi tempat ini tidak aman.", "Perlindungan api unggun sudah habis. Tempat ini tidak lagi aman!"],
"th": ["พลังคุ้มครองของกองไฟกำลังอ่อนลง... อีกไม่นานที่นี่ก็จะไม่ปลอดภัย", "พลังคุ้มครองของกองไฟหมดแล้ว ที่นี่ไม่ปลอดภัยอีกต่อไป!"],
"vi": ["Sự che chở của lửa trại đang yếu dần... Chẳng mấy chốc nơi này sẽ không còn an toàn.", "Sự che chở của lửa trại đã hết. Nơi này không còn an toàn nữa!"],
}
loc = pathlib.Path(__file__).resolve().parents[2] / "src/shared/Locale"
for lang, vals in T.items():
    assert len(vals) == len(K), lang
    p = loc / f"{lang}.json"
    d = json.loads(p.read_text())
    for k, v in zip(K, vals):
        d["Strings"][k] = v
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
print("added", len(K), "strings to", len(T), "languages")
