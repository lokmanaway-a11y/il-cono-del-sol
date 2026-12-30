# Il Cono del Sol · 0.3.14

[Vidéo avec le son du jeu](Rika.mp4) · [Geste de la bague](Bague.png) · [Apparition](Apparition.png) · [Griffes](Griffes.png) · [Disparition](Disparition.png) · [Sélection](Incantations.jpg) · [Paume](paumes-kai.jpg) · [Sphère](sphere-kai.jpg)

## Combat

Les captures ont été produites dans la scène principale de Godot 4.7.2, en OpenGL sous Linux avec llvmpipe. La vidéo utilise une caméra de test et deux cibles placées dans Kasumi, dont une qui se rapproche puis s’éloigne. Le moteur enregistre les images à pas fixe et les effets audio du jeu. La lecture à 30 images/s ne mesure pas la performance du PC.

Rika a 56 os et 21 068 triangles sur une surface. Le test du geste contrôle le dégagement sous le menton du lanceur et la pince de la main droite en vue subjective. Les tests de Paume et Sphère couvrent les quatre tenues.

- Un lancement complet sur cible fixe a produit 18 impacts et 18 contacts de la paume avec le point visé, à 16 cm près. Les doigts laissent jusqu’à 24 segments de sillage à 60 images/s dans ce cas. Le centre de Rika est resté à 2,08 m ou plus du lanceur dans le plan horizontal. Cette mesure ne garantit pas la séparation de chaque doigt dans toutes les configurations.
- Deux cibles visibles ont échangé deux fois leur priorité pendant la première rafale. Les trois frappes ont touché A, B, puis A. Les deux cibles ont fini la série à 92 et 96 PV, sans pacte. Le test vérifie que le changement est pris en compte dès le pas suivant.
- Dans deux autres duels, l’un via WebSocket local et l’autre avec WebRTC, l’IA passe entre l’invité et l’hôte pendant la rafale. Les deux pairs voient les coups sur l’hôte, l’IA puis l’hôte. Après le KO de l’hôte, l’IA redevient la cible. [Extraits des journaux](duels.txt).
- Le modèle n’affiche aucun anneau de portée. Les effets de Rika sont des éclats, des traces attachées aux quatre longues griffes de chaque main et des entailles sur le point d’impact.

## Son et micro

Sept créations sonores sont reproductibles avec [le générateur](../../tools/bake_sound.py). Les Vorbis mono 44,1 kHz ont des crêtes individuelles de −5,9 à −2,9 dBFS. Le bus de combat limite les crêtes à −4,5 dB. Le test de charge a soumis 52 demandes, avec 22 lecteurs simultanés au maximum, dont 15 au plus pour les effets secondaires. Le chat vocal reste indépendant.

Le moteur tinyASR local a traité deux voix françaises de synthèse (Piper, Tom et Siwis). Sur ce petit jeu de réglage, les transcriptions acceptées pour « Rika à moi » sont passées de 8 à 16 sur 16 et aucune des 12 phrases témoins n’a lancé l’ultime. Le passage par un micro virtuel PulseAudio a déclenché une invocation par voix dans la scène de jeu. Les résultats servent à régler la reconnaissance et ne mesurent pas la fiabilité sur des personnes inconnues. Le dernier nombre par fichier dans [le relevé](voix.txt) est le délai de décodage en ms, hors temps de parole et détection de fin de phrase.

## Latence

Le test déterministe [test_latency.gd](../../net/test_latency.gd) impose 72 ms de trajet à l’aller, puis des variations de délai. Les chiffres ci-dessous mesurent l’ancienneté de la position affichée d’un adversaire. Un temps plus court correspond à une position plus récente.

| Scénario simulé | 0.3.13 à 30 Hz | 0.3.14 à 60 Hz |
|---|---:|---:|
| Gigue, médiane | 115,9 ms | 88,6 ms |
| Gigue, 95e centile | 129,2 ms | 96,9 ms |
| Gigue et pertes, médiane | 124,2 ms | 93,4 ms |
| Gigue et pertes, 95e centile | 173,1 ms | 102,2 ms |
| Images avec position figée sur 1 680, gigue et pertes | 85 | 0 |
| Débit utile par destinataire, 2 joueurs et 4 objets en mouvement sur 20 | 16 170 o/s | 11 062 o/s |
| Même mesure avec 8 joueurs | 25 890 o/s | 14 720 o/s |
| Même mesure avec 2 joueurs et 20 objets en mouvement | 16 170 o/s | 19 104 o/s |

[Mesures de rendu](latence.txt) · [Mesures de débit](debit.txt). Les octets excluent les en-têtes réseau, le chat et les événements. La compression ne compense pas toujours le doublement de cadence lorsque tous les objets bougent.

En boucle locale, avec un délai artificiel sur le seul WebSocket, les mesures simultanées au KO étaient de 17 et 22 ms en direct, contre 168 et 187 ms sur le trajet retardé. Le jeu a pu finir la partie après fermeture forcée du canal direct. Ces chiffres ne prédisent pas le gain par Internet.

Le [duel Internet Cloudflare](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52679544109) a utilisé deux machines virtuelles Linux avec des sorties Internet différentes sur la branche de contrôle 3da95b8, avant l’intégration finale de Rika et de la compression. Le tunnel a demandé 14 min 28 s. Le WebSocket sécurisé a transporté le duel après échec du direct, avec 107 ms de ping invité au KO. Les deux machines ont validé Barrage, KO, réapparition, classement et retour au salon. Le résultat ne valide pas la traversée de deux routeurs domestiques par WebRTC.

## Reproduction et limites

[59 contrôles locaux](verification.txt) avec le dernier code de sortie de chaque scénario pendant le développement. Les premiers échecs de chargement, de prise en compte du décompte et d’attente du neuvième client ont été corrigés puis les scénarios relancés. Quelques fermetures de tests accélérés signalent encore des objets Godot en mémoire. La validation des nouveaux gestes et des échanges réseau est automatisée. Les essais sur deux PC Windows de particuliers, le micro physique et une soirée complète à huit restent à faire.

```sh
godot --headless --fixed-fps 60 --script tests/rika_sim.gd
godot --headless --fixed-fps 60 --script tests/show_rika.gd
godot --headless --fixed-fps 60 --script tests/ultimate_pose.gd
ICS_RIKA=1 ICS_BOTS=1 bash tests/match.sh
ICS_RIKA=1 ICS_BOTS=1 ICS_DIRECT=1 ICS_REQUIRE_DIRECT=1 bash tests/match.sh
godot --headless --script net/test_latency.gd
godot --headless --script net/test_stream.gd
```
