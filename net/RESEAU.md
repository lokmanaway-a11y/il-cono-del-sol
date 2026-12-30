# Transport natif v14

Le PC hôte réserve 127.0.0.1:7777 avant d’exécuter cloudflared. L’option Wi-Fi, choisie explicitement, bascule vers une écoute sur toutes les interfaces et coupe le tunnel. En mode Internet le tunnel public transfère directement les requêtes WebSocket vers Godot. Le client transforme l’invitation en WSS sans port ni chemin particulier. Le portail HTTP et ENet ne participent plus aux parties.

`tunnel.gd` écrit la configuration vide et lit toutes les 500 ms le journal propre au processus du jeu. L’hôte réserve le port dès le lancement et refuse les entrées avant l’ouverture du salon. La vérification DNS démarre à la première annonce du nom, en parallèle de l’enregistrement du tunnel. Le jeu interroge directement kevin.ns.cloudflare.com en UDP 53 une fois par seconde. Si le serveur ne répond pas, la première tentative de DNS sur HTTPS démarre après 1,5 s. Un NXDOMAIN autoritaire évite de mettre le nom en cache négatif chez le résolveur de secours. Le démarrage de cloudflared a un délai de 60 s, puis la publication dispose de 25 minutes. Après 90 s les interrogations sont espacées. Un arrêt précoce obligerait Cloudflare à publier un nouveau nom. Le salon permet de relancer une tentative après un échec.

La sonde WSS avance à chaque image. Après une première tentative infructueuse, le jeu peut réutiliser l’adresse publique du salon validée par le DNS sur HTTPS de Cloudflare. Cette adresse ne sert qu’à la connexion TCP. Le nom de l’invitation reste celui du SNI, du certificat TLS et du champ Host. Le jeu exige l’enregistrement du tunnel et une réponse WSS avec un identifiant de pair Godot. Le mode Wi-Fi reste distinct.

Une fois le salon ouvert, une connexion WSS par le lien public doit obtenir son identifiant Godot. Elle se ferme sans se présenter ni réserver une place dans la liste des joueurs. Une vérification réussie depuis l’hôte ne garantit pas l’accès depuis chaque réseau invité. Le processus surveillant Windows attend la fin de Godot pour arrêter son enfant cloudflared si Godot s’arrête brutalement. Une réponse DNS positive ne garantit pas la connectivité WSS depuis tous les réseaux.

## Reprise avant admission

Le connecteur hôte demande le protocole HTTP/2 pour fonctionner via TCP même quand la sortie UDP 7844 est filtrée. Une préparation échouée au démarrage est relancée à la création du salon. La vérification WSS laisse maintenant jusqu’à deux minutes au résolveur de l’hôte après la publication DNS. Le bouton Copier reste conditionné à la vraie ouverture du WebSocket.

L’invité tente d’abord le lien WSS directement, puis la voie de secours Cloudflare dès le premier échec ou après 2,5 s de silence. Une autre tentative peut utiliser le DNS sur HTTPS. Avant son message de présentation seulement, il peut renouveler un transport qui a échoué, dans la limite globale de 20 secondes. Les réponses explicites de l’hôte, les connexions locales et les parties déjà lancées ne sont pas soumises à ce mécanisme.

Aux essais pairs, `cloud_route.gd` demande une adresse A du nom exact à cloudflare-dns.com via HTTPS. La connexion TLS utilise le certificat et le nom de l’invitation, y compris pour le SNI. Godot n’accepte pas d’adresse distincte du champ Host sur son client WebSocket. Un canal interne temporaire, ouvert sur 127.0.0.1 uniquement, accepte une seule connexion, exige un chemin aléatoire et rétablit le nom dans la requête WebSocket. Les octets sortent uniquement via TLS, à destination du domaine trycloudflare.com validé, port 443. Aucune modification du DNS du système. La fermeture de la session supprime le canal.

## Salon

