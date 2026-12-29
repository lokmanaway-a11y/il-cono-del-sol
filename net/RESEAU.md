# Réseau d’Il Cono del Sol

## Cloudflare Quick Tunnel

L’hôte 0.3.7 lance un serveur Godot WebSocket sur la boucle locale et un petit serveur HTTP sur un autre port local. Le binaire serveur-web.exe sert exclusivement les ressources Web autorisées et relaie /partie vers la socket de Godot. Le serveur surveille le processus du jeu. Le tunnel temporaire Cloudflare dessert cette origine HTTP et termine le TLS public. Seul l’hôte lance cloudflared.

Le lien pointe sur le domaine temporaire trycloudflare.com avec le code après #salon=. Le navigateur lit ce fragment localement et présente le code au salon via WSS. Tout détenteur du lien peut se connecter. À l’ouverture du lien sur un PC, le client Godot Web mono-thread sans GDExtensions charge la même scène principale et se connecte sur la même origine. Le clavier est actif par défaut. Le navigateur ne reçoit ni les fichiers Windows ni le modèle vocal natif. Le débit montant de l’hôte conditionne les temps de chargement.

Contrôle, états et voix partagent un flux fiable et ordonné, ce qui peut augmenter le délai en cas de perte. Le type du paquet détermine le canal logique. Si le tampon sortant dépasse 64 Kio, la simulation abandonne les nouveaux paquets éphémères pour éviter de les accumuler. Les règles de validation et de confidentialité restent communes aux deux transports.

## Direct UDP

Une instance d’Il Cono del Sol héberge la partie et joue avec les invités. Le salon accepte de 2 à 8 joueurs, hôte compris. L’hôte choisit un port UDP libre et partage son adresse, le port et le code du salon. Le code est sensible à la casse. Il contient de 1 à 12 lettres ASCII, chiffres, tirets ou soulignements.

1. Dans le menu multijoueur, l’hôte crée le salon. Les invités saisissent les mêmes port et code, ainsi que l’adresse de l’hôte.
2. Chaque joueur sélectionne quatre sorts distincts et un ultime, puis confirme qu’il est prêt. L’hôte peut lancer lorsque tout le monde est prêt.
3. Après la partie, l’hôte peut rouvrir le salon sur la même connexion. Tout le monde confirme à nouveau son kit. Les nouvelles connexions sont acceptées au salon.

## Adresses et pare-feu

- Sur la même machine, utilisez `127.0.0.1`. Sur un réseau local, utilisez l’adresse locale de l’hôte, par exemple `192.168.1.25`. Le pare-feu de l’hôte doit autoriser les connexions UDP entrantes sur le port choisi. Certains réseaux Wi-Fi invités isolent les machines entre elles.
- Sur Internet, utilisez l’adresse publique ou un nom d’hôte joignable. Avec un routeur NAT, configurez le transfert de ce port **UDP** vers l’adresse locale de l’hôte. Un double NAT peut nécessiter un transfert sur les deux routeurs. En IPv6 global, vérifiez l’autorisation entrante sur les pare-feu concernés.
- Le jeu utilise une connexion directe. Si l’opérateur impose un NAT partagé qui bloque l’entrée, les joueurs doivent disposer d’un hôte joignable ou d’un réseau privé virtuel commun. Le code sert au contrôle d’accès du salon. Les paquets ENet circulent sans chiffrement, donc partagez le code entre invités et utilisez un réseau de confiance.
- Une fermeture de l’hôte termine la session. Une rupture réseau peut prendre quelques secondes à être détectée. Un invité déconnecté peut revenir lorsque l’hôte a rouvert le salon.

## Échanges pendant la partie

