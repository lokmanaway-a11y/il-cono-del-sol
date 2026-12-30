# Transport natif v9

Le PC hôte réserve 127.0.0.1:7777 avant d’exécuter cloudflared. L’option Wi-Fi, choisie explicitement, bascule vers une écoute sur toutes les interfaces et coupe le tunnel. En mode Internet le tunnel public transfère directement les requêtes WebSocket vers Godot. Le client transforme l’invitation en WSS sans port ni chemin particulier. Le portail HTTP et ENet ne participent plus aux parties.

`tunnel.gd` écrit la configuration vide et lit toutes les 500 ms le journal propre au processus du jeu. L’hôte réserve le port dès le lancement et refuse les entrées avant l’ouverture du salon. La vérification DNS commence après lecture du nom et de « Registered tunnel connection ». Le jeu interroge directement kevin.ns.cloudflare.com en UDP 53. Après vingt secondes, il ajoute une vérification DNS HTTPS Cloudflare filtrée sur le nom exact et une réponse IPv4. Il continue à attendre la publication jusqu’à 25 minutes, en espaçant les demandes. Le [retard connu des Quick Tunnels](https://github.com/cloudflare/cloudflared/issues/1835) peut dépasser le délai habituel.

Une fois le salon ouvert et le DNS positif, une connexion WSS par le lien public doit obtenir son identifiant Godot. Elle se ferme sans se présenter ni réserver une place dans la liste des joueurs. Une vérification réussie depuis l’hôte ne garantit pas l’accès depuis chaque réseau invité. Le processus surveillant Windows attend la fin de Godot pour arrêter son enfant cloudflared si Godot s’arrête brutalement. Une réponse DNS positive ne garantit pas la connectivité WSS depuis tous les réseaux.

## Reprise avant admission

Le connecteur hôte demande le protocole HTTP/2 pour fonctionner via TCP même quand la sortie UDP 7844 est filtrée. Une préparation échouée au démarrage est relancée à la création du salon. La vérification WSS laisse maintenant jusqu’à deux minutes au résolveur de l’hôte après la publication DNS. Le bouton Copier reste conditionné à la vraie ouverture du WebSocket.

L’invité tente d’abord le lien WSS directement. Avant son message de présentation seulement, il peut renouveler un transport qui a échoué, dans la limite globale de 20 secondes. Les réponses explicites de l’hôte, les connexions locales et les parties déjà lancées ne sont pas soumises à ce mécanisme.

Aux essais pairs, `cloud_route.gd` demande une adresse A du nom exact à cloudflare-dns.com via HTTPS. La connexion TLS utilise le certificat et le nom de l’invitation, y compris pour le SNI. Godot n’accepte pas d’adresse distincte du champ Host sur son client WebSocket. Un canal interne temporaire, ouvert sur 127.0.0.1 uniquement, accepte une seule connexion, exige un chemin aléatoire et rétablit le nom dans la requête WebSocket. Les octets sortent uniquement via TLS, à destination du domaine trycloudflare.com validé, port 443. Aucune modification du DNS du système. La fermeture de la session supprime le canal.

## Salon

L’hôte a l’identifiant 1. Les clients appellent seulement les RPC de l’hôte. La redistribution automatique et le décodage d’objets sont désactivés. L’expéditeur est fourni par Godot. Un client doit présenter la version 9, son nom et l’un des quatre avatars d’indice 0 à 3. L’hôte contrôle la phase, les types, les bornes, la longueur, les quotas et le nombre de places. Les kits et pactes sont privés. Les instantanés contiennent uniquement la section privée du destinataire. Une pulsation par seconde permet de retirer un joueur silencieux depuis 10 s. Une sonde aller-retour sur le WebSocket renseigne `ping_ms` en millisecondes après admission. L’hôte affiche zéro pour son trajet local. Le délai global d’admission est de 20 s.

## Simulation

L’hôte simule les joueurs, objets, bots et scores à 60 Hz. Il distribue le mode FFA et la graine du mélange des points de départ. Le tracé de Kasumi est fixe. Le client prédit son déplacement et transmet les changements de commande dès le pas courant. Les commandes stables sont répétées à 30 Hz. Un paquet d’entrée occupe 33 octets et porte les commandes et leurs numéros de pas. Godot lit le réseau avant le pas physique en plus du scrutage par image. L’accusé sert à comparer la position prédite du pas reçu à la simulation. Le rendu local conserve sa position prédite entre deux pas, et le corps corrige les écarts au fil des pas suivants. La téléportation, la réapparition et les immobilisations suivent l’hôte, qui décide des collisions, impacts et dégâts.

Les états des joueurs et objets sont groupés à 30 Hz. Les deux IA optionnelles utilisent ensemble un paquet binaire à 15 Hz. Le rendu des joueurs distants adapte son délai de 24 à 80 ms à la cadence et à la gigue mesurées. Il prolonge au besoin le dernier déplacement pendant 30 ms au maximum. Le lancement, les événements, les résultats et le chat circulent dans l’ordre fiable du WebSocket. La file sortante suspend les nouvelles trames de voix à 4 Kio et les états à 8 Kio. Une perte TCP peut encore retarder les commandes et les instantanés. Le jeu ne possède pas de migration automatique d’hôte.

La partie privée compte 43 octets, dont 18 recharges, deux bits de stock de kunais et un bit d’ancrage. Un instantané de 8 joueurs, 16 objets et 8 doubles occupe 935 octets avec cet état. Le transport des entrées réserve l’action 18 au lancer de kunai et exige Hiraishin (16) dans le kit. Barrage (17) occupe un emplacement de sort classique. L’instantané public synchronise l’immobilisation de la cible sans exposer le kit du lanceur.

## Reproduction

Utiliser Godot 4.7.2 sur le PATH et libérer le port TCP 7777. Les scripts se lancent depuis la racine.

- `bash tests/match.sh` exécute deux processus sans affichage. `ICS_BOTS=1` ajoute les IA. `CONO_DUEL=1` vérifie le tir manqué suivi de l’attraction et d’un coup de poing.
- `ICS_FULL_MATCH=1 bash tests/windows_match.sh` utilise deux fenêtres X11 et enregistre les captures dans le dossier annoncé. Pour que chaque fenêtre capture sa propre souris, lancer sur deux affichages X11 distincts, par exemple `DISPLAY=:150 ICS_GUEST_DISPLAY=:151 ICS_FULL_MATCH=1 bash tests/windows_match.sh`.
- `bash net/test_session.sh` puis `bash net/test_session.sh capacity` vérifient les admissions, la confidentialité, les messages et les huit places.
- `godot --headless --script net/test_latency.gd` compare les cadences, la pose locale et l’âge du rendu entre les protocoles v8 et v9 sur une trace simulée de 72 ms à l’aller, avec gigue.
- `ICS_HIRAISHIN=1 bash tests/match.sh` lance un duel en boucle locale et teste le lancer puis la téléportation côté invité.
- `godot --headless --script tests/wss_probe.gd` crée un certificat éphémère pour un test WSS en boucle locale, sans contacter Cloudflare.
- `godot --headless --script tests/invite.gd` ne contacte aucun serveur.
- `ICS_CLOUDFLARED=/chemin/absolu/cloudflared bash tests/quick_tunnel.sh` crée un lien public temporaire pour le test sur Linux avec l’éditeur Godot. Fermer tout autre salon au préalable. Ce test n’est pas une preuve sur deux réseaux indépendants.