L’hôte a l’identifiant 1. Les clients appellent seulement les RPC de l’hôte. La redistribution automatique et le décodage d’objets sont désactivés. L’expéditeur est fourni par Godot. Un client doit présenter la version 14, son nom et l’un des quatre avatars d’indice 0 à 3. L’hôte contrôle la phase, les types, les bornes, la longueur, les quotas et le nombre de places. Les kits sont privés. Les instantanés contiennent uniquement la section privée du destinataire. Une pulsation par seconde permet de retirer un joueur silencieux depuis 10 s. Une sonde aller-retour sur la route sélectionnée renseigne `ping_ms` en millisecondes après admission. L’hôte affiche zéro pour son trajet local. Le délai global d’admission est de 20 s.

## Simulation

L’hôte simule les joueurs, objets, bots et scores à 60 Hz. Il distribue les règles choisies et la graine du mélange des points de départ. Le tracé de Kasumi est fixe. Le client prédit son déplacement et transmet les changements de commande dès le pas courant. Les commandes stables sont répétées à 30 Hz. Un paquet d’entrée occupe 25 octets. Il conserve la visée du clic lors des renvois, même si la caméra tourne aussitôt. Les quatre actions ponctuelles indiquent leur âge sur un octet chacune, zéro si absentes et de 1 à 10 pour les pas à rejouer. Godot lit le réseau avant le pas physique en plus du scrutage par image. L’accusé sert à comparer la position prédite du pas reçu à la simulation. Le rendu local conserve sa position prédite entre deux pas, et le corps corrige les écarts au fil des pas suivants. La téléportation, la réapparition et les immobilisations suivent l’hôte, qui décide des collisions, impacts et dégâts.

Les joueurs sont groupés à 60 Hz. Les objets immobiles sont omis entre les états complets envoyés au plus tard tous les 12 pas. Le flux répète les changements récents et compresse le paquet par FastLZ si son volume diminue. Le décodeur borne les tailles. Les deux IA optionnelles partagent une trame binaire à 15 Hz. Le rendu adapte son délai de 12 à 80 ms. L’extrapolation est limitée à 80 ms et à 58 cm avec contrôle des obstacles. La file sortante suspend les nouvelles trames de voix à 4 Kio et les états à 8 Kio. Une perte TCP peut encore retarder les commandes et les instantanés. Il n’y a pas de migration automatique d’hôte.

La partie privée compte 53 octets avec 23 recharges et le stock de kunais. La commande 23 lance un kunai et exige Hiraishin (16) dans le kit. Barrage (17), Répulsion céleste (19), Tusk (21) et Rasengan (22) sont des pouvoirs classiques. Rika (18) est un ultime. Ses changements de cible transitent par l’événement public `focus` après son apparition. L’ultime Naissance de l’astre divin (20) émet `cast`, suivi de `impact` à l’explosion ou de `miss` en cas d’interruption. L’instantané indique si l’astre retient un joueur, pour que ses déplacements suivent l’hôte pendant l’ascension et la suspension.

Chaque instantané public inclut le nombre d’ongles de Tusk encore disponibles, de 0 à 5, et sa durée restante, de 0 à 8 s. L’hôte consomme un ongle par nouveau clic principal pendant l’activation. Les entrées conservent le front et la visée d’un clic bref, et l’hôte diffuse les tirs et leurs résultats.

Le champ public `rasengan` indique de 0 à 5 s restantes. Le prochain clic principal consomme l’activation et déclenche immédiatement une frappe à la visée du clic. L’hôte valide le contact et diffuse `punch` et, en cas de contact, les dégâts et le plaquage. Chaque invité reçoit sa propre recharge de Rasengan dans sa trame privée.

Les danses passent par les contrôles fiables. L’hôte valide le personnage et l’identifiant du catalogue, puis transmet les danseurs actifs, leur numéro de lancement et leur temps écoulé. Chaque invité peut demander un rattrapage et utilise le trajet estimé du WebSocket pour placer le départ sur son horloge locale. Les pistes audio proviennent du catalogue installé sur chaque machine.

