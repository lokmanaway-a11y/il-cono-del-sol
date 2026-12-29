# Il Cono del Sol · Aperçu 0.3.7 · Windows x64

[Télécharger la version hôte Windows x64 au format ZIP](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/windows-alpha-0.3.7/Il-Cono-del-Sol-037.zip)

## Jouer dans Chrome sur ordinateur

**Invités** — Ouvre le lien privé envoyé par ton ami, avec la partie `#salon=` à la fin. Le navigateur charge environ 17 Mo et rejoint directement son salon avec un pseudo temporaire. Aucun ZIP ni programme à installer. Choisis tes pouvoirs, valide ta sélection et clique dans la carte au début de la manche pour capturer la souris. Utilise Échap pour la libérer.

**Commandes Web** — ZQSD ou WASD selon la langue du navigateur, Maj pour courir, Espace pour sauter, clic gauche pour le poing, touches physiques 1 à 4 pour les pouvoirs et F pour l’ultime. Le clavier reste utilisable même en mode vocal. Le réglage du clavier se trouve dans Réglages.

**Hôte** — Extrais une fois le ZIP complet sur ton PC et ouvre **Il Cono del Sol.exe**. Garde le .pck, les DLL, serveur-web.exe et les dossiers web et voice_runtime à côté du jeu. Aucun installateur. Le jeu ouvre et ferme le serveur Web avec le salon. Choisis **Créer un salon → Cloudflare → Ouvrir le salon → Copier l’invitation**. Partage ce lien uniquement avec tes amis. Garde la partie ouverte pendant la session. Si tu recrées le salon, renvoie le nouveau lien.

Le mode Internet est expérimental. La reconnaissance vocale dans Chrome est facultative et le navigateur peut transmettre l’audio à son fournisseur. Les réglages de Chrome contrôlent les autorisations du micro. Les effets des extensions natives utilisent les solutions de repli du jeu ou sont désactivés dans le navigateur. Chrome sur ordinateur avec WebGL 2 est la cible.

## Nouveautés de la 0.3.4

Salons Internet par Cloudflare Quick Tunnel, correction de la synchronisation via relais UDP et redémarrage du moteur vocal. Si Kroko FR s’arrête, ouvre Réglages et clique sur Relancer la reconnaissance. La jauge du micro peut bouger même si le moteur est arrêté.

## Nouveautés de la 0.3.3

Les quatre personnages tirent le bandana sur le côté ou vers le bas quand ils incantent. Le geste accompagne le lancement, sans délai de simulation. Le poing chargé pivote autour de la ceinture pendant le sprint. Pendant la course murale, les jambes prennent appui en alternance. Gravité a un projectile et des traînées plus épais, avec les mêmes dégâts et la même collision.

**F8** coupe ou réactive la musique. Le choix est mémorisé. Le niveau diminue en jeu et à la détection de voix. Les bruits de course, sauts, glissades, tissus et impacts sont localisés en 3D. Voir [les crédits audio](art/audio/CREDITS.md).

## Première partie sur Windows

1. Extrais le ZIP dans un dossier neuf et ouvre **Il Cono del Sol.exe**.
2. Choisis **Entraînement**, puis **Entrer à Kasumi**. En mode automatique, regarde le mannequin et dis **Répulsion**. Il perd des PV et recule. La jauge près des PV donne le niveau du micro. Les cinq icônes au centre indiquent tes délais.
3. **R** recharge les pouvoirs en solo. Dis **Effacement** pour attirer le mannequin et enchaîne deux directs au clic gauche. Maintiens le clic 0,65 s pour armer le poing puis relâche. **T** active les bots.
4. Essaie **Sphère de l’espace infini** en une seule phrase. Un avertissement de 1,05 s précède l’aspiration puis l’expulsion. En entraînement, les quinze noms sont disponibles à la voix quelle que soit ta sélection. Les ultimes partagent une jauge.

## Micro et voix

Sur Windows, le ZIP léger récupère une fois le modèle français de 70 Mo depuis GitHub quand la reconnaissance est activée. Le jeu vérifie son empreinte avant de le conserver dans le profil. Le ZIP complet éventuel inclut déjà ce modèle. La reconnaissance locale utilise Kroko FR avec Sherpa-ONNX. Aucun exemple à enregistrer, compte ou abonnement. Le mode automatique est activé pour un profil neuf. Les anciens profils en mode « Maintenir V » passent une fois en automatique. Tu peux réactiver le mode manuel dans les réglages. Le choix « Clavier seul » reste conservé. Le périphérique sélectionné est conservé.

Dans **Réglages**, tu peux changer de périphérique, ajuster la sensibilité, calibrer le bruit de fond et voir les mots transcrits. L’écran de test ne lance aucun sort. Si la jauge reste vide, vérifie l’accès Windows au micro pour les applications de bureau. Un dossier voice_runtime de la version 0.3 ne contient pas le nouveau moteur.

Le chat de proximité est indépendant et désactivé par défaut. En mode automatique, un nom de sort isolé dit en conversation peut déclencher le sort. Pour bluffer, active le chat avec le mode « Tenir V » et parle sans V. Seule ta propre entrée micro sert au déclenchement.

