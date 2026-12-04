function speakMoney(amount) {
    const voice = new SpeechSynthesisUtterance(
        `ได้รับเงินเข้า ${amount} บาทค่ะ`
    );
    voice.lang = "th-TH";
    voice.rate = 0.9;
    voice.volume = 1;
    window.speechSynthesis.speak(voice);
}
