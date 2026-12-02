"""출시 준비 때 새로 생긴 문구(방 설정·만든 사람들·부활)를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = ["방 설정", "만든 사람들", "살목지 팀", "대문 모델: HoangHiepVu (CC BY 4.0)", "부활", "부활하기 [V] · %d초",
     "부활권 쓰기 [V] (%d장) · %d초", "%s님이 되살아났다!", "되살아났다... 다시는 잡히지 마라.",
     "부활권을 받았습니다. (%d장) 다음에 쓰러졌을 때 쓸 수 있습니다."]
T = {
"en": ["Room setup", "Credits", "Team Dead Lake", "Gate model: HoangHiepVu (CC BY 4.0)", "Revive", "Revive [V] · {1}s",
       "Use revive token [V] ({1} left) · {2}s", "{1} has come back to life!", "You are back... Do not get caught again.",
       "Revive token received. (You have {1}) You can use it the next time you fall."],
"ja": ["部屋の設定", "制作", "Dead Lake チーム", "門のモデル: HoangHiepVu (CC BY 4.0)", "復活", "復活する [V] · {1}秒",
       "復活券を使う [V] ({1}枚) · {2}秒", "{1} が蘇った!", "蘇った… 二度と捕まるな。",
       "復活券を受け取りました。({1}枚) 次に倒れたときに使えます。"],
"zhs": ["房间设置", "制作人员", "Dead Lake 团队", "大门模型:HoangHiepVu (CC BY 4.0)", "复活", "复活 [V] · {1}秒",
        "使用复活券 [V] ({1}张) · {2}秒", "{1} 复活了!", "你回来了……别再被抓住。",
        "已获得复活券。(共{1}张)下次倒下时可以使用。"],
"zht": ["房間設定", "製作人員", "Dead Lake 團隊", "大門模型:HoangHiepVu (CC BY 4.0)", "復活", "復活 [V] · {1}秒",
        "使用復活券 [V] ({1}張) · {2}秒", "{1} 復活了!", "你回來了……別再被抓住。",
        "已獲得復活券。(共{1}張)下次倒下時可以使用。"],
"es": ["Ajustar sala", "Créditos", "Equipo Dead Lake", "Modelo de la puerta: HoangHiepVu (CC BY 4.0)", "Revivir", "Revivir [V] · {1} s",
       "Usar ficha de revivir [V] ({1}) · {2} s", "¡{1} ha vuelto a la vida!", "Has vuelto... No dejes que te atrape otra vez.",
       "Ficha de revivir recibida. (Tienes {1}) Podrás usarla la próxima vez que caigas."],
"pt": ["Ajustar sala", "Créditos", "Equipe Dead Lake", "Modelo do portão: HoangHiepVu (CC BY 4.0)", "Reviver", "Reviver [V] · {1} s",
       "Usar ficha de reviver [V] ({1}) · {2} s", "{1} voltou à vida!", "Você voltou... Não se deixe pegar de novo.",
       "Ficha de reviver recebida. (Você tem {1}) Use na próxima vez que cair."],
"fr": ["Régler la salle", "Crédits", "Équipe Dead Lake", "Modèle du portail : HoangHiepVu (CC BY 4.0)", "Revivre", "Revivre [V] · {1} s",
       "Utiliser un jeton de résurrection [V] ({1}) · {2} s", "{1} est revenu à la vie !", "Vous êtes de retour... Ne vous faites plus attraper.",
       "Jeton de résurrection reçu. (Vous en avez {1}) Utilisable la prochaine fois que vous tombez."],
"de": ["Raum einstellen", "Mitwirkende", "Team Dead Lake", "Tor-Modell: HoangHiepVu (CC BY 4.0)", "Wiederbeleben", "Wiederbeleben [V] · {1} s",
       "Wiederbelebungsmarke nutzen [V] ({1}) · {2} s", "{1} ist ins Leben zurückgekehrt!", "Du bist zurück... Lass dich nicht noch einmal fangen.",
       "Wiederbelebungsmarke erhalten. (Du hast {1}) Nutzbar, wenn du das nächste Mal fällst."],
"it": ["Imposta stanza", "Crediti", "Team Dead Lake", "Modello del portale: HoangHiepVu (CC BY 4.0)", "Rivivi", "Rivivi [V] · {1} s",
       "Usa gettone di rinascita [V] ({1}) · {2} s", "{1} è di nuovo in vita!", "Sei di nuovo qui... Non farti prendere ancora.",
       "Gettone di rinascita ricevuto. (Ne hai {1}) Potrai usarlo la prossima volta che cadi."],
"pl": ["Ustaw pokój", "Twórcy", "Zespół Dead Lake", "Model bramy: HoangHiepVu (CC BY 4.0)", "Wskrzeszenie", "Wskrześ się [V] · {1} s",
       "Użyj żetonu wskrzeszenia [V] ({1}) · {2} s", "{1} wraca do życia!", "Wracasz... Nie daj się złapać ponownie.",
       "Otrzymano żeton wskrzeszenia. (Masz: {1}) Użyjesz go przy następnym upadku."],
"ru": ["Настроить комнату", "Авторы", "Команда Dead Lake", "Модель ворот: HoangHiepVu (CC BY 4.0)", "Воскрешение", "Воскреснуть [V] · {1} с",
       "Использовать жетон воскрешения [V] ({1}) · {2} с", "{1} возвращается к жизни!", "Вы вернулись... Больше не попадайтесь.",
       "Получен жетон воскрешения. (Всего: {1}) Его можно использовать при следующем падении."],
"tr": ["Oda ayarı", "Yapımcılar", "Dead Lake Ekibi", "Kapı modeli: HoangHiepVu (CC BY 4.0)", "Diril", "Diril [V] · {1} sn",
       "Dirilme hakkını kullan [V] ({1}) · {2} sn", "{1} hayata döndü!", "Geri döndün... Bir daha yakalanma.",
       "Dirilme hakkı alındı. (Toplam: {1}) Bir dahaki düşüşünde kullanabilirsin."],
"ar": ["إعداد الغرفة", "صُنّاع اللعبة", "فريق Dead Lake", "نموذج البوابة: HoangHiepVu (CC BY 4.0)", "إحياء", "عُد إلى الحياة [V] · {1} ث",
       "استخدم تذكرة الإحياء [V] ({1}) · {2} ث", "{1} عاد إلى الحياة!", "لقد عدت... لا تدعه يمسك بك مجددًا.",
       "حصلت على تذكرة إحياء. (العدد: {1}) يمكنك استخدامها عند سقوطك القادم."],
"id": ["Atur ruangan", "Kredit", "Tim Dead Lake", "Model gerbang: HoangHiepVu (CC BY 4.0)", "Hidup lagi", "Hidup lagi [V] · {1} dtk",
       "Pakai tiket hidup lagi [V] ({1}) · {2} dtk", "{1} hidup kembali!", "Kamu kembali... Jangan sampai tertangkap lagi.",
       "Tiket hidup lagi diterima. (Punya {1}) Bisa dipakai saat kamu tumbang berikutnya."],
"th": ["ตั้งค่าห้อง", "ผู้สร้าง", "ทีม Dead Lake", "โมเดลประตู: HoangHiepVu (CC BY 4.0)", "ฟื้นคืนชีพ", "ฟื้นคืนชีพ [V] · {1} วิ",
       "ใช้ตั๋วฟื้นคืนชีพ [V] ({1} ใบ) · {2} วิ", "{1} ฟื้นคืนชีพแล้ว!", "เจ้ากลับมาแล้ว... อย่าให้ถูกจับอีก",
       "ได้รับตั๋วฟื้นคืนชีพ (มี {1} ใบ) ใช้ได้เมื่อล้มครั้งต่อไป"],
"vi": ["Cài đặt phòng", "Nhóm làm game", "Nhóm Dead Lake", "Mô hình cổng: HoangHiepVu (CC BY 4.0)", "Hồi sinh", "Hồi sinh [V] · {1} giây",
       "Dùng vé hồi sinh [V] ({1} vé) · {2} giây", "{1} đã sống lại!", "Bạn đã trở lại... Đừng để bị bắt lần nữa.",
       "Đã nhận vé hồi sinh. (Có {1} vé) Dùng được khi bạn gục ngã lần tới."],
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
