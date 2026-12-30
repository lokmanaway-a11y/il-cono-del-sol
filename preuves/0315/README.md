# Il Cono del Sol 0.3.15 · Ce qui a changé

[Voir les 34 secondes de jeu avec le son](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/main/preuves/0315/Changements.mp4) · [Rapport par mot](Voix.md) · [Vérifications](verification.txt) · [Trois essais à quatre instances](Quatre.txt) · [Relevés de performances](Departs.tsv)

![Rika, Sphère, Paume et Éclipse](Apercu.gif)

| Dans la vidéo | À regarder |
|---|---|
| 0 s | Sélection de Rika, appel vocal de synthèse transmis au décodeur du jeu, puis 18 coups à 5 PV. La cible passe de 100 à 10 PV. |
| 10 s | [Sphère en volume](Sphere.mp4), déformation du décor, attraction et expulsion. |
| 15 s | Gong au contact des paumes. Le plan suivant reprend le même coup au ralenti, avec la résonance du premier plan. [Sources CC0](../../art/audio/CREDITS.md). |
| 19 s | Salon de démonstration. Choix de l’équipe, de la vie unique, de l’état prêt et lancement par les portails. |
| 25 s | Éclipse accélérée, sortie de zone, spectateur puis victoire de Soleil. |

La vidéo est une capture du moteur Godot avec une mise en scène locale. Caméras, participants de démonstration, temps restant, éliminations et score de départ sont pilotés pour le montage. Les calculs de combat et les effets proviennent du jeu. L’enregistrement à pas fixe ne mesure pas la fluidité. Les tests réseau sont distincts.

## Jouer à plusieurs

L’hôte choisit **Mêlée** ou **Match par équipes**, puis clique sur **Réapparition** pour activer **Vie unique**. Toutes les machines doivent utiliser la 0.3.15. Le choix reste modifiable au salon. Les changements de règles annulent les validations.

- En équipe, le premier camp à deux manches gagne, avec trois manches au maximum. En mêlée, il faut trois victoires sur cinq manches au maximum. Si plusieurs joueurs gagnent chacun une manche en mêlée, le plus grand total à la limite des cinq manches l’emporte. L’égalité est possible.
- Le serveur gère la zone et les dégâts. Après huit secondes le cercle rétrécit jusqu’à disparaître. Les toits ne permettent pas d’y échapper. Une manche dure au plus 105 secondes. Après une élimination, Espace change le point de vue. En équipe, seuls les alliés sont visibles en spectateur.

[Vue d’ensemble](carte.jpg) · [Limite](zone.jpg) · [Hors de la zone](dehors.jpg) · [Spectateur](spectateur.jpg) · [Résultat](scores.jpg)

## Vérification du multijoueur

Le test [equipes.sh](../../tests/equipes.sh) lance un hôte et trois invités dans quatre processus Godot distincts sur 127.0.0.1. Les durées sont raccourcies et l’hôte provoque les K.-O. pour tester les transitions. Les quatre instances voient le même vainqueur en équipe avec réapparition (1–0), en équipe avec une vie (2–0 en manches) puis en mêlée avec une vie (3–0). Les sélections adverses restent absentes des clients.

Sur un premier passage de la [suite de 61 contrôles](verification.txt), le test à quatre a [dépassé son délai](Avant-synchronisation.txt). L’hôte de test injectait des dégâts 480 ms après sa propre apparition, ce qui pouvait devancer l’observation des combattants par un invité. Le test attend désormais que les quatre processus aient vu la manche avant de forcer une élimination. Les règles réseau restent les mêmes. [Trois passages complets consécutifs](Quatre.txt) ont ensuite réussi. Les coupures, le rejet d’une invitation invalide, les délais de connexion et le transport WebRTC local ont aussi été testés. Aucun essai de cette version sur quatre accès Internet séparés.

## Chargement et ralentissements

Temps médian entre la validation et la première observation de quatre combattants dans l’arène. Chaque case repose sur trois processus neufs. Chronomètre réel et simulation fixe à 60 Hz. Ce test inclut 46 images de préparation du menu avant la validation. Le mode hôte utilise trois participants simulés. Le rendu de compatibilité utilise OpenGL logiciel Mesa llvmpipe à trois fils, 640 × 360 sans ombres, sans Vulkan. La charge partagée de la machine peut varier.

| Étape | Solo sans rendu | Hôte sans rendu | Solo OpenGL logiciel |
|---|---:|---:|---:|
| 0.3.14 | 39,5 ms | 56,3 ms | 929,1 ms |
| Géométrie des mobiles préparée hors ligne | 34,2 ms | 69,2 ms | 758,4 ms |
| Préparation de la scène | 48,8 ms | 68,4 ms | 344,5 ms |
| Préchargement avant validation | 13,7 ms | 14,5 ms | 483,7 ms |
| 0.3.15 avec les nouveaux modes | **15,8 ms** | **21,3 ms** | **253,8 ms** |

[45 mesures](Departs.tsv) dans le même ordre de versions, de base à prod. [Scénario](../../tests/depart.gd). Les séries précèdent les dernières variantes vocales et le changement de gong. Le ZIP final a ensuite été relancé en compatibilité OpenGL.

**Le coût du premier lancement reste élevé.** La préparation se fait plus tôt, avec barre de progression. Dans un essai du parcours complet en OpenGL logiciel, titre et arène préparée en 7,981 s, puis deux parties de suite avec retour au menu. Godot a signalé des objets audio encore en mémoire à la fermeture accélérée du test. Le chargement initial sous 3 s reste à vérifier sur carte graphique physique.

Le seuil de 33 ms par image n’est pas tenu. Après les deux premières images de chaque départ, 0 dépassement sur 639 images sans rendu en solo, 4 sur 639 côté hôte avec un pic à 88 ms, et 48 sur 48 en rendu logiciel avec un pic à 396 ms. Ces échantillons de début de partie ne prédisent pas les performances sur un PC Windows équipé d’une carte graphique. Une partie complète de six minutes simulées avec les bots est allée au classement avec 32 éliminations.
