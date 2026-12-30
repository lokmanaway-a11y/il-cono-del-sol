# Il Cono del Sol 0.3.20

## Salon Cloudflare

Le jeu ouvre le tunnel en parallèle du chargement. Il vérifie l’enregistrement du tunnel, le nom DNS puis une vraie connexion WSS au serveur Godot avant d’afficher le lien. L’intervalle de 500 ms reste réservé à la lecture du journal et à la surveillance des processus. Les échanges TLS progressent à chaque image. Un DNS bloqué déclenche la première requête HTTPS après 1,5 s, contre 20 s auparavant.

Trois connexions WSS en boucle locale avec certificat de test prennent respectivement 1 047, 1 034 et 1 028 ms puis 12, 49 et 49 ms. La médiane passe de **1 034 à 49 ms**. Aucun joueur fantôme. Cette mesure exclut le délai de publication du nom par Cloudflare.

Le premier [essai Windows](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52836851004) a reproduit la publication bloquée à 90 s. Un [second essai](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52837377724) a reçu HTTP 530 en sollicitant directement le réseau Cloudflare. Cette stratégie a été retirée. Le jeu maintient le tunnel actif pendant la publication, au maximum 25 min, avec des requêtes espacées quand l’attente se prolonge. [Incident reconnu par Cloudflare](https://github.com/cloudflare/cloudflared/issues/1835).

[Essai public de la version distribuée](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52837929800). Deux processus Godot sur un même Windows passent par le tunnel Internet. Le PC Linux du banc local ne peut pas créer de Quick Tunnel car sa connexion à l’API est refusée. Une partie sur deux accès résidentiels distincts reste à vérifier.

## Premier lancement des sorts

Médianes de trois lancements à froid par version, en millisecondes, sauf pour la ligne du maximum. Godot 4.7.2, OpenGL 3, Mesa llvmpipe logiciel, quatre fils de rendu, 480 × 270, pilote audio Dummy, simulation à pas fixe. Le banc graphique lance 23 sorts à la suite et les effets peuvent se chevaucher. La charge de la machine partagée varie. Les essais graphiques ont précédé les derniers correctifs réseau, sans changement du rendu ni des sons entre les deux packs.

| Mesure | 0.3.19 | 0.3.20 |
|---|---:|---:|
| Armement de Tusk, CPU isolé | 1,662 ms | 0,198 ms |
| Premier tir de Tusk, CPU isolé | 5,835 ms | 0,175 ms |
| Somme des premiers événements des 23 sorts, CPU | 176,571 ms | 66,850 ms |
| Premier tir de Tusk pendant la série, CPU | 2,209 ms | 0,477 ms |
| Image du tir pendant la série, rendu inclus | 203,105 ms | 196,090 ms |
| Plus longue première image des 23 sorts, maximum | 908,345 ms | 929,685 ms |

La version 0.3.20 réutilise le maillage de l’ongle de Tusk, prépare les mains et affiche le projectile sous le chargement. Une banque de 42 sons courts évite l’ouverture du décodeur Vorbis au déclenchement. La cible de 33 ms par image n’est pas atteinte avec le rendu logiciel. Le test ne mesure pas les performances sur une carte graphique dédiée.

## Combat et voix

- Le Rasengan inflige 48 PV au contact au lieu de 72. Même projection, même plaquage, aucun dégât supplémentaire contre le mur ou à la réception. Le menu indique désormais 48 PV.
- Les deux sons de contact du poing baissent de 5 dB. Le réglage global des effets reste inchangé.
- Un premier essai WebRTC du Rasengan a lu un état en retard sous charge. Trois reprises successives et les trois essais sur le pack final sont passés. Les tests WebSocket, le collage de liens avec caractères invisibles et la sonde TLS locale passent également.
- [Reconnaissance des deux noms de Répulsion céleste et de Tusk](Voix.md) · [Journaux et chronométrages](verification.txt)
