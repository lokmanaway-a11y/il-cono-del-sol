# Auxiliaire vocal natif

`sol-voice` transcrit la parole avec tinyASR, le modèle quantifié fr-de
et Silero VAD. Le moteur sélectionne le français. Godot capture le
microphone et interprète le texte. La transcription fonctionne hors ligne
et conserve l’audio en mémoire le temps de l’inférence.

## Construire et installer

Le script utilise Python 3, Rust 1.101 et Zig 0.14.1 pour produire les
binaires Windows x64 et Linux x86-64. Il vérifie les fichiers amont contre
la révision épinglée. `--platform` limite la construction à une cible.
`--archive-dir` réutilise les téléchargements et le cache de compilation.
Pour compiler depuis Linux, installer les bibliothèques Rust des deux cibles.

```sh
rustup target add x86_64-unknown-linux-gnu x86_64-pc-windows-gnu
python native/build.py /tmp/sol-build --zig /chemin/vers/zig
```

Sous Linux, Zig cible glibc 2.17. L’option `--cc gcc` permet d’utiliser
GCC et la version de glibc de la machine de construction. Les binaires
Windows ciblent Windows 10 et 11.

Copiez `windows/voice_runtime` ou `linux/voice_runtime` à côté du jeu.
`sol-voice` contient l’exécutable et les licences. Le dossier voisin
`tinyasr-fr` contient `fr-de.tzf` et `silero_vad.onnx` décompressés.
Les deux fichiers sont livrés dans le paquet. Python, Rust, Zig et
l’accès à Internet servent uniquement à la construction.

## Protocole UDP 2

Godot lance l’auxiliaire avec `--model <chemin vers tinyasr-fr>` et
`--owner-port <port UDP>`. L’auxiliaire utilise uniquement ce port sur
l’adresse de boucle locale. Il émet un datagramme JSON `ready` au démarrage
ou `error` en cas d’échec de chargement. Le message `P` reçoit un `pong`,
et `X` arrête le processus. Sans message valide, il s’arrête après trente
secondes.

Chaque paquet audio commence par `A` et un identifiant non signé sur
quatre octets en ordre little-endian, suivi d’au plus 1 280 octets de
PCM mono 16 kHz signé sur 16 bits little-endian. `E` suivi du même
identifiant termine la phrase. Si le message `ready` annonce `"context":true`,
Godot peut ajouter à `E` un octet pour le poids des incantations en dixièmes,
de 0 à 18. Le premier passage reste libre. Le jeu ne demande le contexte
que pour relire un passage ambigu. Les anciennes commandes de cinq octets
restent compatibles. Sur les entrées de crête inférieure à 0,10, le gain
est limité à 24 et vise une crête de 0,10.

Le moteur traite jusqu’à quatre secondes
de PCM en contexte complet sur un seul cœur. Une transcription vide
déclenche un réessai en mode glouton, puis un dernier passage sur le segment
capté par Godot si nécessaire. La réponse contient le texte UTF-8 du modèle.
Un énoncé dépassant quatre secondes renvoie un texte vide.

```json
{"kind":"transcript","protocol":2,"utterance":8,"text":"La répulsion."}
```

## Entrée directe sous Windows (0.3.2)

Le script compile aussi microphone.c avec WinMM et Winsock. Le jeu ouvre un port UDP éphémère sur 127.0.0.1 et démarre sol-mic.exe avec le PID du jeu, le port et le nom du périphérique. Les blocs PCM mono 16 bits à 16 kHz durent 40 ms. Le processus s’arrête à la fermeture de l’entrée ou du parent. En cas d’échec, la capture repasse par Godot. Le chat de proximité et les incantations reçoivent les trames locales séparément.

Pour produire l’installateur avec NSIS 3, réunir les fichiers de l’export, les notices et voice_runtime dans ../builds/v032/windows puis lancer `makensis tools/windows.nsi` à la racine du projet. Le jeu s’installe dans le profil courant.
