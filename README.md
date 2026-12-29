# Il Cono del Sol · Aperçu 0.3.6 · Windows x64

[Télécharger le jeu Windows x64 au format ZIP](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/windows-alpha-0.3.6/Il-Cono-del-Sol-036.zip)

Extrais le ZIP dans un dossier accessible en écriture. Lance **Il Cono del Sol.exe**. Au premier lancement, il crée le dossier Kasumi-0.3.6 à côté de lui. Conserve ce dossier pour les lancements suivants. La reconnaissance vocale hors ligne est incluse.

## Nouveautés de la 0.3.6

Une invitation permet de télécharger le ZIP dans Chrome et de rejoindre le salon dans le jeu Windows. Le code est inclus dans la partie du lien après #salon=. Partage uniquement avec tes invités. Le jeu lit le presse-papiers lorsque tu cliques sur Coller et rejoindre.

## Nouveautés de la 0.3.5

Installez la 0.3.5 des deux côtés et recréez le salon. Les anciens liens de la 0.3.4 ne sont pas compatibles. Le jeu utilise le client officiel cloudflared sur les deux PC. Après un échec réseau, il tente jusqu’à quatre connexions avant de revenir au formulaire avec le lien, le pseudo et le code déjà saisis.

## Nouveautés de la 0.3.4

Salons Internet par Cloudflare Quick Tunnel, correction de la synchronisation via relais UDP et redémarrage du moteur vocal. Si Kroko FR s’arrête, ouvre Réglages et clique sur Relancer la reconnaissance. La jauge du micro peut bouger même si le moteur est arrêté.

## Nouveautés de la 0.3.3

Les quatre personnages tirent le bandana sur le côté ou vers le bas quand ils incantent. Le geste accompagne le lancement, sans délai de simulation. Le poing chargé pivote autour de la ceinture pendant le sprint. Pendant la course murale, les jambes prennent appui en alternance. Gravité a un projectile et des traînées plus épais, avec les mêmes dégâts et la même collision.

**F8** coupe ou réactive la musique. Le choix est mémorisé. Le niveau diminue en jeu et à la détection de voix. Les bruits de course, sauts, glissades, tissus et impacts sont localisés en 3D. Voir [les crédits audio](art/audio/CREDITS.md).

## Première partie

1. Extrais le ZIP dans un dossier neuf et ouvre **Il Cono del Sol.exe**.
2. Choisis **Entraînement**, puis **Entrer à Kasumi**. En mode automatique, regarde le mannequin et dis **Répulsion**. Il perd des PV et recule. La jauge près des PV donne le niveau du micro. Les cinq icônes au centre indiquent tes délais.
3. **R** recharge les pouvoirs en solo. Dis **Effacement** pour attirer le mannequin et enchaîne deux directs au clic gauche. Maintiens le clic 0,65 s pour armer le poing puis relâche. **T** active les bots.
4. Essaie **Sphère de l’espace infini** en une seule phrase. Un avertissement de 1,05 s précède l’aspiration puis l’expulsion. En entraînement, les quinze noms sont disponibles à la voix quelle que soit ta sélection. Les ultimes partagent une jauge.

## Micro et voix

La reconnaissance locale utilise Kroko FR avec Sherpa-ONNX. Aucun exemple à enregistrer, compte ou abonnement. Le mode automatique est activé pour un profil neuf. Les anciens profils en mode « Maintenir V » passent une fois en automatique. Tu peux réactiver le mode manuel dans les réglages. Le choix « Clavier seul » reste conservé. Le périphérique sélectionné est conservé.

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

Utilisez tous la 0.3.6.

### Internet · Cloudflare (expérimental)

1. L’hôte choisit **Créer un salon → Cloudflare → Ouvrir le salon**. Le jeu Windows télécharge la première fois [cloudflared 2026.12.2](https://github.com/cloudflare/cloudflared/releases/tag/2026.12.2) depuis GitHub (56 Mo, licence Apache 2.0) et vérifie son SHA-256 avant lancement.
2. Attends **Copier l’invitation**. Envoie ce lien privé à tes amis. Garde le jeu ouvert.
3. Chaque invité ouvre le lien dans Chrome pour obtenir le ZIP si nécessaire. Ensuite, il copie le lien original complet, lance le jeu, entre son pseudo dans **Rejoindre un salon** et clique sur **Coller et rejoindre**. Le port est ignoré. Comme chez l’hôte, cloudflared se télécharge automatiquement au premier usage si nécessaire (56 Mo). Autorise la sortie HTTPS sur le port 443.
4. Si le tunnel échoue, clique sur Réessayer. Vérifie que le PC hôte peut joindre GitHub, api.trycloudflare.com et le réseau de Cloudflare en TCP sortant sur 7844. Un fichier de configuration cloudflared préexistant peut empêcher les Quick Tunnels.

Lien temporaire renouvelé à chaque ouverture. Sans compte ni abonnement, sous les [conditions Cloudflare](https://www.cloudflare.com/website-terms/), sans garantie de disponibilité. Le service termine le chiffrement TLS et relaie le trafic, y compris le chat si activé. La reconnaissance des sorts reste locale. Le tunnel s’arrête à la fermeture normale du salon. Le mode Internet reste à valider sur deux connexions distantes.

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

Appuie sur F5. Pour le micro dans l’éditeur, définis DICTUM_VOICE_DIR sur le dossier voice_runtime du paquet Windows ou suis [la construction native](native/README.md). Les réglages sont conservés dans user://apercu_parkour.cfg. Pour exporter Windows avec les modèles d’export installés, exécute `godot --headless --export-release Windows "../Il Cono del Sol.exe"` et place le dossier vocal à côté.

Terrain3D 1.1.0 sert à produire le relief du Fuji dans tools/fuji_bake.gd. Le maillage préconstruit évite de calculer le terrain lointain en partie. Voxel Tools 1.7x fabrique les cloisons destructibles et EffekseerForGodot4 1.80.7 les particules des impacts. Les bibliothèques et leurs licences sont fournies avec la version Windows. Voir [Effekseer](art/effekseer/README.md) et [composants vocaux](voice/LICENCES.md).

La ville, les personnages, les effets 3D, les pictogrammes et les couches sonores synthétisées en jeu sont originaux. L’illustration d’accueil a été générée avec ImageGen. Les polices sont Open Sans et un sous-ensemble de Noto Sans CJK. Les licences du moteur et des polices figurent dans art/ et dans Licences/ du paquet.

Les 27 animations sont adaptées des Universal Animation Library 1 et 2 de Quaternius, fournies dans Course_Parkour.zip sous licence CC0 1.0. Le jeu utilise la bibliothèque Godot déjà convertie `art/parkour.res`. L’archive d’origine est facultative. Pour reconstruire la bibliothèque à partir de cette archive, lance `godot --headless -s tools/import_parkour.gd -- /chemin/Course_Parkour.zip`. Les sources des modèles et le jeu n’en dépendent plus au lancement. Voir `art/Quaternius.txt`.

Consulte [les essais de cette version](TESTS.md), [le suivi](SUIVI.md) et [l’architecture](INTERFACES.md).
