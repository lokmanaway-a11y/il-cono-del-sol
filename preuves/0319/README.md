# Il Cono del Sol · 0.3.19

[Vidéo en jeu avec le son](Combat.mp4) · [Journal de vérification](verification.txt) · [Voix et mots essayés](Voix.md) · [Mesures brutes](mesures.tsv)

## Voir et essayer

**Rasengan** est un sort normal. Le premier clic libère la sphère, y compris si le coup manque. Le test part de 100 PV et arrive directement à 28, sans charge. Il vérifie que le relâchement ne fait pas partir un second coup. La simulation vérifie séparément le plaquage contre un mur, une chute de plus de 15 m, la protection d’Ancrage, les obstacles, l’expiration et le remplacement de Tusk.

[Choix du sort](Rasengan-selection.jpg) · [Paume de face](rasengan-paume.jpg) · [À l’épaule](Rasengan-epaule.jpg)

![Paume et sphère vues par le lanceur](Rasengan-main.jpg)

![Contact et points de vie restants](Rasengan-contact.jpg)

**Tusk** donne cinq tirs manuels. Les essais à 9 m en visée épaule et subjective ont chacun touché cinq fois, pour 55 PV au total. L’activation de l’un des deux sorts d’armement remplace l’autre. [Carte du sort](Tusk-selection.jpg) · [Vue subjective](Tusk-main.jpg) · [Tir](Tusk-tir.jpg)

**Postures**. Les pieds restent en place à l’arrêt. Le buste respire, les mains suivent avec un léger décalage. Le bras avant est avancé d’environ 8 à 11 cm et le bras arrière de 5 à 7 cm par rapport à la première proposition. Les effets ne modifient pas les collisions. [Seconde phase de respiration](postures-respiration.jpg) · [Direct](Poing1-25.jpg)

![Rei, Sora, Kai et Mika de face puis de profil](postures-repos.jpg)

La vidéo rassemble deux frappes de Rasengan, cinq tirs de Tusk par vue et deux directs au ralenti. Il s’agit du rendu du moteur enregistré image par image à 24 i/s, avec les entrées de test dans Kasumi. Les directs ont été filmés avant la dernière retouche du repos. La planche ci-dessus montre la version finale. La cadence de la vidéo ne mesure pas les performances en temps réel.

**Décor et mixage**. [Rue avant](Rue-avant.jpg) · [Rue après](Rue-apres.jpg) · [Réglages](Reglages.jpg). Les volumes des danses, de la musique, des effets et des voix sont indépendants. Les danses démarrent à 25 % du gain initial. Le fond musical de la Paume a été atténué, des résidus peuvent subsister.

Le test audio initial a échoué de manière intermittente sur le fondu et le délai de filtrage derrière un mur. Il avançait le mixage selon un pas supposé constant, alors que le lecteur et le fondu utilisent le temps réel. Le contrôle révisé attend la mise à jour des collisions, mesure le temps écoulé et vérifie le gain à 90 %, 50 % et 10 % du fondu de 170 ms. Il passe trois fois de suite, 39 vérifications par essai.

## Visée et réseau

Le parcours de visée passe de 30/44 à 44/44 sur des cas contrôlés. Les rayons partent de la position des yeux en tenant compte du point visé par la caméra et de la posture. Les bords de la silhouette bénéficient d’une marge de 16 cm. Le test ne mesure pas un taux de réussite en duel réel.

Un essai WebRTC de Tusk a reproduit une perte de direction lorsque le relâchement arrivait avant le paquet du clic. Les répétitions de l’entrée conservent désormais les deux angles du clic. Le paquet passe de 33 à 25 octets grâce à l’encodage des quatre actions par âge. Une vérification dédiée écarte le premier paquet puis change la direction de la caméra avant le renvoi. Les tests de salon incluent huit joueurs et le refus du neuvième.

Les essais locaux avec hôte, invité et témoin couvrent le WebSocket et le transport direct WebRTC, l’armement public, la recharge privée, le refus d’un sort non équipé et la direction du clic. Ils ne mesurent pas la latence entre deux accès Internet. La sortie vers api.trycloudflare.com a échoué depuis la machine Linux de test. Aucune connexion par lien public n’est certifiée ici.

## Première utilisation des effets

Godot 4.7.2, Linux x64, OpenGL 4.5 Compatibility, Mesa llvmpipe 25.0.7, quatre fils de rendu logiciel, fenêtre de 480 × 270, qualité Éco, pilote audio Dummy, simulation fixée à 30 Hz. Chaque essai démarre un nouveau processus avec des caches Godot et Mesa vierges. Trois essais par version. Le premier passage de validation de la version finale, concomitant aux tests fonctionnels, est exclu des trois mesures isolées. Les 22 effets communs sont comparés dans le même ordre. Le banc appelle la présentation des événements et mesure le temps réel écoulé jusqu’à la fin du dessin. Il ne mesure ni le micro, ni la connexion, ni un duel complet.

| Mesure en ms | Avant | Après |
|---|---:|---:|
| Médiane des 22 premiers événements CPU | 7,0 | 3,6 |
| Médiane des 22 premières images | 198,3 | 154,0 |
| Pic sur la première image | 5264,7 | 584,3 |
| Pic sur les deux premières images | 5264,7 | 982,6 |
| Effacement · première image | 1324,7 | 157,3 |
| Sphère de l’espace infini · première image | 1166,0 | 146,7 |
| Rika aide-moi · première image | 5264,7 | 584,3 |
| Naissance de l’astre divin · première image | 3862,5 | 255,3 |
| Tusk · première image | 222,1 | 296,1 |

Chaque cellule donne la médiane des trois essais. Tusk reste un cas moins favorable avec une première image plus longue que dans la version de travail. Le correctif final des paquets de commande a été appliqué après les essais graphiques, qui n’utilisent pas le transport réseau. Le pic sur deux images retient la plus lente des deux, sans les additionner. La référence est la version de travail incluant Tusk avant préparation des effets. Rasengan a été ajouté après cette référence. Son événement figure séparément dans le fichier brut. Le test du globe et de la paume en jeu est dans `tests/spirale.gd`.

Le chargement anticipe les sons, les maillages et les variantes de shaders avec et sans lumière ponctuelle. Les traînées partagent des primitives au lieu de créer un nœud par segment. Cette préparation déplace une partie du travail au chargement initial. **Les 33 ms par image et le chargement sous 3 s ne sont pas validés.** Un GPU physique et un PC de joueur restent nécessaires pour mesurer le résultat sur le matériel cible.