## Parcours et brèches

- Le long d’une façade, saute et maintiens **Espace** avec la direction de course. En diagonale vers le mur, tu cours le long de la façade. L’appui dure jusqu’à 0,96 s. Relâche et réappuie rapidement pour rebondir.
- Face à la façade, maintiens **avance + Espace** pour grimper jusqu’à 3 m et saisir un rebord à portée. Le sol rétablit l’appui.
- Les **quatre cloisons jaunes fissurées** se percent au centre avec un poing chargé ou Répulsion. Deux ouvrent un raccourci à travers la supérette et deux se trouvent au parking. Rupture spatiale et Sphère de l’espace infini les brisent aussi. Le reste des immeubles conserve sa structure.
- Les douze caisses, deux ballons et deux fûts sont physiques. Un projectile improvisé peut blesser un rival.
- **G** lance le parcours de la supérette en solo. **B** change la caméra. **F3** au titre ouvre les 27 animations fournies. Flèches pour naviguer, Espace pour suspendre la lecture.

## Lire le combat

Les nombres à droite du viseur correspondent aux PV effectivement retirés, après application des pactes et dans la limite des PV restants. La cause apparaît à côté du montant. En haut, la dernière cible touchée affiche ses PV et son éventuel étourdissement. À gauche, au-dessus de ta vie, apparaissent les dégâts reçus. Chute, choc contre une surface et cube projeté peuvent provoquer des dégâts supplémentaires.

| Incantation | Visée et portée | Dégâts directs hors pacte |
| --- | --- | --- |
| Effacement | Rayon instantané, 16 m. Attire à 1,55 m, étourdit 0,8 s | 0 |
| Paralysie | Rayon instantané, 20 m. Étourdit 0,68 s | 6 |
| Répulsion | Cône, 9 m | 8 à 16 |
| Permutation | Rayon instantané, 23 m. Échange les places | 0 |
| Retour | Sur soi, 3 s de trajectoire rejouées en 0,75 s | 0 |
| Gravité | Projectile à 34 m/s, 22 m | 24 à 50 à l’atterrissage |
| Inversion | Projectile à 24 m/s, 20 m | 0, risque de chute |
| Ancrage | Rayon à 18 m ou sur soi sans cible | 0 |
| Silence | Projectile à 43 m/s, 18 m. Bloque les sorts | 0 |
| Ricochet | Renvoie un pouvoir pendant une fenêtre de 2,35 s | Selon le renvoi |
| Duplication | Sur soi, double qui rejoue une trajectoire | 0 |
| Compression | Zone visée à 24 m, rayon de 5 m | 8 |
| Rupture spatiale | Ultime, 3 contractions | 11 + 14 + 24 |
| Sphère de l’espace infini | Ultime, aspiration puis expulsion | 36 |
| Boucle temporelle | Ultime, 3 rappels de zone | 3 × 10 |

Les ultimes exigent une jauge pleine. Prononce chaque nom composé d’une traite. Les dégâts de zone dépendent du nombre de vagues qui te touchent. La résistance réduit les étourdissements successifs. Les projectiles peuvent être esquivés ou interceptés. Pour les recharges et contres, voir [le guide de combat](sim/README.md).

## Commandes

| Action | Commande |
| --- | --- |
| Marcher et viser | ZQSD ou WASD dans Réglages, souris |
| Courir, sauter, esquiver | Maj, Espace, E |
| Grimper, changer de caméra | Avancer + maintenir Espace, B |
| S’accroupir ou glisser en course | Ctrl ou C |
| Coup de poing, 18 à 36 PV sur 2,20 à 2,85 m | Clic gauche, maintenir jusqu’à 0,65 s puis relâcher pour charger |
| Sorts et ultime en mode automatique | Prononcer le nom sans appuyer |
| Incantation manuelle, émission du chat | Maintenir V, M |
| Mode Clavier seul | Rangée 1 à 4 sans Maj, F pour l’ultime |
| Forcer Ancrage sur soi en visant un adversaire | Maintenir le clic droit pendant Ancrage |
| Classement, menu, plein écran | Tab, Échap, F11 |
| Entraînement uniquement | G pour le parcours, T pour les bots, R pour recharger |

## À plusieurs

L’hôte utilise la 0.3.7 et les invités reçoivent automatiquement son client Web.

### Internet · Cloudflare (expérimental)

