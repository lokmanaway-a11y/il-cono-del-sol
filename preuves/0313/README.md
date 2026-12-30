# Il Cono del Sol · Vérifications de la 0.3.13

[Entrées des personnages et salon](Entrees.mp4) · [Portail, départ et boxe](Combat.mp4) · [Salon en image](Salon.jpg)

Godot 4.7.2, rendu OpenGL sous Mesa llvmpipe. Les vidéos ont été enregistrées à pas fixe, sans mesure de fréquence sur une carte graphique physique. Pour la présentation, le salon affiche quatre profils de démonstration. La caméra latérale du test de boxe fige les positions pour isoler les gestes, les dégâts et les réactions. Les duels réseau utilisent deux processus de jeu distincts.

## Mesurer le retard

| Mesure | 0.3.12 | 0.3.13 |
| --- | ---: | ---: |
| État des joueurs distribué par seconde | 20 | 30 |
| Octets par paquet de commandes, hors transport | 51 | 33 |
| Envoi et trajet aller d’un changement de direction, médiane | 88,7 ms | 72,0 ms |
| Âge médian de la position distante affichée | 176,3 ms | 115,9 ms |
| Âge au 95e centile | 202,7 ms | 129,2 ms |
| Recul local sur l’instantané sans nouvel accusé du test | 84 cm | 0 cm |

[Mesures brutes](latence.txt). Le test déterministe `godot --headless --script net/test_latency.gd` compare les deux méthodes sur un trajet de 72 ms à l’aller, avec une variation de −5 à +43 ms pour la présentation distante. La commande mesurée comprend l’attente d’émission et le trajet aller fixe. Le jeu envoie les changements immédiatement et répète les commandes stables à 30 Hz. L’estimation du retard d’affichage ne comprend ni le délai du moniteur ni celui du périphérique d’entrée.

[Deux duels avec retard réseau](duels.txt). `python3 tests/match_latency.py` lance les deux processus Godot et retarde le flux TCP dans chaque sens sur la boucle locale, avec le même profil de gigue. Le ping affiché au KO côté invité était de 184 ms sur Barrage et 192 ms sur Effacement suivi d’un poing. Chaque duel court a abouti au KO, à la réapparition, au résultat et au retour au salon. Les deux joueurs utilisaient Rei. Le test vérifie les teintes et l’absence de la sélection du rival chez le client.

[Essai Internet distinct par Cloudflare](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52673991411). La branche de contrôle teste le protocole v9 sur deux machines virtuelles Linux avec le scénario Barrage. Le résultat et la durée de publication du lien sont consignés par GitHub Actions. L’animation locale anticipée du poing a ensuite été validée séparément. Les conditions de deux foyers sous Windows restent à vérifier. L’affichage du ping chez l’invité permet de comparer le Wi-Fi et le tunnel.

## Reconnaissance

- Deux voix de synthèse, différentes vitesses et niveaux. Le lot ciblé de noms et d’alias a donné 40 commandes reconnues sur 40. Les 38 témoins sans commande ont tous été rejetés. Les mots « Téléportation » et « Frappe divine » doivent être isolés.
- [Trajet par le mixeur du jeu](micro.txt). Huit déclenchements corrects et quatre témoins rejetés, médiane de 367 ms après la fin du signal, maximum de 488 ms. Le décodage seul sur le lot ciblé prend 74 ms en médiane.
- En jeu sur micro virtuel Linux, la prise de référence, « iraye chine » et « Téléportation » ont chacune consommé exactement une marque de kunai. « Frappe divine » a déclenché Paume et consommé la jauge. Aucun test sur un micro physique Windows.
- Lot historique, 34/36 en synthèse et 11/11 sur les extraits humains disponibles. Aucun déclenchement sur les 104 témoins. Ricochet et Barrage ont été transcrits « Retoché » et « Par âge » par la voix TOM. Ces deux expressions restent exclues pour limiter les faux positifs.

## Jeu et stabilité

- [Exécutions locales](verification.txt). Les tests couvrent notamment 116 contrôles de simulation, 32 de Barrage et 15 de visée. Ils vérifient les projectiles contre les parois minces, la perte de prise derrière un obstacle et l’esquive de Paume hors de sa zone. La charge du poing, l’alternance des bras et la confirmation sans deuxième geste ont leur test dans `tests/punch.gd`.
- Le salon à huit, le refus des versions incompatibles, les messages invalides et le WSS sur certificat local sont testés. Les cinq scénarios de coupure couvrent l’arrêt de chaque processus, le blocage bidirectionnel, un mauvais lien dans le presse-papiers et le délai d’admission de 20 s.
- Le PCK Windows a chargé la scène principale et Kasumi sous OpenGL. Le test Barrage sur le paquet exporté a produit les 13 impacts. Certains arrêts automatisés sous Godot signalent des références ObjectDB restantes, notamment lors de la fermeture forcée du rendu. Les contrôles Entrée et Kunai repassent sans cette alerte à vitesse normale.
- [Démarrage sous Windows x64](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52674970420). GitHub Actions a téléchargé le ZIP, vérifié son empreinte, extrait les fichiers et exécuté le jeu sans fenêtre pendant 300 images. La scène principale, le surveillant et cloudflared ont démarré. Sortie 0, aucune erreur du moteur détectée et aucun processus de tunnel restant.
- Présentation et portail sur le PCK exporté. Les jalons du test reposent sur les pas de simulation. Une vérification initiale après 185 images de rendu à 75 Hz arrivait 0,55 s avant la fin du décompte. Après correction du banc de test, les huit passages à 30, 60, 75 et 144 images/s imposées réussissent. Ces cadences sont celles du test à pas fixe, sans mesure de performances graphiques.
