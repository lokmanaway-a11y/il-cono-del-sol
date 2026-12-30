# Il Cono del Sol · 0.3.20 · préversion

- Préparation du lien pendant le chargement, vérification WSS à chaque image, secours Cloudflare et collage des liens.
- Rasengan à 48 PV au contact, bruit d’impact du poing réduit de 5 dB.
- Préparation de Tusk et de 42 sons courts, reconnaissance de « Teusk » et « Shinra Tensei ».
- [Comparatif](preuves/0320/README.md) et [essais vocaux](preuves/0320/Voix.md).

# Il Cono del Sol · 0.3.19 · préversion

- Protocole 14. Tusk et Rasengan sont les sorts normaux 21 et 22. Le lancer du kunai passe à 23. Le serveur valide les coups et réplique les armements, avec une recharge privée.
- Les paquets x64 Windows et Linux conservent le moteur précompilé. Utiliser le lanceur du système correspondant. Les deux ZIP incluent le modèle vocal français.
- Visée, nouvelles poses visuelles, effets du direct, ombres de contact et préparation des shaders. Mixage indépendant de la musique, des danses et des effets. Touche d’incantation personnalisable.
- [Rapport de contrôle](preuves/0319/README.md) et [voix](preuves/0319/Voix.md).

# Il Cono del Sol · 0.3.18 · préversion

- Protocole 13 obligatoire. Le lancer du kunai passe à 21. L’astre occupe le numéro 20. Pactes supprimés. Les six ultimes déclenchent un son et une image d’impact désactivable.
- Roue H et neuf danses synchronisées. La ressource intégrée `art/danses.res` suffit pour jouer. Pour la régénérer, utiliser le pack original privé avec `tools/convert_dances.gd`. Crédits dans `art/audio/danses/CREDITS.md`.
- [Mesures vocales](preuves/0318/Voix.md) et [essais](preuves/0318/README.md). À reprendre sur micro physique avec de nouvelles voix et en ligne entre deux accès Internet. Vérifier particulièrement les expressions de conversation que Barrage accepte désormais et la synchronisation longue des musiques.
- Conserver le PCK et les fichiers voisins de l’exécutable ensemble. L’auxiliaire vocal et le moteur Windows restent ceux de 0.3.17.

# Il Cono del Sol · 0.3.17 · préversion

- Protocole réseau 12 inchangé. Le paquet doit contenir le nouvel auxiliaire local sol-voice. Le message ready indique la disponibilité du contexte de décodage. Conserver le filtrage des formules complètes et le partage de la recharge entre les noms du sort 19.
- [Comparaison par mot](preuves/0317/Voix.md). Priorité aux essais avec consentement sur plusieurs micros Windows et plusieurs voix françaises. Refaire en particulier Shinra Tensei, Paralysie, Retour, Ricochet, Hiraishin et Barrage, avec des témoins ressemblants. Les séries Jessica et Gilles sont désormais connues. Réserver de nouvelles prises pour le prochain contrôle indépendant.
- Chronométrer capture physique, reconnaissance et effet affiché sous charge. Contrôler les chevauchements du chat acoustique sans réinjecter la sortie du jeu dans le décodeur.

# Il Cono del Sol · 0.3.16 · préversion

- Protocole 12 pour tous. Sort classique 19 et commande de lancer 20. Surveiller la durée du plaquage des deux Répulsions et le contre par Ancrage. [Tests en jeu](preuves/0316/README.md).
- Reprendre sur plusieurs connexions Internet et sur un écran rapide avec un vrai GPU. Journaliser les changements de route WebRTC/WebSocket, les corrections de position et les temps d’image des invités.
- Refaire Ricochet, Barrage, Rika, Permutation et les variantes de Shinra Tensei avec plusieurs micros physiques. Conserver un nouveau lot séparé pour le contrôle et mesurer les déclenchements en conversation. [Résultats détaillés](preuves/0316/Voix.md).

# Il Cono del Sol · 0.3.15 · préversion