1. L’hôte choisit **Créer un salon → Cloudflare → Ouvrir le salon**. Le jeu Windows télécharge la première fois [cloudflared 2026.12.2](https://github.com/cloudflare/cloudflared/releases/tag/2026.12.2) depuis GitHub (56 Mo, licence Apache 2.0) et vérifie son SHA-256 avant lancement.
2. Attends **Copier l’invitation**. Envoie ce lien privé à tes amis. Garde le jeu ouvert.
3. Chaque invité ouvre le lien sur Chrome. Les joueurs ayant déjà le client Windows 0.3.7 peuvent aussi utiliser **Rejoindre un salon → Coller et rejoindre**.
4. Si le tunnel échoue, clique sur Réessayer. Vérifie que le PC hôte peut joindre GitHub, api.trycloudflare.com et le réseau de Cloudflare en TCP sortant sur 7844. Un fichier de configuration cloudflared préexistant peut empêcher les Quick Tunnels.

Lien temporaire renouvelé à chaque ouverture. Sans compte ni abonnement, sous les [conditions Cloudflare](https://www.cloudflare.com/website-terms/), sans garantie de disponibilité. Le service termine le chiffrement TLS et relaie le trafic, y compris le chat si activé. La reconnaissance des sorts sur Windows reste locale. Le tunnel s’arrête à la fermeture normale du salon. Le mode Internet reste à valider sur deux connexions distantes.

### Direct UDP

L’hôte choisit Créer un salon → Direct UDP, entre son pseudo et garde ou change le code privé. Il communique son adresse IP, le code et le port UDP, par défaut 27461. Les autres ouvrent Rejoindre un salon et recopient ces trois éléments. Sur le même PC utilise 127.0.0.1. Sur le réseau local utilise l’adresse locale de l’hôte.

En UDP sur Internet, l’hôte doit être joignable. Il peut être nécessaire d’autoriser le port UDP dans son pare-feu et de le transférer sur son routeur vers son PC. Un NAT partagé peut empêcher cette méthode. Un réseau privé virtuel commun est une autre possibilité. L’accès depuis des connexions Internet distinctes reste à tester.

Chaque joueur choisit sa tenue, quatre pouvoirs et une ultime. Clique sur une carte numérotée puis sur le pouvoir qui la remplace. Valide en secret. L’hôte lance dès que les 2 à 8 joueurs sont prêts. Une manche dure 6 minutes. Le classement départage les égalités aux éliminations par le plus petit nombre de morts. L’hôte peut rouvrir le salon après la manche. S’il quitte, la connexion prend fin.

Le protocole ENet ne chiffre pas les échanges. L’hôte connaît les kits et relaie le chat activé. Joue avec des personnes de confiance.

Chaque pacte est facultatif. Sacrifice donne 80 PV et +20 % de dégâts. Dernier souffle diminue les dégâts de 10 % et les augmente de 30 % à 35 PV ou moins. Immobile réduit la vitesse de 15 % et raccourcit les recharges classiques de 22 % pour les sorts lancés à l’arrêt au sol.

## Sources et reprise

Utilise Godot 4.7.2 stable et le rendu GL Compatibility. Le moteur de physique Jolt est intégré à Godot. L’archive source légère inclut les scènes, scripts, animations et effets compilés. Pour retrouver les trois extensions sur Windows ou Linux x86-64, lance depuis la racine du dossier source les commandes suivantes. Le premier script télécharge les versions officielles et vérifie leur empreinte.

~~~sh
python tools/extensions.py
godot --headless --import
godot --editor
~~~

Appuie sur F5. Pour le micro dans l’éditeur, définis DICTUM_VOICE_DIR sur le dossier voice_runtime du paquet Windows ou suis [la construction native](native/README.md). Les réglages sont conservés dans user://apercu_parkour.cfg. Pour mettre à jour les données du jeu, exécute `godot --headless --export-pack Windows "../builds/v037/windows/Il Cono del Sol.pck"`. Le modèle Godot Windows x64 4.7.2 déjà compilé sert d’EXE. Place à côté les DLL et le dossier vocal. Avec les modèles Web sans threads et Go 1.23 ou ultérieur, lance `bash tools/build_web.sh` puis `bash tools/build_portal.sh`. Construis l’archive avec `python3 tools/portable.py` ou ajoute `--full` pour y placer le modèle vocal.

Terrain3D 1.1.0 sert à produire le relief du Fuji dans tools/fuji_bake.gd. Le maillage préconstruit évite de calculer le terrain lointain en partie. Voxel Tools 1.7x fabrique les cloisons destructibles et EffekseerForGodot4 1.80.7 les particules des impacts. Les bibliothèques et leurs licences sont fournies avec la version Windows. Voir [Effekseer](art/effekseer/README.md) et [composants vocaux](voice/LICENCES.md).

La ville, les personnages, les effets 3D, les pictogrammes et les couches sonores synthétisées en jeu sont originaux. L’illustration d’accueil a été générée avec ImageGen. Les polices sont Open Sans et un sous-ensemble de Noto Sans CJK. Les licences du moteur et des polices figurent dans art/ et dans Licences/ du paquet.

Les 27 animations sont adaptées des Universal Animation Library 1 et 2 de Quaternius, fournies dans Course_Parkour.zip sous licence CC0 1.0. Le jeu utilise la bibliothèque Godot déjà convertie `art/parkour.res`. L’archive d’origine est facultative. Pour reconstruire la bibliothèque à partir de cette archive, lance `godot --headless -s tools/import_parkour.gd -- /chemin/Course_Parkour.zip`. Les sources des modèles et le jeu n’en dépendent plus au lancement. Voir `art/Quaternius.txt`.

Consulte [les essais de cette version](TESTS.md), [le suivi](SUIVI.md) et [l’architecture](INTERFACES.md).
