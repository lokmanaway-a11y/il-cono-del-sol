// Le navigateur demande l'autorisation uniquement après activation explicite.
window.kasumi = (() => {
    const Speech = window.SpeechRecognition || window.webkitSpeechRecognition;
    let active = false, allowed = false, recognizer = null, result = "", error = "";
    function start() {
        if (!active || !allowed || recognizer) return;
        const rec = new Speech();
        recognizer = rec;
        rec.lang = "fr-FR";
        rec.continuous = true;
        rec.interimResults = false;
        rec.onresult = e => {
            if (recognizer !== rec) return;
            for (let i=e.resultIndex; i<e.results.length; i++) {
                if (e.results[i].isFinal) result=e.results[i][0].transcript.trim();
            }
        };
        rec.onerror = e => {
            if (recognizer !== rec || ["no-speech","aborted"].includes(e.error)) return;
            error = e.error==="not-allowed" ? "Micro refusé dans Chrome" : "Voix indisponible · touches 1 à 4 et F";
            active=false;
        };
        rec.onend = () => {
            if (recognizer === rec) recognizer=null;
            if (active) setTimeout(start,350);
        };
        try { rec.start(); }
        catch (_) { active=false; recognizer=null; error="Reconnaissance indisponible"; }
    }
    return {
        playing:false,
        allowSpeech() {
            if (!Speech) return false;
            if (!allowed) allowed=confirm("Activer la reconnaissance vocale en français ? Chrome peut envoyer ta voix à son service de transcription. Tu peux aussi garder le clavier.");
            return allowed;
        },
        listen(on, discard) {
            active=on && allowed;
            if (discard) {
                result="";
                const old=recognizer; recognizer=null;
                if (old) old.abort();
            } else if (active) {
                error="";
                start();
            } else if (recognizer) recognizer.stop();
        },
        take() { const word=result; result=""; return word; },
        status() { return error || (active ? "Écoute · Chrome" : "Maintiens V pour parler"); }
    };
})();
document.addEventListener("contextmenu", e=>e.preventDefault());
