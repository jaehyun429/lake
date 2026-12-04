"""부활 결제 처리 중 안내 문구를 모든 언어 파일에 추가한다. 여러 번 돌려도 같은 결과."""
import json, pathlib
K = "결제를 처리하는 중입니다. 잠시만 기다려 주세요."
T = {
"en": "Processing your purchase. Please wait a moment.",
"ja": "購入を処理しています。少々お待ちください。",
"zhs": "正在处理购买，请稍候。",
"zht": "正在處理購買，請稍候。",
"es": "Procesando tu compra. Espera un momento.",
"pt": "Processando sua compra. Aguarde um momento.",
"fr": "Traitement de ton achat. Patiente un instant.",
"de": "Dein Kauf wird verarbeitet. Bitte einen Moment warten.",
"it": "Elaborazione dell'acquisto in corso. Attendi un momento.",
"pl": "Przetwarzanie zakupu. Poczekaj chwilę.",
"ru": "Покупка обрабатывается. Подождите немного.",
"tr": "Satın alma işleniyor. Lütfen biraz bekle.",
"ar": "جارٍ معالجة عملية الشراء. يرجى الانتظار قليلًا.",
"id": "Pembelian sedang diproses. Mohon tunggu sebentar.",
"th": "กำลังดำเนินการซื้อ โปรดรอสักครู่",
"vi": "Đang xử lý giao dịch. Vui lòng chờ giây lát.",
}
loc = pathlib.Path(__file__).resolve().parents[2] / "src/shared/Locale"
for lang, v in T.items():
    p = loc / f"{lang}.json"
    d = json.loads(p.read_text())
    d["Strings"][K] = v
    p.write_text(json.dumps(d, ensure_ascii=False, indent=1) + "\n")
print("added 1 string to", len(T), "languages")
