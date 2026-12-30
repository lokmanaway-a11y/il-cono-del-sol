# Simulation d’Il Cono del Sol

`sim.gd` se place sous le nœud qui pilote la manche. Il reçoit les commandes à 60 Hz et applique la simulation chez l’hôte et en entraînement. Le décor fournit les collisions statiques sur la couche 1. Les joueurs et les cubes occupent les couches 2 et 4. Le client reçoit les positions, rotations et états de combat via `snapshot()`, puis les recharges et la jauge de son personnage via `private_state(id)`.

Les positions des joueurs correspondent aux pieds. Les yeux se trouvent à 1,62 m des pieds debout et à 0,92 m accroupi. Pendant Inversion, ces distances se mesurent vers le bas. Les cubes ont une arête de 0,75 m et apparaissent aux positions de centre fournies à `start()`.

## Déplacements et combat

- Le recul volontaire est réduit de 20 % indépendamment de la composante latérale. La marche atteint 6,2 m/s, la course 9,7 m/s et l’accroupissement réduit la vitesse à 3,35 m/s. S’accroupir après avoir pris de l’élan déclenche une glissade qui conserve une partie de la vitesse.
- Le saut conserve l’élan horizontal et permet de corriger la trajectoire dans les airs. À pleine course, un saut atteint environ 1,6 m de haut et couvre environ 7 m entre deux surfaces à la même hauteur. Le personnage franchit automatiquement les marches jusqu’à 0,36 m.
- Une course latérale dure au maximum 0,96 s et permet de rebondir pendant 0,20 s après détachement. La montée verticale sur une façade est limitée à 3 m avant un éventuel franchissement.
- Maintenir Espace et avancer vers une façade permet de grimper jusqu’à 2,5 m au-dessus des pieds si le rebord et l’espace pour se redresser sont dégagés. La commande `jump` signale l’impulsion et `climb` signale le maintien. Le dash suit le déplacement ou l’orientation du regard et se recharge en 1,2 s.
- Maintenir le coup de poing atteint la charge maximale au bout de 0,65 s. Le relâchement déclenche un coup de 18 à 36 dégâts, à une portée de 2,20 à 2,85 m selon la charge. La récupération varie de 0,15 à 0,32 s. Les directs légers laissent la cible à portée. Une frappe chargée la repousse et peut projeter un cube.
- Les chocs contre le décor, les chutes et les cubes rapides peuvent infliger des dégâts. Une chute sous −10 m élimine le joueur et crédite son dernier agresseur pendant cinq secondes. La réapparition marque une pause de 2,45 s et donne une seconde de protection, écourtée si le joueur lance un pouvoir ou un coup.
- Une forte projection ou un effet de contrôle déclenche une résistance temporaire qui réduit les contrôles suivants. L’entraînement ajoute deux bots et un mannequin qui attend sur place, subit les mêmes effets physiques et revient à son point de départ après 1,55 s.

Les deux ballons et les deux fûts ont des formes et des rebonds distincts. Un impact rapide de ballon inflige au plus 14 dégâts de base. Les parois fissurées utilisent des grilles de 6 × 4 cellules de 64 cm et des colliders synchronisés. Une brèche ordinaire libère un passage de 1,28 × 1,92 m.

## Pouvoirs