- [Rapport, vidéo et mesures](preuves/0315/README.md) et [essais par formule](preuves/0315/Voix.md). Protocole 11. Tester ensuite quatre PC sur plusieurs connexions avec les règles Vie unique. Surveiller les premières images, le passage entre manches, le joueur qui quitte et la remise à zéro du salon.
- La reconnaissance est locale. Recueillir avec accord des prises humaines pour les six noms manquants, notamment « Rika aide-moi ». Refaire les prises rapides au micro sans déclencher sur « Rita, aide-moi ». Maintenir les témoins négatifs.
- **Bruitages à venir**. Par défaut, rechercher les prises CC0 via l’API Openverse demandée par le joueur. Si elle est inaccessible, utiliser les références des dépôts GitHub pour remonter aux sources libres et vérifier la licence chez l’auteur. Conserver les crédits et ne pas générer les bruitages par défaut. Voir le [gong de Paume](art/audio/CREDITS.md).
- Conserver la préparation anticipée de Kasumi et régénérer les géométries avec tools/bake_mobiles.gd en cas de modification. Profiler le chargement à froid, les objets audio en fermeture et les pics au-delà de 33 ms sur GPU Windows. Le banc accéléré ne mesure pas la latence Internet.
- Diffuser une seule archive Windows complète, sans installation ni recompilation. Les modes d’équipes et de survie demeurent facultatifs.

# Il Cono del Sol · 0.3.14 · préversion

- Protocole v10. Conserver la liaison directe sur consentement mutuel. Les deux machines de test Internet ont utilisé WSS. À vérifier entre deux foyers avec Auto et relever la route et le ping chez l’invité.
- Rika (18) est une ultime. La commande de lancer du kunai passe à 19. Maintenir le choix des cibles côté hôte à 60 Hz. Le signal focus ne doit pas produire de notification. Vérifier après chaque changement de modèle la bague, les 18 contacts et les quatre griffes par main. Conserver une portée invisible.
- Les sept sons générés sont dans art/audio. Sur des enceintes et au casque, comparer le dernier impact de la rafale au chat de proximité. Tester la formule complète sur de vrais micros. Examiner les avertissements de libération des objets à la sortie accélérée.
- [Vidéo, preuves et commandes de reproduction](preuves/0314/README.md).

# Il Cono del Sol · 0.3.13 · préversion

- Protocole v9, hôte et invités sur la même version. Mesurer le ping du salon puis en combat si les à-coups persistent. La comparaison reproductible des tampons est dans net/test_latency.gd.
- Les quatre GLB à 56 os sont les seules apparences jouables. Le modèle autonome Polly est exclu des exports. Conserver les crédits de Rei et Mika. Le salon valide séparément la sélection et la disponibilité. Les variantes sont figées au départ.
- Sept clips de boxe dans art/boxing.res. Les coups réagissent au relâchement sur le client et seuls les dégâts confirmés déclenchent une réaction. Les portails suivent le temps restant de l’hôte.
- Sur poste Windows, retester « iraye chine », « Téléportation » et « Frappe divine » au micro habituel. Recueillir le ressenti sur la tolérance de Barrage après une prise, le rayon de Paume et les trois projectiles.
- [Tests et captures de la 0.3.13](preuves/0313/README.md)

## Historique 0.3.12

- Reprise des tentatives avant admission, DNS Cloudflare par HTTPS en secours et HTTP/2 sur le tunnel. Les deux PC doivent utiliser le ZIP 0.3.12. Contrôler les réseaux domestiques, les invitations copiées depuis une messagerie et les longues manches.
- Rendu et cri de Barrage validés par le porteur du projet pour la publication de la préversion. L’extrait vocal de l’animé a été fourni pour le jeu. Aucune licence tierce indépendante fournie pour le cri. Même vigilance pour les autres extraits sans licence documentée et les modèles non commerciaux.
- Le sort 17 se prononce « Barrage ». Le lancer du kunai possède une commande distincte. Les deux postes doivent être en protocole 8. Le double et ses poings sont à 140 %. Les coups bloquent les actions jusqu’à perte de visée, interruption ou projection. Les tests incluent les cinq tenues et trois duels.
- Grille du terrain à 1,40 m, passage élargi, cadres de fenêtre encastrés. Regénérer la scène statique après toute retouche de géométrie. Les commandes de reconstruction sont dans le [rapport de mesures](preuves/0312/README.md).
- tinyASR est livré avec le modèle fr-de et le détecteur Silero. Contrôler Barrage et Ricochet sur de vrais micros après deux rejets avec la voix synthétique Tom. Pas d’apprentissage manuel.
- Vérifier le temps d’image sur Windows avec un GPU, puis à huit en ligne. L’objectif des 33 ms reste ouvert. Recontrôler les avertissements de fermeture sur une longue session. [Bilan des essais](TESTS.md).

