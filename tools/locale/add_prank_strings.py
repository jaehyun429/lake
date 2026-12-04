"""놀래키기(팀원 화면에 귀신 얼굴 띄우기)에서 새로 생긴 문구를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = ["놀래키기", "놀래키기는 한 판에 %d번까지입니다.", "아직 놀래킬 수 없습니다. (%d초 뒤)", "놀래킬 팀원이 없습니다.",
     "%s님이 당신을 놀래켰습니다!", "팀원들을 놀래켰습니다! (남은 횟수 %d)",
     "팀원이 있다면 [T] 로 놀래킬 수 있습니다. 팀원 모두의 화면에 그 얼굴이 뜹니다."]
T = {
"en": ["Scare", "You can scare only {1} times per run.", "You cannot scare yet. ({1}s left)", "There is no teammate to scare.",
       "{1} scared you!", "You scared your teammates! ({1} left)",
       "If you have teammates, press [T] to scare them. That face appears on every teammate's screen."],
"ja": ["驚かす", "驚かせるのは1プレイに{1}回までです。", "まだ驚かせません。(あと{1}秒)", "驚かす仲間がいません。",
       "{1} に驚かされました!", "仲間を驚かせました! (残り{1}回)",
       "仲間がいるなら [T] で驚かせます。仲間全員の画面にあの顔が出ます。"],
"zhs": ["吓人", "每局最多只能吓人{1}次。", "现在还不能吓人。({1}秒后)", "没有可以吓的队友。",
        "{1} 吓了你一跳!", "你吓到了队友!(剩余{1}次)",
        "有队友的话,按 [T] 可以吓他们。那张脸会出现在所有队友的屏幕上。"],
"zht": ["嚇人", "每局最多只能嚇人{1}次。", "現在還不能嚇人。({1}秒後)", "沒有可以嚇的隊友。",
        "{1} 嚇了你一跳!", "你嚇到了隊友!(剩餘{1}次)",
        "有隊友的話,按 [T] 可以嚇他們。那張臉會出現在所有隊友的螢幕上。"],
"es": ["Asustar", "Solo puedes asustar {1} veces por partida.", "Aún no puedes asustar. (faltan {1} s)", "No hay compañeros a quienes asustar.",
       "¡{1} te ha asustado!", "¡Has asustado a tus compañeros! (quedan {1})",
       "Si tienes compañeros, pulsa [T] para asustarlos. Esa cara aparece en la pantalla de todos."],
"pt": ["Assustar", "Você só pode assustar {1} vezes por partida.", "Ainda não dá para assustar. (faltam {1} s)", "Não há colegas para assustar.",
       "{1} assustou você!", "Você assustou seus colegas! (restam {1})",
       "Se tiver colegas, aperte [T] para assustá-los. Aquele rosto aparece na tela de todos eles."],
"fr": ["Effrayer", "Vous ne pouvez effrayer que {1} fois par partie.", "Vous ne pouvez pas encore effrayer. (encore {1} s)", "Aucun coéquipier à effrayer.",
       "{1} vous a fait peur !", "Vous avez effrayé vos coéquipiers ! ({1} restant)",
       "Si vous avez des coéquipiers, appuyez sur [T] pour les effrayer. Ce visage apparaît sur l'écran de chacun."],
"de": ["Erschrecken", "Du kannst nur {1}-mal pro Runde erschrecken.", "Du kannst noch nicht erschrecken. (noch {1} s)", "Es gibt keine Mitspieler zum Erschrecken.",
       "{1} hat dich erschreckt!", "Du hast deine Mitspieler erschreckt! (noch {1})",
       "Hast du Mitspieler, drücke [T], um sie zu erschrecken. Das Gesicht erscheint auf dem Bildschirm aller Mitspieler."],
"it": ["Spaventa", "Puoi spaventare solo {1} volte a partita.", "Non puoi ancora spaventare. (ancora {1} s)", "Non ci sono compagni da spaventare.",
       "{1} ti ha spaventato!", "Hai spaventato i tuoi compagni! (rimasti {1})",
       "Se hai dei compagni, premi [T] per spaventarli. Quel volto appare sullo schermo di tutti."],
"pl": ["Przestrasz", "Możesz straszyć tylko {1} razy na rozgrywkę.", "Jeszcze nie możesz straszyć. (za {1} s)", "Nie ma kogo przestraszyć.",
       "{1} cię przestraszył!", "Przestraszyłeś drużynę! (zostało {1})",
       "Jeśli masz drużynę, naciśnij [T], żeby ją przestraszyć. Ta twarz pojawi się na ekranie każdego."],
"ru": ["Напугать", "Пугать можно только {1} раза за игру.", "Пока нельзя пугать. (ещё {1} с)", "Некого пугать.",
       "{1} напугал вас!", "Вы напугали команду! (осталось {1})",
       "Если у вас есть команда, нажмите [T], чтобы напугать её. Это лицо появится на экране у каждого."],
"tr": ["Korkut", "Bir oyunda yalnızca {1} kez korkutabilirsiniz.", "Henüz korkutamazsınız. ({1} sn sonra)", "Korkutacak takım arkadaşı yok.",
       "{1} sizi korkuttu!", "Takım arkadaşlarınızı korkuttunuz! (kalan {1})",
       "Takım arkadaşınız varsa [T] ile onları korkutabilirsiniz. O yüz herkesin ekranında belirir."],
"ar": ["إخافة", "يمكنك الإخافة {1} مرات فقط في كل لعبة.", "لا يمكنك الإخافة الآن. (بعد {1} ث)", "لا يوجد زملاء لإخافتهم.",
       "{1} أخافك!", "لقد أخفت زملاءك! (بقي {1})",
       "إن كان معك زملاء فاضغط [T] لإخافتهم. سيظهر ذلك الوجه على شاشة كل واحد منهم."],
"id": ["Kagetkan", "Kamu hanya bisa mengagetkan {1} kali per permainan.", "Belum bisa mengagetkan. ({1} dtk lagi)", "Tidak ada teman untuk dikagetkan.",
       "{1} mengagetkanmu!", "Kamu mengagetkan teman-temanmu! (sisa {1})",
       "Kalau ada teman, tekan [T] untuk mengagetkan mereka. Wajah itu muncul di layar semua teman."],
"th": ["แกล้งให้ตกใจ", "แกล้งได้แค่ {1} ครั้งต่อรอบ", "ยังแกล้งไม่ได้ (อีก {1} วิ)", "ไม่มีเพื่อนร่วมทีมให้แกล้ง",
       "{1} แกล้งให้คุณตกใจ!", "คุณแกล้งเพื่อนร่วมทีมแล้ว! (เหลือ {1} ครั้ง)",
       "ถ้ามีเพื่อนร่วมทีม กด [T] เพื่อแกล้งให้ตกใจได้ ใบหน้านั้นจะโผล่บนจอของทุกคน"],
"vi": ["Hù dọa", "Mỗi ván chỉ được hù {1} lần.", "Chưa thể hù. (còn {1} giây)", "Không có đồng đội nào để hù.",
       "{1} vừa hù bạn!", "Bạn đã hù đồng đội! (còn {1} lần)",
       "Nếu có đồng đội, nhấn [T] để hù họ. Khuôn mặt đó sẽ hiện trên màn hình của mọi đồng đội."],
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
