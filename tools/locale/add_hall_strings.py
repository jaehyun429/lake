"""출발 초읽기와 명예의 전당(탈출 기록)에서 새로 생긴 문구를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = ["살목지로 출발까지 %d", "명예의 전당", "가장 빨리 탈출한 사람들", "탈출 기록 %s", "내 최고 기록! %s"]
T = {
"en": ["Leaving for Dead Lake in {1}", "Hall of Fame", "Fastest escapes", "Escape time {1}", "Escape time {1} · New personal best!"],
"ja": ["出発まで {1}", "殿堂", "最速で脱出した人たち", "脱出タイム {1}", "脱出タイム {1} · 自己ベスト!"],
"zhs": ["{1} 秒后出发", "名人堂", "最快逃脱的人", "逃脱用时 {1}", "逃脱用时 {1} · 个人最佳!"],
"zht": ["{1} 秒後出發", "名人堂", "最快逃脫的人", "逃脫用時 {1}", "逃脫用時 {1} · 個人最佳!"],
"es": ["Salida hacia Dead Lake en {1}", "Salón de la fama", "Las huidas más rápidas", "Tiempo de huida {1}", "Tiempo de huida {1} · ¡Nuevo récord personal!"],
"pt": ["Partida para Dead Lake em {1}", "Hall da fama", "As fugas mais rápidas", "Tempo de fuga {1}", "Tempo de fuga {1} · Novo recorde pessoal!"],
"fr": ["Départ pour Dead Lake dans {1}", "Temple de la renommée", "Les évasions les plus rapides", "Temps d'évasion {1}", "Temps d'évasion {1} · Nouveau record personnel !"],
"de": ["Aufbruch zum Dead Lake in {1}", "Ruhmeshalle", "Die schnellsten Fluchten", "Fluchtzeit {1}", "Fluchtzeit {1} · Neue persönliche Bestzeit!"],
"it": ["Partenza per Dead Lake tra {1}", "Albo d'oro", "Le fughe più veloci", "Tempo di fuga {1}", "Tempo di fuga {1} · Nuovo record personale!"],
"pl": ["Wyruszamy do Dead Lake za {1}", "Galeria sław", "Najszybsze ucieczki", "Czas ucieczki {1}", "Czas ucieczki {1} · Nowy rekord życiowy!"],
"ru": ["Отправление к Dead Lake через {1}", "Зал славы", "Самые быстрые побеги", "Время побега {1}", "Время побега {1} · Новый личный рекорд!"],
"tr": ["Dead Lake'e hareket: {1}", "Şöhretler Salonu", "En hızlı kaçanlar", "Kaçış süresi {1}", "Kaçış süresi {1} · Yeni kişisel rekor!"],
"ar": ["الانطلاق إلى Dead Lake خلال {1}", "قاعة المشاهير", "أسرع الهاربين", "زمن الهروب {1}", "زمن الهروب {1} · رقم شخصي جديد!"],
"id": ["Berangkat ke Dead Lake dalam {1}", "Aula Kehormatan", "Pelarian tercepat", "Waktu kabur {1}", "Waktu kabur {1} · Rekor pribadi baru!"],
"th": ["ออกเดินทางไป Dead Lake ใน {1}", "หอเกียรติยศ", "ผู้ที่หนีได้เร็วที่สุด", "เวลาหลบหนี {1}", "เวลาหลบหนี {1} · สถิติใหม่ของคุณ!"],
"vi": ["Khởi hành đến Dead Lake sau {1}", "Bảng vàng", "Những người thoát nhanh nhất", "Thời gian thoát {1}", "Thời gian thoát {1} · Kỷ lục cá nhân mới!"],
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
