"""관전 중 "로비로 이동" 단추 문구를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = [
"로비로 이동",
"로비로 나가시겠습니까?",
"이 판에는 다시 들어올 수 없습니다.",
"확인",
"취소",
"로비로 이동합니다...",
"이 서버에서는 판이 끝나면 로비로 돌아갑니다.",
"로비로 이동하지 못했습니다. 잠시 후 다시 눌러 주세요.",
]
T = {
"en": ["Return to Lobby", "Return to the lobby?", "You can't rejoin this round.", "Confirm", "Cancel", "Returning to the lobby...", "On this server you return to the lobby when the round ends.", "Couldn't return to the lobby. Please try again in a moment."],
"ja": ["ロビーへ戻る", "ロビーへ戻りますか?", "このラウンドには戻れません。", "確認", "キャンセル", "ロビーへ移動します...", "このサーバーではラウンド終了後にロビーへ戻ります。", "ロビーへ移動できませんでした。少ししてからもう一度押してください。"],
"zhs": ["返回大厅", "要返回大厅吗?", "无法重新加入本局。", "确认", "取消", "正在返回大厅...", "在此服务器中，本局结束后会返回大厅。", "无法返回大厅。请稍后再按一次。"],
"zht": ["返回大廳", "要返回大廳嗎?", "無法重新加入本局。", "確認", "取消", "正在返回大廳...", "在此伺服器中，本局結束後會返回大廳。", "無法返回大廳。請稍後再按一次。"],
"es": ["Volver a la sala", "¿Volver a la sala?", "No podrás volver a esta partida.", "Confirmar", "Cancelar", "Volviendo a la sala...", "En este servidor volverás a la sala cuando termine la partida.", "No se pudo volver a la sala. Inténtalo de nuevo en un momento."],
"pt": ["Voltar ao lobby", "Voltar ao lobby?", "Você não poderá voltar a esta partida.", "Confirmar", "Cancelar", "Voltando ao lobby...", "Neste servidor você volta ao lobby quando a partida terminar.", "Não foi possível voltar ao lobby. Tente de novo em instantes."],
"fr": ["Retour au lobby", "Retourner au lobby ?", "Tu ne pourras pas revenir dans cette partie.", "Confirmer", "Annuler", "Retour au lobby...", "Sur ce serveur, tu retournes au lobby à la fin de la partie.", "Impossible de retourner au lobby. Réessaie dans un instant."],
"de": ["Zur Lobby", "Zur Lobby zurückkehren?", "Du kannst dieser Runde nicht wieder beitreten.", "Bestätigen", "Abbrechen", "Zurück zur Lobby...", "Auf diesem Server kehrst du nach Rundenende zur Lobby zurück.", "Rückkehr zur Lobby fehlgeschlagen. Bitte gleich noch einmal versuchen."],
"it": ["Torna alla lobby", "Tornare alla lobby?", "Non potrai rientrare in questa partita.", "Conferma", "Annulla", "Ritorno alla lobby...", "Su questo server torni alla lobby quando finisce la partita.", "Impossibile tornare alla lobby. Riprova tra un momento."],
"pl": ["Wróć do lobby", "Wrócić do lobby?", "Nie będzie można wrócić do tej rundy.", "Potwierdź", "Anuluj", "Powrót do lobby...", "Na tym serwerze wracasz do lobby po zakończeniu rundy.", "Nie udało się wrócić do lobby. Spróbuj ponownie za chwilę."],
"ru": ["В лобби", "Вернуться в лобби?", "Вернуться в этот раунд будет нельзя.", "Подтвердить", "Отмена", "Возвращение в лобби...", "На этом сервере вы вернётесь в лобби после окончания раунда.", "Не удалось вернуться в лобби. Попробуйте ещё раз чуть позже."],
"tr": ["Lobiye dön", "Lobiye dönülsün mü?", "Bu tura tekrar katılamazsın.", "Onayla", "İptal", "Lobiye dönülüyor...", "Bu sunucuda tur bitince lobiye dönersin.", "Lobiye dönülemedi. Lütfen birazdan tekrar dene."],
"ar": ["العودة إلى الردهة", "هل تريد العودة إلى الردهة؟", "لن تتمكن من العودة إلى هذه الجولة.", "تأكيد", "إلغاء", "جارٍ العودة إلى الردهة...", "في هذا الخادم ستعود إلى الردهة عند انتهاء الجولة.", "تعذّرت العودة إلى الردهة. حاول مرة أخرى بعد قليل."],
"id": ["Kembali ke Lobi", "Kembali ke lobi?", "Kamu tidak bisa masuk lagi ke ronde ini.", "Konfirmasi", "Batal", "Kembali ke lobi...", "Di server ini kamu kembali ke lobi saat ronde berakhir.", "Gagal kembali ke lobi. Coba lagi sebentar lagi."],
"th": ["กลับล็อบบี้", "กลับล็อบบี้หรือไม่?", "คุณจะกลับเข้ารอบนี้ไม่ได้อีก", "ยืนยัน", "ยกเลิก", "กำลังกลับล็อบบี้...", "ในเซิร์ฟเวอร์นี้คุณจะกลับล็อบบี้เมื่อจบรอบ", "กลับล็อบบี้ไม่สำเร็จ โปรดลองอีกครั้งในอีกสักครู่"],
"vi": ["Về sảnh", "Về sảnh?", "Bạn không thể vào lại ván này.", "Xác nhận", "Hủy", "Đang về sảnh...", "Ở máy chủ này bạn sẽ về sảnh khi ván kết thúc.", "Không thể về sảnh. Hãy thử lại sau giây lát."],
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
