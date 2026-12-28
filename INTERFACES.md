# Il Cono del Sol · Interfaces de la v0.2

Le projet Godot 4.7.2 démarre dans `main.tscn`. `main.gd` gère le profil local, l’orientation du regard, les menus et le cycle de vie d’une partie. `ui/interface.gd` lit le contrôleur pour dessiner les menus et les retours du combat. Les réglages du profil résident dans `user://il_cono_del_sol.cfg`.

## Commandes et autorité

`main.controls()` produit un dictionnaire avec le déplacement horizontal `move`, l’orientation en radians `yaw` et `pitch`, les états `run`, `crouch`, `punch` et `alt`, les impulsions `jump` et `dash` et l’identifiant `cast`. La valeur −1 indique l’absence de sort. Un clic bref conserve au moins un pas de pression. Le maintien gauche compte uniquement pour la charge du poing. La commande secondaire force Ancrage sur soi.

L’hôte et le mode solo instancient `sim/sim.gd`. La méthode `start` prend le registre des joueurs, les sélections privées, les points de départ, les cubes, le mode entraînement et les pactes. La simulation avance à 60 Hz par `step(dt, commands)`. Les identifiants positifs désignent les joueurs, 1 l’hôte, −1 le mannequin, −2 et −3 les bots, 0 une absence de cible. Le décor, les personnages et les cubes occupent les couches de collision 1, 2 et 4. La visée suit l’axe −Z de la caméra à rotation nulle.

`sim/spells.gd` définit la portée, la recharge et la vitesse des sorts. `art/powers.gd` garde les mêmes indices pour le nom, les couleurs et les cartes. Le kit initial contient [0, 1, 2, 5, 13]. Les quatre premiers éléments sont distincts et compris entre 0 et 11. Le dernier est compris entre 12 et 14. Voir [le catalogue](sim/README.md).

## Réplication et rendu

`net/session.gd` transporte les salons, commandes, résultats et flux de voix avec le protocole ENet v3 de `net/wire.gd`. L’hôte appelle `take_inputs()` à chaque pas et `broadcast()` à 20 Hz. `snapshot()` contient les joueurs, les cubes et les doubles. Seule la section `private_state(id)` du destinataire accompagne son état public avec les recharges et la jauge. Les autres sélections et pactes n’y figurent pas. Voir [le protocole](net/RESEAU.md).

`sim.fx` émet les événements de combat ordonnés. `kind` identifie la nature, `id` l’auteur, `target` la victime, `spell` la technique, `a` et `b` les points du monde, `value` la valeur selon le type et `msg` la cause ou le motif. Les refus `deny` sont privés. `warn` annonce les ultimes. `cast` déclenche les effets instantanés ou de zone. `shot` démarre un projectile à une vitesse en m/s, `impact` et `miss` terminent son rendu. Le serveur teste les déplacements relatifs des corps et du projectile à chaque pas. `punch` anime les poings. Seul `hit` avec une valeur positive alimente les dégâts affichés. `kill` déclenche la chute du personnage et la notification.

`world/arena.gd` crée Kasumi, les avatars, les mains et la caméra, lisse les états distants et relaie les événements à `art/fx.gd`. Les effets visuels ne calculent aucun dégât.

## Voix

`voice/voice.gd` configure le périphérique, la sensibilité et les modes. `recognized(id, mot)` alimente la visée uniquement dans l’état `game`. `feedback(message)` explique les rejets. L’écran des réglages accepte les quinze noms et coupe l’émission. `meter_peak`, `mic_detail` et `status` permettent de distinguer acquisition, seuil, chargement de Vosk et reconnaissance.

Le flux du micro est capturé sur un bus local muet. La reconnaissance utilise le moteur natif Vosk via la boucle locale. Le chat compresse et relaie des paquets distincts. `set_transmit` contrôle uniquement l’émission du chat, `hold` l’incantation manuelle. `locate` met à jour les positions d’écoute 3D. Voir [la voix](voice/README.md) et [l’auxiliaire natif](native/README.md).
