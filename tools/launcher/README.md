# Launcher de Il Cono del Sol

Le ZIP additionnel se décompresse directement à côté du moteur de jeu de la version 0.3.20 ou ultérieure. Les extensions natives, le moteur, le modèle vocal et les sauvegardes restent en place. Le programme charge une interface Godot embarquée et applique les mises à jour du PCK avant le lancement.

Depuis la 0.3.28, le portrait de Rei identifie le lanceur Windows. Après vérification, l’interface utilise l’illustration du pack installé. L’illustration embarquée reste affichée pendant la vérification et en cas d’erreur. Extraire le petit ZIP dans le sous-dossier Launcher-Windows ou Launcher-Linux du jeu fonctionne aussi.

Bureau-Windows-Rei.zip contient uniquement une copie de Launcher.exe nommée Il Cono del Sol - Rei.exe. Extraire cette copie sur le Bureau, jamais à la place du moteur dans le dossier du jeu. La sélection mémorisée dans %APPDATA%\Il Cono del Sol\installation.txt est prioritaire pour cette copie. La recherche automatique se limite aux dossiers voisins du jeu. La sélection manuelle porte sur le PCK et requiert le moteur Windows connu de cette série.

Le lanceur met à jour l’icône du fichier dans l’Explorateur et définit aussi celle de la fenêtre Godot. L’animation de vérification reste visible au moins 0,55 seconde. « Aucun téléchargement » indique une installation déjà à jour. Pour un transfert rapide, l’interface récapitule la taille réelle du correctif et confirme son installation. Le bouton Jouer attend la validation du pack.

Pour tester les transitions après compilation, exécuter `godot --headless --main-pack display.pck --script "$PWD/verify_ui.gd"` depuis tools/launcher.

## Utilisation

- Windows x64, ouvrir Launcher.exe. Linux x64, exécuter ./Lancer.sh ou sh Lancer.sh.
- Jouer hors ligne permet de jouer avec la version locale vérifiée. Le retour à la version précédente restaure le dernier PCK sauvegardé et démarre hors ligne. À la prochaine ouverture en ligne, la mise à jour sera de nouveau proposée et installée.
- Conserver .kasumi dans le dossier du jeu. Ce dossier contient le catalogue signé, la sauvegarde, les téléchargements interrompus et launcher.log.
- Les arguments du launcher --update-only, --rollback et --offline permettent de vérifier, restaurer ou jouer depuis le terminal. Sous Linux, les arguments de Lancer.sh sont transmis au jeu pour les diagnostics Godot.

## Publication

Le lanceur vérifie le catalogue Ed25519 de la branche launcher, les SHA-256 des fichiers téléchargés puis celui du PCK reconstruit. La clé privée doit rester hors du dépôt, des archives et des journaux. Conserver une copie sécurisée pour toute nouvelle publication. Le fichier public.hex et le catalogue bootstrap.json sont intégrés aux binaires. Une nouvelle clé exigerait de redistribuer le launcher.

1. Exporter le même PCK pour les deux plateformes et conserver les packs précédents dans les dossiers builds/v03NN/{windows,linux}. Cette série utilise la numérotation 0.3.NN et une version strictement croissante.
2. Depuis tools/launcher, utiliser Python 3 et cryptography pour lancer `python3 release.py --key "$CLE" --out "$DIST" --builds "$BUILDS" --number "$NN"`. Pour une mise à jour de contenu, conserver les binaires existants. Pour recompiler le launcher, utiliser Godot 4.7.2 et Go 1.24 ou plus récents, et rsrc v0.10.2 (récupéré par Go pour l’icône Windows), puis `./build.sh "$BIN"` avec un dossier absolu.
3. Vérifier les correctifs, le pack intégral et le retour arrière. Pour la série initiale, exécuter `ASSETS="$DIST" BUILDS="$BUILDS" go test -v .` avec display.pck généré par build.sh. À partir de la 0.3.30, placer aussi Voix-Linux.zip et Voix-Windows.zip dans le dossier des mises à jour. Chacun contient uniquement voice_runtime/sol-voice/sol-voice avec le suffixe .exe sous Windows, exécutable sous Linux. Pour recréer les quatre ZIP, placer les deux ZIP de la 0.3.20 dans un dossier de travail, puis lancer `python3 assemble.py "$DOSSIER" "$DIST" --binaries "$BIN"` depuis une copie complète du projet à jour.
4. Mettre les fichiers .gz et stable.json dans la release v0.3.NN avec les ZIP puis vérifier leurs empreintes. Publier la release avant de remplacer stable.json à la racine de la branche launcher. Tester --update-only depuis une version précédente, puis --rollback. Ne jamais republier des fichiers différents pour un même numéro de version.

Un changement du moteur, de ses bibliothèques ou des outils annexes nécessite une nouvelle distribution de ces composants. Ils sont volontairement exclus du mécanisme de mise à jour du PCK.
