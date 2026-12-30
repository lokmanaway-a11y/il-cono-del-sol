# Il Cono del Sol 0.3.11

[ZIP Windows x64](https://github.com/lokmanaway-a11y/il-cono-del-sol/releases/download/v0.3.11/Il-Cono-del-Sol-0311.zip) · [Menu et sélection](Menu.mp4) · [Parkour en jeu](Appuis.mp4) · [Vue de dos](tenues-dos.png)

![Rei, Sora, Kai et Mika](tenues.png)

## Personnages et mouvements

Les quatre personnages fournis remplacent les anciennes tenues aux mêmes emplacements. Leurs 56 os d’origine sont conservés. Leurs clips de mouvement sont ceux du jeu. Les douze pivots de référence guident le bassin, la colonne, la tête, les bras et les jambes. Les doigts se referment autour du kunai et pendant la frappe. Le bandeau suit l’incantation. Les échos du Retour et la chute utilisent chacun une copie du squelette. Polly reste accessible après Mika.

| Modèle | Triangles | Os | Surfaces |
|---|---:|---:|---:|
| Rei | 22 598 | 56 | 4 |
| Sora | 20 682 | 56 | 1 |
| Kai | 20 322 | 56 | 1 |
| Mika | 23 014 | 56 | 4 |
| Polly | 8 910 | 18 | 10 |

[Mesures des avatars](modeles.txt) · [Huit avatars en mouvement](huit.png) · [Compteurs](huit.txt) · [Métadonnées et licences](../../art/raiden/LICENCE.txt)

Pour le même groupe de huit, la scène de mesure passe de 67 644 triangles et 110 appels de rendu en 0.3.10 à 147 716 et 35 en 0.3.11. Le nombre de surfaces baisse. La géométrie à traiter augmente. Cette scène isolée, sans carte, interface ou ombres, a été mesurée à 1 280 × 720 en rendu logiciel Mesa llvmpipe. Aucun débit d’images sur GPU physique ne peut être déduit de ces valeurs.

## En jeu

- [Entrée en entraînement](loadout-entree.jpg), [sélection de Mika](perso3.jpg). Le menu ouvre les écrans immédiatement et anime le personnage par-dessus. Pour réduire le mouvement, mettre les secousses à zéro.
- [Course sur un mur](mur.jpg). Les semelles laissent des traînées brèves en 3D. La ruée, la glissade, le double saut, les appuis et les réceptions ont une impulsion distincte. Ces effets restent locaux. La vidéo a été tournée avec une caméra latérale sur deux sections de Kasumi. Les trajectoires viennent de la simulation pilotée par le test.
- [Contrôles des os, des gestes et des effets](animation.txt). Les tests de mouvement portent sur 41 clips. Le contrôle de la tenue des semelles et des os comprend 15 154 vérifications. Le parcours dans Kasumi en compte 228. Les vidéos sont enregistrées au pas fixe de 60 images par seconde, sans musique.
- [Duel Hiraishin](kunai_reseau.txt) et [duel au corps à corps](corps_reseau.txt). L’hôte et le client ont chacun obtenu le même score, observé la mort et la réapparition, puis retrouvé le salon. Ils tournaient sur la même machine.
- [Cinq scénarios de déconnexion](coupures.txt). L’invité fermé de force a été retiré du salon, de la partie et des données privées. La fermeture forcée de l’hôte a ramené le client au titre avec un message. Le pont local a bloqué tout le trafic sans fermer les sockets. Les derniers signes de vie avaient 10,030 s et 10,061 s à la détection. Le mauvais lien a été collé via le presse-papiers de X11. Le serveur muet a déclenché le délai de 20 secondes puis permis une nouvelle tentative.
- [Essais Internet](../039/README.md). Le protocole est inchangé. Le test d’admission entre deux machines virtuelles a utilisé les scripts réseau de la 0.3.9. Le jeu reste natif. Aucun essai de manche complète entre deux PC domestiques ni de perte d’accès physique à Internet.
