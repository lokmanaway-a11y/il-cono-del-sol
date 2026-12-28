# Simulation de DICTUM

`sim.gd` se place sous le nœud qui pilote la manche. Il reçoit les commandes à 60 Hz et applique la simulation chez l’hôte et en entraînement. Le décor fournit les collisions statiques sur la couche 1. Les joueurs et les cubes occupent les couches 2 et 4. Le client reçoit les positions, rotations et états de combat via `snapshot()`, puis les recharges et la jauge de son personnage via `private_state(id)`.

Les positions des joueurs correspondent aux pieds. Les yeux se trouvent à 1,62 m des pieds debout et à 0,92 m accroupi. Pendant Inversion, ces distances se mesurent vers le bas. Les cubes ont une arête de 0,75 m et apparaissent aux positions de centre fournies à `start()`.

## Déplacements et combat

- La marche atteint 6,2 m/s, la course 9,7 m/s et l’accroupissement réduit la vitesse à 3,35 m/s. S’accroupir après avoir pris de l’élan déclenche une glissade qui conserve une partie de la vitesse.
- Le saut conserve l’élan horizontal et permet de corriger la trajectoire dans les airs. Le personnage franchit automatiquement les marches jusqu’à 0,36 m si le passage offre assez de hauteur. Le dash suit le déplacement ou l’orientation du regard et se recharge en 1,2 s.
- Maintenir le coup de poing atteint la charge maximale au bout de 0,82 s. Le relâchement déclenche un coup de 9 à 27 dégâts, à une portée de 1,95 à 2,65 m selon la charge. Une forte frappe repousse la cible et peut projeter un cube.
- Les chocs contre le décor, les chutes et les cubes rapides peuvent infliger des dégâts. Une chute sous −10 m élimine le joueur et crédite son dernier agresseur pendant cinq secondes. La réapparition marque une pause de 2,45 s et donne une seconde de protection, écourtée si le joueur lance un pouvoir ou un coup.
- Une forte projection ou un effet de contrôle déclenche une résistance temporaire qui réduit les contrôles suivants. L’entraînement ajoute deux bots et un mannequin fixe qui revient à son point de départ après 1,55 s.

## Pouvoirs

| ID | Pouvoir | Recharge | Portée | Effet |
|---:|---|---:|---:|---|
| 0 | Effacement | 3,8 s | 8,5 m | Propulse dans la direction du regard jusqu’au premier obstacle. Avec la commande secondaire maintenue, attire un joueur ou un cube visé à 16 m. |
| 1 | Paralysie | 6,5 s | 20 m | Coupe l’élan, bloque les actions et interrompt une préparation ultime. L’immobilisation de base dure 0,68 s. |
| 2 | Répulsion | 5,2 s | 9 m | Repousse les joueurs et les cubes dans un cône. La projection peut se terminer par un impact contre le décor. |
| 3 | Permutation | 8,5 s | 23 m | Échange les positions avec la cible lorsque les destinations sont dégagées. Chaque corps conserve sa vitesse. |
| 4 | Retour | 9 s | Personnel | Rétablit la position et la vitesse d’environ trois secondes plus tôt. |
| 5 | Gravité | 7,5 s | 22 m | Plaque au sol une cible aérienne et inflige des dégâts directs à une cible au sol. Peut faire retomber un cube. |
| 6 | Inversion | 8 s | 20 m | Inverse la gravité d’un joueur pendant 2,15 s ou celle d’un cube pendant 3,2 s. |
| 7 | Ancrage | 6 s | 18 m | Atténue le déplacement et résiste aux projections et téléportations. Avec la commande secondaire ou en l’absence de cible, ancre le lanceur. |
| 8 | Silence | 8,5 s | 18 m | Bloque les pouvoirs jusqu’à 2,15 s et rompt une préparation ultime. |
| 9 | Ricochet | 7,2 s | Personnel | Renvoie un pouvoir ciblé ou une onde de Répulsion pendant une fenêtre de 2,35 s. |
| 10 | Duplication | 8 s | Personnel | Crée un double qui rejoue jusqu’à 2,5 s de mouvement. Une frappe ou un sort ciblé le dissipe. |
| 11 | Compression | 8,8 s | 24 m | Attire les cibles autour du point visé dans un rayon de 5 m. |
| 12 | Rupture spatiale | 26 s | 23 m | Produit trois contractions de rayon décroissant dans une zone de 5,4 m de rayon initial. |
| 13 | Singularité | 28 s | 22 m | Aspire et expulse les cibles dans un rayon de 6,5 m. |
| 14 | Boucle temporelle | 30 s | 22 m | Ramène périodiquement les cibles présentes dans 5,8 m à leur position et vitesse d’entrée dans la zone. |

La jauge ultime progresse en infligeant ou recevant des dégâts, avec un bonus d’élimination. La préparation dure de 0,85 à 1,05 s selon le pouvoir et se signale par `warn` au point annoncé. Un coup assez puissant, une Paralysie, un Silence ou un déplacement de plus de 4,3 m interrompt la préparation et restitue 55 % de la charge. Les zones visées peuvent se centrer sur le décor, une cible ou un point dans l’air.

## Vérification

Depuis la racine du projet, lancer les vérifications avec Godot 4.7.2.

```sh
godot --headless --path . --fixed-fps 60 --quit-after 6000 --script res://sim/test_sim.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://sim/test_arena.gd
```

Le premier test utilise un décor physique minimal. Le second lance l’entraînement sur la scène principale et vérifie la commande de Paralysie, l’état de combat, les bots et les cubes de la carte.
