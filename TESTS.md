# Rapport d’essai · DICTUM Alpha 0.1

Godot 4.7.2 stable, Linux x86-64, rendu OpenGL logiciel Mesa llvmpipe. Les vérifications ont été faites en cours d’intégration. Les essais Windows passent par Wine 10 sous Linux. Il reste à valider Windows natif.

- 63 contrôles de simulation réussis, dont déplacements, collisions, pouvoirs, ultimes, pactes et respawn. La scène d’entraînement a chargé 4 acteurs et 12 caisses. Paralysie a touché le mannequin.
- Les 12 positions de départ et les trois escaliers ont été contrôlés après correction. La manche d’endurance a atteint le classement après 360 secondes simulées à pas fixe, avec 23 morts au dernier passage.
- Deux processus du jeu en boucle locale ont validé le salon, le lancement, un coup fatal, la réapparition, les scores et la réouverture. Le duel contrôlé impose positions, 7 PV sur la cible et une fin accélérée. Une passe utilise le clavier. Une deuxième injecte un WAV français dans le mixeur du client. L’hôte a reçu les trames de chat et arbitré l’élimination par Paralysie.
- Tests ENet à cinq puis neuf processus réussis. Huit joueurs admis, neuvième refusé. Code invalide, arrivée tardive, déconnexions, délais privés, refus privés et seconde manche vérifiés. Aucune validation sur Internet.
- Vosk de référence a reconnu 75 exemples synthétiques sur 75 et rejeté 13 exemples négatifs. L’auxiliaire Windows sous Wine a reconnu 45 WAV synthétiques français, belges et suisses. Un export de test du circuit Godot Windows a reconnu les 15 formules via AudioEffectCapture et l’auxiliaire natif. Médiane 301 ms et maximum 448 ms après fin acoustique en automatique. Un essai manuel a donné 43 ms après relâchement. Aucun micro physique ni panel humain. Ces chiffres ne prédisent pas la précision réelle en conversation.
- Test visuel de l’export Windows sous Wine avec souris et clavier, du titre au choix des pouvoirs, au lancement du moteur vocal, à Paralysie puis à la pause. Captures Godot de la déformation spatiale et des réglages. Le délai initial des bots, le compte à rebours et le réglage Éco ont été modifiés pendant les dernières passes. Le rendu CPU était lent, environ 5,4 images/s sur 25 images en 960 × 540 sans ombres avant le dernier ajustement Éco. Les performances GPU en conditions de jeu restent inconnues.

## Reproduire dans le dossier du projet

Après import, lancer les commandes ci-dessous. Les tests réseau requièrent des sockets UDP locales. Les tests vocaux et la génération des WAV sont décrits dans voice/README.md et native/README.md.

    godot --headless --fixed-fps 60 -s sim/test_sim.gd
    godot --headless --fixed-fps 60 -s sim/test_arena.gd
    godot --headless --fixed-fps 60 -s tests/city.gd
    godot --headless --fixed-fps 60 -s tests/endurance.gd
    bash net/test_session.sh
    bash net/test_session.sh capacity
    bash tests/match.sh

Pour le duel vocal, définir DICTUM_VOICE_DIR et DICTUM_VOICE_TEST_WAVS avant de lancer tests/match.sh. Les scripts graphiques tests/screens.gd et tests/perf.gd nécessitent un écran ou un écran virtuel. Utiliser un profil de test pour éviter de remplacer les préférences locales.