## Liaison directe facultative

Les deux participants doivent activer Auto. Chaque invité négocie avec l’hôte seul. Les messages SDP et ICE passent via le WebSocket après admission, avec limites sur les rôles, types, tailles et destinations. Le réglage expose les adresses IP à l’autre participant. En mode Internet, le client et l’hôte sollicitent stun.cloudflare.com sur le port 3478. Le mode local ignore le STUN public. Il n’y a pas de relais TURN.

WebRTC transporte des datagrammes chiffrés sur un canal SCTP non ordonné, sans retransmission, avec une limite de 1 200 octets. Chaque sens mesure les deux chemins. Après deux confirmations, le direct est accepté jusqu’à 5 ms au-dessus du WebSocket et conservé jusqu’à 18 ms au-dessus. Sans confirmation pendant 320 à 600 ms selon la latence, le jeu revient au WebSocket. Une trame d’état sur huit reste doublée sur la voie fiable. Les entrées récentes sont répétées. Les effets publics sont numérotés et dédoublonnés. Le salon, la présence, les résultats, le chat, les refus privés et la copie fiable des effets restent sur le WebSocket.

## Reproduction

Utiliser Godot 4.7.2 sur le PATH et libérer le port TCP 7777. Les scripts se lancent depuis la racine.

- `bash tests/match.sh` exécute deux processus sans affichage. `ICS_BOTS=1` ajoute les IA. `CONO_DUEL=1` vérifie le tir manqué suivi de l’attraction et d’un coup de poing.
- `ICS_FULL_MATCH=1 bash tests/windows_match.sh` utilise deux fenêtres X11 et enregistre les captures dans le dossier annoncé. Pour que chaque fenêtre capture sa propre souris, lancer sur deux affichages X11 distincts, par exemple `DISPLAY=:150 ICS_GUEST_DISPLAY=:151 ICS_FULL_MATCH=1 bash tests/windows_match.sh`.
- `bash net/test_session.sh` puis `bash net/test_session.sh capacity` vérifient les admissions, la confidentialité, les messages et les huit places.
- `godot --headless --script net/test_latency.gd` compare les cadences, la pose locale et l’âge du rendu entre les protocoles v8, v9 et v10 sur une trace simulée de 72 ms à l’aller, avec gigue.
- `godot --headless --script net/test_stream.gd` mesure les octets transmis hors enveloppes de transport. `godot --headless --script net/test_direct.gd` vérifie deux pairs sur une seule machine.
- `godot --headless --max-fps 120 --script tests/tusk_network.gd` vérifie les kits privés, les instantanés et les tirs de Tusk entre deux sessions. Ajouter `-- direct` pour tester les mêmes échanges sur WebRTC.
- `godot --headless --max-fps 120 --script tests/rasengan_network.gd` vérifie le passage entre Tusk et Rasengan, la visée du clic et la confidentialité de la recharge. Ajouter `-- direct` pour tester WebRTC.
- `godot --headless --script net/test_dances.gd` lance trois pairs sur le port local 17778 et vérifie les lancements simultanés, les refus et le rattrapage.
- `ICS_RIKA=1 ICS_BOTS=1 bash tests/match.sh` contrôle les changements de cible au milieu de trois coups. Ajouter `ICS_DIRECT=1 ICS_REQUIRE_DIRECT=1` pour imposer la liaison directe pendant le test.
- `ICS_HIRAISHIN=1 bash tests/match.sh` lance un duel en boucle locale et teste le lancer puis la téléportation côté invité.
- `godot --headless --script tests/wss_probe.gd` crée un certificat éphémère pour un test WSS en boucle locale, sans contacter Cloudflare.
- `godot --headless --script tests/invite.gd` ne contacte aucun serveur.
- `ICS_CLOUDFLARED=/chemin/absolu/cloudflared bash tests/quick_tunnel.sh` crée un lien public temporaire pour le test sur Linux avec l’éditeur Godot. Fermer tout autre salon au préalable. Ce test n’est pas une preuve sur deux réseaux indépendants.

