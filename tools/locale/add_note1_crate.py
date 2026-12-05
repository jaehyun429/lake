"""첫 쪽지에 '나무 궤짝에 숨을 수 있다'는 문단을 모든 언어 파일에 넣는다 (둘째 문단 뒤). 여러 번 돌려도 같은 결과."""
import json, pathlib
T = {
"en": "If she comes for you, hide in the wooden crates by the path.\nBut if she sees you climb in, it is over.",
"ja": "追われたら、道ばたの木箱に隠れろ。\nただし、あの女の目の前で隠れたら終わりだ。",
"zhs": "被追的时候，躲进路边的木箱。\n但若在那个女人眼前躲进去，就完了。",
"zht": "被追的時候，躲進路邊的木箱。\n但若在那個女人眼前躲進去，就完了。",
"es": "Si te persigue, escóndete en los cajones de madera junto al camino.\nPero si ella te ve meterte, se acabó.",
"pt": "Se ela vier atrás de você, esconda-se nos caixotes de madeira à beira do caminho.\nMas se ela vir você entrar, acabou.",
"fr": "Si elle vous poursuit, cachez-vous dans les caisses en bois au bord du chemin.\nMais si elle vous voit y entrer, c'est fini.",
"de": "Wenn sie dich jagt, versteck dich in den Holzkisten am Weg.\nSieht sie dich aber hineinsteigen, ist es aus.",
"it": "Se ti insegue, nasconditi nelle casse di legno lungo il sentiero.\nMa se lei ti vede entrare, è finita.",
"pl": "Gdy cię ściga, ukryj się w drewnianych skrzyniach przy ścieżce.\nAle jeśli ona zobaczy, jak wchodzisz, to koniec.",
"ru": "Если она гонится за тобой, прячься в деревянных ящиках у тропы.\nНо если она увидит, как ты прячешься, — всё кончено.",
"tr": "Peşine düşerse yol kenarındaki tahta sandıklara saklan.\nAma o kadın içine girdiğini görürse her şey biter.",
"ar": "إذا طاردتك فاختبئ في الصناديق الخشبية بجانب الطريق.\nلكن إن رأتك تلك المرأة وأنت تختبئ فقد انتهى أمرك.",
"id": "Kalau dikejar, bersembunyilah di peti kayu di tepi jalan.\nTapi kalau perempuan itu melihatmu masuk, tamatlah.",
"th": "ถ้าถูกไล่ตาม ให้ซ่อนในลังไม้ริมทาง\nแต่ถ้าผู้หญิงคนนั้นเห็นตอนซ่อน ก็จบกัน",
"vi": "Nếu bị đuổi, hãy trốn vào những thùng gỗ ven đường.\nNhưng nếu người đàn bà đó thấy bạn chui vào thì hết.",
}
loc = pathlib.Path(__file__).resolve().parents[2] / "src/shared/Locale"
for lang, para in T.items():
    p = loc / f"{lang}.json"
    d = json.loads(p.read_text())
    parts = d["Notes"][0]["Body"].split("\n\n")
    if para not in parts:
        assert len(parts) == 4, (lang, len(parts))
        parts.insert(2, para)
        d["Notes"][0]["Body"] = "\n\n".join(parts)
        p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
print("ok")
