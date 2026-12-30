# Il Cono del Sol · 0.3.16

[ZIP Windows x64](https://github.com/lokmanaway-a11y/il-cono-del-sol/releases/download/v0.3.16/Il-Cono-del-Sol-0316.zip) · [Vidéo avec son](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/main/preuves/0316/Repulsion.mp4) · [Essais par incantation](Voix.md) · [Journaux des tests](verification.txt)

![Le joueur écarte les bras, l’onde se propage, un adversaire reste plaqué au mur.](Apercu.gif)

## Répulsion céleste

La vidéo est capturée dans Kasumi sous Godot 4.7.2, en OpenGL, avec caméra de test et adversaires placés pour la démonstration. Le deuxième plan tourne à demi-vitesse. Les tests pilotent les vrais sorts. Le son de l’onde combine les prises existantes de Répulsion et de propulsion avec une hauteur plus basse.

- Les deux premiers plans montrent le geste des paumes et le passage du front à 360°. Trois cibles placées à 3, 4 et 6 m sont touchées respectivement à 0,75, 0,783 et 0,85 s de l’essai. La dernière est derrière le lanceur. La compétence a sa propre recharge. Les personnages abrités, les coéquipiers et le lanceur sont exclus.
- Le troisième plan montre une Répulsion classique. Le mannequin reste suspendu à 0,83 m pendant 60 pas de physique. Il subit un seul dégât de collision, puis redescend. Avec une voiture sur le trajet, le maintien reste à 60 pas, à 1,06 m de hauteur dans cet essai.
- Sur le nouveau sort, les appels par micro virtuel « Répulsion céleste » et « Shinra Tensei » produisent chacun 15 dégâts directs et 39 d’impact contre une façade. La victime conserve 46 PV. Le plaquage n’inflige aucun dégât périodique.

## Fluidité des invités

Les valeurs de réseau sont des simulations reproductibles. Chaque version a été mesurée trois fois avec la même trace de déplacement. Le trajet simulé est de 72 ms dans un sens, avec des variations de délai et des pertes. Les résultats réseau sont identiques sur les trois répétitions. Les colonnes reprennent les sorties de chaque version, sans la référence historique interne au banc.

| Mesure | 0.3.15 | 0.3.16 |
|---|---:|---:|
| Âge des positions distantes à 60 Hz, P95 | 102,2 ms | 89,5 ms |
| Erreur de vitesse à 60 Hz, P95 | 1,04 m/s | 0,09 m/s |
| Âge des positions distantes à 30 Hz, P95 | 144,2 ms | 130,5 ms |
| Erreur de vitesse à 30 Hz, P95 | 1,54 m/s | 0,70 m/s |
| Positions figées à 30 Hz | 13 / 1 680 | 0 / 1 680 |
| Premier déplacement correctif pour un écart de 1 m | 16,7 cm | 1,0 cm |
| Temps pour résorber 90 % de cet écart | 200 ms | 267 ms |

Une correction étalée évite le coup brusque de caméra, au prix de 67 ms supplémentaires pour rattraper 90 % de cet écart. La commande locale est appliquée immédiatement. Une coupure dépassant la fenêtre d’extrapolation peut encore figer un adversaire. Le ping réel dépend de la connexion.

### Coût du rendu logique et régularité

Le [banc de cadence](../../tests/cadence.gd) exécute trois paires alternées sur les deux paquets du jeu avec le même moteur Linux sans rendu graphique. Il fait avancer huit personnages dans Kasumi. Le joueur local court à 6 m/s en ligne droite, à 60 pas physiques par seconde. L’échantillonnage à 144 Hz donne 432 positions. Le moteur vérifie séparément une collision de face et l’arrêt pendant un plaquage.

| Durée du travail CPU par appel mesuré | Essai 1 | Essai 2 | Essai 3 | Médiane des trois |
|---|---:|---:|---:|---:|
| 0.3.15, médiane | 1,203 ms | 1,627 ms | 1,439 ms | 1,439 ms |
| 0.3.16, médiane | 0,807 ms | 1,198 ms | 1,284 ms | 1,198 ms |
| 0.3.15, P95 | 2,712 ms | 4,562 ms | 4,386 ms | 4,386 ms |
| 0.3.16, P95 | 3,452 ms | 2,836 ms | 3,745 ms | 3,452 ms |

Sur chacun des essais, la position affichée se répète 252 fois sur 432 en 0.3.15 et zéro fois en 0.3.16. Cela mesure le déplacement affiché à vitesse constante. Le coût inclut la mise à jour des poses et des objets et exclut le GPU, la voix et le transport. Le P95 du premier essai est plus élevé dans la nouvelle version. Ces mesures ne garantissent ni 144 images par seconde sur PC ni une durée maximale de 33 ms par image.

## Contrôles et limites

- Contrôle de l’export sous Linux avec OpenGL logiciel, WebRTC direct entre deux pairs locaux, Barrage, Rika, les deux Répulsions et 138 vérifications de simulation. Le scénario de Paume attend maintenant la fermeture des lecteurs audio après la disparition du gardien.
- Les sockets WebSocket sur une seule machine valident le salon, les kits privés, la compatibilité des versions, les effets, l’élimination, la réapparition et le retour. Les quatre instances terminent trois parties raccourcies avec des éliminations provoquées par le test. Le score d’équipes se termine à 1–0, les manches de Vie unique en équipes à 2–0 et le chacun pour soi à 3 victoires.
- Les contrôles avec micro virtuel utilisent deux enregistrements humains pour Répulsion et la synthèse pour les autres formules. [Voir aussi les limites de la reconnaissance](Voix.md).
- À mesurer sur deux connexions Internet réelles, avec les micros physiques des joueurs et sur GPU Windows. L’essai des quatre instances ne passe pas par un tunnel public. Tous les joueurs doivent installer la même 0.3.16.