---

# Il Cono del Sol · 0.3.11

- Quatre GLB fournis dans le dernier Personnages-56-os.zip, mêmes identifiants, cinquième tenue Polly conservée. Le squelette complet est piloté localement à partir des 12 cibles existantes. Conserver les crédits de Polly, Rei et Mika dans les ZIP. Voir [la licence](art/raiden/LICENCE.txt).
- Transitions de mode courtes, sélection animée et appuis en 3D. [Rapport et captures](preuves/0311/README.md). Vérifier sur carte graphique modeste avec huit joueurs visibles et effets simultanés avant d’envisager une simplification.
- Les quatre étapes du protocole d’essai sont [documentées](preuves/039/README.md). L’admission a réussi sur deux machines virtuelles. Une partie complète sur deux connexions domestiques, la reconnexion après une panne réelle, une session prolongée à huit et les voix françaises sur micro Windows restent à évaluer.

# Il Cono del Sol · 0.3.10

Les bruitages fournis pour Hiraishin et Sphère de l’espace infini sont convertis dans art/audio. L’activation de l’ultime déclenche une seule piste 3D au centre du champ. La téléportation en déclenche une à chaque extrémité. Les sons du lancer, de la fixation et des rebonds du kunai restent distincts. Aucune licence indépendante indiquée pour les deux MP3. Vérifier les droits avant toute exploitation commerciale, y compris ceux du personnage Polly.

Le [test WSS public](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52656315430) confirme l’admission après une attente de 698,4 s. Ne pas mettre fin au tunnel après une minute. Suivre les essais séparés des deux connexions et des coupures dans [le rapport](preuves/039/README.md).

# Il Cono del Sol · 0.3.9

Distribution Windows x64 en un seul ZIP avec le jeu, ses bibliothèques, le modèle vocal et les deux exécutables du tunnel. Le PCK, l’interface, le protocole et les tests sont mis à jour. Pas de modification du moteur Windows.

- Hiraishin en case classique, commande 17 pour le lancer physique et 16 pour l’échange. Le stock, la marque et les recharges sont privés. Seule la dernière lame peut être rejointe. Contrôler l’incantation sur de vrais micros français et le jeu à forte latence.
- Polly est l’apparence 5. Conserver le crédit de noisychain sous CC BY-NC-SA 4.0, les avertissements d’utilisation non commerciale et le fichier art/Polly.txt dans chaque paquet contenant le modèle.
- Nouvelle déchirure 3D d’Effacement, fondu commun du gardien, recul réduit, montée de Répulsion et réception sans chute après les deux déplacements personnels. Vérifier l’équilibrage avec des joueurs sur les toits.
- La publication Quick Tunnel dépasse parfois plusieurs minutes. Attendre la confirmation DNS et la sonde WSS. Suivre les essais par étape dans [le dossier de preuves](preuves/039/README.md). Les tests de conversation en conditions réelles et sur GPU physique restent ouverts.

## Historique

# Il Cono del Sol · 0.3.8

Distribution Windows x64 en un seul ZIP. L’hôte et les invités lancent le jeu natif et utilisent l’invitation dans le jeu. Le portail navigateur de la 0.3.7 est retiré du chemin de production. Voir le README actuel pour l’export, les dépendances et la reconstruction des mouvements. La carte est fixe, la graine mélange les apparitions.

Les prochaines vérifications commencent à l’étape 2 du protocole réseau. Obtenir un vrai lien, confirmer l’enregistrement et le DNS, tester la connexion par ce lien, puis deux accès Internet et les coupures. Conserver les preuves séparément pour chaque étape. Mesurer aussi la latence du chat, de la visée en mouvement et des corrections de prédiction. Refaire le test vocal sur micro Windows, en particulier Paume des mille mains. Vérifier les poses et l’impact sur un GPU matériel. Les contacts muraux utilisent des clips dédiés. Le salto, la suspension et la traversée latérale n’ont pas encore de commande en jeu.

Les huit recherches Mixamo ont trouvé des candidats dont Wall Run, Jump From Wall, Braced Hang Shimmy, Vault Over Box, Freehang Climb et Falling To Roll. Le téléchargement exige une connexion Adobe. L’export KinemIQ exige WebGL 2, les mouvements Quaternius correspondants ont été obtenus en CC0. Les fichiers de Cosindra exigent un compte, l’exemple Fab est un projet Unreal Engine. Aucun de ces trois derniers catalogues propriétaires ne fournit de fichier dans ce dépôt. Si de nouvelles prises sont apportées, contrôler la licence de redistribution avant toute publication publique.

