"""숨는 초가집 문구를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = [
"숨기",
"나가기",
"초가집",
"문밖에 무언가 서 있다...",
"문이 부서져 더는 숨을 수 없다.",
"누군가 이미 안에 숨어 있다.",
"귀신이 들어가는 것을 봤다! 문이 버티지 못한다...",
"랜턴 불빛이 문틈으로 새어 나간다. 랜턴을 꺼라!",
"숨었다. 랜턴을 끄고 숨을 죽여라.",
"문이 덜컹거린다... 나갈 수 없다!",
"길가의 초가집에 숨을 수 있습니다. 하지만 귀신이 보는 앞에서 들어가면 문을 부수고 끌어냅니다. 따돌린 뒤에 숨으세요.",
]
T = {
"en": ["Hide", "Leave", "Thatched Hut", "Something is standing outside the door...", "The door is broken. You can't hide here anymore.", "Someone is already hiding inside.", "The ghost saw you go in! The door won't hold...", "Your lantern light is leaking through the door. Turn it off!", "You're hidden. Lantern off and hold your breath.", "The door is rattling... You can't get out!", "You can hide in the thatched huts by the path. But if the ghost sees you go in, it breaks the door and drags you out. Lose it first, then hide."],
"ja": ["隠れる", "出る", "わらぶきの家", "戸の外に何かが立っている…", "戸が壊れて、もう隠れられない。", "すでに誰かが中に隠れている。", "入るところを幽霊に見られた！戸がもたない…", "ランタンの光が戸の隙間から漏れている。ランタンを消せ！", "隠れた。ランタンを消して息をひそめろ。", "戸がガタガタ鳴っている…出られない！", "道ばたのわらぶきの家に隠れられます。ただし、幽霊の目の前で入ると戸を壊して引きずり出されます。振り切ってから隠れましょう。"],
"zhs": ["躲藏", "出去", "茅草屋", "门外站着什么东西……", "门已经坏了，不能再躲在这里。", "已经有人躲在里面了。", "鬼看见你进去了！门撑不住了……", "灯光从门缝漏出去了。快关掉提灯！", "躲好了。关掉提灯，屏住呼吸。", "门在哐哐作响……出不去了！", "可以躲进路边的茅草屋。但如果在鬼眼前进去，它会破门把你拖出来。先甩掉它再躲。"],
"zht": ["躲藏", "出去", "茅草屋", "門外站著什麼東西……", "門已經壞了，不能再躲在這裡。", "已經有人躲在裡面了。", "鬼看見你進去了！門撐不住了……", "燈光從門縫漏出去了。快關掉提燈！", "躲好了。關掉提燈，屏住呼吸。", "門在哐哐作響……出不去了！", "可以躲進路邊的茅草屋。但如果在鬼眼前進去，它會破門把你拖出來。先甩掉它再躲。"],
"es": ["Esconderse", "Salir", "Choza de paja", "Hay algo de pie al otro lado de la puerta...", "La puerta está rota. Ya no puedes esconderte aquí.", "Ya hay alguien escondido dentro.", "¡El fantasma te vio entrar! La puerta no aguantará...", "La luz del farol se escapa por la puerta. ¡Apágalo!", "Estás escondido. Apaga el farol y contén la respiración.", "La puerta tiembla... ¡No puedes salir!", "Puedes esconderte en las chozas de paja junto al camino. Pero si el fantasma te ve entrar, rompe la puerta y te saca a rastras. Despístalo primero y luego escóndete."],
"pt": ["Esconder-se", "Sair", "Cabana de palha", "Tem algo parado do lado de fora da porta...", "A porta quebrou. Não dá mais para se esconder aqui.", "Já tem alguém escondido lá dentro.", "O fantasma viu você entrar! A porta não vai aguentar...", "A luz da lanterna está vazando pela porta. Apague!", "Você se escondeu. Apague a lanterna e prenda a respiração.", "A porta está tremendo... Não dá para sair!", "Você pode se esconder nas cabanas de palha à beira do caminho. Mas se o fantasma vir você entrar, ele quebra a porta e arrasta você para fora. Despiste-o antes de se esconder."],
"fr": ["Se cacher", "Sortir", "Chaumière", "Quelque chose se tient derrière la porte...", "La porte est cassée. Impossible de se cacher ici.", "Quelqu'un se cache déjà à l'intérieur.", "Le fantôme vous a vu entrer ! La porte ne tiendra pas...", "La lumière de la lanterne filtre par la porte. Éteignez-la !", "Vous êtes caché. Éteignez la lanterne et retenez votre souffle.", "La porte tremble... Impossible de sortir !", "Vous pouvez vous cacher dans les chaumières au bord du chemin. Mais si le fantôme vous voit entrer, il brise la porte et vous traîne dehors. Semez-le d'abord, puis cachez-vous."],
"de": ["Verstecken", "Rausgehen", "Strohhütte", "Etwas steht draußen vor der Tür...", "Die Tür ist kaputt. Hier kannst du dich nicht mehr verstecken.", "Drinnen versteckt sich schon jemand.", "Der Geist hat dich hineingehen sehen! Die Tür hält nicht...", "Das Laternenlicht dringt durch die Tür. Mach sie aus!", "Du bist versteckt. Laterne aus und Atem anhalten.", "Die Tür rüttelt... Du kommst nicht raus!", "Du kannst dich in den Strohhütten am Weg verstecken. Sieht der Geist dich aber hineingehen, bricht er die Tür auf und zerrt dich heraus. Erst abhängen, dann verstecken."],
"it": ["Nasconditi", "Esci", "Capanna di paglia", "Qualcosa è in piedi fuori dalla porta...", "La porta è rotta. Non puoi più nasconderti qui.", "Qualcuno è già nascosto dentro.", "Il fantasma ti ha visto entrare! La porta non reggerà...", "La luce della lanterna filtra dalla porta. Spegnila!", "Sei nascosto. Spegni la lanterna e trattieni il respiro.", "La porta trema... Non puoi uscire!", "Puoi nasconderti nelle capanne di paglia lungo il sentiero. Ma se il fantasma ti vede entrare, sfonda la porta e ti trascina fuori. Prima seminalo, poi nasconditi."],
"pl": ["Ukryj się", "Wyjdź", "Chata kryta strzechą", "Coś stoi za drzwiami...", "Drzwi są wyłamane. Tu już się nie ukryjesz.", "Ktoś już się tu ukrywa.", "Duch widział, jak wchodzisz! Drzwi nie wytrzymają...", "Światło latarni przebija przez drzwi. Zgaś ją!", "Jesteś w ukryciu. Zgaś latarnię i wstrzymaj oddech.", "Drzwi się trzęsą... Nie możesz wyjść!", "Możesz ukryć się w chatach przy ścieżce. Ale jeśli duch zobaczy, jak wchodzisz, wyłamie drzwi i wyciągnie cię na zewnątrz. Najpierw go zgub, potem się ukryj."],
"ru": ["Спрятаться", "Выйти", "Соломенная хижина", "За дверью кто-то стоит...", "Дверь сломана. Здесь больше не спрятаться.", "Внутри уже кто-то прячется.", "Призрак видел, как ты вошёл! Дверь не выдержит...", "Свет фонаря пробивается сквозь дверь. Погаси его!", "Ты спрятался. Погаси фонарь и затаи дыхание.", "Дверь трясётся... Выйти нельзя!", "Можно спрятаться в соломенных хижинах у тропы. Но если призрак увидит, как ты входишь, он выломает дверь и вытащит тебя. Сначала оторвись от него, потом прячься."],
"tr": ["Saklan", "Çık", "Saz damlı kulübe", "Kapının dışında bir şey duruyor...", "Kapı kırıldı. Artık burada saklanamazsın.", "İçeride zaten biri saklanıyor.", "Hayalet içeri girdiğini gördü! Kapı dayanmayacak...", "Fener ışığı kapıdan sızıyor. Feneri kapat!", "Saklandın. Feneri kapat ve nefesini tut.", "Kapı sarsılıyor... Çıkamazsın!", "Yol kenarındaki saz damlı kulübelere saklanabilirsin. Ama hayalet içeri girdiğini görürse kapıyı kırıp seni dışarı sürükler. Önce izini kaybettir, sonra saklan."],
"ar": ["اختبئ", "اخرج", "كوخ القش", "شيء ما يقف خارج الباب...", "الباب مكسور. لا يمكنك الاختباء هنا بعد الآن.", "هناك من يختبئ في الداخل بالفعل.", "رآك الشبح وأنت تدخل! الباب لن يصمد...", "ضوء الفانوس يتسرب من الباب. أطفئه!", "أنت مختبئ. أطفئ الفانوس واحبس أنفاسك.", "الباب يهتز... لا يمكنك الخروج!", "يمكنك الاختباء في أكواخ القش بجانب الطريق. لكن إذا رآك الشبح وأنت تدخل فسيكسر الباب ويسحبك للخارج. تخلّص منه أولاً ثم اختبئ."],
"id": ["Sembunyi", "Keluar", "Gubuk jerami", "Ada sesuatu yang berdiri di luar pintu...", "Pintunya rusak. Tidak bisa bersembunyi di sini lagi.", "Sudah ada yang bersembunyi di dalam.", "Hantu melihatmu masuk! Pintunya tidak akan tahan...", "Cahaya lentera bocor lewat pintu. Matikan!", "Kamu bersembunyi. Matikan lentera dan tahan napas.", "Pintunya berguncang... Tidak bisa keluar!", "Kamu bisa bersembunyi di gubuk jerami di tepi jalan. Tapi kalau hantu melihatmu masuk, ia akan mendobrak pintu dan menyeretmu keluar. Lepas dulu dari kejarannya, baru bersembunyi."],
"th": ["ซ่อนตัว", "ออกไป", "กระท่อมหลังคาฟาง", "มีบางอย่างยืนอยู่นอกประตู...", "ประตูพังแล้ว ซ่อนที่นี่ไม่ได้อีก", "มีคนซ่อนอยู่ข้างในแล้ว", "ผีเห็นตอนเข้าไป! ประตูจะทนไม่ไหว...", "แสงตะเกียงลอดออกทางประตู ดับตะเกียงเร็ว!", "ซ่อนตัวแล้ว ดับตะเกียงและกลั้นหายใจไว้", "ประตูสั่นกึกกัก... ออกไปไม่ได้!", "ซ่อนตัวในกระท่อมหลังคาฟางริมทางได้ แต่ถ้าผีเห็นตอนเข้าไป มันจะพังประตูแล้วลากออกมา หนีให้พ้นก่อนแล้วค่อยซ่อน"],
"vi": ["Trốn", "Ra ngoài", "Nhà tranh", "Có thứ gì đó đang đứng ngoài cửa...", "Cửa đã vỡ. Không thể trốn ở đây nữa.", "Đã có người trốn bên trong.", "Con ma đã thấy bạn vào! Cánh cửa sẽ không trụ nổi...", "Ánh đèn lọt qua khe cửa. Tắt đèn đi!", "Bạn đã trốn. Tắt đèn và nín thở.", "Cửa đang rung bần bật... Không ra được!", "Bạn có thể trốn trong những ngôi nhà tranh ven đường. Nhưng nếu con ma thấy bạn vào, nó sẽ phá cửa và lôi bạn ra. Hãy cắt đuôi nó rồi mới trốn."],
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
