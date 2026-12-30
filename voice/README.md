# Reconnaissance et chat

L’archive Windows comprend déjà le moteur et les poids français. Pour lancer le projet dans l’éditeur, définir `DICTUM_VOICE_DIR` sur le dossier `voice_runtime` de la plateforme courante. Les [instructions de construction](../native/README.md) décrivent la version native pour Windows et Linux.

## Incantations courtes en 0.3.20

En cas de réponse vide, si Tusk est équipé et que le segment dure au plus une seconde, le jeu peut relire le même son en le ralentissant. La dernière lecture réduit l’écart de volume entre voyelles et consonnes. Les relectures restent dans le délai de la commande initiale. La transformation est locale et ne modifie pas le son du chat.

Le nom japonais de Répulsion céleste exige les deux parties de « Shinra Tensei ». Les confusions ambiguës comme « Chara dansait » doivent être confirmées par un second décodage. Voir [les résultats par groupe](../preuves/0320/Voix.md).

## Du son à l’incantation

1. Le jeu prépare le modèle lors de la sélection, avec le micro fermé. Le menu principal coupe la capture et le décodeur.
2. Sur Windows, sol-mic.exe ouvre le microphone choisi via WinMM en mono 16 kHz. Les trames restent sur la boucle locale et le processus surveille la fermeture du jeu. Si le pilote refuse ce format, si le nom du périphérique est ambigu ou si les trames cessent d’arriver, le jeu passe au mixeur Godot. Sur cette voie de secours et sous Linux, un bus privé muet reçoit exclusivement `AudioStreamMicrophone`. Le jeu choisit le canal le plus fort si le mélange stéréo réduit excessivement le niveau. Il rééchantillonne à 16 kHz, filtre le continu et garde 160 ms de son précédant le seuil.
3. Deux trames de 40 ms déclenchent la détection. Le seuil s’adapte à l’ambiance et à la sensibilité choisie. Sur un micro silencieux, quatre trames suffisent à réduire le seuil initial. Huit trames calmes terminent l’énoncé, ce qui garde les pauses brèves au milieu des formules. En automatique, le moteur commence à transcrire après cinq trames calmes. Si la parole reprend, y compris sur une consonne moins forte que les voyelles précédentes, le jeu ignore le résultat provisoire. Le mode manuel peut anticiper dès la première trame calme et termine au relâchement de V ou au seuil normal de silence. Une incantation trop longue est abandonnée, et une reprise exige une pause.
4. Le programme `sol-voice` tourne sur le même PC. Il décode avec tinyASR en français à partir des deux fichiers présents dans `voice_runtime/tinyasr-fr`. Les résultats expirent après 2,5 s. Le jeu écarte les données en attente en quittant le combat.
5. Le premier passage transcrit du français libre. En cas de silence du modèle ou de transcription ambiguë, une relecture du même segment peut donner plus de poids au vocabulaire du jeu. Une différence d’une lettre peut justifier une relecture. Elle ne suffit jamais à lancer un sort. Le jeu compare l’énoncé entier aux noms et aux variantes de `incantations.gd`. Dites « Paume des mille mains » ou « Frappe divine ». Après avoir lancé un kunai avec X, dites « Hiraishin » (iraye chine) ou « Téléportation » pour le rejoindre. Pour Répulsion céleste, dites « Répulsion céleste » ou « Shinra Tensei ». Prononcez chaque formule seule. Le jeu affiche le nom officiel du sort et filtre deux déclenchements du même sort à moins de 650 ms, quelle que soit la formule prononcée.
6. Les Réglages montrent le résultat du test et le niveau sonore. La partie affiche seulement la jauge de niveau, la réaction des icônes et les conséquences de l’action. En multijoueur, l’hôte revalide sélection, statut et recharges. En entraînement, le joueur humain peut essayer les incantations avec le micro.

La version 0.3.1 ignore les anciens profils de prononciation. Aucune inscription vocale ni connexion à un fournisseur de transcription. Le diagnostic reste en mémoire. Pour exclure les mots du chat du déclenchement, choisir le mode manuel et parler sans maintenir V. Dans ce mode, la voix peut toujours être envoyée aux autres si le chat et l’émission sont activés.

## Chat

Le chat encode des paquets ADPCM indépendants du décodeur. L’hôte relaie les paquets. Le client reconstruit un tampon par joueur et le joue dans la scène avec atténuation selon la distance. Le son reçu n’est pas envoyé au décodeur. L’écho acoustique des haut-parleurs reste possible. M coupe uniquement l’émission du chat, et le menu permet de masquer un joueur. Le chat est désactivé à la première installation.

## Vérification

Voir [TESTS.md](../TESTS.md). Le script `verify_audio.py` est un générateur de données pour les tests. Il utilise piper-tts, NumPy et SciPy sur deux modèles français déjà présents, nommés `siwis.onnx` et `tom.onnx` avec leurs `.onnx.json`. Exécuter le script depuis un dossier de travail externe au jeu. Les résultats sont dans `fixtures/siwis` et `fixtures/tom`. Le test du mixeur prend `france` comme nom du dossier de la voix SIWIS.

Régénérer les données de synthèse pour les vingt et un pouvoirs. `15.wav` contient « Paume des mille mains », `16.wav` contient la prononciation française de « Hiraishin » et `17.wav` contient « Barrage ». `18.wav` contient « Rika aide-moi ». `19.wav` contient « Répulsion céleste ». `20.wav` contient « Naissance de l’astre divin ». Les témoins commencent à `21.wav`. Le test `godot --headless -s res://tests/voice_transcripts.gd` vérifie les variantes, les phrases rejetées et la segmentation sans modèle ni microphone.

