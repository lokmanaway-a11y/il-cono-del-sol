# Auxiliaire vocal natif

`dictum-voice` est le processus de reconnaissance Vosk pour Il Cono del Sol. Les cibles sont Windows 10 ou 11 x64 et Linux x86-64 avec glibc 2.17 ou supérieure. Le jeu lance cet auxiliaire à la demande et lui envoie l’audio mono 16 kHz sur UDP en boucle locale. Il reproduit la grammaire des quinze sorts français, l’option `[unk]`, la correspondance exacte du texte, le seuil de confiance de 0,60 et la limite de quatre secondes du moteur de référence Python.

## Construire et installer

Python 3 et Zig 0.14.1 servent à la construction. Le script télécharge les roues Vosk 0.3.45 officielles, vérifie les empreintes SHA-256 et extrait les seules bibliothèques nécessaires. Il accepte un chemin vers Zig et un choix de plateforme facultatifs.

```sh
python -m pip install --target /tmp/dictum-zig ziglang==0.14.1
python native/build.py /tmp/dictum-native --zig /tmp/dictum-zig/ziglang/zig
```

Copiez le dossier `windows/dictum-voice` ou `linux/dictum-voice` dans `voice_runtime`, à côté du dossier `vosk-model-small-fr-0.22`. Téléchargez le modèle depuis le catalogue de Vosk ou utilisez celui fourni avec Il Cono del Sol. La distribution conserve les DLL ou la bibliothèque `.so` à côté de l’exécutable, avec leurs notices dans `dictum-voice/licences`. Une fois le runtime installé, Python, Zig et l’accès à Internet sont inutiles pour reconnaître les sorts. [Catalogue Vosk](https://alphacephei.com/vosk/models)

## Vérifier sous Linux

Les fichiers WAV sont ceux préparés par `voice/verify_audio.py`. Le test Godot utilise l’exécutable natif lorsqu’il est présent dans `DICTUM_VOICE_DIR`.

```sh
DICTUM_VOICE_DIR=/tmp/dictum-native/linux \
DICTUM_VOICE_TEST_WAVS=/tmp/dictum-voice-wavs \
godot --headless --path . --script res://voice/verify_godot.gd
```

Le modèle est chargé localement. Le processus accepte uniquement les datagrammes du port UDP de boucle locale associé au jeu et s’arrête après dix secondes sans message valide. Le groupe de bibliothèques Windows est issu du même paquet Vosk et doit être essayé sur une machine Windows pour valider l’exécution réelle.
