# Il Cono del Sol · Interfaces de l’aperçu 0.3.16

Le projet Godot 4.7.2 charge `main.tscn` depuis `ui/amorce.tscn`. `main.gd` gère le profil local, l’orientation du regard, les menus et le cycle de vie d’une partie. `ui/interface.gd` lit le contrôleur pour dessiner les menus et les retours du combat. Les réglages du profil résident dans `user://apercu_parkour.cfg`.

## Commandes et autorité

`main.controls()` produit un dictionnaire avec le déplacement horizontal `move`, l’orientation en radians `yaw` et `pitch`, les états `run`, `climb`, `crouch`, `punch` et `alt`, les impulsions `jump` et `dash` et l’identifiant `cast`. La valeur −1 indique l’absence de sort. Un clic bref conserve au moins un pas de pression. Le maintien gauche compte uniquement pour la charge du poing. La commande secondaire force Ancrage sur soi.

L’hôte et le mode solo instancient `sim/sim.gd`. La méthode `start` prend le registre des joueurs, les sélections privées, les points de départ, les cubes, et le mode entraînement. La simulation avance à 60 Hz par `step(dt, commands)`. Les identifiants positifs désignent les joueurs, 1 l’hôte, −1 le mannequin, −2 et −3 les bots, 0 une absence de cible. Le décor, les personnages et les cubes occupent les couches de collision 1, 2 et 4. La visée suit l’axe −Z de la caméra à rotation nulle.

`sim/spells.gd` définit la portée, la recharge et la vitesse des sorts. `art/powers.gd` garde les mêmes indices pour le nom, les couleurs et les cartes. Le kit initial contient [0, 2, 4, 5, 13]. Les quatre premiers éléments sont distincts et choisis entre 0 et 11 ou aux indices 16, 17 et 19. Le dernier prend une valeur de 12 à 15, 18 (Rika aide-moi) ou 20 (Naissance de l’astre divin). Voir [le catalogue](sim/README.md).

La validation du choix reste locale. Le bouton de disponibilité dans le salon transmet la sélection privée à l’hôte. Pour chaque tenue, le rang de l’identifiant parmi ses doublons définit la teinte. Le jeu fige ce rang au départ. Le rendu de la tenue reste local. Une émote est identifiée par son indice, son numéro de lancement et son âge. Les clips et les pistes audio restent sur le poste de chaque joueur.

La commande 21 est une action physique de lancer, accessible avec Hiraishin en case classique. Seul l’indice 16 représente ce sort dans le catalogue et les effets. X lance, l’incantation ou la touche de la case en mode clavier commande le déplacement. Une activation et un lancer arrivant dans le même lot réseau sont répartis sur deux pas consécutifs.

## Réplication et rendu

`net/session.gd` transporte les salons, commandes, résultats et flux de voix avec le protocole WebSocket RPC v13 de `net/wire.gd`. L’hôte appelle `take_inputs()` à chaque pas et `broadcast()` à 60 Hz. `snapshot()` contient les joueurs, les objets, les quatre masques de brèches et les doubles. Seule la section `private_state(id)` du destinataire accompagne son état public avec les recharges, le stock de kunais, la présence de la marque et la jauge. Les autres sélections n’y figurent pas. Voir [le protocole](net/RESEAU.md).

`sim.fx` émet les événements de combat ordonnés. `kind` identifie la nature, `id` l’auteur, `target` la victime, `spell` la technique, `a` et `b` les points du monde, `value` la valeur selon le type et `msg` la cause ou le motif. Les refus `deny` sont privés. `cast` déclenche les effets instantanés ou de zone. `shot` démarre un projectile à une vitesse en m/s, `impact` et `miss` terminent son rendu. Le serveur teste les déplacements relatifs des corps et du projectile à chaque pas. `punch` anime les poings. Seul `hit` avec une valeur positive alimente les dégâts affichés. `kill` déclenche la chute du personnage et la notification.

`world/arena.gd` crée Kasumi, les avatars, les mains et la caméra, lisse les états distants et relaie les événements à `art/fx.gd`. Les effets visuels ne calculent aucun dégât.

Les commandes et états peuvent aussi passer par `net/direct.gd` et `net/fast_path.gd` avec accord des deux participants. `net/state_stream.gd` réduit la taille des paquets. La liaison rapide ne modifie ni le propriétaire de la simulation ni les droits de lecture des invités.

