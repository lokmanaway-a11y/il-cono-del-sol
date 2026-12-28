# DICTUM · Alpha 0.1 · Essai Windows x64

**[Télécharger DICTUM pour Windows x64 · 97 Mio](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/8da1eb19f706497ed555b134c9e8bd58238ac843/DICTUM-0.1-Windows-x64.zip)**

Le ZIP contient le jeu, ses données et la reconnaissance vocale française hors ligne.

## Jouer tout de suite

1. Extrais toute l’archive dans un dossier local. Garde ensemble DICTUM.exe, DICTUM.pck et le dossier voice_runtime. Lance DICTUM.exe. Le programme Windows n’est pas signé.
2. Choisis Entraînement. Garde les pouvoirs de départ et clique sur Entrer à Kasumi. Vise le mannequin au milieu de la rue.
3. Appuie sur T pour suspendre les deux bots. Essaie 2 pour Paralysie, puis 1 pour Effacement. Maintiens le clic gauche puis relâche au contact pour frapper. Avec R, tu peux recharger toutes les techniques en solo.
4. Appuie sur Échap pour consulter les commandes, ajuster la sensibilité ou revenir au choix des pouvoirs. Le mode Éco réduit la définition 3D et coupe les ombres.

## Micro et incantations

La voix est coupée au premier lancement. Le moteur français est inclus dans la version Windows. Aucun compte, abonnement, téléchargement ni installation de Python nécessaires pour jouer.

- Dans Réglages, choisis le micro et passe Incantations sur Maintenir V. Clique sur Calibrer et reste silencieux environ 1,4 seconde. Si le signal est absent, vérifie les autorisations du micro pour les applications de bureau dans Windows.
- Une fois prêt, maintiens V, dis « Paralysie » puis relâche. En partie, garde la cible en joue jusqu’au déclenchement. Le dernier mot reconnu et les éventuels refus s’affichent. Le mode Automatiques attend une courte pause après le mot.
- Les sorts et le chat sont indépendants. Active Chat de proximité et Émettre ma voix pour discuter. En mode manuel, parle sans appuyer sur V pour bluffer. M coupe uniquement l’émission du chat. Échap permet de rendre un autre joueur muet. Pour couper toute capture, désactive aussi les incantations.
- Porte un casque. Vosk reconnaît les noms localement. Seul le chat est transmis aux autres quand il est activé. L’hôte relaie l’audio et le jeu applique la distance à la réception. Le réseau utilise ENet sans chiffrement. Réserve tes parties à des personnes de confiance.

## À plusieurs

L’hôte choisit Créer un salon, entre son pseudo et garde ou change le code privé. Il communique son adresse IP, le code et le port UDP, par défaut 27461. Les autres ouvrent Rejoindre un salon et recopient ces trois éléments. Sur le même PC utilise 127.0.0.1. Sur le réseau local utilise l’adresse locale de l’hôte.

Sur Internet, l’hôte doit être joignable. Il peut être nécessaire d’autoriser le port UDP dans son pare-feu et de le transférer sur son routeur vers son PC. Un NAT partagé peut empêcher cette méthode. Un réseau privé virtuel commun est une autre possibilité. Aucun relais fourni. L’accès depuis des connexions Internet distinctes reste à tester.

Chaque joueur choisit sa tenue, quatre pouvoirs et une ultime. Clique sur une carte numérotée puis sur le pouvoir qui la remplace. Valide en secret. L’hôte lance dès que les 2 à 8 joueurs sont prêts. Une manche dure 6 minutes. Le classement départage les égalités aux éliminations par le plus petit nombre de morts. L’hôte peut rouvrir le salon après la manche. S’il quitte, la connexion prend fin.

## Commandes

| Action | Commande |
| --- | --- |
| Déplacements, visée | ZQSD ou WASD dans Réglages, souris |
| Courir, sauter, esquiver | Maj, Espace, E |
| S’accroupir ou glisser en course | Ctrl ou C |
| Coup de poing, coup chargé | Clic gauche, maintenir puis relâcher |
| Quatre pouvoirs, ultime | Rangée 1 à 4 sans Maj, F |
| Attirer avec Effacement ou s’ancrer soi-même | Maintenir le clic droit pendant le sort |
| Incanter en mode manuel, couper ou rétablir sa voix dans le chat | V, M |
| Classement, menu, plein écran | Tab, Échap, F11 |
| Entraînement uniquement | T active ou suspend les bots, R recharge les techniques |

## Formules

Effacement, Paralysie, Répulsion, Permutation, Retour, Gravité, Inversion, Ancrage, Silence, Ricochet, Duplication, Compression.

Ultimes disponibles avec la jauge pleine, à prononcer d’une traite — Rupture spatiale, Singularité, Boucle temporelle.

Chaque pacte est facultatif. Sacrifice donne 80 PV et +20 % de dégâts. Dernier souffle diminue les dégâts de 10 % et les augmente de 30 % à 35 PV ou moins. Immobile réduit la vitesse de 15 % et raccourcit les recharges classiques de 22 % pour les sorts lancés à l’arrêt au sol.

## Sources et reprise

Ouvre project.godot dans Godot 4.7.2 stable, attends l’import puis appuie sur F5. Pour la reconnaissance dans l’éditeur, définis DICTUM_VOICE_DIR sur le dossier voice_runtime décompressé de l’archive Windows. La solution de développement Python est documentée dans voice/README.md. Les réglages sont conservés dans user://dictum.cfg. Les exports utilisent export_presets.cfg.

La carte, les personnages, les effets 3D, les pictogrammes et les sons de combat sont produits par le code du jeu. L’illustration d’accueil originale a été générée avec ImageGen. Les polices sont Open Sans et un sous-ensemble de Noto Sans CJK. Les licences du moteur et des polices figurent dans art/ ou Licences/ dans le paquet. Les mentions de Vosk et de ses dépendances accompagnent l’auxiliaire vocal.