| ID | Pouvoir | Recharge | Portée | Effet |
|---:|---|---:|---:|---|
| 0 | Effacement | 3,8 s | 16 m | Attire instantanément le joueur visé à 1,55 m, coupe son élan et l’étourdit 0,8 s. Un obstacle arrête l’attraction. Un cube reçoit une impulsion vers le lanceur. Dans le vide en vol, le lanceur se téléporte en conservant sa vitesse. |
| 1 | Paralysie | 6,5 s | 20 m | Coupe l’élan, bloque les actions. Inflige 6 dégâts et immobilise 0,68 s avant résistance. |
| 2 | Répulsion | 5,2 s | 9 m | Repousse les joueurs et les cubes dans un cône. Viser le sol à portée déclenche une impulsion de 16,8 à 20,5 m/s vers le haut. |
| 3 | Permutation | 8,5 s | 23 m | Échange les positions avec un joueur, une caisse ou une voiture lorsque les destinations sont dégagées. Chaque corps conserve sa vitesse. |
| 4 | Retour | 9 s | Personnel | Remonte la trajectoire des trois dernières secondes en 0,75 s et restitue l’élan enregistré à l’arrivée. Le combattant garde ses PV actuels et s’arrête si un obstacle bloque le trajet. Ancrage empêche le départ. |
| 5 | Gravité | 7,5 s | 22 m | Projectile à 34 m/s. Coupe l’ascension et annule Inversion, puis plaque la cible au sol. Au contact avec le sol, inflige 24 dégâts plus 3,2 par mètre de chute, jusqu’à 50 au total. Bloque les actions pendant 1 s, ramenée à 0,34 s par la résistance. Ancrage bloque le projectile. Peut faire retomber un cube. |
| 6 | Inversion | 8 s | 20 m | Projectile à 24 m/s. Inverse la gravité d’un joueur pendant 2,15 s ou celle d’un cube pendant 3,2 s. |
| 7 | Ancrage | 6 s | 18 m | Atténue le déplacement et résiste aux projections et téléportations. Avec la commande secondaire ou en l’absence de cible, ancre le lanceur. |
| 8 | Silence | 8,5 s | 18 m | Projectile à 43 m/s. Bloque les pouvoirs jusqu’à 2,15 s. |
| 9 | Ricochet | 7,2 s | Personnel | Renvoie un pouvoir ciblé ou une onde de Répulsion pendant une fenêtre de 2,35 s. |
| 10 | Duplication | 8 s | Personnel | Crée un double qui rejoue jusqu’à 2,5 s de mouvement. Une frappe ou un sort ciblé le dissipe. |
| 11 | Compression | 8,8 s | 24 m | Attire les cibles autour du point visé dans un rayon de 5 m. |
| 12 | Rupture spatiale | 26 s | 23 m | Produit trois contractions de rayon décroissant dans une zone de 5,4 m de rayon initial. |
| 13 | Sphère de l’espace infini | 28 s | 22 m | Aspire et expulse les cibles dans un rayon de 6,5 m. |
| 14 | Boucle temporelle | 30 s | 22 m | Ramène périodiquement les cibles présentes dans 5,8 m à leur position et vitesse d’entrée dans la zone. |
| 15 | Paume des mille mains | 29 s | 23 m | À 0,32 s, 46 dégâts au combattant visible le plus proche à 2,65 m du point de claquement. Étourdit 0,65 s avant résistance. |
| 16 | Hiraishin | 6 s par kunai | 48 m | Technique classique. X lance le kunai à 30 m/s sans dégâts. La voix ou la touche du sort échange la place du joueur avec le dernier kunai, même en vol. De 1 à 3 en réserve avant utilisation. |
| 17 | Barrage | 9 s | 3,8 m | Le double enchaîne 12 frappes de 3 PV puis un direct de 12 PV avec projection. La cible reste immobilisée tant que le lanceur la vise et que rien ne bloque les coups. |
| 18 | Rika aide-moi | 29 s | 5 m | Ultime. Après 0,65 s, Rika apparaît derrière le lanceur et le suit pendant 6 s. Elle enchaîne six rafales de trois frappes de 5 PV sur la cible visible la plus proche, sans l’immobiliser. Les 18 frappes cumulent 90 PV de dégâts de base. |
| 19 | Répulsion céleste | 13 s | 15 m | Classique. « Shinra Tensei » déclenche la même onde. À 30 m/s sur 360°, le front atteint chaque cible visible une fois. 15 dégâts directs et poussée de 24 à 35 m/s avant résistances et plafond de vitesse. |
| 20 | Naissance de l’astre divin | 30 s | 24 m | Ultime. « Chibaku Tensei » saisit la cible visible et la soulève de 8 m au plus. À 2,40 s, l’astre relâche la cible et explose. Il inflige jusqu’à 70 PV et repousse les adversaires et objets dans un rayon de 10 m. |
| 21 | Tusk | 12 s | 30 m | Classique. Équipe cinq ongles pendant 8 s. Chaque clic principal tire un ongle à 38 m/s, à 0,20 s d’intervalle minimum. Une touche inflige 11 dégâts. |
| 22 | Rasengan | 16 s | 2,85 m | Classique. Arme la main pendant 5 s. Le prochain clic principal frappe immédiatement et inflige 72 dégâts au contact. Il projette la cible, qui peut être plaquée au mur. |

