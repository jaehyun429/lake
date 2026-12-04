"""구조 횟수 제한 알림 문구를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = [
"%s님이 %s님을 구조했습니다! (남은 구조 %d번)",
"%s님이 붙잡혔습니다! 구조 횟수를 다 써서 더는 구조할 수 없습니다.",
]
T = {
"en": ["{1} rescued {2}! (Rescues left: {3})", "{1} has been grabbed! They are out of rescues and can't be saved."],
"ja": ["{1}が{2}を救助しました！（残り救助{3}回）", "{1}が捕まりました！救助回数を使い切ったため、もう救助できません。"],
"zhs": ["{1}救出了{2}！（剩余救援{3}次）", "{1}被抓住了！救援次数已用完，无法再救援。"],
"zht": ["{1}救出了{2}！（剩餘救援{3}次）", "{1}被抓住了！救援次數已用完，無法再救援。"],
"es": ["¡{1} rescató a {2}! (Rescates restantes: {3})", "¡{1} ha sido atrapado! Ya no le quedan rescates y no se le puede salvar."],
"pt": ["{1} resgatou {2}! (Resgates restantes: {3})", "{1} foi agarrado! Os resgates acabaram e não dá mais para salvar."],
"fr": ["{1} a secouru {2} ! (Sauvetages restants : {3})", "{1} s'est fait attraper ! Plus de sauvetages : impossible de l'aider."],
"de": ["{1} hat {2} gerettet! (Rettungen übrig: {3})", "{1} wurde gepackt! Keine Rettungen mehr übrig – Hilfe ist nicht mehr möglich."],
"it": ["{1} ha salvato {2}! (Salvataggi rimasti: {3})", "{1} è stato afferrato! Ha finito i salvataggi e non può più essere salvato."],
"pl": ["{1} ratuje {2}! (Pozostałe ratunki: {3})", "{1} został złapany! Ratunki się skończyły – nie da się już pomóc."],
"ru": ["{1} спасает {2}! (Осталось спасений: {3})", "{1} схвачен! Спасения закончились — помочь уже нельзя."],
"tr": ["{1}, {2} adlı oyuncuyu kurtardı! (Kalan kurtarma: {3})", "{1} yakalandı! Kurtarma hakkı bitti, artık kurtarılamaz."],
"ar": ["{1} أنقذ {2}! (مرات الإنقاذ المتبقية: {3})", "تم الإمساك بـ {1}! انتهت مرات الإنقاذ ولا يمكن إنقاذه بعد الآن."],
"id": ["{1} menyelamatkan {2}! (Sisa penyelamatan: {3})", "{1} tertangkap! Jatah penyelamatan habis, tidak bisa diselamatkan lagi."],
"th": ["{1} ช่วย {2} ไว้ได้! (ช่วยได้อีก {3} ครั้ง)", "{1} ถูกจับ! ใช้สิทธิ์ช่วยเหลือหมดแล้ว ช่วยไม่ได้อีก"],
"vi": ["{1} đã cứu {2}! (Còn {3} lần cứu)", "{1} đã bị bắt! Đã hết lượt cứu nên không thể cứu nữa."],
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
