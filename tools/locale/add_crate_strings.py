"""숨는 곳이 초가집에서 나무 상자로 바뀌며 달라진 문구를 모든 언어 파일에 넣고, 안 쓰게 된 문구는 지운다."""
import json, pathlib
OLD = [
"초가집",
"창밖에서 무언가 들여다본다...",
"창살이 뜯겨 나가 더는 숨을 수 없다.",
"귀신이 들어가는 것을 봤다! 창문으로 온다...",
"문이 열리지 않는다!",
"랜턴 불빛이 문틈으로 새어 나간다. 랜턴을 꺼라!",
"길가의 초가집에 숨을 수 있습니다. 하지만 귀신이 보는 앞에서 들어가면 창문을 뜯고 끌어냅니다. 따돌린 뒤에 숨으세요.",
"길가 초가집에 숨을 수 있다. 다만 그 여자가 보는 앞에서 들어가면 창문을 뜯고 끌어낸다.",
]
K = [
"나무 상자",
"틈새로 무언가 들여다본다...",
"상자가 부서져 더는 숨을 수 없다.",
"귀신이 숨는 것을 봤다! 이쪽으로 온다...",
"몸이 굳어 움직일 수 없다!",
"랜턴 불빛이 틈새로 새어 나간다. 랜턴을 꺼라!",
"길가의 나무 상자에 숨을 수 있습니다. 하지만 귀신이 보는 앞에서 숨으면 상자를 뜯고 끌어냅니다. 따돌린 뒤에 숨으세요.",
"길가의 나무 상자에 숨을 수 있다. 다만 그 여자가 보는 앞에서 숨으면 상자를 뜯고 끌어낸다.",
]
T = {
"en": ["Wooden Crate", "Something is peering in through the gap...", "The crate is broken. You can't hide here anymore.", "The ghost saw you hide! It's coming this way...", "You're frozen. You can't move!", "Your lantern light is leaking through the gaps. Turn it off!", "You can hide in the wooden crates by the path. But if the ghost sees you hide, it tears the crate open and drags you out. Lose it first, then hide.", "You can hide in the wooden crates by the path. But if she sees you hide, she tears the crate open and drags you out."],
"ja": ["木箱", "すき間から何かがのぞき込んでいる…", "箱が壊れて、もう隠れられない。", "隠れるところを幽霊に見られた！こっちへ来る…", "体がすくんで動けない！", "ランタンの光がすき間から漏れている。ランタンを消せ！", "道ばたの木箱に隠れられます。ただし、幽霊の目の前で隠れると箱を引きはがして引きずり出されます。振り切ってから隠れましょう。", "道ばたの木箱に隠れられる。ただし、あの女の目の前で隠れれば、箱を引きはがして引きずり出される。"],
"zhs": ["木箱", "有什么东西正从缝隙往里看……", "箱子坏了，不能再躲在这里。", "鬼看见你躲进去了！它朝这边来了……", "身体僵住了，动不了！", "灯光从缝隙漏出去了。快关掉提灯！", "可以躲进路边的木箱。但如果在鬼眼前躲进去，它会撕开箱子把你拖出来。先甩掉它再躲。", "可以躲进路边的木箱。但若在那个女人眼前躲进去，她会撕开箱子把你拖出来。"],
"zht": ["木箱", "有什麼東西正從縫隙往裡看……", "箱子壞了，不能再躲在這裡。", "鬼看見你躲進去了！它朝這邊來了……", "身體僵住了，動不了！", "燈光從縫隙漏出去了。快關掉提燈！", "可以躲進路邊的木箱。但如果在鬼眼前躲進去，它會撕開箱子把你拖出來。先甩掉它再躲。", "可以躲進路邊的木箱。但若在那個女人眼前躲進去，她會撕開箱子把你拖出來。"],
"es": ["Cajón de madera", "Algo se asoma por la rendija...", "El cajón está roto. Ya no puedes esconderte aquí.", "¡El fantasma te vio esconderte! Viene hacia aquí...", "Estás paralizado. ¡No puedes moverte!", "La luz del farol se escapa por las rendijas. ¡Apágalo!", "Puedes esconderte en los cajones de madera junto al camino. Pero si el fantasma te ve esconderte, destroza el cajón y te saca a rastras. Despístalo primero y luego escóndete.", "Puedes esconderte en los cajones de madera junto al camino. Pero si ella te ve esconderte, destroza el cajón y te saca a rastras."],
"pt": ["Caixote de madeira", "Algo está espiando pela fresta...", "O caixote quebrou. Não dá mais para se esconder aqui.", "O fantasma viu você se esconder! Ele está vindo para cá...", "Você travou. Não consegue se mexer!", "A luz da lanterna está vazando pelas frestas. Apague!", "Você pode se esconder nos caixotes de madeira à beira do caminho. Mas se o fantasma vir você se esconder, ele arrebenta o caixote e arrasta você para fora. Despiste-o antes de se esconder.", "Dá para se esconder nos caixotes de madeira à beira do caminho. Mas se ela vir você se esconder, arrebenta o caixote e arrasta você para fora."],
"fr": ["Caisse en bois", "Quelque chose regarde par la fente...", "La caisse est cassée. Impossible de se cacher ici.", "Le fantôme vous a vu vous cacher ! Il vient par ici...", "Vous êtes pétrifié. Impossible de bouger !", "La lumière de la lanterne filtre par les fentes. Éteignez-la !", "Vous pouvez vous cacher dans les caisses en bois au bord du chemin. Mais si le fantôme vous voit vous cacher, il éventre la caisse et vous traîne dehors. Semez-le d'abord, puis cachez-vous.", "On peut se cacher dans les caisses en bois au bord du chemin. Mais si elle vous voit vous cacher, elle éventre la caisse et vous traîne dehors."],
"de": ["Holzkiste", "Etwas späht durch den Spalt herein...", "Die Kiste ist kaputt. Hier kannst du dich nicht mehr verstecken.", "Der Geist hat gesehen, wie du dich versteckst! Er kommt hierher...", "Du bist wie erstarrt. Du kannst dich nicht bewegen!", "Das Laternenlicht dringt durch die Ritzen. Mach sie aus!", "Du kannst dich in den Holzkisten am Weg verstecken. Sieht der Geist aber, wie du dich versteckst, reißt er die Kiste auf und zerrt dich heraus. Erst abhängen, dann verstecken.", "In den Holzkisten am Weg kann man sich verstecken. Sieht sie aber, wie du dich versteckst, reißt sie die Kiste auf und zerrt dich heraus."],
"it": ["Cassa di legno", "Qualcosa sta sbirciando dalla fessura...", "La cassa è rotta. Non puoi più nasconderti qui.", "Il fantasma ti ha visto nasconderti! Sta venendo qui...", "Sei paralizzato. Non riesci a muoverti!", "La luce della lanterna filtra dalle fessure. Spegnila!", "Puoi nasconderti nelle casse di legno lungo il sentiero. Ma se il fantasma ti vede nasconderti, squarcia la cassa e ti trascina fuori. Prima seminalo, poi nasconditi.", "Puoi nasconderti nelle casse di legno lungo il sentiero. Ma se lei ti vede nasconderti, squarcia la cassa e ti trascina fuori."],
"pl": ["Drewniana skrzynia", "Coś zagląda przez szparę...", "Skrzynia jest rozbita. Tu już się nie ukryjesz.", "Duch widział, jak się chowasz! Idzie tutaj...", "Zamarłeś. Nie możesz się ruszyć!", "Światło latarni przebija przez szpary. Zgaś ją!", "Możesz ukryć się w drewnianych skrzyniach przy ścieżce. Ale jeśli duch zobaczy, jak się chowasz, rozerwie skrzynię i wyciągnie cię na zewnątrz. Najpierw go zgub, potem się ukryj.", "Można ukryć się w drewnianych skrzyniach przy ścieżce. Ale jeśli ona zobaczy, jak się chowasz, rozerwie skrzynię i wyciągnie cię na zewnątrz."],
"ru": ["Деревянный ящик", "Кто-то заглядывает в щель...", "Ящик сломан. Здесь больше не спрятаться.", "Призрак видел, как ты прячешься! Он идёт сюда...", "Ты оцепенел. Не пошевелиться!", "Свет фонаря пробивается сквозь щели. Погаси его!", "Можно спрятаться в деревянных ящиках у тропы. Но если призрак увидит, как ты прячешься, он разломает ящик и вытащит тебя. Сначала оторвись от него, потом прячься.", "Можно спрятаться в деревянных ящиках у тропы. Но если она увидит, как ты прячешься, разломает ящик и вытащит тебя."],
"tr": ["Tahta sandık", "Bir şey aralıktan içeri bakıyor...", "Sandık kırıldı. Artık burada saklanamazsın.", "Hayalet saklandığını gördü! Bu tarafa geliyor...", "Donup kaldın. Kıpırdayamıyorsun!", "Fener ışığı aralıklardan sızıyor. Feneri kapat!", "Yol kenarındaki tahta sandıklara saklanabilirsin. Ama hayalet saklandığını görürse sandığı parçalayıp seni dışarı sürükler. Önce izini kaybettir, sonra saklan.", "Yol kenarındaki tahta sandıklara saklanabilirsin. Ama o kadın saklandığını görürse sandığı parçalayıp seni dışarı sürükler."],
"ar": ["صندوق خشبي", "شيء ما يحدّق من الشق...", "الصندوق مكسور. لا يمكنك الاختباء هنا بعد الآن.", "رآك الشبح وأنت تختبئ! إنه قادم إلى هنا...", "تجمّدت في مكانك. لا يمكنك الحركة!", "ضوء الفانوس يتسرب من الشقوق. أطفئه!", "يمكنك الاختباء في الصناديق الخشبية بجانب الطريق. لكن إذا رآك الشبح وأنت تختبئ فسيمزق الصندوق ويسحبك للخارج. تخلّص منه أولاً ثم اختبئ.", "يمكنك الاختباء في الصناديق الخشبية بجانب الطريق. لكن إذا رأتك تلك المرأة وأنت تختبئ فستمزق الصندوق وتسحبك للخارج."],
"id": ["Peti kayu", "Ada sesuatu yang mengintip dari celah...", "Petinya rusak. Tidak bisa bersembunyi di sini lagi.", "Hantu melihatmu bersembunyi! Ia datang ke sini...", "Tubuhmu kaku. Tidak bisa bergerak!", "Cahaya lentera bocor lewat celah. Matikan!", "Kamu bisa bersembunyi di peti kayu di tepi jalan. Tapi kalau hantu melihatmu bersembunyi, ia akan menjebol peti dan menyeretmu keluar. Lepas dulu dari kejarannya, baru bersembunyi.", "Kamu bisa bersembunyi di peti kayu di tepi jalan. Tapi kalau perempuan itu melihatmu bersembunyi, ia menjebol peti dan menyeretmu keluar."],
"th": ["ลังไม้", "มีบางอย่างแอบมองเข้ามาทางช่อง...", "ลังพังแล้ว ซ่อนที่นี่ไม่ได้อีก", "ผีเห็นตอนซ่อน! มันกำลังมาทางนี้...", "ตัวแข็งทื่อ ขยับไม่ได้!", "แสงตะเกียงลอดออกทางช่อง ดับตะเกียงเร็ว!", "ซ่อนตัวในลังไม้ริมทางได้ แต่ถ้าผีเห็นตอนซ่อน มันจะฉีกลังแล้วลากออกมา หนีให้พ้นก่อนแล้วค่อยซ่อน", "ซ่อนตัวในลังไม้ริมทางได้ แต่ถ้าผู้หญิงคนนั้นเห็นตอนซ่อน นางจะฉีกลังแล้วลากออกมา"],
"vi": ["Thùng gỗ", "Có thứ gì đó đang nhìn vào qua khe hở...", "Thùng đã vỡ. Không thể trốn ở đây nữa.", "Con ma đã thấy bạn trốn! Nó đang tới đây...", "Bạn cứng đờ người. Không cử động được!", "Ánh đèn lọt qua khe hở. Tắt đèn đi!", "Bạn có thể trốn trong những thùng gỗ ven đường. Nhưng nếu con ma thấy bạn trốn, nó sẽ xé toang thùng và lôi bạn ra. Hãy cắt đuôi nó rồi mới trốn.", "Có thể trốn trong những thùng gỗ ven đường. Nhưng nếu người đàn bà đó thấy bạn trốn, ả sẽ xé toang thùng và lôi bạn ra."],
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
