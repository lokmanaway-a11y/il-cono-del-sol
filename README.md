# Il Cono del Sol · Aperçu 0.3.20 · Windows et Linux x64

[Télécharger pour Windows](https://github.com/lokmanaway-a11y/il-cono-del-sol/releases/download/v0.3.20/Il-Cono-del-Sol-0320.zip) · [Télécharger pour Linux](https://github.com/lokmanaway-a11y/il-cono-del-sol/releases/download/v0.3.20/Il-Cono-del-Sol-0320-Linux.zip) · [Vidéo de combat](preuves/0319/Combat.mp4) · [Quatre postures](preuves/0319/postures-repos.jpg) · [Tests et mesures](preuves/0320/README.md) · [Mesures vocales](preuves/0320/Voix.md)

Extrais tout le ZIP dans un **nouveau dossier**. Ouvre **Il Cono del Sol.exe** sous Windows ou exécute **./Lancer.sh** sous Linux. Si ton extracteur a perdu les droits d’exécution, utilise **sh Lancer.sh**. Garde le PCK, les bibliothèques et le répertoire voice_runtime à côté du jeu. Rendu OpenGL 3, sans Vulkan obligatoire. Solo hors ligne. Tous les membres du salon doivent utiliser la 0.3.20.

## Changements de la 0.3.20

- **Salon privé** — Le jeu prépare le tunnel pendant le chargement. Attends que **Copier le lien** apparaisse. Le jeu vérifie la connexion au salon en passant par Cloudflare avant de proposer le lien.
- **Incantations** — Dis « Teusk » même brièvement. Pour Répulsion céleste, prononce « Shinra Tensei » en entier ou utilise « Répulsion céleste ».
- **Combat** — Le Rasengan inflige 48 PV au lieu de 72. Le son de contact du coup de poing baisse de 5 dB. Le jeu prépare les sons courts et la géométrie des tirs de Tusk avant de combattre.

## Deux techniques normales

- **Rasengan**. Une sphère bleue tourbillonne au-dessus de ta paume pendant 5 s. Clique une fois pour frapper immédiatement, même sans charge. Portée de 2,85 m, 48 PV au contact et projection à 24 m/s. Un choc au mur peut immobiliser la cible pendant 1 s. Le mur et la chute consécutive n’ajoutent aucun dégât. Le coup est consommé même à vide. Recharge de 16 s dès l’armement.
- **Tusk** se prononce « Teusk ». La main présente cinq ongles en rotation pendant 8 s. Tire au clic gauche, une pointe à la fois, jusqu’à 30 m. Chaque projectile parcourt 38 m/s et inflige 11 PV. Intervalle de 0,20 s, recharge de 12 s dès l’activation.
- Arme une seule technique à la fois. Passer de l’une à l’autre abandonne les charges restantes. Les recharges continuent. Si tu tenais déjà le bouton, relâche-le et clique à nouveau.

## Combat, son et commandes

Les quatre personnages respirent à l’arrêt. Leurs bras restent légèrement allongés et leurs coudes souples. Ces poses sont purement visuelles. Les directs transfèrent le poids vers la jambe avant et laissent un trait qui déforme brièvement l’image près du gant. Les tirs tiennent compte de la caméra à l’épaule, de la visée au clic droit et de la position accroupie. Le viseur reste libre.

Dans **Réglages**, sélectionne **Touche d’incantation**, puis presse une touche, la molette ou un bouton latéral de la souris. Échap annule. V reste la touche initiale. En mode manuel, maintiens la touche pour parler et relâche après la dernière syllabe. Le chat de proximité reste distinct. Évite de choisir une commande de mouvement déjà utilisée.

La musique de fond, les danses et les effets ont chacun un volume sauvegardé. Les valeurs initiales sont de 65 %, 25 % et 80 %. F8 coupe ou réactive la musique et les danses. La nouvelle ambiance instrumentale dure six minutes. Les coups au contact, la Paume et l’Astre reprennent les sons fournis. Rika perd son flash d’impact et son attaque sonore métallique. Les cinq autres ultimes gardent leurs images d’impact désactivables.

Les matériaux du décor, les vêtements et les ombres de contact ont été retravaillés. Une partie des effets est dessinée pendant la préparation de Kasumi pour limiter les à-coups lors de leur première apparition.

## Historique

## Aperçu 0.3.18

**Neuf danses en jeu** · À l’arrêt, maintiens **H**, pointe la silhouette avec la souris puis relâche. Une pression brève sur **H** rejoue la dernière danse ou l’arrête. **Échap** annule le choix. **Tab + 1 à 9** lance directement une danse. **B** passe à la caméra à l’épaule et **F8** coupe ou réactive la musique. Le déplacement et les actions de combat ont priorité. Les autres joueurs voient la danse et entendent sa musique en proximité. [Voir les neuf poses](preuves/0318/Danses.jpg).

**Naissance de l’astre divin** · Dis son nom français ou « Chibaku Tensei ». Le lanceur joint les mains, le noyau noir entraîne sa cible vers le haut et les roches forment une coque qui se comprime puis éclate. La montée atteint 8 m en 1,4 s si le plafond le permet. L’explosion survient à 2,4 s. [Sélection](preuves/0318/Astre-selection.jpg) · [Geste](preuves/0318/Geste.jpg).

Chaque ultime a son propre son et une brève image contrastée à l’impact. Désactive **Images d’impact** dans les options pour éviter ces flashs. Le système de pactes a été retiré.

**Barrage** se lance dès la première transcription complète acceptée. Si le moteur écrit « Parage », « Par âge », « La rage » ou « À l’âge », le jeu comprend aussi Barrage. La sélection, le délai entre deux ordres identiques et la recharge du sort restent les mêmes. En automatique, ces expressions prononcées seules peuvent donc lancer le sort pendant une conversation.

Pour un lancer rapide, ouvre les options et choisis **Maintenir V** pour les incantations. Enfonce V avant de parler, finis la dernière syllabe et relâche aussitôt. Le moteur peut préparer sa réponse pendant que la touche est enfoncée. Une reprise de parole annule cette première lecture. Ce réglage reste indépendant du chat de proximité.

**Extrais le ZIP entier dans un nouveau dossier**, puis lance **Il Cono del Sol.exe**. Le modèle français est fourni. Tu peux conserver le mode automatique.

## Aperçu 0.3.17

**Répulsion céleste** garde son nom dans la sélection et en partie. Sa fiche indique les deux incantations, « Répulsion céleste » et « Shinra Tensei ». Tu peux alterner entre elles, elles partagent les mêmes 13 secondes de recharge. « Répulsion » seule reste le sort en cône.

Sur l’écran des incantations, choisis **Voix / Auto** pour lancer tes sorts sans touche. Laisse la détection terminer une formule avant d’en dire une autre. Le jeu commence à décoder pendant la fin de la phrase et annule ce premier résultat si tu reprends la parole. Un signal très faible est amplifié localement. En cas de doute sur un mot, une seconde écoute peut confirmer la formule.

**Extrais tout le ZIP dans un nouveau dossier.** Cette mise à jour remplace aussi le moteur de reconnaissance dans `voice_runtime`. Le jeu fonctionne hors ligne en entraînement, sans profil de prononciation.

## Aperçu 0.3.16

**Répulsion céleste** se trouve dans la rangée **Dégâts et renvoi**, à côté de Répulsion. Équipe-la dans l’un des quatre emplacements classiques. Dis « Répulsion céleste » ou « Shinra Tensei ». Les deux noms utilisent la même recharge de 13 s. Tu peux aussi garder **Répulsion** qui a sa propre recharge de 5,2 s.

Le geste des deux paumes déclenche une onde qui parcourt 15 m en une demi-seconde, y compris derrière toi. Elle frappe une fois, depuis le point où tu as lancé le sort. Une façade te protège, tout comme Ancrage contre la projection. Avec les deux Répulsions, projeter un ennemi contre un mur le plaque 1 s, ou 0,34 s s’il résiste déjà aux immobilisations. Les dégâts de collision s’ajoutent une seule fois.

L’affichage de l’invité suit désormais les déplacements entre deux pas de simulation. Les corrections de position et le mouvement des adversaires sont plus progressifs. Le moteur vocal relit certaines prises ambiguës, notamment pour Rika, Ricochet et Paume. [Consulter les essais, y compris les ratés](preuves/0316/Voix.md).

## Aperçu 0.3.15

**Paume des mille mains** fait résonner un gong à la fermeture des mains. [Écouter le résultat dans la vidéo](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/main/preuves/0315/Changements.mp4#t=15).

L’hôte choisit le mode en haut du salon, puis clique sur **Réapparition** pour basculer en **Vie unique**. Tous les joueurs doivent être sur la même version. Le changement de règles ou de camp annule l’état prêt.

| Salon | Réapparition | Vie unique |
|---|---|---|
| Mêlée | Le plus de K.-O. en six minutes | Dernier survivant, trois manches gagnées sur cinq maximum |
| Match par équipes | Le camp avec le plus de K.-O. en six minutes | Dernier camp en vie, deux manches gagnées sur trois maximum |

**Soleil et Lune** forment les deux équipes. Le bouton **Changer de camp** permet aux amis d’échanger leurs places avant la partie. Chaque équipe doit avoir au moins un humain et les effectifs humains peuvent différer d’une personne. Avec les IA, chaque camp reçoit un combattant de plus. Le symbole au-dessus d’un allié rappelle ton camp. Les attaques, les entraves et les invocations épargnent les coéquipiers.

**Éclipse** se déclenche en Vie unique. Chaque manche dure au plus 1 min 45 s. Suis la flèche vers le centre. La limite lumineuse se resserre après huit secondes et traverse les toits. À l’extérieur, les dégâts augmentent toutes les demi-secondes. Les quatre dernières secondes ne laissent plus d’abri. Une fois éliminé, observe les survivants avec **Espace**, uniquement les alliés si tu joues en équipe. **Tab** affiche le classement. Les K.-O. s’accumulent, seules les manches gagnées décident de la victoire. Des éliminations simultanées peuvent donner une manche nulle. À la limite de manches, le meilleur total gagne. Une égalité reste possible.

**Rika aide-moi** remplace l’ancien appel. Chaque griffe inflige 5 PV, soit 90 PV si les 18 frappes touchent. En mode **Clavier seul**, appuie sur **F**. En entraînement, **R** remplit la jauge. La reconnaissance reste sur ton PC et vérifie une seconde fois les appels ambigus. [Voir les mots et les confusions relevées](preuves/0315/Voix.md).

**Sphère de l’espace infini** possède un noyau noir en volume. Le décor se courbe et tremble autour de lui. Si tu vises la chaussée, le noyau flotte au-dessus. Le réglage **Secousses et déformation** à zéro neutralise la réfraction. La ville et les personnages sont préparés dès l’ouverture du jeu pour réduire l’attente après validation.

## Aperçu 0.3.14

- Le personnage enfile sa bague, coude baissé. Après 0,65 s, Rika apparaît dans son dos et le suit pendant 6 secondes. Elle frappe par rafales de trois, jusqu’à 18 coups. Le troisième a un son plus grave. Ses griffes laissent des traînées violettes.
- **Rika choisit l’adversaire visible le plus proche du lanceur à 5 m ou moins.** Elle peut changer de cible entre deux griffures, même si l’ancienne cible reste à portée. Pour la contrer, éloigne-toi du lanceur ou passe derrière un mur. Elle disparaît si son maître est éliminé.
- **Paume des mille mains** soulève le combattant, bras ouverts et paumes vers le ciel. **Sphère de l’espace infini** place deux doigts près du visage et l’autre main sur le col.
- Les coups chargés, les impacts de sorts et les impulsions de parkour ont de nouveaux sons. Les impacts prioritaires gardent des places dans le mix pendant les combats chargés.
- **En ligne**, les positions des joueurs passent à 60 envois par seconde. Le nouveau réglage **Liaison directe** est facultatif. Le lien du salon reste le même.

## Aperçu 0.3.13

- **Salon privé** — Choisis Rei, Sora, Kai ou Mika. Chaque combattant fait une entrée différente. Clique sur **Valider**, vérifie tes cinq techniques dans le salon, puis clique sur **Je suis prêt**. Un autre clic annule ton état prêt. Les autres joueurs voient ta tenue, tes sorts restent privés. Si plusieurs personnes jouent le même personnage, elles reçoivent des tenues de couleurs distinctes pour la manche.
- **Voix** — Lance le kunai avec X puis dis « iraye chine » ou « Téléportation ». Pour Paume des mille mains, tu peux aussi dire « Frappe divine ». Prononce une seule formule à la fois.
- **Combat** — Direct et croisé alternent. La cible réagit au niveau de la tête, du torse, des épaules ou du ventre selon le coup. Les projectiles ont plus de largeur. Paume frappe l’adversaire visible le plus proche du point visé dans un rayon de 2,65 m. Barrage tolère un écart de visée momentané.
- **En ligne** — Le décompte de trois secondes fait surgir les joueurs du sol par un portail. Tu peux te déplacer dès « GO ! ». La latence aller-retour apparaît chez l’invité. Le jeu transmet les changements de commande dès le pas de simulation et ajuste le délai d’affichage des adversaires aux variations du réseau.

## Aperçu 0.3.12

- Choisis **Barrage** dans la rangée des dégâts. Dis « Barrage » ou utilise la touche de son emplacement en mode clavier. Une copie translucide 40 % plus grande frappe à ta place. Son cri suit la rafale en 3D. Le premier coup bloque les déplacements et le treizième projette. Les 13 coups infligent 48 PV au total. Après la prise, tu disposes de 120 ms pour recentrer si tu sors de la marge de 38 cm. Un mur ou une sortie de portée libère la cible. Recharge de 9 secondes.
- Le passage derrière le terrain de basket est dégagé et la grille de 1,40 m se franchit en un saut. Les bandeaux en façade sont encastrés. Les grandes enseignes ont toujours une collision.
- Lancement et préparation de Kasumi ont une barre de progression. Le jeu utilise le rendu OpenGL et précalcule le décor et plusieurs effets. Le modèle vocal tinyASR est inclus pour fonctionner sans connexion.
- Paume des mille mains produit un claquement au contact des paumes. Barrage alterne trois impacts. Les changements de son concernent aussi Inversion, Ancrage et Duplication.

## Nouveautés de la 0.3.11

- Choisis Rei, Sora, Kai ou Mika avec les flèches de l’écran des incantations. Chacun utilise les 56 os de son GLB d’origine.
- Le menu anime la tenue active lors du choix d’un mode. Les écrans restent utilisables. Le réglage **Secousses et déformation** à zéro remplace les transitions rapides par un bref fondu et stabilise la caméra.
- Les traces de semelles suivent la course, la glissade, l’impulsion aérienne et les appuis au mur. Les sauts, les ruées et les réceptions font varier brièvement le champ de vision. Le viseur reste centré.
- La Sphère attire les adversaires et les objets visibles à 6,5 m du centre pendant 1,22 s, puis les expulse. Un mur ou Ancrage peuvent contrer le déplacement.

## Jouer à plusieurs

Utilisez la 0.3.20 chez l’hôte et les invités. Le protocole reste en version 14. Utilisez la même mise à jour pour jouer avec les mêmes dégâts. Extrais le ZIP entier dans un nouveau dossier et ouvre **Il Cono del Sol.exe** sous Windows ou **Lancer.sh** sous Linux. Laisse les fichiers voisins en place. Le programme utilise le moteur Godot déjà compilé et charge les données du jeu depuis le PCK.

1. L’hôte choisit **Créer un salon → Cloudflare → Ouvrir le salon**. Le jeu Windows commence à préparer le lien dès le lancement. Si le port local 7777 est déjà occupé, ferme l’autre salon.
2. Attends **Copier le lien** et envoie-le en privé. Toute personne en possession du lien peut demander à entrer tant que le salon est ouvert.
3. Chaque invité lance son jeu et choisit **Rejoindre un salon → Coller et rejoindre**. Le lien complet, le domaine ou le nom seul avec ses tirets sont acceptés. Aucun compte, code ni numéro de port à saisir. Le lien doit être collé dans le jeu. Il n’ouvre pas de partie dans le navigateur. En cas d’échec avant l’admission, laisse la fenêtre de connexion ouverte. Le jeu réessaie pendant 20 secondes en alternant le DNS du PC et celui de Cloudflare.
4. Choisissez vos tenues, quatre techniques et une ultime. Cliquez sur une carte numérotée puis sur sa remplaçante. Cliquez sur **Valider** puis sur **Je suis prêt** dans le salon. L’hôte peut ajouter deux IA et lance quand tous les joueurs sont prêts. En mêlée avec réapparition, le classement départage les égalités aux éliminations par le plus petit nombre de morts.
5. Pour changer de pouvoirs après la manche, l’hôte clique sur **Rouvrir le salon**. Quitter ferme le tunnel. Si tu recrées un salon, partage son nouveau lien.

**Liaison directe entre amis.** Avant d’ouvrir ou de rejoindre le salon, l’hôte et chaque invité qui le souhaite choisissent **Liaison directe / Auto**. Ce réglage est désactivé par défaut. Il permet à ces deux PC de connaître leurs adresses IP respectives. Réserve-le à des amis de confiance. Sur Internet, le jeu utilise le service STUN de Cloudflare pour chercher un trajet UDP direct. Si les deux PC peuvent se joindre et que le délai est favorable, le jeu utilise ce trajet pour les commandes, les positions et une copie des événements publics. Le salon, le chat et les événements fiables restent sur le WebSocket. En cas d’échec, la partie continue par le tunnel. Le délai de création du lien ne dépend pas de ce réglage.

**Lien Internet.** Laisse le salon ouvert pendant « Lien bientôt prêt… ». La publication du nom par Cloudflare peut prendre plusieurs minutes. Fermer puis recréer le salon relance cette attente. Le jeu attend la confirmation DNS, puis se connecte au salon en WSS avant de proposer le lien. Si la préparation échoue, utilise **Réessayer**. Lors du [test d’admission par lien public](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52656315430), il a fallu 11 min 38 s pour obtenir le lien. Il s’agit d’un essai, le délai varie. Un [deuxième essai](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52658022670) a confirmé l’admission sur deux machines virtuelles avec des adresses Internet de sortie différentes. La 0.3.8 utilise un protocole incompatible. [Résultats et limites des essais](preuves/039/README.md).

Aucune redirection de port sur le routeur n’est nécessaire. L’hôte utilise les sorties TCP 443 et 7844. L’invité utilise HTTPS et WSS sur le port 443. Le jeu vérifie la publication par DNS direct, puis aussi via HTTPS si nécessaire. [Conditions de Cloudflare](https://www.cloudflare.com/website-terms/). Le service gratuit ne garantit pas la disponibilité et termine le chiffrement TLS, y compris pour le chat si activé.

**Même Wi-Fi.** Choisis **Réseau local** à la création. Autorise le jeu sur le réseau privé si Windows le demande. L’invité colle l’IP locale de l’hôte. Sur la même machine, utilise `127.0.0.1`. Le Wi-Fi utilise WebSocket non chiffré. Réserve-le à un réseau de confiance.

**Solo.** Ouvre **Entraînement**. Le tunnel s’arrête. Le terrain fonctionne sans accès réseau. En entraînement, les vingt-trois noms sont disponibles à la voix et R remplit la jauge. En ligne, seuls les cinq pouvoirs sélectionnés peuvent être invoqués.

## Bruitages de la 0.3.10

Les deux bruits de téléportation fournis pour Hiraishin sont émis au départ et à l’arrivée. La lame continue de tinter lorsqu’elle rebondit au sol. Le grondement de Sphère de l’espace infini vient du centre de la zone. Le souffle final accompagne l’expulsion à 1,22 s. [Crédits des enregistrements](art/audio/CREDITS.md).

## Hiraishin

Choisis **Hiraishin** parmi les déplacements, puis **X** pour lancer le kunai dans le viseur. Dis **« Hiraishin »** (iraye chine) ou **« Téléportation »** dès le lancer pour échanger ta place avec lui. Tu peux aussi attendre qu’il se plante. En mode Clavier seul, la touche numérotée du sort déclenche la téléportation. La touche F reste celle de l’ultime.

- Un kunai au départ. Tu en récupères un toutes les six secondes, trois au maximum. Le cercle du sort indique la recharge du prochain. Les points indiquent le stock. Une double bordure indique que tu peux rejoindre le dernier lancer, même avec zéro en réserve.
- La lame file droit à 30 m/s sur 48 m. Elle se fixe au premier contact sans infliger de dégâts. La marque reste à cet endroit même si le véhicule ou l’adversaire bouge. Lancer à nouveau fait tomber l’ancienne lame.
- Après l’échange, la lame chute à ton point de départ. Le métal tinte sur les rebonds. Une arrivée bloquée laisse la marque active. Un mur destructible qui disparaît, la mort ou la sortie du joueur l’effacent.

## Déplacements et effets

Le recul volontaire est réduit de 20 % au sol et en l’air. Les esquives, l’élan et le déplacement latéral conservent leur vitesse. Répulsion vers le sol permet de monter d’environ 7 m depuis l’arrêt. Cette propulsion et l’Effacement aérien protègent de la chute à la première réception. Gravité hostile, les impacts contre un mur et les sorties de carte restent dangereux.

La déchirure d’Effacement part de la cible et se referme à son point d’arrivée. La statue dorée, les bras et les mains de Paume des mille mains s’effacent ensemble.


Les lampadaires et les câbles de l’avenue ont été retirés. Les voitures sont des objets physiques. Le clic droit resserre le champ de vision. Le viseur reste au centre, même au passage d’une cible. Alt force Ancrage sur soi.

En l’air, appuie de nouveau sur Espace pour un deuxième saut. Pour prendre de la hauteur entre deux façades, dirige-toi vers le mur et appuie sur Espace chaque fois que tu changes de côté. Enchaîne les sauts dans les 110 ms suivant la réception pour conserver de l’élan, avec un bonus plafonné à 14 %. Vise le sol avec Répulsion pour décoller, puis utilise Effacement dans le vide pendant le saut. Permutation échange aussi ta place avec une caisse ou une voiture si le volume est dégagé.

Chaque ultime a son propre geste de lancement. **Paume des mille mains** invoque une statue dorée qui referme ses paumes après 0,32 s. Sors de la zone ou abrite-toi pour éviter la frappe.

## Micro et voix

Le ZIP complet inclut le modèle français. La reconnaissance locale utilise [tinyASR](https://github.com/dkaraush/tinyasr) avec son modèle français-allemand réglé sur le français. Aucun exemple à enregistrer, compte ou abonnement. Le mode automatique est activé pour un profil neuf. Les anciens profils en mode « Maintenir V » passent une fois en automatique. Tu peux réactiver le mode manuel dans les réglages. Le choix « Clavier seul » reste conservé. Le périphérique sélectionné est conservé.

Dans **Réglages**, tu peux changer de périphérique, ajuster la sensibilité, calibrer le bruit de fond et voir les mots transcrits. L’écran de test ne lance aucun sort. Si la jauge reste vide, vérifie l’accès Windows au micro pour les applications de bureau. Extrais le ZIP entier, y compris le nouveau dossier voice_runtime. Garde le dossier du jeu et son modèle vocal ensemble.

Le chat de proximité est indépendant et désactivé par défaut. En mode automatique, un nom de sort isolé dit en conversation peut déclencher le sort. Pour bluffer, active le chat avec le mode manuel et parle sans enfoncer la touche d’incantation. Seule ta propre entrée micro sert au déclenchement.

## Parcours et brèches

- Le long d’une façade, saute et maintiens **Espace** avec la direction de course. En diagonale vers le mur, tu cours le long de la façade. L’appui dure jusqu’à 0,96 s. Relâche et réappuie rapidement pour rebondir.
- Face à la façade, maintiens **avance + Espace** pour grimper jusqu’à 3 m et saisir un rebord à portée. Le sol rétablit l’appui.
- Les **quatre cloisons jaunes fissurées** se percent au centre avec un poing chargé ou Répulsion. Deux ouvrent un raccourci à travers la supérette et deux se trouvent au parking. Rupture spatiale et Sphère de l’espace infini les brisent aussi. Le reste des immeubles conserve sa structure.
- Les douze caisses, deux ballons, deux fûts et quatre voitures sont physiques. Un projectile improvisé peut blesser un rival.
- **G** lance le parcours de la supérette en solo. **B** change la caméra. **F3** au titre ouvre les 41 animations. Flèches pour naviguer, Espace pour suspendre la lecture.

## Lire le combat

Les nombres à droite du viseur correspondent aux PV effectivement retirés, dans la limite des PV restants. La cause apparaît à côté du montant. En haut, la dernière cible touchée affiche ses PV et son éventuel étourdissement. À gauche, au-dessus de ta vie, apparaissent les dégâts reçus. Chute, choc contre une surface et cube projeté peuvent provoquer des dégâts supplémentaires.

| Incantation | Visée et portée | Dégâts directs |
| --- | --- | --- |
| Effacement | Rayon instantané, 16 m. Attire à 1,55 m, étourdit 0,8 s | 0 |
| Paralysie | Rayon instantané, 20 m. Étourdit 0,68 s | 6 |
| Répulsion | Cône, 9 m. Vise au sol pour décoller | 8 à 16 + impact |
| Répulsion céleste ou Shinra Tensei | Onde à 360°, 15 m en 0,5 s | 15 + impact |
| Permutation | Rayon instantané, 23 m. Échange les places | 0 |
| Retour | Sur soi, 3 s de trajectoire rejouées en 0,75 s | 0 |
| Gravité | Projectile de rayon 24 cm à 34 m/s, 22 m | 24 à 50 à l’atterrissage |
| Inversion | Projectile de rayon 18 cm à 24 m/s, 20 m | 0, risque de chute |
| Ancrage | Rayon à 18 m ou sur soi sans cible | 0 |
| Silence | Projectile de rayon 16 cm à 43 m/s, 18 m. Bloque les sorts | 0 |
| Ricochet | Renvoie un pouvoir pendant une fenêtre de 2,35 s | Selon le renvoi |
| Duplication | Sur soi, double qui rejoue une trajectoire | 0 |
| Compression | Zone visée à 24 m, rayon de 5 m | 8 |
| Hiraishin | Kunai, 48 m à 30 m/s. Une charge toutes les 6 s | 0 |
| Barrage | Maintiens la cible dans le viseur à moins de 3,8 m. La série bloque les déplacements, puis le dernier coup projette. | 12 × 3 + 12 |
| Rupture spatiale | Ultime, 3 contractions | 11 + 14 + 24 |
| Sphère de l’espace infini | Ultime, aspiration puis expulsion | 36 |
| Boucle temporelle | Ultime, 3 rappels de zone | 3 × 10 |
| Paume des mille mains | Ultime, cible à 23 m, rayon de 2,65 m. Autre formule « Frappe divine » | 46 |
| Rika aide-moi | Ultime, 6 s, rayon de 5 m autour du lanceur. Recharge de 29 s | 6 × 3 × 5 |
| Naissance de l’astre divin · Chibaku Tensei | Ultime, cible à 24 m, explosion de rayon 10 m. Recharge de 30 s | 15 à 70 |

Les ultimes exigent une jauge pleine. Prononce chaque nom composé d’une traite. Les dégâts de zone dépendent du nombre de vagues qui te touchent. La résistance réduit les étourdissements successifs. Les projectiles peuvent être esquivés ou interceptés. Pour les recharges et contres, voir [le guide de combat](sim/README.md).

## Commandes

| Action | Commande |
| --- | --- |
| Viser avec précision | Maintenir le clic droit |
| Marcher et viser | ZQSD ou WASD dans Réglages, souris |
| Courir, sauter, esquiver | Maj, Espace, E |
| Grimper, changer de caméra | Avancer + maintenir Espace, B |
| S’accroupir ou glisser en course | Ctrl ou C |
| Coup de poing, 18 à 36 PV sur 2,20 à 2,85 m | Clic gauche, maintenir jusqu’à 0,65 s puis relâcher pour charger |
| Sorts et ultime en mode automatique | Prononcer le nom sans appuyer |
| Incantation manuelle, émission du chat | Maintenir V par défaut, M pour le chat |
| Mode Clavier seul | Rangée 1 à 4 sans Maj, F pour l’ultime |
| Lancer le kunai | X, puis la voix ou la touche du sort pour le rejoindre |
| Forcer Ancrage sur soi en visant un adversaire | Maintenir Alt pendant Ancrage |
| Classement, menu, plein écran | Tab, Échap, F11 |
| Entraînement uniquement | G pour le parcours, T pour les bots, R pour recharger |

## Sources et reprise

Utilise Godot 4.7.2 stable et le rendu GL Compatibility. Le moteur de physique Jolt est intégré à Godot. L’archive source légère inclut les scènes, scripts, animations et effets compilés. Pour retrouver les quatre extensions sur Windows ou Linux x86-64, lance depuis la racine du dossier source les commandes suivantes. Le premier script télécharge les versions officielles et vérifie leur empreinte.

~~~sh
python tools/extensions.py
godot --headless --import
godot --editor
~~~

Appuie sur F5. Pour le micro dans l’éditeur, définis DICTUM_VOICE_DIR sur le dossier voice_runtime du paquet Windows ou suis [la construction native](native/README.md). Les réglages sont conservés dans user://apercu_parkour.cfg. Pour mettre à jour les données du jeu, exécute `godot --headless --export-pack Windows "../builds/v0315/windows/Il Cono del Sol.pck"`. Le modèle Godot Windows x64 4.7.2 déjà compilé sert d’EXE. Place à côté les DLL, dont addons/webrtc_native/lib/libwebrtc_native.windows.template_release.x86_64.dll, le dossier Licences/webrtc_native avec les fichiers LICENSE* de cette extension et le dossier vocal, puis [cloudflared 2026.12.2](https://github.com/cloudflare/cloudflared/releases/tag/2026.12.2) Windows AMD64 sous le nom cloudflared.exe. Lance `bash tools/build_tunnel_watch.sh` avec Go, puis `python3 tools/portable.py`. Le script vérifie les empreintes des fichiers Cloudflare et du modèle vocal.

[WebRTC Native 1.2.2](https://github.com/godotengine/webrtc-native) fournit la liaison facultative entre deux joueurs. Terrain3D 1.1.0 sert à produire le relief du Fuji dans tools/fuji_bake.gd. Le maillage préconstruit évite de calculer le terrain lointain en partie. Voxel Tools 1.7x fabrique les cloisons destructibles et EffekseerForGodot4 1.80.7 les particules des impacts. Les bibliothèques et leurs licences sont fournies avec la version Windows. Voir [Effekseer](art/effekseer/README.md) et [composants vocaux](voice/LICENCES.md).

Les quatre nouveaux personnages proviennent de Personnages-56-os.zip. Les métadonnées de Rei et Mika créditent Polly de noisychain sous CC BY-NC-SA 4.0. Sora et Kai ne renseignent aucune licence distincte. [Détails](art/raiden/LICENCE.txt). Cette version est non commerciale.

La ville, les effets 3D, les pictogrammes et les couches sonores synthétisées en jeu sont originaux. L’illustration d’accueil a été générée avec ImageGen. Les polices sont Open Sans et un sous-ensemble de Noto Sans CJK. Les licences du moteur et des polices figurent dans art/ et dans Licences/ du paquet.

Les 41 mouvements proviennent des Universal Animation Library 1 et 2 de Quaternius (CC0 1.0). Les 27 premiers viennent de Course_Parkour.zip. Les 14 suivants incluent les courses murales, les rebonds et les doubles sauts. La suspension, les deux déplacements latéraux en suspension et le salto arrière sont des études dans F3 uniquement. Le jeu utilise la bibliothèque Godot déjà convertie `art/parkour.res`. L’archive d’origine est facultative. Pour reconstruire la bibliothèque, récupère [ual1.glb](https://raw.githubusercontent.com/YoItSoul/TrueSandbox/fb9f2dc88bf48dbe7452bd6e23cdc4fcbc8eeb6b/base/ual/assets/animations/ual1.glb) et [ual2.glb](https://raw.githubusercontent.com/YoItSoul/TrueSandbox/fb9f2dc88bf48dbe7452bd6e23cdc4fcbc8eeb6b/base/ual/assets/animations/ual2.glb) puis lance `godot --headless -s tools/import_parkour.gd -- /chemin/Course_Parkour.zip /chemin/ual1.glb /chemin/ual2.glb`. Les sources des modèles et le jeu n’en dépendent plus au lancement. Voir `art/Quaternius.txt`.

Consulte [les essais de cette version](TESTS.md), [le suivi](SUIVI.md) et [l’architecture](INTERFACES.md).


### Régénérer les données

Les ressources binaires précalculées font partie du projet. Après un changement des accessoires, du viaduc ou des rames, lancer `godot --headless --script tools/bake_mobiles.gd`. Après un changement de géométrie statique de Kasumi, lancer `godot --headless --script tools/bake_city.gd`. Pour les poings et le mannequin, utiliser `tools/bake_actor.gd`. Pour les sept parties du gardien, les bouffées de poussière et les sons synthétisés, utiliser `tools/bake_fx.gd`. Redémarrer Godot entre la génération et le contrôle. Les sept clips de boxe sont issus de la bibliothèque CC0 de Quaternius. Pour reproduire la conversion, lance `godot --headless --script tools/boxing.gd -- /chemin/ual1.glb` avec [la version créditée](art/Quaternius.txt).
