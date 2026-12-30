# Transport natif v6

Le PC hôte réserve 127.0.0.1:7777 avant d’exécuter cloudflared. L’option Wi-Fi, choisie explicitement, bascule vers une écoute sur toutes les interfaces et coupe le tunnel. En mode Internet le tunnel public transfère directement les requêtes WebSocket vers Godot. Le client transforme l’invitation en WSS sans port ni chemin particulier. Le portail HTTP et ENet ne participent plus aux parties.

`tunnel.gd` écrit la configuration vide et lit toutes les 500 ms le journal propre au processus du jeu. Avant de proposer la copie, il exige un domaine autre que celui de l’API, la trace de connexion enregistrée et une réponse DNS positive et autoritaire de kevin.ns.cloudflare.com. Seul le nom du serveur DNS est résolu via le système de l’hôte. Le processus surveillant Windows attend la fin de Godot pour arrêter son enfant cloudflared si Godot s’arrête brutalement. Une réponse DNS positive ne garantit pas la connectivité WSS depuis tous les réseaux.

## Salon

L’hôte a l’identifiant 1. Les clients appellent seulement les RPC de l’hôte. La redistribution automatique et le décodage d’objets sont désactivés. L’expéditeur est fourni par Godot. Un client doit présenter sa version, son nom et son avatar. L’hôte contrôle la phase, les types, les bornes, la longueur, les quotas et le nombre de places. Les kits et pactes sont privés. Les instantanés ne contiennent que la section privée du destinataire. Une pulsation par seconde permet de retirer un joueur silencieux depuis 10 s. Le délai global d’admission est de 20 s.

## Simulation

L’hôte simule les joueurs, objets, bots et scores à 60 Hz. Il distribue le mode FFA et la graine du mélange des points de départ. Le tracé de Kasumi est fixe. Le client simule son propre corps, envoie à 20 Hz ses commandes et son état prédits, et transmet immédiatement les fronts d’action. L’hôte exploite les commandes et garde ses propres positions. Un accusé de réception permet de comparer la position prédite de ce pas à celle de la simulation. Les écarts modérés sont lissés, les gros déplacements corrigés immédiatement. Les impacts et dégâts restent décidés par l’hôte.

Les états des joueurs et objets sont groupés à 20 Hz. Les deux IA optionnelles utilisent ensemble un paquet binaire à 15 Hz. Le rendu invité interpole les joueurs distants avec un tampon de 100 ms. Le transport est fiable et ordonné pour le lancement, les événements, les résultats et le chat. Si le tampon sortant dépasse 64 Kio, les prochains états et trames de voix sont omis pour limiter les files d’attente. Une perte TCP reste susceptible d’augmenter la latence. Le jeu ne possède pas de migration automatique d’hôte.

## Reproduction

Utiliser Godot 4.7.2 sur le PATH et libérer le port TCP 7777. Les scripts se lancent depuis la racine.

- `bash tests/match.sh` exécute deux processus sans affichage. `ICS_BOTS=1` ajoute les IA. `CONO_DUEL=1` vérifie le tir manqué suivi de l’attraction et d’un coup de poing.
- `ICS_FULL_MATCH=1 bash tests/windows_match.sh` utilise deux fenêtres X11 et enregistre les captures dans le dossier annoncé. Pour que chaque fenêtre capture sa propre souris, lancer sur deux affichages X11 distincts, par exemple `DISPLAY=:150 ICS_GUEST_DISPLAY=:151 ICS_FULL_MATCH=1 bash tests/windows_match.sh`.
- `bash net/test_session.sh` puis `bash net/test_session.sh capacity` vérifient les admissions, la confidentialité, les messages et les huit places.
- `godot --headless --script tests/invite.gd` ne contacte aucun serveur.
- `ICS_CLOUDFLARED=/chemin/absolu/cloudflared bash tests/quick_tunnel.sh` crée un lien public temporaire pour le test sur Linux avec l’éditeur Godot. Fermer tout autre salon au préalable. Ce test n’est pas une preuve sur deux réseaux indépendants.