Les deux Répulsions peuvent plaquer un joueur si l’impulsion et la vitesse entrante sont dirigées vers un vrai mur. L’hôte maintient le joueur à la hauteur du choc pendant 1 s (0,34 s sous résistance), sans répéter les dégâts d’impact. Si le support disparaît, le joueur retombe. Les limites invisibles, sols et plafonds sont exclus. L’onde céleste part d’un point fixe et n’intercepte aucun projectile. Les adversaires derrière un obstacle solide ou ayant déjà croisé le front ne sont pas frappés une seconde fois.

La propulsion personnelle de Répulsion et le saut spatial d’Effacement arment une protection contre les dégâts de chute pour le premier contact avec un sol praticable. Les coups adverses, Gravité et la limite basse de l’arène conservent leurs effets.

Tous les ultimes consomment une jauge pleine au lancement. La jauge se recharge avec les dégâts infligés ou subis et les éliminations. Le double saut est réservé à un appui par envol. Le rebond mural nécessite une autre paroi pour être renouvelé. Le bonus de vitesse à la réception vaut 0,75 m/s par saut, plafonné à 114 % de l’allure normale.

## Tirs et événements

Barrage commence à 0,20 s, espace les directs de 85 ms et projette à 1,30 s. La prise interdit les déplacements, le dash, les sauts, les coups de poing et les sorts sans empêcher la victime de regarder autour d’elle. Après un premier direct au viseur, les suivants bénéficient d’une marge de 38 cm autour de la capsule du combattant. Un écart hors de cette marge laisse 120 ms pour recentrer la visée et les directs manqués ne blessent pas. Un obstacle, la sortie de portée, un demi-tour ou l’interruption de la rafale libèrent la cible immédiatement. L’hôte décide des touches. Le double animé est purement visuel.

Paume fixe son point de claquement au lancement. Si le rayon frôle une cible visible à moins de 64 cm de sa capsule, il peut prendre sa profondeur en conservant la direction visée. Au claquement, un combattant doit être visible depuis le point d’impact et depuis le point de lancement.

Hiraishin est le sort 16. L’action 23 lance le kunai et produit un événement de sort 16. Le message « Planté » transporte la direction dans `a` et le point de contact dans `b`. La position est fixe au premier contact, y compris sur une cible mobile. Une nouvelle arme, un support statique détruit ou la disparition du joueur émettent « Chute ». Le transfert « Hiraishin » transmet les deux centres du joueur. Le débris est un corps physique local sans dégâts qui ne participe plus à la simulation du combat.

Tusk émet `cast` quand les cinq ongles sont équipés, avec la durée de 8 s dans `value`. Chaque appui accepté émet un `shot` distinct. Pour `shot`, `impact` et `miss`, `msg` utilise le format `numéro|raison` pour relier chaque projectile à sa fin de trajet. Le bouton doit être relâché après chaque appui. Les ongles ont un rayon de collision de 14 cm et suivent les règles de couvert, de protection et de Ricochet des autres projectiles. Le cinquième tir, la fin de la durée ou le KO rendent les poings disponibles au prochain appui. Dans `snapshot().players[id]`, `tusk` compte les ongles disponibles et `tusk_time` indique le temps restant en secondes. Les deux valeurs sont à zéro si Tusk est déséquipé.

Le Rasengan émet `cast` à l’armement avec la durée dans `value`, puis `punch` au premier clic avec le point de contact dans `b` et la puissance de frappe dans `value`. L’armement est consommé même si la frappe manque. Le `hit` donne les dégâts directs, et un `impact` « Plaqué au mur » donne la durée de prise. La projection n’inflige aucun dégât de collision. `snapshot().players[id].rasengan` contient les secondes d’armement restantes. Une activation réussie de Tusk ou du Rasengan déséquipe le précédent armement sans modifier sa recharge.

Rika émet `cast` au geste de bague, puis `shot` à son apparition avec sa position dans `a` et sa durée dans `value`. Elle frappe trois fois chaque seconde, à 0,28 s, 0,48 s et 0,68 s. À chaque pas de 1⁄60 s, le serveur choisit le combattant vulnérable visible le plus proche du lanceur dans un rayon de 5 m. Le signal `focus` indique chaque changement de cible, y compris au milieu d’une rafale. À égalité exacte, Rika conserve sa cible. Un `impact` annonce la frappe, avec son numéro dans `value` et son point de contact dans `b`, puis `hit` donne les dégâts. Sans cible visible, le créneau passe sans frappe. Un `miss` annonce la disparition à la fin de la durée, au KO ou au départ du lanceur.