`verify_audio.py --aliases` génère un lot distinct dans `aliases/`. Il inclut deux prononciations de Hiraishin, la formule longue de Paume, les deux formules courtes, des variations de débit et de niveau, et des phrases voisines. Définir `ICS_FIXTURES` sur le dossier qui contient `aliases/`, puis lancer `godot --headless -s res://tests/voice_alias_audio.gd` depuis le jeu avec `DICTUM_VOICE_DIR` configuré. Le test fait passer les WAV par la segmentation Godot et le décodeur tinyASR. Il vérifie le déclenchement unique des commandes et le rejet des témoins.

Sur Linux, `tests/test_hiraishin_voice.gd` lance un kunai avec X puis rejoue `france/16.wav` dans le micro virtuel PulseAudio. Utiliser les mêmes variables `DICTUM_VOICE_TEST_WAVS` et `VOICE_TEST_PAPLAY` que pour `tests/incantations.gd`.

### Version 0.3.18

Le mode manuel prépare une lecture après huit trames de parole et une première trame calme, si aucune demande n’est en cours. Un intervalle de 240 ms limite les tentatives entre syllabes. La réponse reste provisoire. Si le signal reprend, son numéro est invalidé. En relâchant V, le jeu collecte les données déjà disponibles sur le périphérique et soumet immédiatement le segment ou valide la lecture en cours. Couper une syllabe trop tôt peut toujours supprimer des phonèmes utiles.

Les expressions complètes « Parage », « Par âge », « La rage » et « À l’âge » ainsi que cinq autres transcriptions observées utilisent l’identifiant 17. Les articles et les mots supplémentaires ne sont pas retirés pour faire correspondre ces variantes. Barrage n’exige plus deux transcriptions concordantes. Les autres reprises acoustiques sont conservées.

Pour chronométrer, définir `ICS_VOICE_CASES` sur un fichier JSON contenant une liste de triplets `[chemin WAV, identifiant entier, légende]` et lancer `godot --headless --max-fps 180 --script tests/voix_appui.gd`. Utiliser des exemples positifs PCM 16 bits mono à 16 kHz. La variable `ICS_VOICE_IMMEDIATE=1` teste le relâchement sans les deux trames supplémentaires. Pour l’essai de combat sous PulseAudio, sélectionner en entrée la source qui recopie uniquement la sortie privée `voice_test`, définir `ICS_BARRAGE_WAV` et `VOICE_TEST_PAPLAY`, puis lancer `godot --display-driver headless --audio-driver PulseAudio --max-fps 75 --script tests/voix_barrage.gd`. [Protocole et résultats](../preuves/0318/README.md).

### Version 0.3.17

Les deux formules de la fiche de Répulsion céleste utilisent la même commande 19. [Résultats de 2 194 essais](../preuves/0317/Voix.md). Le test `tests/voice_transcripts.gd` couvre les réponses anticipées, tardives et périmées. `tests/voix_delai.gd` lit trois fois un manifeste de commandes positives à cadence réelle. Pour mesurer aussi la capture du système sous Linux, `tests/voix_celeste.gd` attend un fichier `ICS_CELESTIAL_WAV`, le chemin de paplay dans `VOICE_TEST_PAPLAY` et une entrée PulseAudio alimentée par une sortie privée `voice_test`. La sortie du jeu doit être distincte.

### Version 0.3.16

Les deux formules « Répulsion céleste » et « Shinra Tensei » correspondent au même sort classique (19). « Répulsion » reste distinct (2). La recherche porte sur la formule entière. En 0.3.18, le code 20 désigne « Naissance de l’astre divin » ou « Chibaku Tensei ». Le code de lancer du kunai, 21, est réservé à la commande physique.

Quand tinyASR renvoie un texte vide sur un extrait court ou une confusion connue, une seule nouvelle lecture est permise dans le budget restant. Le volume des syllabes faibles peut être rééquilibré et le débit légèrement modifié. Dans cette ancienne version, « Parage » ne suffisait pas à lancer Barrage. Les essais ne requièrent aucun apprentissage individuel. [Mesures et confusions persistantes](../preuves/0316/Voix.md).

### Version 0.3.15

« Rika aide-moi » exige le nom et la demande entière. L’ancien appel, le nom seul et « aide-moi » seul sont rejetés. Une série initiale de neuf trames de faible intensité très stable sert à estimer un souffle présent avant le premier mot. Sur certains résultats incertains, le jeu soumet une seule relecture du même extrait à vitesse modifiée, dans le délai d’origine. La double lecture de Barrage a été supprimée en 0.3.18. Le délai de 650 ms entre deux lancements identiques reste commun aux variantes.

`python3 verify_audio.py --stress` prépare des cas couvrant les 19 pouvoirs, ensuite `godot --headless -s res://tests/voice_alias_audio.gd -- stress` les relit. [Rapport par incantation](../preuves/0315/Voix.md). Les échantillons de voix publiques servent uniquement aux essais.

### Rejouer un corpus audio existant

Définir `ICS_VOICE_CASES` sur le chemin absolu d’un manifeste JSON, puis lancer `godot --headless --script tests/voix_banc.gd`. Chaque entrée contient le chemin du WAV 16 kHz mono PCM 16 bits, le numéro du sort attendu (ou −1 pour une phrase témoin) et un libellé. Les chemins relatifs partent du dossier du manifeste. Exemple de manifeste pour deux fichiers locaux

```json
[["effacement0.wav", 0, "Effacement"], ["amitié0.wav", -1, "Amitié"]]
```

Le test ouvre le moteur local, soumet des trames de 40 ms et compte les signaux du jeu. Il renvoie 0 si tous les essais réussissent, 1 si un résultat diffère et 2 en cas de problème de configuration.
