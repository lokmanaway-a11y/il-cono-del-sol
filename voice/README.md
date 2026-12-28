# Voix DICTUM

DICTUM attend le nom français d’un sort du kit. Choisissez l’écoute automatique ou maintenez la touche d’incantation pendant le nom complet et relâchez-la ensuite. Pour calibrer le seuil d’écoute, lancez le calibrage et restez silencieux environ 1,4 seconde. Ajustez la sensibilité si le micro répond à la pièce ou peine à capter la voix. Le casque évite que les haut-parleurs soient repris par le micro.

## Installer Vosk

Les réglages du micro et le chat spatial sont disponibles sous Godot. Vosk apporte la reconnaissance hors ligne. Le modèle français pèse 41 Mo au téléchargement et environ 66 Mio une fois installé. L’installation nécessite Python 3.11 ou ultérieur. Python 3.12 a été testé. Sous Linux, certaines distributions installent `venv` séparément, par exemple `python3-venv` sur Debian.

Depuis le dossier `voice/`, pour l’éditeur ou le jeu exporté sur le même compte :

| Système | Commande | Architecture |
| --- | --- | --- |
| Linux | `./setup_voice.sh --user` | x86-64, ARM64 |
| macOS | `./setup_voice.sh --user` | Apple Silicon et Intel via Vosk 0.3.44 universal2 |
| Windows | `setup_voice.cmd --user` | x86-64 |

Le terminal indique le dossier d’installation. Relancez DICTUM ou désactivez puis réactivez l’incantation pour démarrer Vosk. Autorisez DICTUM à utiliser le micro si le système l’exige. Sans `--user`, la copie de développement vit dans `voice/.runtime`. L’option `--model-zip` accepte l’archive officielle préchargée. Ajoutez `--wheelhouse` avec les roues et dépendances locales pour installer sans réseau.

## Distribuer un exécutable avec la voix

Construisez sur chaque plateforme destinataire avec `setup_voice.sh --runtime chemin/voice_runtime --bundle` ou `setup_voice.cmd --runtime chemin\voice_runtime --bundle`. Sur Linux ciblez la version de glibc minimale auprès de vos joueurs en choisissant la machine de construction. Le paquet autonome contient `dictum-voice/`, `vosk-model-small-fr-0.22/`, `licences-tierces/` et les licences. L’environnement `venv/` sert seulement à la construction. Copiez le dossier `voice_runtime` à côté de l’exécutable ou de l’application `.app`. L’export du jeu doit également déclarer l’usage du micro dans les permissions macOS et être signé comme requis par le canal de distribution. Le chemin de test `DICTUM_VOICE_DIR` peut pointer vers le dossier runtime.

## Fonctionnement

Le moteur analyse les quinze noms avec une grammaire qui accepte le rejet. Le jeu filtre les propositions par kit et ne retient qu’une commande par énoncé. Un délai de 650 ms bloque une répétition du même sort. En écoute automatique, la détection attend environ 280 ms de calme avant de conclure. Le relâchement en mode poussé conclut l’énoncé en cours. Les groupes de mots d’un sort, tels que « Rupture spatiale », se disent d’une traite. Un accent ou un micro différent peut changer les résultats.

L’audio des incantations va au processus Vosk via un socket `127.0.0.1`. Aucun WAV ni historique de transcription n’est conservé. Le chat peut être utilisé indépendamment. Il transmet à la partie des trames mono IMA ADPCM de 40 ms et 326 octets, environ 8,2 ko/s quand une personne parle, hors en-têtes réseau. La coupure d’émission garde l’écoute. Chaque joueur peut être mis en sourdine et la proximité règle son volume. Le module n’inclut pas d’annulation d’écho.

## Vérifier

Avec Vosk installé, eSpeak NG disponible et le modèle local :

```sh
python verify_audio.py --model /chemin/vosk-model-small-fr-0.22 --wavs /tmp/dictum-voice-wavs
DICTUM_VOICE_DIR=/chemin/voice_runtime DICTUM_VOICE_TEST_WAVS=/tmp/dictum-voice-wavs \
  godot --headless --path .. --script res://voice/verify_godot.gd
```

Le premier test mesure le calcul Vosk sur 75 WAV synthétisés, dont des profils eSpeak français, belge et suisse, une voix de timbre différent et un mélange à 12 dB de rapport signal/bruit. Le second remplace la source micro par des WAV dans Godot et traverse le mixeur, `AudioEffectCapture`, la détection et le processus Vosk. Il vérifie aussi le calibrage, le filtrage par kit, la répétition immédiate, le format du chat et les coupures. Ces tests utilisent de l’audio synthétisé. Un test de micro physique et une campagne de locuteurs humains restent à faire.

Sur Linux x86-64, Vosk a reconnu 75 échantillons sur 75 et a rejeté les 13 entrées hors grammaire, dont une entrée silencieuse et du bruit seul. La médiane de calcul variait de 39 à 45 ms selon le profil. Le test Godot a reconnu les 15 commandes. Le délai entre la fin acoustique estimée et le signal du jeu était de 309 ms en médiane et 466 ms au maximum. Le délai mesuré après le relâchement de la touche était de 17 ms sur un échantillon.
