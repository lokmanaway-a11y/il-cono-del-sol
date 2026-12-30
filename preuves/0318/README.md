# Il Cono del Sol · 0.3.18

[Windows x64](https://github.com/lokmanaway-a11y/il-cono-del-sol/releases/download/v0.3.18/Il-Cono-del-Sol-0318.zip) · [Reconnaissance et latence par mot](Voix.md) · [Sorties de tests](verification.txt) · [Fichiers modifiés](https://github.com/lokmanaway-a11y/il-cono-del-sol/compare/v0.3.17...v0.3.18)

## Les neuf emotes

![Roue des danses dans Kasumi](Roue.jpg)

En partie, maintiens **H**, choisis une silhouette et relâche. **H** bref arrête la danse ou reprend la dernière depuis le début. **Échap** annule le choix. **Tab + 1 à 9** lance directement une danse. **B** change la caméra. **F8** coupe ou réactive la musique. À la marche, les jambes reprennent progressivement la locomotion. Sprint et combat interrompent la danse. Les huit premières se terminent seules. Back on 74 boucle jusqu’à interruption. En groupe, on entend sa danse en priorité, sinon la plus proche dans un rayon de 11 m.

![Poses des neuf emotes](Danses.jpg)

- [Roue](../../ui/roue.gd), [transitions de pose](../../art/danse.gd), [lecture et mixage](../../art/dance_audio.gd), [coordination](../../art/dance_director.gd), [échanges réseau](../../net/session.gd) et [crédits des animations et des sons](../../art/audio/danses/CREDITS.md). Les ressources intégrées figurent dans le jeu. Les archives de travail restent privées.
- Godot 4.7.2 sur le PCK exporté. 57 vérifications de la roue et des entrées en mode sans rendu, dont 12 de géométrie et de gestes simulés en portrait et paysage. Première série de 45 contrôles également rejouée sous OpenGL Compatibility avec Mesa llvmpipe. Les captures proviennent du jeu.
- 6 106 poses échantillonnées sur chacune des quatre tenues, 88 808 contrôles. 37 vérifications audio en temps réel, dont changements rapides, fin, répétition et sourdine. La phase de boucle est aussi vérifiée à des temps avancés artificiellement. Aucun appareil mobile physique ni exécution continue de 45 minutes.
- Partie locale à deux processus, de l’entrée au retour au salon avec Back on 74, élimination et réapparition. Trois pairs sur la boucle locale pour la validation et la reprise de l’état des danses. Quatre processus pour le jeu en équipe. Les règles d’accès à une partie en cours restent inchangées. Aucun essai de cette version sur deux accès Internet distincts.

## Naissance de l’astre divin et impacts

[Voir les six ultimes avec son, environ 17 secondes](Ultimes.mp4). **La vidéo contient des flashs contrastés.** En jeu, désactiver « Images d’impact » pour les éviter.

![Choix de la nouvelle technique](Astre-selection.jpg)

![Mains jointes pendant la préparation](Geste.jpg)

- [Simulation](../../sim/combat.gd), [aspect de la sphère](../../art/astre.gd), [images d’impact](../../art/impact_ultime.gd) et [sources sonores](../../art/audio/CREDITS.md). « Naissance de l’astre divin » et « Chibaku Tensei » déclenchent le même ultime.
- 32 contrôles de simulation de l’astre et 2 130 contrôles visuels automatisés, six techniques jouées. La vidéo a été enregistrée dans Godot par [chocs.gd](../../tests/chocs.gd) avec repositionnement des combattants entre les essais. Le libellé de dégâts de l’astre a ensuite été raccourci pour éviter la coupure visible dans la vidéo.
- Protocole réseau 13. Hôte et invités doivent extraire la même version. Essais de non-régression sur Hiraishin, Barrage, Rika, les deux Répulsions, les équipes et Vie unique. Les pactes ont été retirés. Voir aussi les [contrats entre modules](../../INTERFACES.md).