L’astre émet `cast` à la saisie avec le centre initial dans `a`, le centre final dans `b`, la victime dans `target` et la durée de 2,40 s dans `value`. Il monte avec une interpolation douce pendant 1,40 s et garde ensuite sa position jusqu’à l’explosion. Le balayage de la capsule écourte la montée sous un plafond. La résistance au contrôle ramène la hauteur maximale à 2,72 m. Ancrage, Ricochet, le décor et les doubles peuvent bloquer la saisie. Pendant la prise, `snapshot().players[id].astre_locked` bloque les commandes de déplacement et de combat, et la victime peut encore regarder autour d’elle.

L’explosion émet un seul `impact` avec `a` et `b` égaux au centre final et le rayon en mètres dans `value`. Les dégâts passent de 70 PV au centre à 15 PV en bordure, diminuent avec la distance et respectent le couvert. Un obstacle rencontré pendant la montée, un KO, une déconnexion, une nouvelle manche, une rupture de la concentration du lanceur ou un Ancrage de la victime libèrent immédiatement la prise et émettent `miss`.

Les sorts offensifs disponibles consomment leur recharge dès le tir, y compris dans le vide. Effacement, Paralysie et Permutation suivent le rayon de visée jusqu’au premier obstacle ou à la première cible. Répulsion couvre un cône. Ancrage s’applique au lanceur en l’absence de cible. Effacement peut être renvoyé par Ricochet ou bloqué par Ancrage. La résistance au contrôle ramène son étourdissement de 0,80 à 0,272 s.

Gravité, Inversion et Silence avancent à chaque pas de simulation dans la direction du tir initial avec des rayons de 24, 18 et 16 cm. Le serveur compare le volume balayé au décor et aux trajectoires des joueurs, cubes et doubles. Une cible peut esquiver ou intercepter le projectile après le départ. `spells.gd` donne les recharges dans `CD`, les portées dans `RANGE` et les vitesses en m/s dans `SPEED`. Une vitesse nulle indique un pouvoir sans projectile.

- `cast` indique la réussite d’un sort instantané, personnel ou de zone. Pour l’attraction d’Effacement, `b` est le centre initial et `a` le centre à l’arrivée après collision et `value` est la durée de l’étourdissement sur un combattant. Pour Retour, `a` est l’œil au départ, `b` l’œil à la destination prévue et `value` la durée du trajet en secondes.
- `shot` indique le départ d’un projectile. `a` est l’origine, `b` est l’extrémité à portée maximale et `value` est la vitesse en m/s.
- `impact` indique qu’un projectile a touché. `a` garde l’origine du tir, `b` indique le point touché et `target` identifie le combattant ou le double concerné quand il y en a un. Gravité émet un second `impact` avec le message `Plaqué au sol`, de la position des pieds au contact du projectile à celle à l’atterrissage. `value` donne les secondes de plaquage restantes.
- `miss` annonce un tir manqué. `b` indique où le tir s’arrête et `msg` en donne la raison. `deny` signale un pouvoir indisponible.
- `hit` indique les dégâts appliqués dans `value` et leur cause dans `msg`.

Dans `snapshot().players[id]`, `mantle` donne la progression du franchissement entre 0 et 1, avec 0 au repos. `pin` et `rewind` indiquent les secondes restantes de plaquage et de retour.

## Vérification

Depuis la racine du projet, lancer les vérifications avec Godot 4.7.2.

```sh
godot --headless --path . --fixed-fps 60 --quit-after 6000 --script res://sim/test_sim.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://sim/test_arena.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://tests/barrage_sim.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://tests/rika_sim.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://tests/combat_aim.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://tests/astre_sim.gd
godot --headless --path . --fixed-fps 60 --quit-after 1500 --script res://tests/rasengan_sim.gd
```

Le premier test couvre les tirs libres, les pouvoirs, le franchissement des rebords et les sauts entre toits dans un décor physique minimal. Le second lance l’entraînement sur la scène principale et vérifie les pouvoirs équipés, les bots, les cubes et le trajet jusqu’au toit de la supérette. Les autres vérifient la prise de Barrage, les frappes de Rika, la zone de Paume, la largeur des projectiles contre des cibles mobiles et derrière des murs, ainsi que l’élévation, l’explosion et les interruptions de l’astre.