Pour Rika, `cast` lance le geste, `shot` fait apparaître le modèle. `focus` indique une nouvelle priorité définie par le serveur (zéro si plus personne à portée). `impact` engage une main sur la position du coup, `hit` confirme les dégâts et `miss` termine l’invocation. Le rendu local pilote les os et le sillage de chaque griffe.

## Corps et caméra

Le fichier `art/parkour.res` contient 41 animations partagées. L’importateur `tools/import_parkour.gd` échantillonne à 30 Hz les squelettes des GLB Standard et des deux exports sans maillage. Il reconstruit 12 rotations et 6 translations locales, sans la translation du personnage dans le monde. `art/motion.gd` choisit les pistes selon la vitesse et les états de la simulation. Les coudes, genoux et chaussures sont enfants des segments précédents. `art/actor.gd` ajoute la visée, la frappe, le tissu et les réactions avant de mémoriser les poses récentes pour Retour. Le déplacement inverse est calculé par l’hôte, les rémanences bleues par chaque client.

`grounded`, `sliding` et `dashing` partagent l’octet de posture avec `crouch`. La progression `mantle` synchronise le franchissement. Les durées restantes de `pin` et `rewind` sont exprimées en secondes. La caméra balaie une sphère vers l’épaule pour éviter les murs. Le réticule reste au centre. Un rayon part de la caméra pour déterminer le point visé, puis la simulation vérifie la trajectoire depuis le personnage. Le bit 7 de la posture signale un passement rapide. Hors contact mural, l’octet de normale signale un rebord haut.

## Voix

`voice/voice.gd` configure le périphérique, la sensibilité et les modes. `recognized(id, mot)` alimente la visée uniquement dans l’état `game`. `feedback(message)` explique les rejets. L’écran des réglages accepte les dix-neuf noms et coupe l’émission. `meter_peak`, `mic_detail` et `status` permettent de distinguer acquisition, seuil, chargement de tinyASR et reconnaissance.

Le flux du micro est capturé sur un bus local muet. La reconnaissance utilise le moteur natif tinyASR via la boucle locale. Le chat compresse et relaie des paquets distincts. `set_transmit` contrôle uniquement l’émission du chat, `hold` l’incantation manuelle. `locate` met à jour les positions d’écoute 3D. Voir [la voix](voice/README.md) et [l’auxiliaire natif](native/README.md).

Les pages de réglages et le solo permettent les dix-neuf incantations. En réseau le service vocal et le serveur vérifient indépendamment la sélection. Le micro ne s’ouvre pas pendant le préchargement. Les diagnostics sont réservés aux réglages.

## Décor

Les changements de géométrie appartiennent à world/shutters.gd. Le combat sur l’hôte sélectionne les cellules et world/arena.gd relaie les éclats locaux à Effekseer. Le mouvement des pétales, des oiseaux, des arbres et de la rame n’intervient pas dans les collisions. Le fichier art/motion.gd choisit le clip gauche ou droit selon la direction et la normale du mur. Il recale les semelles à partir du rayon de collision avant de mélanger les poses.

## Apparences 0.3.13

Les identifiants 0, 1, 2 et 3 désignent Rei, Sora, Kai et Mika. 4 est le mannequin. Le réseau transmet l’identifiant public. Les squelettes ne transitent pas. `art/rig56.gd` conserve le GLB actif, applique les douze cibles de `art/motion.gd` et les poses des doigts. Les échos et la chute ont leurs propres instances. `art/traces.gd` groupe les appuis sur une surface locale. `ui/entree.gd` réagit au changement de page sans prendre la main sur les événements.

## Modes et rendu

`net/session.gd` conserve les règles du salon, les camps et les scores. L’hôte copie les camps dans `sim/sim.gd` au lancement. `sim/survie.gd` suit les survivants, les transitions et la frontière commune. `art/eclipse.gd` affiche cette frontière, `ui/equipes.gd` et `ui/survie.gd` affichent les compteurs.

`world/preparation.gd` prépare une seule arène par partie. Les maillages sont partagés entre les corps dynamiques via `world/mobiles.res`. Un rendu hors écran prépare les effets du portail et de la Sphère sans lancer de sort. `art/infinite.gd` partage le centre et la taille du noyau avec la simulation.
