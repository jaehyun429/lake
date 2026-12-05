"""초가집: 귀신이 문 대신 살창을 뜯는 것으로 바뀌며 달라진 문구를 모든 언어 파일에 넣고, 안 쓰게 된 문구는 지운다."""
import json, pathlib
OLD = [
"문밖에 무언가 서 있다...",
"문이 부서져 더는 숨을 수 없다.",
"귀신이 들어가는 것을 봤다! 문이 버티지 못한다...",
"문이 덜컹거린다... 나갈 수 없다!",
"길가의 초가집에 숨을 수 있습니다. 하지만 귀신이 보는 앞에서 들어가면 문을 부수고 끌어냅니다. 따돌린 뒤에 숨으세요.",
"길가 초가집에 숨을 수 있다. 다만 그 여자가 보는 앞에서 들어가면 문을 부수고 끌어낸다.",
]
K = [
"창밖에서 무언가 들여다본다...",
"창살이 뜯겨 나가 더는 숨을 수 없다.",
"귀신이 들어가는 것을 봤다! 창문으로 온다...",
"문이 열리지 않는다!",
"길가의 초가집에 숨을 수 있습니다. 하지만 귀신이 보는 앞에서 들어가면 창문을 뜯고 끌어냅니다. 따돌린 뒤에 숨으세요.",
"길가 초가집에 숨을 수 있다. 다만 그 여자가 보는 앞에서 들어가면 창문을 뜯고 끌어낸다.",
]
T = {
"en": ["Something is peering in through the window...", "The window bars are torn off. You can't hide here anymore.", "The ghost saw you go in! It's coming for the window...", "The door won't open!", "You can hide in the thatched huts by the path. But if the ghost sees you go in, it tears open the window and drags you out. Lose it first, then hide.", "You can hide in the thatched huts by the path. But if she sees you go in, she tears open the window and drags you out."],
"ja": ["窓の外から何かがのぞき込んでいる…", "窓の格子がもぎ取られて、もう隠れられない。", "入るところを幽霊に見られた！窓から来る…", "戸が開かない！", "道ばたのわらぶきの家に隠れられます。ただし、幽霊の目の前で入ると窓を引きはがして引きずり出されます。振り切ってから隠れましょう。", "道ばたのわらぶきの家に隠れられる。ただし、あの女の目の前で入れば、窓を引きはがして引きずり出される。"],
"zhs": ["有什么东西正从窗外往里看……", "窗棂被扯掉了，不能再躲在这里。", "鬼看见你进去了！它朝窗户来了……", "门打不开！", "可以躲进路边的茅草屋。但如果在鬼眼前进去，它会扯开窗户把你拖出来。先甩掉它再躲。", "可以躲进路边的茅草屋。但若在那个女人眼前进去，她会扯开窗户把你拖出来。"],
"zht": ["有什麼東西正從窗外往裡看……", "窗櫺被扯掉了，不能再躲在這裡。", "鬼看見你進去了！它朝窗戶來了……", "門打不開！", "可以躲進路邊的茅草屋。但如果在鬼眼前進去，它會扯開窗戶把你拖出來。先甩掉它再躲。", "可以躲進路邊的茅草屋。但若在那個女人眼前進去，她會扯開窗戶把你拖出來。"],
"es": ["Algo se asoma por la ventana...", "Arrancaron los barrotes de la ventana. Ya no puedes esconderte aquí.", "¡El fantasma te vio entrar! Viene hacia la ventana...", "¡La puerta no se abre!", "Puedes esconderte en las chozas de paja junto al camino. Pero si el fantasma te ve entrar, arranca la ventana y te saca a rastras. Despístalo primero y luego escóndete.", "Puedes esconderte en las chozas de paja junto al camino. Pero si ella te ve entrar, arranca la ventana y te saca a rastras."],
"pt": ["Algo está espiando pela janela...", "As grades da janela foram arrancadas. Não dá mais para se esconder aqui.", "O fantasma viu você entrar! Ele está vindo pela janela...", "A porta não abre!", "Você pode se esconder nas cabanas de palha à beira do caminho. Mas se o fantasma vir você entrar, ele arranca a janela e arrasta você para fora. Despiste-o antes de se esconder.", "Dá para se esconder nas cabanas de palha à beira do caminho. Mas se ela vir você entrar, arranca a janela e arrasta você para fora."],
"fr": ["Quelque chose regarde par la fenêtre...", "Les barreaux de la fenêtre ont été arrachés. Impossible de se cacher ici.", "Le fantôme vous a vu entrer ! Il vient par la fenêtre...", "La porte ne s'ouvre pas !", "Vous pouvez vous cacher dans les chaumières au bord du chemin. Mais si le fantôme vous voit entrer, il arrache la fenêtre et vous traîne dehors. Semez-le d'abord, puis cachez-vous.", "On peut se cacher dans les chaumières au bord du chemin. Mais si elle vous voit entrer, elle arrache la fenêtre et vous traîne dehors."],
"de": ["Etwas späht durchs Fenster herein...", "Die Fenstergitter wurden herausgerissen. Hier kannst du dich nicht mehr verstecken.", "Der Geist hat dich hineingehen sehen! Er kommt zum Fenster...", "Die Tür geht nicht auf!", "Du kannst dich in den Strohhütten am Weg verstecken. Sieht der Geist dich aber hineingehen, reißt er das Fenster auf und zerrt dich heraus. Erst abhängen, dann verstecken.", "In den Strohhütten am Weg kann man sich verstecken. Sieht sie dich aber hineingehen, reißt sie das Fenster auf und zerrt dich heraus."],
"it": ["Qualcosa sta sbirciando dalla finestra...", "Le sbarre della finestra sono state strappate. Non puoi più nasconderti qui.", "Il fantasma ti ha visto entrare! Sta venendo alla finestra...", "La porta non si apre!", "Puoi nasconderti nelle capanne di paglia lungo il sentiero. Ma se il fantasma ti vede entrare, strappa la finestra e ti trascina fuori. Prima seminalo, poi nasconditi.", "Puoi nasconderti nelle capanne di paglia lungo il sentiero. Ma se lei ti vede entrare, strappa la finestra e ti trascina fuori."],
"pl": ["Coś zagląda przez okno...", "Kraty w oknie zostały wyrwane. Tu już się nie ukryjesz.", "Duch widział, jak wchodzisz! Idzie do okna...", "Drzwi nie chcą się otworzyć!", "Możesz ukryć się w chatach przy ścieżce. Ale jeśli duch zobaczy, jak wchodzisz, wyrwie okno i wyciągnie cię na zewnątrz. Najpierw go zgub, potem się ukryj.", "Można ukryć się w chatach przy ścieżce. Ale jeśli ona zobaczy, jak wchodzisz, wyrwie okno i wyciągnie cię na zewnątrz."],
"ru": ["Кто-то заглядывает в окно...", "Решётка окна вырвана. Здесь больше не спрятаться.", "Призрак видел, как ты вошёл! Он идёт к окну...", "Дверь не открывается!", "Можно спрятаться в соломенных хижинах у тропы. Но если призрак увидит, как ты входишь, он выломает окно и вытащит тебя. Сначала оторвись от него, потом прячься.", "Можно спрятаться в соломенных хижинах у тропы. Но если она увидит, как ты входишь, выломает окно и вытащит тебя."],
"tr": ["Bir şey pencereden içeri bakıyor...", "Pencere parmaklıkları söküldü. Artık burada saklanamazsın.", "Hayalet içeri girdiğini gördü! Pencereye geliyor...", "Kapı açılmıyor!", "Yol kenarındaki saz damlı kulübelere saklanabilirsin. Ama hayalet içeri girdiğini görürse pencereyi söküp seni dışarı sürükler. Önce izini kaybettir, sonra saklan.", "Yol kenarındaki saz damlı kulübelere saklanabilirsin. Ama o kadın içeri girdiğini görürse pencereyi söküp seni dışarı sürükler."],
"ar": ["شيء ما يحدّق من النافذة...", "انتُزعت قضبان النافذة. لا يمكنك الاختباء هنا بعد الآن.", "رآك الشبح وأنت تدخل! إنه قادم نحو النافذة...", "الباب لا يُفتح!", "يمكنك الاختباء في أكواخ القش بجانب الطريق. لكن إذا رآك الشبح وأنت تدخل فسينتزع النافذة ويسحبك للخارج. تخلّص منه أولاً ثم اختبئ.", "يمكنك الاختباء في أكواخ القش بجانب الطريق. لكن إذا رأتك تلك المرأة وأنت تدخل فستنتزع النافذة وتسحبك للخارج."],
"id": ["Ada sesuatu yang mengintip dari jendela...", "Jeruji jendela sudah dicabut. Tidak bisa bersembunyi di sini lagi.", "Hantu melihatmu masuk! Ia datang ke jendela...", "Pintunya tidak mau terbuka!", "Kamu bisa bersembunyi di gubuk jerami di tepi jalan. Tapi kalau hantu melihatmu masuk, ia akan menjebol jendela dan menyeretmu keluar. Lepas dulu dari kejarannya, baru bersembunyi.", "Kamu bisa bersembunyi di gubuk jerami di tepi jalan. Tapi kalau perempuan itu melihatmu masuk, ia menjebol jendela dan menyeretmu keluar."],
"th": ["มีบางอย่างแอบมองเข้ามาทางหน้าต่าง...", "ซี่หน้าต่างถูกกระชากออกแล้ว ซ่อนที่นี่ไม่ได้อีก", "ผีเห็นตอนเข้าไป! มันกำลังมาที่หน้าต่าง...", "ประตูเปิดไม่ออก!", "ซ่อนตัวในกระท่อมหลังคาฟางริมทางได้ แต่ถ้าผีเห็นตอนเข้าไป มันจะกระชากหน้าต่างแล้วลากออกมา หนีให้พ้นก่อนแล้วค่อยซ่อน", "ซ่อนตัวในกระท่อมหลังคาฟางริมทางได้ แต่ถ้าผู้หญิงคนนั้นเห็นตอนเข้าไป นางจะกระชากหน้าต่างแล้วลากออกมา"],
"vi": ["Có thứ gì đó đang nhìn vào qua cửa sổ...", "Song cửa sổ đã bị giật tung. Không thể trốn ở đây nữa.", "Con ma đã thấy bạn vào! Nó đang tới chỗ cửa sổ...", "Cửa không mở được!", "Bạn có thể trốn trong những ngôi nhà tranh ven đường. Nhưng nếu con ma thấy bạn vào, nó sẽ giật tung cửa sổ và lôi bạn ra. Hãy cắt đuôi nó rồi mới trốn.", "Có thể trốn trong những ngôi nhà tranh ven đường. Nhưng nếu người đàn bà đó thấy bạn vào, ả sẽ giật tung cửa sổ và lôi bạn ra."],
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
