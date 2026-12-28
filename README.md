# Il Cono del Sol · Alpha 0.2 · Windows x64

**[Télécharger le jeu pour Windows avec la reconnaissance française](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/63ac0a7178a46fb0e9d8106aa5a950b4b2beceb9/Il-Cono-del-Sol-0.2-Windows-x64.zip)**

FPS multijoueur à incantations vocales. À Kasumi, le premier à crier « Effacement » peut aussi être le premier à recevoir un coup de poing.

## Première partie

1. Extrais **tout** le ZIP dans un nouveau dossier. Garde ensemble `Il Cono del Sol.exe`, `Il Cono del Sol.pck` et `voice_runtime`. Ouvre l’exécutable Windows x64. Cette alpha est non signée.
2. Ouvre **Réglages**. L’écoute locale est automatique en partie et pendant ce test. Choisis ton micro, attends le chargement de Vosk puis dis « Effacement ». La jauge doit bouger et le mot doit s’afficher. Les 15 noms sont testables ici, sans déclencher de sort.
3. Choisis **Entraînement**, garde les sorts proposés et entre à Kasumi. Vise le mannequin au milieu de la rue et dis « Effacement » sans cliquer. Garde le viseur sur lui jusqu’au déclenchement. Quand il arrive face à toi, place deux directs au clic gauche ou charge un coup.
4. Appuie sur **R** pour tout recharger. Essaie « Gravité » en visant le ciel, puis un adversaire. Même un tir dans le vide consomme sa recharge. **T** active ou suspend les deux bots. Ils démarrent passifs.

Le nom du jeu et le profil ont changé depuis DICTUM 0.1. Les anciens réglages, dont le micro désactivé, ne sont pas importés. Tous les participants doivent utiliser la v0.2.

## Si un sort ne part pas

- **Jauge vide en parlant**. Dans Windows, autorise le microphone pour les applications de bureau, vérifie le périphérique et le niveau d’entrée. Dans le jeu, essaie le nom précis du micro à la place de « Par défaut ». Un casque évite que les voix des autres soient reprises par ton micro.
- **Signal présent, mot absent**. Calibre en gardant le silence pendant 1,4 s, puis prononce un seul nom et marque une brève pause. Augmente la sensibilité si ta voix est faible. Réduis-la si le bruit ouvre l’écoute en continu. Le calibrage vaut pour le micro de la session en cours.
- **Moteur introuvable**. Vérifie que le jeu est décompressé et que le dossier `voice_runtime` est complet. Il contient le modèle français et le processus de reconnaissance `dictum-voice`. Aucun compte, abonnement ou téléchargement supplémentaire n’est requis.
- **Mot reconnu, aucun dégât**. En partie seuls les quatre sorts équipés et l’ultime sont disponibles. Le jeu indique les recharges, le Silence, les protections ou le résultat du tir. Un nom reconnu ne garantit pas de toucher. La visée est prise au déclenchement.

Les incantations sont traitées sur le PC. Le chat de proximité est indépendant et désactivé par défaut. Pour parler aux autres et bluffer, active le chat avec l’émission et choisis le mode **Maintenir V**. Ta voix n’active alors un sort que si tu maintiens V pendant le mot. **M** coupe l’émission du chat, sans couper les sorts. Pour fermer entièrement le micro, choisis **Clavier seul** et coupe le chat. Le volume et les sourdines individuelles se règlent depuis la pause.

## Lire le combat

Les nombres à droite du viseur correspondent aux PV effectivement retirés, après application des pactes et dans la limite des PV restants. La cause apparaît à côté du montant. En haut, la dernière cible touchée affiche ses PV et son éventuel étourdissement. À gauche, au-dessus de ta vie, apparaissent les dégâts reçus. Chute, choc contre une surface et cube projeté peuvent provoquer des dégâts supplémentaires.

| Incantation | Visée et portée | Dégâts directs hors pacte |
| --- | --- | --- |
| Effacement | Rayon instantané, 16 m. Attire à 1,55 m, étourdit 0,8 s | 0 |
| Paralysie | Rayon instantané, 20 m. Étourdit 0,68 s | 6 |
| Répulsion | Cône, 9 m | 8 à 16 |
| Permutation | Rayon instantané, 23 m. Échange les places | 0 |
| Retour | Sur soi, position et vitesse d’il y a 3 s | 0 |
| Gravité | Projectile à 34 m/s, 22 m | 24 au sol, 13 en l’air |
| Inversion | Projectile à 24 m/s, 20 m | 0, risque de chute |
| Ancrage | Rayon à 18 m ou sur soi sans cible | 0 |
| Silence | Projectile à 43 m/s, 18 m. Bloque les sorts | 0 |
| Ricochet | Renvoie un pouvoir pendant une fenêtre de 2,35 s | Selon le renvoi |
| Duplication | Sur soi, double qui rejoue une trajectoire | 0 |
| Compression | Zone visée à 24 m, rayon de 5 m | 8 |
| Rupture spatiale | Ultime, 3 contractions | 11 + 14 + 24 |
| Singularité | Ultime, aspiration puis expulsion | 36 |
| Boucle temporelle | Ultime, 3 rappels de zone | 3 × 10 |