## Règles des salons depuis la 0.3.15

Le salon et le départ partagent le même format public. Le serveur fixe le mode, la règle de réapparition, les IA et les deux camps éventuels. Un invité peut demander un changement de camp pour son propre compte avant le départ. On vérifie les effectifs au lancement et on conserve les camps pendant la partie, même après un départ. Les modifications du score d’équipe et le verdict des manches passent par le canal fiable. Seul l’hôte envoie ces valeurs.

En Vie unique, le centre dépend de la graine et du numéro de manche. Le rayon se calcule à partir du temps de l’hôte. Le serveur applique les dégâts toutes les 0,5 s et décide du dernier joueur ou camp en vie. Les positions et effets temporaires sont remis à zéro à la manche suivante. Les choix et les compteurs d’éliminations restent les mêmes. Une revanche ouvre à nouveau le choix des pouvoirs.

- `bash tests/equipes.sh` lance quatre processus sur la boucle locale et alterne trois règles de jeu.
- `godot --headless --max-fps 120 --script tests/teams_network.gd` vérifie les échanges de contrôle, le secret et les départs sur le port local 17777.

## Fluidité des invités depuis la 0.3.16

L’horloge de rendu des adversaires avance sans reculer. Elle absorbe les écarts de phase progressivement, avec une variation de cadence plafonnée à 10 %. Le délai reste adaptatif. En cas de manque d’états, l’extrapolation peut atteindre 80 ms et 58 cm si deux positions confirment le mouvement et si le balayage de la capsule ne rencontre aucun obstacle. Téléportations, réapparitions, changements de gravité et transitions d’immobilisation effacent la trajectoire précédente du joueur concerné.

Le corps local applique les corrections avec une accélération et un freinage bornés. Le déplacement prédit répond au pas courant. Les pas en attente utilisent un cumul de correction plutôt qu’une réécriture de chaque position. Les corps de collision des objets se mettent à jour lorsque leur position ou leur rotation change.

`godot --headless --script net/test_latency.gd` joue une trace déterministe à 72 ms de trajet simulé, avec gigue et pertes. Trois passages avant et trois après ont donné les mêmes mesures dans chaque version. Les paires indiquent l’âge médian et P95 de la pose affichée. Les 1 680 images mesurées à chaque cadence représentent un rendu simulé à 240 Hz.

| Instantanés | Conditions | Âge avant → après | Erreur de vitesse P95 | Images figées |
|---|---|---:|---:|---:|
| 60 Hz | Gigue et pertes | 93,4/102,2 → 88,9/89,5 ms | 1,04 → 0,09 m/s | 0 → 0 |
| 60 Hz | Gigue | 88,6/96,9 → 86,8/86,9 ms | 0,97 → 0,04 m/s | 0 → 0 |
| 30 Hz | Gigue et pertes | 107,6/144,2 → 105,4/130,5 ms | 1,54 → 0,70 m/s | 13 → 0 |
| 30 Hz | Gigue | 101,5/107,7 → 97,9/98,1 ms | 0,73 → 0,04 m/s | 0 → 0 |

Sur un écart local d’un mètre, le premier pas applique 1,0 cm contre 16,7 cm et la variation maximale de vitesse par pas passe de 10,0 à 0,60 m/s. La correction de 90 % de l’écart prend 267 ms contre 200 ms. Les limites de collision, l’arrêt, le plaquage au mur et la téléportation sont testés. Les mesures d’âge et de vitesse utilisent une trajectoire rectiligne et ne mesurent pas la latence de deux connexions Internet. Une interruption qui dépasse l’horizon de prévision peut encore figer un adversaire jusqu’au prochain état.
