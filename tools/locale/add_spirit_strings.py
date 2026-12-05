"""탈출 단계의 원령들 문구를 모든 언어 파일에 넣고, 붉은 안개 때 쓰던 문구는 지운다."""
import json, pathlib
OLD = ["호수에서 붉은 안개가 밀려온다! 닿으면 원령에게 붙들린다. 앞서 달리거나 뚫고 지나가라!", "원령들이 발목을 붙든다! 안개에서 벗어나라!"]
K = ["그 여자에게 붙들려 있던 원령들이 풀려났다! 붙잡히기 전에 문으로 달려라!", "원령이 달라붙었다! 연타해서 떼어내라. 다섯이 붙으면 끌려간다!"]
T = {
"en": ["The spirits she held captive are loose! Run for the gate before they catch you!", "A spirit is clinging to you! Mash to shake it off. Five of them and you're dragged away!"],
"ja": ["あの女に捕らわれていた怨霊たちが解き放たれた!捕まる前に門へ走れ!", "怨霊がしがみついた!連打で振りほどけ。五体つくと引きずり込まれる!"],
"zhs": ["被那个女人困住的怨灵们挣脱了!趁被抓住之前跑向大门!", "怨灵缠上你了!连按把它甩掉。缠上五个就会被拖走!"],
"zht": ["被那個女人困住的怨靈們掙脫了!趁被抓住之前跑向大門!", "怨靈纏上你了!連按把它甩掉。纏上五個就會被拖走!"],
"es": ["¡Los espíritus que ella tenía atrapados están libres! ¡Corre a la puerta antes de que te alcancen!", "¡Un espíritu se te ha pegado! Pulsa rápido para quitártelo. ¡Con cinco te arrastran!"],
"pt": ["Os espíritos que ela mantinha presos estão soltos! Corra para o portão antes que te peguem!", "Um espírito grudou em você! Aperte rápido para se soltar. Com cinco, você é arrastado!"],
"fr": ["Les esprits qu'elle retenait sont libres ! Courez vers le portail avant qu'ils ne vous attrapent !", "Un esprit s'accroche à vous ! Martelez pour le décrocher. À cinq, ils vous emportent !"],
"de": ["Die Geister, die sie gefangen hielt, sind frei! Lauf zum Tor, bevor sie dich erwischen!", "Ein Geist klammert sich an dich! Hämmere, um ihn abzuschütteln. Bei fünf zerren sie dich fort!"],
"it": ["Gli spiriti che lei teneva prigionieri sono liberi! Corri al cancello prima che ti prendano!", "Uno spirito ti si è aggrappato! Premi a raffica per staccarlo. Con cinque ti trascinano via!"],
"pl": ["Duchy, które więziła, są wolne! Biegnij do bramy, zanim cię dopadną!", "Duch się do ciebie przyczepił! Wciskaj szybko, by go strząsnąć. Pięć i cię porwą!"],
"ru": ["Духи, которых она держала в плену, вырвались! Беги к воротам, пока тебя не схватили!", "Дух вцепился в тебя! Жми быстро, чтобы стряхнуть. Пятеро — и тебя утащат!"],
"tr": ["Onun tutsak ettiği ruhlar serbest kaldı! Yakalanmadan kapıya koş!", "Bir ruh sana yapıştı! Hızlıca basarak silkele. Beş tane olursa sürüklenirsin!"],
"ar": ["الأرواح التي كانت تحتجزها تحررت! اركض إلى البوابة قبل أن تمسك بك!", "روح تتشبث بك! اضغط بسرعة لتتخلص منها. خمس أرواح وسيسحبونك!"],
"id": ["Arwah-arwah yang ditawannya telah lepas! Lari ke gerbang sebelum tertangkap!", "Arwah menempel padamu! Tekan cepat untuk melepaskannya. Lima arwah dan kamu diseret!"],
"th": ["เหล่าวิญญาณที่นางกักขังไว้หลุดออกมาแล้ว! วิ่งไปที่ประตูก่อนจะถูกจับ!", "วิญญาณเกาะตัวแล้ว! กดรัว ๆ เพื่อสลัดออก ถ้าเกาะครบห้าจะถูกลากไป!"],
"vi": ["Những oan hồn bị ả giam giữ đã thoát ra! Chạy tới cổng trước khi bị bắt!", "Oan hồn đang bám lấy bạn! Bấm liên tục để hất ra. Đủ năm con là bị lôi đi!"],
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
