# Il Cono del Sol · Aperçu privé 0.3.12

[Chronométrages individuels en microsecondes](mesures.json) · [Vérifications et reconnaissance](verification.txt)

## Conditions

Godot 4.7.2 stable, Jolt, Linux, quatre cœurs logiques attribués. La machine ne donne accès à aucune carte graphique physique. Le pilote OpenGL 4.5 de Mesa 25.0.7 utilise llvmpipe sur le processeur, avec trois fils de calcul pour le rendu. Les captures Godot sont enregistrées à pas fixe, puis lues à 60 images par seconde. Leur cadence de lecture ne représente donc pas les performances sur ce matériel.

Référence du code au début des mesures, 6f61148. Trois démarrages de processus par configuration. Même profil de test, même graine et caméra, ombres activées, MSAA 2×, résolution de 1280 × 720, fenêtre Xvfb et synchronisation verticale désactivée. Le mode sans rendu isole la simulation, les scripts et la gestion de la scène. Les ressources déjà en cache système ne sont pas purgées.

Le chronomètre de Kasumi commence quand le joueur valide ses pouvoirs après douze images du menu. Il s'arrête dès le premier état jouable suivi d'une image. Le préchargement commence au menu. Le temps de démarrage du programme et celui du menu restent donc distincts du chargement de la carte. Le champ menu_us inclut la création de la scène principale et les douze images, pas l'ouverture du processus.

La mesure des intervalles utilise l'horloge réelle de Godot. Le pas fixe sert à reproduire les entrées, sans imposer leur durée réelle. Dans les 110 intervalles suivants, le joueur vise, saute et utilise Paralysie, Répulsion, Gravité, Paume et Effacement. Les événements surviennent aux mêmes indices dans les six séquences OpenGL. Les médianes de rendu sont 274 appels et 377 855,5 primitives. Ces contrôles ne prouvent pas une identité pixel par pixel. Les changements demandés au décor, au chargement et aux nouveaux effets sont intentionnels.

## Mesures comparables sur 110 intervalles

| Mesure | Avant | Après |
|---|---:|---:|
| Kasumi en OpenGL, trois essais en ms | 4 018 / 3 354 / 3 251 | 2 993 / 2 371 / 1 893 |
| Médiane du chargement OpenGL | 3,35 s | 2,37 s |
| Médiane des trois temps d'image médians en rendu logiciel | 903 ms | 791 ms |
| Image la plus longue en rendu logiciel | 2 306 ms | 2 297 ms |
| Intervalles au-delà de 33 ms en rendu logiciel | 330 sur 330 | 330 sur 330 |
| Kasumi sans rendu, avec d'autres tâches, médiane | 532 ms | 82 ms |
| Intervalles au-delà de 33 ms sans rendu, avec d'autres tâches | 14 sur 330 | 3 sur 330 |
| Kasumi sans rendu, essais isolés en fin de travail, médiane | 598 ms | 204 ms |
| Intervalles au-delà de 33 ms sans rendu, essais isolés | 8 sur 330 | 1 sur 330 |
| Pire intervalle sans rendu, essais isolés | 245 ms | 103 ms |

Le seuil de 33 ms n'est pas atteint. Les résultats sans rendu n'estiment pas les FPS du jeu. Refaire le test sur le PC Windows cible, avec son GPU, le micro actif et plusieurs joueurs, puis profiler les pics sur plusieurs manches. La comparaison complète OpenGL a précédé les retouches de grille, du cri et de la taille du double. Un contrôle plus court sur la version finale alterne ancienne et nouvelle carte et s'arrête une image après le chronométrage du chargement.

## Étapes des optimisations

Chaque étape a trois essais sans rendu. Le chargement médian initial dure 654 ms. Le précalcul de 21 sons et des maillages de Paume donne 604 ms. L'enregistrement de la géométrie fixe de Kasumi, de ses collisions et des index de sommets donne 373 ms. Les accessoires, le mannequin et le chargement parallèle des ressources depuis le menu donnent 104 ms, puis 91 ms dans la première passe complète. La charge de la machine varie entre les passes. Conserver les séries entières et éviter d'attribuer toutes les différences de temps au code.

Les objets mobiles, le combat, le vent, les destructions et les personnages restent dynamiques. La file de ressources charge les données sur les fils de travail de Godot. L'arbre de scène actif reste sur le fil principal. L'indicateur montre le nombre de ressources prêtes. Une barre mobile indique l'attente de la voix ou du réseau sans pourcentage inventé.

Pour recréer les données après une modification du décor, de la géométrie ou des sons, puis chronométrer depuis le dossier du jeu avec Godot installé, utiliser les commandes suivantes.

~~~sh
godot --headless --import
godot --headless --script tools/bake_city.gd
godot --headless --script tools/bake_actor.gd
godot --headless --script tools/bake_fx.gd
godot --headless --fixed-fps 60 --script tests/mesure.gd
godot --rendering-method gl_compatibility --rendering-driver opengl3 --disable-vsync --audio-driver Dummy --fixed-fps 60 --script tests/mesure.gd
~~~

Refaire les deux dernières commandes trois fois par version en enregistrant la ligne MESURE. Utiliser le même script pour la référence avec un chemin absolu. Les écrans titre et sélection restent utilisables pendant le préchargement.

## Contrôle final alterné en OpenGL

Trois essais d'entrée de jeu par version avec une seule image supplémentaire après le chargement, en alternant les versions pour limiter l'effet des tâches de fond.

| Carte | Premier | Deuxième | Troisième | Médiane |
|---|---:|---:|---:|---:|
| 0.3.11 | 2,573 s | 2,345 s | 3,050 s | 2,573 s |
| 0.3.12 privée | 1,768 s | 2,585 s | 1,844 s | 1,844 s |

Les trois passages de la nouvelle carte respectent la cible de trois secondes. Ce résultat porte uniquement sur la transition depuis la sélection des pouvoirs. Le pilote de rendu logiciel empêche de conclure sur la fluidité d'une partie avec un GPU physique.
