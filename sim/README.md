# Simulation d’Il Cono del Sol

`sim.gd` se place sous le nœud qui pilote la manche. Il reçoit les commandes à 60 Hz et applique la simulation chez l’hôte et en entraînement. Le décor fournit les collisions statiques sur la couche 1. Les joueurs et les cubes occupent les couches 2 et 4. Le client reçoit les positions, rotations et états de combat via `snapshot()`, puis les recharges et la jauge de son personnage via `private_state(id)`.

Les positions des joueurs correspondent aux pieds. Les yeux se trouvent à 1,62 m des pieds debout et à 0,92 m accroupi. Pendant Inversion, ces distances se mesurent vers le bas. Les cubes ont une arête de 0,75 m et apparaissent aux positions de centre fournies à `start()`.

## Déplacements et combat

- La marche atteint 6,2 m/s, la course 9,7 m/s et l’accroupissement réduit la vitesse à 3,35 m/s. S’accroupir après avoir pris de l’élan déclenche une glissade qui conserve une partie de la vitesse.
- Le saut conserve l’élan horizontal et permet de corriger la trajectoire dans les airs. Le personnage franchit automatiquement les marches jusqu’à 0,36 m si le passage offre assez de hauteur. Le dash suit le déplacement ou l’orientation du regard et se recharge en 1,2 s.
- Maintenir le coup de poing atteint la charge maximale au bout de 0,65 s. Le relâchement déclenche un coup de 18 à 36 dégâts, à une portée de 2,20 à 2,85 m selon la charge. La récupération varie de 0,15 à 0,32 s. Les directs légers laissent la cible à portée. Une frappe chargée la repousse et peut projeter un cube.
- Les chocs contre le décor, les chutes et les cubes rapides peuvent infliger des dégâts. Une chute sous −10 m élimine le joueur et crédite son dernier agresseur pendant cinq secondes. La réapparition marque une pause de 2,45 s et donne une seconde de protection, écourtée si le joueur lance un pouvoir ou un coup.
- Une forte projection ou un effet de contrôle déclenche une résistance temporaire qui réduit les contrôles suivants. L’entraînement ajoute deux bots et un mannequin qui attend sur place, subit les mêmes effets physiques et revient à son point de départ après 1,55 s.

## Pouvoirs

| ID | Pouvoir | Recharge | Portée | Effet |
|---:|---|---:|---:|---|
| 0 | Effacement | 3,8 s | 16 m | Attire instantanément le joueur visé à 1,55 m, coupe son élan et l’étourdit 0,8 s. Un obstacle arrête l’attraction. Un cube reçoit une impulsion vers le lanceur. |
| 1 | Paralysie | 6,5 s | 20 m | Coupe l’élan, bloque les actions et interrompt une préparation ultime. Inflige 6 dégâts et immobilise 0,68 s avant résistance. |
| 2 | Répulsion | 5,2 s | 9 m | Repousse les joueurs et les cubes dans un cône. La projection peut se terminer par un impact contre le décor. |
| 3 | Permutation | 8,5 s | 23 m | Échange les positions avec la cible lorsque les destinations sont dégagées. Chaque corps conserve sa vitesse. |
| 4 | Retour | 9 s | Personnel | Rétablit la position et la vitesse d’environ trois secondes plus tôt. |
| 5 | Gravité | 7,5 s | 22 m | Projectile à 34 m/s. Plaque au sol une cible aérienne avec 13 dégâts et inflige 24 dégâts à une cible au sol. Peut faire retomber un cube. |
| 6 | Inversion | 8 s | 20 m | Projectile à 24 m/s. Inverse la gravité d’un joueur pendant 2,15 s ou celle d’un cube pendant 3,2 s. |
| 7 | Ancrage | 6 s | 18 m | Atténue le déplacement et résiste aux projections et téléportations. Avec la commande secondaire ou en l’absence de cible, ancre le lanceur. |
| 8 | Silence | 8,5 s | 18 m | Projectile à 43 m/s. Bloque les pouvoirs jusqu’à 2,15 s et rompt une préparation ultime. |
| 9 | Ricochet | 7,2 s | Personnel | Renvoie un pouvoir ciblé ou une onde de Répulsion pendant une fenêtre de 2,35 s. |
| 10 | Duplication | 8 s | Personnel | Crée un double qui rejoue jusqu’à 2,5 s de mouvement. Une frappe ou un sort ciblé le dissipe. |
| 11 | Compression | 8,8 s | 24 m | Attire les cibles autour du point visé dans un rayon de 5 m. |
| 12 | Rupture spatiale | 26 s | 23 m | Produit trois contractions de rayon décroissant dans une zone de 5,4 m de rayon initial. |
| 13 | Singularité | 28 s | 22 m | Aspire et expulse les cibles dans un rayon de 6,5 m. |
| 14 | Boucle temporelle | 30 s | 22 m | Ramène périodiquement les cibles présentes dans 5,8 m à leur position et vitesse d’entrée dans la zone. |

La jauge ultime progresse en infligeant ou recevant des dégâts, avec un bonus d’élimination. La préparation dure de 0,85 à 1,05 s selon le pouvoir et se signale par `warn` au point annoncé. Un coup assez puissant, une Paralysie, un Silence ou un déplacement de plus de 4,3 m interrompt la préparation et restitue 55 % de la charge. Le point d’impact du rayon détermine le centre des zones. Le rayon atteint la portée maximale dans une direction dégagée.

## Tirs et événements

Les sorts offensifs disponibles consomment leur recharge dès le tir, y compris dans le vide. Effacement, Paralysie et Permutation suivent le rayon de visée jusqu’au premier obstacle ou à la première cible. Répulsion couvre un cône. Ancrage s’applique au lanceur en l’absence de cible. Effacement peut être renvoyé par Ricochet ou bloqué par Ancrage. La résistance au contrôle ramène son étourdissement de 0,80 à 0,272 s.

Gravité, Inversion et Silence avancent à chaque pas de simulation dans la direction du tir initial. Le serveur compare le segment parcouru au décor et aux trajectoires des joueurs, cubes et doubles. Une cible peut esquiver ou intercepter le projectile après le départ. `spells.gd` donne les recharges dans `CD`, les portées dans `RANGE` et les vitesses en m/s dans `SPEED`. Une vitesse nulle indique un pouvoir sans projectile.

- `cast` indique la réussite d’un sort instantané, personnel ou de zone. Pour Effacement, `b` est le point touché avant l’attraction et `value` est la durée de l’étourdissement sur un combattant.
- `shot` indique le départ d’un projectile. `a` est l’origine, `b` est l’extrémité à portée maximale et `value` est la vitesse en m/s.
- `impact` indique qu’un projectile a touché. `a` garde l’origine du tir, `b` indique le point touché et `target` identifie le combattant ou le double concerné quand il y en a un.
- `miss` annonce un tir manqué. `b` indique où le tir s’arrête et `msg` en donne la raison. `deny` signale un pouvoir indisponible.
- `hit` indique les dégâts appliqués dans `value` et leur cause dans `msg`.

## Vérification

Depuis la racine du projet, lancer les vérifications avec Godot 4.7.2.

```sh
godot --headless --path . --fixed-fps 60 --quit-after 6000 --script res://sim/test_sim.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://sim/test_arena.gd
```

Le premier test couvre les tirs libres, les trajectoires, les poings et les pouvoirs dans un décor physique minimal. Le second lance l’entraînement sur la scène principale et vérifie l’enchaînement Effacement–poings, Paralysie, les bots et les cubes de la carte.