Le protocole réseau est en version 5. Toutes les instances d’un salon doivent utiliser la même version. L’hôte reçoit les commandes des joueurs et publie des instantanés compacts à 20 Hz. Les autres instances utilisent ces états pour l’affichage. La réception ignore les anciens états après changement de manche. Le mouvement et les actions maintenues, dont l’escalade (`climb`), expirent après 350 ms de silence. Les envois répètent brièvement les impulsions de saut, de ruée et d’incantation, que l’hôte consomme une seule fois. Le début d’un coup de poing est aussi répété. Un appui déjà relâché à la lecture par l’hôte est appliqué sur un pas de simulation, puis relâché au pas suivant.

L’hôte envoie quatre masques de 24 bits. Chaque bit décrit une cellule cassée. À la réception, le client applique les différences au maillage et aux collisions. Un instantané perdu se corrige à la réception du suivant. La posture inclut le mode mural et un octet donne l’angle de la normale. Les objets physiques sont ordonnés selon le tableau PROPS de Kasumi.

Le salon, les résultats et les effets de combat partagent un canal fiable et ordonné. Un lancement et son résultat restent ainsi dans l’ordre même si ENet doit les retransmettre. Instantanés, commandes et voix ont leurs propres flux indépendants dans chaque direction. L’état public de chaque joueur inclut la progression d’escalade (`mantle`, de 0 à 1) ainsi que les durées restantes de l’immobilisation de Gravité (`pin`) et de Retour (`rewind`), en secondes. Le même octet indique l’accroupissement, l’appui au sol, la glissade et la ruée. Chaque client reçoit uniquement ses propres délais de recharge et sa jauge d’ultime. Les refus d’action sont envoyés au seul lanceur. L’hôte conserve les kits et simule la partie. Les sorts joués produisent des effets visibles pour les autres joueurs.

L’événement `shot` transmet l’origine, la destination à portée maximale et la vitesse en mètres par seconde. `impact` fournit l’origine, le point d’arrivée et l’identifiant de la cible. Gravité peut envoyer un impact supplémentaire pour le plaquage. L’événement `cast` de Retour transmet sa durée en secondes dans `value`. `miss` fournit l’origine, le point où le tir s’arrête et un motif en français. `hit` donne les dégâts et leur cause.

La voix est relayée par l’hôte pendant la partie, avec une limite de 1 100 octets par paquet et un quota de 50 paquets par seconde avec une courte tolérance aux rafales. L’identité de l’émetteur provient de la connexion. L’atténuation de proximité est appliquée chez les destinataires. ENet réduit moins vite le débit des flux non fiables face aux variations ponctuelles du temps d’aller-retour et le rétablit plus vite quand le délai baisse. Lorsqu’un invité utilise la boucle locale (127.0.0.1 ou ::1), ENet utilise le mode fiable sur les trois canaux. Cela évite les pertes observées dans cet environnement entre deux processus de la même machine. La réception accepte des modes différents de chaque côté pour les états et la voix, car un relais peut être local pour le seul hôte. Sur des machines distinctes, les positions et commandes restent sur un canal non fiable ordonné, la voix sur un canal non fiable indépendant. Le débit montant requis par l’hôte augmente avec le nombre de joueurs et de voix simultanées.

## Test en boucle locale

Depuis le dossier du projet, lancez `bash net/test_session.sh`. Le script utilise six processus Godot et un port UDP local. `GODOT` permet de choisir le binaire, et `DICTUM_TEST_PORT` permet de choisir le port. Le test vérifie l’admission et le refus d’un code erroné, d’une version incompatible et d’une arrivée tardive. Il couvre aussi l’autorité de l’hôte, la confidentialité des données, la voix, les impulsions avec premier envoi perdu, le clic bref, le maintien et le relâchement de l’escalade, les états de Gravité et de Retour, l’ordre des effets avant le classement, les déconnexions et une deuxième partie.

Lancez `bash net/test_session.sh capacity` pour vérifier une partie à huit, le refus d’un neuvième joueur et la réception d’un instantané de 924 octets avec huit joueurs, seize objets et huit doubles. L’accès Internet dépend du réseau de déploiement.
