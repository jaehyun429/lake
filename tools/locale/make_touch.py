"""터치 기기용 문구(src/shared/Locale/Touch.luau)를 만든다: 키보드 글쇠를 누르라는 말을 빼거나 화면 버튼 이름으로 바꾼 것.
글쇠 표시만 빼면 되는 문구는 각 언어 파일의 번역에서 자동으로 만들고, 문장을 고쳐야 하는 것은 아래 M 에 직접 적는다.
사용: python3 tools/locale/make_touch.py"""
import json, pathlib, re
root = pathlib.Path(__file__).resolve().parents[2]
loc = root / "src/shared/Locale"
K_LAN_OFF, K_LAN_ON = "랜턴 꺼짐  [F]", "랜턴 켜짐  [F]"
K_CLOSE = "[E] 닫기 · 멀어지면 닫힘"
K_CARRY = "양동이 들고 있음 (느려짐 · G 버리기)"
K_FILLED = "양동이를 채웠습니다. 제단으로 가져가세요. (느려짐 · G 로 버리기)"
K_ROOM = "%d번 방 · %d인 · %s 으로 정했습니다   [R] 다시 정하기"
K_SPEC = "관전 중: %s   (← → 전환)"
K_DARK = "어두워서 읽을 수 없다. 랜턴을 켜세요. [F]"
K_BOARD = "쫓기면 랜턴을 끄고 달려라. 발목을 잡히면 스페이스바 연타."
K_TIP = "발목을 잡히면 스페이스바를 연타해 뿌리치세요. 스스로 뿌리칠 수 있는 횟수는 정해져 있습니다."
K_REV, K_REV2 = "부활하기 [V] · %d초", "부활권 쓰기 [V] (%d장) · %d초"
K_OBJ = "[%s] 물가에서 푸르게 빛나는 자리를 찾아 물을 긷고, 사당의 항아리 %d개를 채우세요. 랜턴(F)을 켜면 그 여자가 곧바로 찾아옵니다."
K_WATER = "물은 아무 데서나 뜰 수 없습니다. 호수 둘레에 푸르게 빛나는 자리가 다섯 곳 있습니다. 거기서 [E] 를 누르고 가만히 서 있으면 양동이가 찹니다."
K_JAR = "찬 양동이를 사당의 항아리 앞으로 가져가 [E] 를 길게 눌러 부으세요. 항아리 하나를 채우려면 여러 번 날라야 합니다."
K_NOTES = "찾은 쪽지 %d / %d · [←][→] 넘기기 · [N] 닫기"
K_GRAB = "발목을 잡혔다!\n[스페이스바] 를 연타해서 뿌리치세요!"
K_GRAB_TOUCH = "발목을 잡혔다!\n[뿌리치기] 버튼을 연타하세요!"
# 직접 고쳐 쓴 문장: (게시판 줄, 도움말, 물 긷기, 항아리 붓기). {MASH} = 그 언어의 '뿌리치기' 버튼 이름
M = {
"ko": ["쫓기면 랜턴을 끄고 달려라. 발목을 잡히면 [{MASH}] 버튼 연타.", "발목을 잡히면 [{MASH}] 버튼을 연타해 뿌리치세요. 스스로 뿌리칠 수 있는 횟수는 정해져 있습니다.", "물은 아무 데서나 뜰 수 없습니다. 호수 둘레에 푸르게 빛나는 자리가 다섯 곳 있습니다. 거기서 화면에 뜨는 단추를 누르고 가만히 서 있으면 양동이가 찹니다.", "찬 양동이를 사당의 항아리 앞으로 가져가 화면에 뜨는 단추를 길게 눌러 부으세요. 항아리 하나를 채우려면 여러 번 날라야 합니다."],
"en": ["If it chases you, lantern off and run. If it grabs your ankle, mash the [{MASH}] button.", "If it grabs your ankle, mash the [{MASH}] button to break free. You can only do that a limited number of times.", "You cannot draw water just anywhere. There are five spots around the lake that glow blue. Tap the on-screen prompt there and stand still until your bucket fills.", "Carry the full bucket to a shrine jar and hold the on-screen prompt to pour. One jar takes several trips."],
"ja": ["追われたらランタンを消して走れ。足首をつかまれたら[{MASH}]ボタンを連打。", "足首をつかまれたら[{MASH}]ボタンを連打して振りほどきましょう。自力で振りほどける回数には限りがあります。", "水はどこでも汲めるわけではありません。湖のまわりに青く光る場所が五か所あります。そこで画面に出るボタンを押してじっと立っていると、桶に水がたまります。", "水の入った桶を祠の甕の前まで運び、画面に出るボタンを長押しして注ぎましょう。甕ひとつを満たすには何度も運ぶ必要があります。"],
"zhs": ["被追时关掉提灯快跑。被抓住脚踝就连按[{MASH}]按钮。", "被抓住脚踝时连按[{MASH}]按钮挣脱。能自己挣脱的次数是有限的。", "不是哪里都能打水。湖边有五处发蓝光的地方。在那里点屏幕上出现的按钮并站着不动,水桶就会装满。", "把装满的水桶提到祠堂的水缸前,长按屏幕上出现的按钮倒水。装满一个水缸要来回好几趟。"],
"zht": ["被追時關掉提燈快跑。被抓住腳踝就連按[{MASH}]按鈕。", "被抓住腳踝時連按[{MASH}]按鈕掙脫。能自己掙脫的次數是有限的。", "不是哪裡都能打水。湖邊有五處發藍光的地方。在那裡點螢幕上出現的按鈕並站著不動,水桶就會裝滿。", "把裝滿的水桶提到祠堂的水缸前,長按螢幕上出現的按鈕倒水。裝滿一個水缸要來回好幾趟。"],
"es": ["Si te persigue, apaga el farol y corre. Si te agarra el tobillo, pulsa rápido el botón [{MASH}].", "Si te agarra el tobillo, pulsa rápido el botón [{MASH}] para soltarte. Solo puedes hacerlo un número limitado de veces.", "No se puede sacar agua en cualquier parte. Hay cinco puntos alrededor del lago que brillan en azul. Toca allí el botón que aparece en pantalla y quédate quieto hasta que se llene el cubo.", "Lleva el cubo lleno hasta una tinaja del santuario y mantén pulsado el botón que aparece en pantalla para verter. Llenar una tinaja requiere varios viajes."],
"pt": ["Se ele te perseguir, apague a lanterna e corra. Se agarrar seu tornozelo, aperte rápido o botão [{MASH}].", "Se ele agarrar seu tornozelo, aperte rápido o botão [{MASH}] para se soltar. Você só pode fazer isso um número limitado de vezes.", "Não dá para pegar água em qualquer lugar. Há cinco pontos ao redor do lago que brilham em azul. Toque ali no botão que aparece na tela e fique parado até o balde encher.", "Leve o balde cheio até um pote do santuário e segure o botão que aparece na tela para despejar. Encher um pote exige várias viagens."],
"fr": ["S'il vous poursuit, éteignez la lanterne et courez. S'il attrape votre cheville, martelez le bouton [{MASH}].", "S'il attrape votre cheville, martelez le bouton [{MASH}] pour vous libérer. Vous ne pouvez le faire qu'un nombre limité de fois.", "On ne peut pas puiser de l'eau n'importe où. Il y a cinq endroits autour du lac qui brillent en bleu. Touchez-y le bouton qui apparaît à l'écran et restez immobile jusqu'à ce que le seau soit plein.", "Portez le seau plein jusqu'à une jarre du sanctuaire et maintenez le bouton qui apparaît à l'écran pour verser. Remplir une jarre demande plusieurs trajets."],
"de": ["Wenn er dich jagt: Laterne aus und lauf. Packt er deinen Knöchel, tippe schnell immer wieder auf [{MASH}].", "Packt er deinen Knöchel, tippe schnell immer wieder auf [{MASH}], um dich loszureißen. Das geht nur begrenzt oft.", "Wasser lässt sich nicht überall schöpfen. Rund um den See gibt es fünf blau leuchtende Stellen. Tippe dort auf die eingeblendete Schaltfläche und bleib stehen, bis der Eimer voll ist.", "Trag den vollen Eimer zu einem Krug am Schrein und halte die eingeblendete Schaltfläche gedrückt, um zu gießen. Für einen Krug brauchst du mehrere Gänge."],
"it": ["Se ti insegue, spegni la lanterna e corri. Se ti afferra la caviglia, premi a raffica il pulsante [{MASH}].", "Se ti afferra la caviglia, premi a raffica il pulsante [{MASH}] per liberarti. Puoi farlo solo un numero limitato di volte.", "Non si può attingere acqua ovunque. Ci sono cinque punti intorno al lago che brillano di blu. Lì tocca il pulsante che appare sullo schermo e resta fermo finché il secchio non è pieno.", "Porta il secchio pieno a una giara del santuario e tieni premuto il pulsante che appare sullo schermo per versare. Per riempire una giara servono più viaggi."],
"pl": ["Gdy cię goni, zgaś latarnię i uciekaj. Gdy złapie cię za kostkę, wciskaj szybko przycisk [{MASH}].", "Gdy złapie cię za kostkę, wciskaj szybko przycisk [{MASH}], by się wyrwać. Możesz to zrobić tylko ograniczoną liczbę razy.", "Wody nie da się nabrać byle gdzie. Wokół jeziora jest pięć miejsc świecących na niebiesko. Dotknij tam przycisku, który pojawi się na ekranie, i stój w miejscu, aż wiadro się napełni.", "Zanieś pełne wiadro do dzbana przy kapliczce i przytrzymaj przycisk, który pojawi się na ekranie, aby wlać wodę. Napełnienie jednego dzbana wymaga kilku kursów."],
"ru": ["Если гонится — гаси фонарь и беги. Если схватит за лодыжку — быстро жми кнопку [{MASH}].", "Если схватит за лодыжку, быстро жми кнопку [{MASH}], чтобы вырваться. Вырваться самому можно лишь ограниченное число раз.", "Воду нельзя набрать где попало. Вокруг озера есть пять мест, светящихся синим. Нажми там кнопку, которая появится на экране, и стой на месте, пока ведро не наполнится.", "Отнеси полное ведро к кувшину у святилища и удерживай кнопку, которая появится на экране, чтобы вылить воду. Чтобы наполнить один кувшин, нужно несколько ходок."],
"tr": ["Kovalarsa feneri kapat ve koş. Bileğini yakalarsa [{MASH}] düğmesine art arda bas.", "Bileğini yakalarsa kurtulmak için [{MASH}] düğmesine art arda bas. Bunu yalnızca sınırlı sayıda yapabilirsin.", "Her yerden su çekemezsin. Gölün çevresinde mavi parlayan beş nokta var. Orada ekranda beliren düğmeye dokun ve kovan dolana kadar kıpırdamadan dur.", "Dolu kovayı tapınaktaki küpün önüne götür ve dökmek için ekranda beliren düğmeyi basılı tut. Bir küpü doldurmak için birkaç sefer gerekir."],
"ar": ["إذا طاردك فأطفئ الفانوس واركض. إذا أمسك بكاحلك فاضغط بسرعة على زر [{MASH}].", "إذا أمسك بكاحلك فاضغط بسرعة على زر [{MASH}] لتتحرر. يمكنك فعل ذلك عدداً محدوداً من المرات فقط.", "لا يمكن سحب الماء من أي مكان. هناك خمس نقاط حول البحيرة تتوهج بالأزرق. اضغط هناك على الزر الذي يظهر على الشاشة وقف ساكناً حتى يمتلئ الدلو.", "احمل الدلو الممتلئ إلى جرة المزار واضغط مطولاً على الزر الذي يظهر على الشاشة لتصب الماء. ملء جرة واحدة يحتاج إلى عدة رحلات."],
"id": ["Kalau dikejar, matikan lentera dan lari. Kalau pergelangan kakimu dicengkeram, tekan cepat tombol [{MASH}].", "Kalau pergelangan kakimu dicengkeram, tekan cepat tombol [{MASH}] untuk melepaskan diri. Itu hanya bisa dilakukan beberapa kali.", "Air tidak bisa ditimba di sembarang tempat. Ada lima titik di sekeliling danau yang bercahaya biru. Ketuk tombol yang muncul di layar di sana dan diam sampai embermu penuh.", "Bawa ember penuh ke tempayan di kuil dan tahan tombol yang muncul di layar untuk menuang. Satu tempayan perlu beberapa kali angkut."],
"th": ["ถ้าถูกไล่ ให้ดับตะเกียงแล้ววิ่ง ถ้าถูกจับข้อเท้า ให้กดปุ่ม [{MASH}] รัว ๆ", "ถ้าถูกจับข้อเท้า ให้กดปุ่ม [{MASH}] รัว ๆ เพื่อสลัดให้หลุด สลัดเองได้จำกัดจำนวนครั้ง", "ตักน้ำที่ไหนก็ได้ไม่ได้ รอบทะเลสาบมีจุดเรืองแสงสีฟ้าห้าแห่ง แตะปุ่มที่ขึ้นบนหน้าจอตรงนั้นแล้วยืนนิ่ง ๆ จนถังเต็ม", "ถือถังที่เต็มไปที่โอ่งของศาล แล้วแตะปุ่มที่ขึ้นบนหน้าจอค้างไว้เพื่อเท โอ่งหนึ่งใบต้องขนหลายรอบ"],
"vi": ["Nếu bị đuổi, tắt đèn và chạy. Nếu bị nắm cổ chân, bấm liên tục nút [{MASH}].", "Nếu bị nắm cổ chân, bấm liên tục nút [{MASH}] để thoát ra. Bạn chỉ tự thoát được một số lần nhất định.", "Không phải chỗ nào cũng múc được nước. Quanh hồ có năm điểm phát sáng màu xanh. Chạm vào nút hiện trên màn hình ở đó và đứng yên cho đến khi xô đầy.", "Mang xô đầy tới chum ở miếu và giữ nút hiện trên màn hình để đổ. Một chum phải gánh nhiều lượt mới đầy."],
}
def lua(s): return json.dumps(s, ensure_ascii=False)
out = ["-- 터치 기기용 문구: 키보드 글쇠를 누르라는 말을 빼거나 화면 버튼 이름으로 바꾼 것. 원문(한국어) → 그 언어의 터치용 문구.",
       "-- tools/locale/make_touch.py 가 만든 파일. 직접 고치지 말고 그 스크립트를 고쳐 다시 만들 것", "return {"]
