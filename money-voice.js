function thaiNumber(n) {
    const digits = ["ศูนย์", "หนึ่ง", "สอง", "สาม",
        "สี่", "ห้า", "หก", "เจ็ด", "แปด", "เก้า"];
    const units = ["", "สิบ", "ร้อย", "พัน", "หมื่น", "แสน"];

    if (n === 0) return "ศูนย์";

    if (n >= 1000000) {
        return thaiNumber(Math.floor(n / 1000000)) +
            "ล้าน" +
            (n % 1000000 ? thaiNumber(n % 1000000) : "");
    }

    const s = String(n);
    let result = "";

    for (let i = 0; i < s.length; i++) {
        const d = Number(s[i]);
        const p = s.length - i - 1;

        if (d === 0) continue;

        if (p === 0 && d === 1 && s.length > 1)
            result += "เอ็ด";
        else if (p === 1 && d === 2)
            result += "ยี่";
        else if (!(p === 1 && d === 1))
            result += digits[d];

        result += units[p];
    }

    return result;
}

function speakMoney(amount) {
    const value = Number(amount);
    if (!Number.isFinite(value) || value < 0) return;

    const total = Math.round(value * 100);
    if (!Number.isSafeInteger(total)) return;

    const baht = Math.floor(total / 100);
    const satang = total % 100;

    showMoneyPopup(amount);
    const words = thaiNumber(baht) + "บาท" +
        (satang ? thaiNumber(satang) + "สตางค์" : "");

    const voice = new SpeechSynthesisUtterance(
        "ได้รับเงินเข้า " + words + "ค่ะ"
    );

    voice.lang = "th-TH";
    voice.rate = 0.9;
    voice.volume = 1;
    const audio = new (window.AudioContext ||
    window.webkitAudioContext)();

const bell = audio.createOscillator();
const gain = audio.createGain();

bell.type = "sine";
bell.frequency.value = 1046.5;

bell.connect(gain);
gain.connect(audio.destination);

gain.gain.setValueAtTime(0.2, audio.currentTime);
gain.gain.exponentialRampToValueAtTime(
    0.001, audio.currentTime + 0.5
);

bell.onended = () => {
    audio.close();
    window.speechSynthesis.speak(voice);
};

bell.start();
bell.stop(audio.currentTime + 0.5);
}
function showMoneyPopup(amount) {
    const old = document.getElementById("money-voice-popup");
    if (old) old.remove();

    const popup = document.createElement("div");
    popup.id = "money-voice-popup";

    popup.style.cssText = `
        position: fixed;
        top: 20px;
        right: 20px;
        background: #15803d;
        color: white;
        padding: 20px 28px;
        border-radius: 12px;
        box-shadow: 0 4px 20px #0003;
        z-index: 99999;
        font-family: Tahoma, sans-serif;
        pointer-events: none;
    `;

    popup.innerHTML = `
        <div>✓ ได้รับเงินเข้า</div>
        <div style="font-size:32px;font-weight:bold">
            ฿${Number(amount).toLocaleString("th-TH", {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2
            })}
        </div>
    `;

    document.body.appendChild(popup);

    setTimeout(() => popup.remove(), 5000);
}