## Historique

# Il Cono del Sol · 0.3.7

Désormais, distribuer seulement un ZIP portable pour l’hôte, avec l’EXE Godot inchangé, son .pck et le serveur Web. Aucun lanceur auto-extractible. Les invités ouvrent le lien du tunnel dans Chrome sans installation. La procédure de construction est en fin du README. Maintenir les deux tests Web et Windows et les empreintes des fichiers récupérés.

Prochains essais sur deux accès Internet réels via Quick Tunnel. Mesurer la latence et le temps de chargement, tester le chat et la reconnaissance dans Chrome sur un vrai micro et vérifier la fermeture après perte du réseau. La reconnaissance Chrome nécessite le consentement et peut recourir à un service distant.

# Il Cono del Sol · 0.3.6

Distribuer chaque mise à jour en ZIP sur GitHub. Après export et ajout du moteur vocal, compiler tools/windows.nsi puis lancer python3 tools/portable.py. Aligner la version de net/invite.gd sur la publication GitHub. Pour Chrome, le lien ouvre la fiche du jeu. Le portage Web complet reste à faire, notamment les extensions natives, le transport et la voix.

# Il Cono del Sol · 0.3.5

Le tunnel Quick Tunnel transporte maintenant du TCP via cloudflared sur les deux PC. Recréer le salon à chaque changement de version. Prochaine vérification sur deux PC Windows via le service public, en relevant le message persistant de l’écran Rejoindre en cas d’échec.

# Il Cono del Sol · 0.3.4

Transport WebSocket et tunnel éphémère Windows dans net/session.gd et net/tunnel.gd. Tester en priorité le téléchargement automatique, l’ouverture du lien sur deux réseaux réels, la latence et la fermeture du tunnel. Le service vocal retente un démarrage et affiche une panne distincte du niveau micro. Si l’arrêt persiste, relever le code affiché sur le PC concerné.

# Il Cono del Sol · 0.3.3

Conserver le chemin du microphone validé par le joueur en 0.3.2. Prochain tri par écoute en situation des 32 bruitages Kenney CC0 dans art/audio. Les affectations des sorts sont dans art/fx.gd, celles des déplacements dans world/arena.gd. Le geste utilise un tissu déformé par shader et une chaîne articulée dans art/pose_ik.gd, également utilisée pour poser les semelles pendant la course murale. Aucun changement de protocole ou de dégâts.

# Il Cono del Sol · 0.3.2

Publier chaque mise à jour des sources sur main et l’installateur Windows unique sur une branche windows-alpha dédiée. Vérifier le fichier téléchargé et fournir le lien direct. Exclure les vidéos et pistes privées.

Capture directe WinMM, secours Godot et migration unique du mode V des anciens profils vers Auto. Cadrage du personnage revu, faces des enseignes séparées, quatre limites invisibles sans prise. Les appuis diagonaux favorisent la course et les prises verticales nécessitent une façade suffisamment large. À confirmer sur du matériel Windows réel.

# Il Cono del Sol · Aperçu 0.3.1

Cible Windows x64. La préversion v0.3.1 succède à la v0.2 sur `lokmanaway-a11y/il-cono-del-sol`. Le script tools/windows.nsi prépare l’installateur Windows unique. Le protocole 5 exige la même version chez tous les joueurs.

## À essayer en premier