bad = 0
for lang in ["ko"] + sorted(m for m in M if m != "ko"):
    if lang == "ko":
        S = None
        tr = lambda k: re.sub(r"%[sd]", lambda m, c=iter(range(1, 9)): "{%d}" % next(c), k)
        names = {"MASH": "뿌리치기", "DROP": "버리기", "ROOM": "방 설정"}
    else:
        S = json.loads((loc / f"{lang}.json").read_text())["Strings"]
        tr = lambda k: S[k]
        names = {"MASH": S["뿌리치기"], "DROP": S["버리기"], "ROOM": S["방 설정"]}
    def strip(k, pat):
        v = tr(k); r = re.sub(pat, "", v)
        assert r != v, (lang, k, v)
        return r.strip()
    t = {}
    t[K_LAN_OFF] = strip(K_LAN_OFF, r"\s*\[F\]"); t[K_LAN_ON] = strip(K_LAN_ON, r"\s*\[F\]")
    t[K_DARK] = strip(K_DARK, r"\s*\[F\]")
    t[K_REV] = strip(K_REV, r"\s*\[V\]"); t[K_REV2] = strip(K_REV2, r"\s*\[V\]")
    t[K_SPEC] = strip(K_SPEC, r"\s*[（(]← →[^)）]*[)）]")
    t[K_OBJ] = strip(K_OBJ, r"\s*[（(]F[)）]")
    v = tr(K_NOTES); t[K_NOTES] = v.split(" · ")[0]; assert "[" not in t[K_NOTES], (lang, v)
    v = tr(K_CLOSE); last = v.split(" · ")[-1]; assert "[" not in last, (lang, v); t[K_CLOSE] = last[:1].upper() + last[1:]
    for k in (K_CARRY, K_FILLED):
        v = tr(k); m = re.search(r"([（(])([^·()（）]*)·[^()（）]*([)）])", v); assert m, (lang, v)
        t[k] = v[:m.start()] + m.group(1) + m.group(2) + "· [" + names["DROP"] + "]" + m.group(3) + v[m.end():]
    v = tr(K_ROOM); assert "[R]" in v, (lang, v); t[K_ROOM] = v.replace("[R]", "[" + names["ROOM"] + "]")
    t[K_GRAB] = tr(K_GRAB_TOUCH)
    for k, v in zip((K_BOARD, K_TIP, K_WATER, K_JAR), M[lang]): t[k] = v.replace("{MASH}", names["MASH"])
    if lang == "ko":
        t["%d.  %s"] = "{1}.  {2}"  # 게시판의 번호 붙은 줄: 번호를 떼고 속 문장을 다시 찾게 함 (다른 언어는 언어 파일에 이미 있음)
    for k, v in t.items():
        want = set(str(i) for i in range(1, len(re.findall(r"%[sd]", k)) + 1)); got = set(re.findall(r"\{(\d+)\}", v))
        if want != got or re.search(r"\[(F|E|V|R|N|G|←|→)\]|\(F\)", v) or (lang != "ko" and re.search(r"[가-힣]", v)):
            bad += 1; print("문제:", lang, k[:30], "→", v)
    out.append("\t%s = {" % lang)
    for k, v in t.items(): out.append("\t\t[%s] = %s," % (lua(k), lua(v)))
    out.append("\t},")
out.append("}")
(loc / "Touch.luau").write_text("\n".join(out) + "\n")
print("언어", len(M), "문구", len(t), "문제", bad)
