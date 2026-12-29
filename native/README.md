# Auxiliaire vocal natif

`sol-voice` transcrit la parole en français avec Sherpa-ONNX 2.0.4,
ONNX Runtime 1.28.2 et le modèle Kroko FR du 6 août 2025. Godot capture
le microphone et interprète le texte. Le moteur fonctionne hors ligne et
conserve l’audio en mémoire le temps de la transcription.

## Construire et installer

Le script utilise Python 3 et Zig 0.14.1 pour produire les binaires
Windows x64 et Linux x86-64. Il vérifie en SHA-256 l’en-tête C,
les archives des bibliothèques et du modèle, ainsi que les notices
ONNX Runtime. `--platform` permet de limiter la construction à
une cible et `--archive-dir` de réutiliser les fichiers téléchargés.

```sh
python -m pip install --target /tmp/sol-zig ziglang==0.14.1
python native/build.py /tmp/sol-build --zig /tmp/sol-zig/ziglang/zig
```

Sous Linux, Zig cible glibc 2.17. L’option `--cc gcc` permet d’utiliser
GCC et la version de glibc de la machine de construction. Les binaires
Windows ciblent Windows 10 et 11.

Copiez `windows/voice_runtime` ou `linux/voice_runtime` à côté du jeu.
`sol-voice` contient l’exécutable, ses bibliothèques et les licences.
Le dossier voisin `kroko-fr` contient le modèle et sa table de jetons.
Python, Zig et l’accès à Internet servent uniquement à la construction.

## Protocole UDP 2

Godot lance l’auxiliaire avec `--model <chemin vers kroko-fr>` et
`--owner-port <port UDP>`. L’auxiliaire utilise uniquement ce port sur
l’adresse de boucle locale. Il émet un datagramme JSON `ready` au démarrage
ou `error` en cas d’échec de chargement. Le message `P` reçoit un `pong`,
et `X` arrête le processus. Sans message valide, il s’arrête après dix
secondes.

Chaque paquet audio commence par `A` et un identifiant non signé sur
quatre octets en ordre little-endian, suivi d’au plus 1 280 octets de
PCM mono 16 kHz signé sur 16 bits little-endian. `E` suivi du même
identifiant termine la phrase. Le moteur traite jusqu’à quatre secondes
de PCM et ajoute 1,6 seconde de silence avant de finaliser le flux.
Il répond avec le texte UTF-8 du modèle, y compris si le texte est vide.
Un énoncé dépassant quatre secondes renvoie un texte vide.

```json
{"kind":"transcript","protocol":2,"utterance":8,"text":"La répulsion."}
```