- Ouvrir l’entraînement en Voix / Auto puis dire « Répulsion » face au mannequin. Le mode solo accepte les quinze noms avec le micro. En salon, les choix et les recharges restent contrôlés par l’hôte. L’ancien apprentissage a été retiré. Le nouveau moteur local Kroko FR fonctionne avec Sherpa-ONNX. Seuls les réglages présentent la transcription et les diagnostics.
- Observer au centre les cinq icônes de recharge. Les quinze pictogrammes du sélecteur et du HUD sont dessinés dans `ui/talismans.gd`. La recherche graphique a notamment porté sur [game-icons](https://github.com/game-icons/icons). Les tracés du jeu sont originaux.
- Viser la rue et prononcer « Sphère de l’espace infini ». L’ultime n° 13 remplace Singularité à la voix et à l’écran. Son cœur noir et ses bandes blanches et bleues sont générés par `art/infinite.gdshader`.
- Maintenir le poing puis casser une cloison jaune. Les cinq tenues ont des volumes plus arrondis et une pose de charge renforcée. Les appuis sur le mur réutilisent les mouvements de sprint et de montée fournis dans Course_Parkour.zip. La bibliothèque ne contient pas de course murale dédiée.
- Revoir le quartier depuis les hauteurs. Contrôler les appuis sur les 20 panneaux, l’escalier dégagé, le Fuji, les oiseaux, le train, les arbres et les pétales. Les 16 objets physiques et les quatre parois destructibles sont synchronisés.
- Jolt est intégré dans Godot 4.7.2. Terrain3D prépare le maillage du relief, Effekseer anime les ondes et les débris, Voxel Tools génère les cloisons. Les versions et empreintes des trois extensions externes sont dans `tools/extensions.py`.

## Éléments conservés de la 0.3

- Caméra à l’épaule par défaut, B pour changer de vue. Kasumi de 52 m de côté, trajets verticaux et parcours de la supérette accessible avec G.
- Galerie F3 avec les 27 animations fournies. Vingt mouvements suivent les actions en partie. Les sept études restent disponibles pour de futures mécaniques. Après modification du squelette, relancer tests/motion.gd et tests/parkour_preview.gd.
- Gravité interrompt la montée, compte les dégâts à l’impact puis immobilise. Retour rejoue le trajet et les poses en bleu. Le profil de cet aperçu est séparé de celui de la v0.2.

## Réponse aux essais de la v0.1

- Nouveau nom et nouveau profil. L’écoute automatique démarre dans les réglages et en partie. Le chat reste facultatif. En mode vocal, aucune touche de sort ne lance une incantation.
- Jauge, diagnostics, essai des quinze noms, réglage des seuils et du gain, reprise du flux audio entre écrans. Prochain relevé prioritaire sur les micros des joueurs.
- Sorts lancés dans le vide, recharges même en cas d’échec, trois projectiles interceptables, distinction entre dégâts, effets de contrôle et impacts.
- Effacement attire la cible à 1,55 m, étourdissement de base de 0,8 s, coups de 18 à 36 PV. Le mannequin réagit aux pouvoirs. Les bots démarrent passifs.

## Direction à conserver

Jeu de combat 3D original en français, mêlée physique à 2–8, incantations au micro local, secrets et bluff par chat de proximité. Kasumi, ville japonaise déserte au couchant, esthétique console du début des années 2000. Priorité aux déplacements, à la lisibilité et aux interactions des pouvoirs avant une extension du catalogue vers 30 à 40 sorts. Maintenir les choix privés, éviter les blocages infinis, garder les alternatives clavier. Aucune API payante obligatoire.

## Organisation

- main.gd orchestre les menus, les préférences, les commandes, les manches et le lien entre modules. ui/interface.gd dessine les écrans et le HUD.
- world/kasumi.gd crée le décor, ses collisions et ses points de départ. world/arena.gd gère l’affichage du combat, la vue et le lissage. art/ contient les personnages, les effets, l’illustration et les sons procéduraux.
- sim/ contient la simulation de l’hôte, les bots, les objets, 12 sorts et 3 ultimes. Les pactes Sacrifice, Dernier souffle et Immobile sont optionnels. Voir sim/README.md.
- net/ contient le salon, le protocole ENet v5 et les tests. Les kits et pactes sont connus du processus hôte et absents des instantanés publics. Voir net/RESEAU.md.
- voice/ gère capture, reconnaissance et chat spatial. native/ contient le code C du décodeur sol-voice et le script de construction. Les contrats actuels sont décrits dans INTERFACES.md.

## À vérifier après retour du joueur

Consulter TESTS.md avant de comparer les nouveaux résultats. Surveiller en particulier les mots précédés d’un article et la première incantation après le chargement. Relever Windows, carte graphique, FPS, sensibilité de la souris, micro, mode de reconnaissance et mots mal compris. Tester des voix humaines variées, l’écho, le chat avec casque et plusieurs connexions Internet. Pas de relais, migration d’hôte ni prédiction complète des déplacements clients. Mesurer la fluidité sur GPU physiques. Les personnages, animations, bruitages, effets, bots, collisions des petits détails, carte et équilibrage restent ceux d’une alpha. Les bots peuvent buter sur certains chemins. La configuration du clavier propose deux dispositions. La réaffectation libre des touches et les statistiques détaillées restent à faire.
