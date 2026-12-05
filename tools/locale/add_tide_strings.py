"""탈출 단계의 붉은 안개(원령의 물결) 문구를 모든 언어 파일에 넣는다."""
import json, pathlib
K = [
"호수에서 붉은 안개가 밀려온다! 닿으면 원령에게 붙들린다. 앞서 달리거나 뚫고 지나가라!",
"원령들이 발목을 붙든다! 안개에서 벗어나라!",
"%s님이 원령들에게 끌려갔습니다...",
"판이 진행 중일 때만 탈출 단계로 건너뛸 수 있습니다.",
"테스트: 봉인 장면부터 탈출 단계로 건너뜁니다.",
]
T = {
"en": ["A red mist is rolling in from the lake! Touch it and the spirits seize you. Outrun it or push straight through!", "The spirits are clutching your ankles! Get out of the mist!", "{1} was dragged away by the spirits...", "You can only skip to the escape phase during a run.", "Test: skipping to the escape phase, starting from the sealing scene."],
"ja": ["湖から赤い霧が押し寄せてくる!触れると怨霊に捕まる。先に走るか、突っ切れ!", "怨霊たちが足首をつかんでいる!霧から抜け出せ!", "{1} が怨霊たちに引きずり込まれました…", "プレイ中のみ脱出段階へスキップできます。", "テスト:封印の場面から脱出段階へスキップします。"],
"zhs": ["红雾正从湖中涌来!碰到就会被怨灵缠住。跑在它前面,或者直接冲过去!", "怨灵们抓住了你的脚踝!快离开红雾!", "{1} 被怨灵们拖走了……", "只有在游戏进行中才能跳到逃脱阶段。", "测试:从封印场景开始跳到逃脱阶段。"],
"zht": ["紅霧正從湖中湧來!碰到就會被怨靈纏住。跑在它前面,或者直接衝過去!", "怨靈們抓住了你的腳踝!快離開紅霧!", "{1} 被怨靈們拖走了……", "只有在遊戲進行中才能跳到逃脫階段。", "測試:從封印場景開始跳到逃脫階段。"],
"es": ["¡Una niebla roja avanza desde el lago! Si te toca, los espíritus te atrapan. ¡Corre por delante o atraviésala!", "¡Los espíritus te agarran los tobillos! ¡Sal de la niebla!", "Los espíritus se llevaron a {1}...", "Solo puedes saltar a la fase de escape durante una partida.", "Prueba: saltando a la fase de escape desde la escena del sellado."],
"pt": ["Uma névoa vermelha vem do lago! Se tocar em você, os espíritos te agarram. Corra na frente ou atravesse direto!", "Os espíritos estão agarrando seus tornozelos! Saia da névoa!", "{1} foi arrastado pelos espíritos...", "Só dá para pular para a fase de fuga durante uma partida.", "Teste: pulando para a fase de fuga a partir da cena do selamento."],
"fr": ["Une brume rouge déferle depuis le lac ! Si elle vous touche, les esprits vous saisissent. Devancez-la ou traversez-la !", "Les esprits vous agrippent les chevilles ! Sortez de la brume !", "{1} a été emporté par les esprits...", "On ne peut passer à la phase de fuite que pendant une partie.", "Test : passage à la phase de fuite à partir de la scène du scellement."],
"de": ["Roter Nebel wälzt sich vom See heran! Berührt er dich, packen dich die Geister. Lauf ihm davon oder mitten hindurch!", "Die Geister klammern sich an deine Knöchel! Raus aus dem Nebel!", "{1} wurde von den Geistern fortgezerrt...", "Zur Fluchtphase kann nur während einer Runde gesprungen werden.", "Test: Sprung zur Fluchtphase, beginnend mit der Versiegelungsszene."],
"it": ["Una nebbia rossa avanza dal lago! Se ti tocca, gli spiriti ti afferrano. Corri davanti a lei o attraversala!", "Gli spiriti ti afferrano le caviglie! Esci dalla nebbia!", "{1} è stato trascinato via dagli spiriti...", "Puoi saltare alla fase di fuga solo durante una partita.", "Test: salto alla fase di fuga a partire dalla scena del sigillo."],
"pl": ["Znad jeziora nadciąga czerwona mgła! Dotknie cię, a duchy cię pochwycą. Uciekaj przed nią albo przebij się na wylot!", "Duchy chwytają cię za kostki! Wyjdź z mgły!", "Duchy porwały gracza {1}...", "Do fazy ucieczki można przeskoczyć tylko w trakcie rozgrywki.", "Test: przeskok do fazy ucieczki, od sceny pieczętowania."],
"ru": ["С озера надвигается красный туман! Коснётся — и духи схватят тебя. Беги впереди него или прорывайся насквозь!", "Духи хватают тебя за лодыжки! Выбирайся из тумана!", "Духи утащили игрока {1}...", "Перейти к этапу побега можно только во время игры.", "Тест: переход к этапу побега, начиная со сцены запечатывания."],
"tr": ["Gölden kızıl bir sis geliyor! Dokunursa ruhlar seni yakalar. Önünde koş ya da içinden geç!", "Ruhlar bileklerine yapışıyor! Sisten çık!", "{1} ruhlar tarafından sürüklendi...", "Kaçış aşamasına yalnızca oyun sırasında geçilebilir.", "Test: mühürleme sahnesinden başlayarak kaçış aşamasına geçiliyor."],
"ar": ["ضباب أحمر يزحف من البحيرة! إن لمسك أمسكت بك الأرواح. اسبقه أو اخترقه مباشرة!", "الأرواح تمسك بكاحليك! اخرج من الضباب!", "سحبت الأرواح {1}...", "لا يمكن الانتقال إلى مرحلة الهروب إلا أثناء اللعب.", "اختبار: الانتقال إلى مرحلة الهروب بدءاً من مشهد الختم."],
"id": ["Kabut merah datang dari danau! Kalau tersentuh, arwah-arwah akan mencengkerammu. Lari di depannya atau terobos saja!", "Arwah-arwah mencengkeram pergelangan kakimu! Keluar dari kabut!", "{1} diseret oleh para arwah...", "Hanya bisa melompat ke tahap kabur saat permainan berlangsung.", "Tes: melompat ke tahap kabur, mulai dari adegan penyegelan."],
"th": ["หมอกแดงกำลังไหลมาจากทะเลสาบ! ถ้าโดนจะถูกวิญญาณจับ วิ่งนำหน้ามันหรือฝ่าทะลุไปเลย!", "วิญญาณกำลังคว้าข้อเท้า! ออกจากหมอกเร็ว!", "{1} ถูกเหล่าวิญญาณลากไป...", "ข้ามไปช่วงหลบหนีได้เฉพาะตอนกำลังเล่นเท่านั้น", "ทดสอบ: ข้ามไปช่วงหลบหนี เริ่มจากฉากผนึก"],
"vi": ["Sương đỏ đang tràn lên từ hồ! Chạm vào là bị oan hồn tóm lấy. Chạy trước nó hoặc lao thẳng xuyên qua!", "Oan hồn đang níu cổ chân bạn! Ra khỏi màn sương!", "{1} đã bị các oan hồn lôi đi...", "Chỉ có thể chuyển sang giai đoạn thoát thân khi đang chơi.", "Thử nghiệm: chuyển sang giai đoạn thoát thân, bắt đầu từ cảnh phong ấn."],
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
