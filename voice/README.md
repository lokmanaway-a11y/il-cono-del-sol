# Voix d’Il Cono del Sol

En partie, l’écoute automatique lance le sort du kit dès que vous prononcez son nom complet. En mode manuel, maintenez V en parlant, puis relâchez la touche. Dans Réglages, parlez pour vérifier la jauge et essayez l’un des quinze sorts. Le résultat s’affiche à l’écran. Pour calibrer le seuil d’écoute, restez silencieux environ 1,4 seconde. Si la jauge reste vide quand vous parlez, sélectionnez l’entrée utilisée et vérifiez son volume et les autorisations micro du système. Sous Windows, l’autorisation des applications de bureau se trouve dans les réglages de confidentialité du microphone. Le casque évite que les haut-parleurs soient repris par le micro.

## Installer Vosk

Les réglages du micro et le chat spatial sont disponibles sous Godot. Vosk apporte la reconnaissance hors ligne. Le modèle français pèse 41 Mo au téléchargement et environ 66 Mio une fois installé. L’installation nécessite Python 3.11 ou ultérieur. Python 3.12 a été testé. Sous Linux, certaines distributions installent `venv` séparément, par exemple `python3-venv` sur Debian.

Depuis le dossier `voice/`, pour l’éditeur ou le jeu exporté sur le même compte :

| Système | Commande | Architecture |
| --- | --- | --- |
| Linux | `./setup_voice.sh --user` | x86-64, ARM64 |
| macOS | `./setup_voice.sh --user` | Apple Silicon et Intel via Vosk 0.3.44 universal2 |
| Windows | `setup_voice.cmd --user` | x86-64 |

Le terminal indique le dossier d’installation. Relancez Il Cono del Sol ou désactivez puis réactivez l’incantation pour démarrer Vosk. Autorisez le jeu à utiliser le micro si le système l’exige. Sans `--user`, la copie de développement vit dans `voice/.runtime`. L’option `--model-zip` accepte l’archive officielle préchargée. Ajoutez `--wheelhouse` avec les roues et dépendances locales pour installer sans réseau.

## Distribuer un exécutable avec la voix

Construisez sur chaque plateforme destinataire avec `setup_voice.sh --runtime chemin/voice_runtime --bundle` ou `setup_voice.cmd --runtime chemin\voice_runtime --bundle`. Sur Linux ciblez la version de glibc minimale auprès de vos joueurs en choisissant la machine de construction. Le paquet autonome contient `dictum-voice/`, `vosk-model-small-fr-0.22/`, `licences-tierces/` et les licences. L’environnement `venv/` sert seulement à la construction. Copiez le dossier `voice_runtime` à côté de l’exécutable ou de l’application `.app`. L’export du jeu doit également déclarer l’usage du micro dans les permissions macOS et être signé comme requis par le canal de distribution. Le chemin de test `DICTUM_VOICE_DIR` peut pointer vers le dossier runtime.

## Fonctionnement

Le moteur analyse les quinze noms avec une grammaire qui accepte le rejet. Le jeu filtre les propositions par kit pendant la partie et ne retient qu’une commande par énoncé. Un délai de 650 ms bloque une répétition du même sort. En écoute automatique, la détection attend environ 240 ms de calme avant de conclure. Le relâchement en mode manuel conclut l’énoncé en cours. Prononcez les noms composés d’une traite, comme « Rupture spatiale ». Le niveau du micro, le bruit ambiant et la prononciation influencent la reconnaissance.

L’audio des incantations va au processus Vosk via un socket `127.0.0.1`. Aucun WAV ni historique de transcription n’est conservé. Le chat peut être utilisé indépendamment. Il transmet à la partie des trames mono IMA ADPCM de 40 ms et 326 octets, environ 8,2 ko/s quand une personne parle, hors en-têtes réseau. La coupure d’émission garde l’écoute. Chaque joueur peut être mis en sourdine et la proximité règle son volume. Le module n’inclut pas d’annulation d’écho.

## Vérifier

Avec Vosk installé, eSpeak NG disponible et le modèle local :

```sh
python verify_audio.py --model /chemin/vosk-model-small-fr-0.22 --wavs /tmp/dictum-voice-wavs
DICTUM_VOICE_DIR=/chemin/voice_runtime DICTUM_VOICE_TEST_WAVS=/tmp/dictum-voice-wavs \
  godot --headless --path .. --script res://voice/verify_godot.gd
```

Le premier test mesure le calcul Vosk sur 75 WAV synthétisés, dont des profils eSpeak français, belge et suisse, une voix de timbre différent et un mélange à 12 dB de rapport signal/bruit. Le second injecte les WAV à travers le mixeur, `AudioEffectCapture`, la détection et le processus Vosk. Il vérifie aussi la capture de signaux faibles, le calibrage, le filtrage par kit, la répétition immédiate, le format du chat et les coupures.

Sur Linux x86-64, Vosk a reconnu 75 échantillons synthétisés sur 75 et a rejeté 13 entrées hors grammaire, dont une entrée silencieuse et du bruit seul. La médiane de calcul variait de 39 à 45 ms selon le profil. `AudioStreamMicrophone` a également reconnu les commandes synthétisées via une entrée système PulseAudio virtuelle, avec des signaux atténués de 24 dB, un signal sur le seul canal droit et un signal stéréo avec des canaux en opposition de phase. Le micro physique et la capture Windows native restent à vérifier.

Le test de bout en bout avec le mixeur Godot a reconnu les 15 échantillons français et les 5 échantillons atténués de 24 dB. La reconnaissance automatique a pris 299 ms en médiane et 325 ms au maximum entre la fin acoustique estimée et le signal du jeu. Les séries belge et suisse synthétisées donnent entre 14 et 15 commandes reconnues sur 15 selon l’essai. « Paralysie » a fait l’objet de rejets intermittents. Les mesures sur ces voix de synthèse ne couvrent que les prononciations échantillonnées.