Les ultimes exigent une jauge pleine. Prononce chaque nom composé d’une traite. Les dégâts de zone dépendent du nombre de vagues qui te touchent. La résistance réduit les étourdissements successifs. Les projectiles peuvent être esquivés ou interceptés. Pour les recharges et contres, voir [le guide de combat](sim/README.md).

## Commandes

| Action | Commande |
| --- | --- |
| Marcher et viser | ZQSD ou WASD dans Réglages, souris |
| Courir, sauter, esquiver | Maj, Espace, E |
| S’accroupir ou glisser en course | Ctrl ou C |
| Coup de poing, 18 à 36 PV sur 2,20 à 2,85 m | Clic gauche, maintenir jusqu’à 0,65 s puis relâcher pour charger |
| Sorts et ultime en mode automatique | Prononcer le nom sans appuyer |
| Incantation manuelle, émission du chat | Maintenir V, M |
| Mode Clavier seul | Rangée 1 à 4 sans Maj, F pour l’ultime |
| Forcer Ancrage sur soi en visant un adversaire | Maintenir le clic droit pendant Ancrage |
| Classement, menu, plein écran | Tab, Échap, F11 |
| Entraînement uniquement | T pour les bots, R pour recharger |

## À plusieurs

L’hôte choisit Créer un salon, entre son pseudo et garde ou change le code privé. Il communique son adresse IP, le code et le port UDP, par défaut 27461. Les autres ouvrent Rejoindre un salon et recopient ces trois éléments. Sur le même PC utilise 127.0.0.1. Sur le réseau local utilise l’adresse locale de l’hôte.

Sur Internet, l’hôte doit être joignable. Il peut être nécessaire d’autoriser le port UDP dans son pare-feu et de le transférer sur son routeur vers son PC. Un NAT partagé peut empêcher cette méthode. Un réseau privé virtuel commun est une autre possibilité. Aucun relais fourni. L’accès depuis des connexions Internet distinctes reste à tester.

Chaque joueur choisit sa tenue, quatre pouvoirs et une ultime. Clique sur une carte numérotée puis sur le pouvoir qui la remplace. Valide en secret. L’hôte lance dès que les 2 à 8 joueurs sont prêts. Une manche dure 6 minutes. Le classement départage les égalités aux éliminations par le plus petit nombre de morts. L’hôte peut rouvrir le salon après la manche. S’il quitte, la connexion prend fin.

Le protocole ENet ne chiffre pas les échanges. L’hôte connaît les kits et relaie le chat activé. Joue avec des personnes de confiance.

Chaque pacte est facultatif. Sacrifice donne 80 PV et +20 % de dégâts. Dernier souffle diminue les dégâts de 10 % et les augmente de 30 % à 35 PV ou moins. Immobile réduit la vitesse de 15 % et raccourcit les recharges classiques de 22 % pour les sorts lancés à l’arrêt au sol.

## Sources et reprise

Ouvre project.godot dans Godot 4.7.2 stable, attends l’import puis appuie sur F5. Pour la reconnaissance dans l’éditeur, définis DICTUM_VOICE_DIR sur le dossier voice_runtime décompressé de l’archive Windows. La solution de développement Python est documentée dans voice/README.md. Les réglages sont conservés dans user://il_cono_del_sol.cfg. Les exports utilisent export_presets.cfg.

La carte, les personnages, les effets 3D, les pictogrammes et les sons de combat sont produits par le code du jeu. L’illustration d’accueil originale a été générée avec ImageGen. Les polices sont Open Sans et un sous-ensemble de Noto Sans CJK. Les licences du moteur et des polices figurent dans art/ ou Licences/ dans le paquet. Les mentions de Vosk et de ses dépendances accompagnent l’auxiliaire vocal.

Consulte [les essais de cette version](TESTS.md), [le suivi](SUIVI.md) et [l’architecture](INTERFACES.md).
