# Vérifications de la préversion 0.3.20

[Comparatif](preuves/0320/README.md) · [Reconnaissance](preuves/0320/Voix.md) · [Relevés](preuves/0320/verification.txt)

- Avec Godot 4.7.2, lancer trois fois chaque version dans un processus neuf avec `godot --headless --max-fps 60 --main-pack chemin/jeu.pck --script "$PWD/tests/tusk_chrono.gd"`. Les deux mesures en microsecondes sont l’armement et le premier tir, hors rendu.
- Pour la charge graphique, employer `tests/premiers_sorts.gd` avec OpenGL, un cache neuf par lancement, `--fixed-fps 30 --resolution 480x270` et le pilote audio Dummy. Deux passages des 23 sorts par lancement.
- Exécuter `tests/invite.gd` sur les packs exportés. Contrôler aussi `tests/cloud_route.gd`, `tests/cloud_recovery.gd`, `tests/wss_probe.gd` et, sous Linux, `tests/lien_chrono.gd`. Le dernier teste la sonde locale avec TLS, sans inclure la publication Cloudflare.
- `tests/cloudflare_direct.gd` nécessite un vrai accès réseau et les binaires du tunnel. L’hôte puis l’invité partagent un fichier temporaire privé au moyen de la variable `ICS_TEST_INVITATION`.

# Vérifications de la préversion 0.3.19

[Rapport, vidéo et relevés](preuves/0319/README.md) · [Détail vocal](preuves/0319/Voix.md) · [Résultats bruts](preuves/0319/verification.txt)

Avec Godot 4.7.2, lancer `godot --headless --fixed-fps 60 --script res://tests/spirale.gd`. Refaire avec `rasengan_sim.gd`, `rasengan_pose.gd`, `arsenal.gd`, `tusk_pose.gd`, `boxing.gd`, `direct.gd`, `visee_jeu.gd` et `sim/test_sim.gd` depuis la racine pour la simulation. Les tests de réseau et de lecture audio nécessitent une horloge réelle. Pour les deux armements, lancer `godot --headless --max-fps 100 --script res://tests/rasengan_network.gd`, puis ajouter `-- direct` pour la variante WebRTC. Remplacer rasengan par tusk pour les cinq ongles. Pour le fondu, lancer `godot --headless --max-fps 120 --script res://tests/dance_audio.gd`.

Le banc `tests/premiers_sorts.gd` doit avoir accès à un affichage OpenGL. Il consigne le temps de préparation de chaque événement et celui des deux images consécutives. Les réglages, conditions et limites de la comparaison sont dans le rapport.

# Vérifications de la préversion 0.3.18

[Rapport, vidéo et relevés](preuves/0318/README.md) · [Détail vocal](preuves/0318/Voix.md) · [Résultats bruts](preuves/0318/verification.txt)

Sous Godot 4.7.2, lancer `godot --headless --script res://tests/roue.gd`, puis refaire avec `danse_rig.gd`, `dance_audio.gd`, `astre_sim.gd`, `astre_art.gd` et `chocs.gd`. Pour le son conserver la vitesse réelle. Vérifier les emotes sur plusieurs pairs avec `godot --headless --script res://net/test_dances.gd`. Les fichiers de mesure de la voix figurent dans le rapport.

# Vérifications de la préversion 0.3.17

[Rapport et mesures](preuves/0317/README.md) · [Toutes les formules](preuves/0317/Voix.md) · [Essais individuels](preuves/0317/voix.tsv) · [Vidéo](preuves/0317/Incantations.mp4)

Sur 932 commandes audio, le bon sort est reconnu seul 873 fois, contre 835 auparavant. Les 1 262 extraits témoins sont rejetés, contre 1 261. Répulsion céleste passe sur 20 prises sur 20 et Shinra Tensei sur 19 sur 24. Ces formules ont été synthétisées. Sur le dernier lot réservé à deux voix de synthèse, le taux de réussite est plus faible, 60 commandes sur 92, dont une seule des quatre prises de Shinra Tensei.

La capture via un microphone virtuel valide les deux incantations de Répulsion céleste et le plaquage. Un micro Windows réel reste à vérifier. Les vérifications locales de simulation comprennent Rika, Barrage, les deux Répulsions et deux pairs WebRTC. Aucun nouvel essai du tunnel Internet dans cette mise à jour.

# Vérifications de la préversion 0.3.16

[Rapport, vidéo et mesures](preuves/0316/README.md) · [Détail par mot](preuves/0316/Voix.md) · [Traces](preuves/0316/verification.txt)

Le contrôle à quatre processus locaux valide les scores et les transitions. Les essais de gigue et de pertes utilisent une trace simulée. La mesure de cadence à huit personnages porte sur les scripts du rendu invité sous Linux sans GPU. La latence Internet, les micros physiques et les pics sur GPU Windows restent à mesurer.

Pour reproduire depuis le projet importé sous Godot 4.7.2, lancer `godot --headless --fixed-fps 60 --script tests/celeste.gd`, puis répéter avec `tests/repulsion_mur.gd`, `tests/celestial_pose.gd` et `tests/cadence.gd`. Pour les sockets, lancer `bash net/test_session.sh`, `bash tests/match.sh` et `bash tests/equipes.sh`. Le moteur vocal local est requis pour rejouer l’audio.

# Vérifications de la préversion 0.3.15

[Vidéo, conditions et mesures](preuves/0315/README.md) · [Essais par mot](preuves/0315/Voix.md) · [61 contrôles et reprises](preuves/0315/verification.txt) · [Trois séquences réseau](preuves/0315/Quatre.txt)

- Godot 4.7.2. Simulation, équipes, manches, Éclipse, spectateur, tirs alliés, portails, sorts, animations, retour au salon, WebRTC, WebSocket et coupures. Le test à quatre a dépassé son délai une fois. Le banc attend désormais l’affichage des quatre combattants avant les K.-O. forcés. Trois essais successifs réussis. Réseau local uniquement pour les nouveaux modes.
- Sur les données Windows exportées, contrôles sous Linux du lancement OpenGL, des 18 coups de Rika, de Barrage, des trois trajectoires de Paume, de WebRTC entre deux pairs et d’une voix SIWIS sur 21 formules et trois témoins. Le microphone matériel Windows reste à tester.
- Rapport vocal séparé sur 1 182 passages de fichiers audio, dont 34 prises humaines positives d’origine. Test de l’invocation au micro virtuel réussi deux fois sur quatre. Les sorties brutes sont dans preuves/0315.
- 45 essais de démarrage répartis sur cinq étapes. La transition est plus courte. Le premier lancement complet et les images sous 33 ms restent des points ouverts.

# Vérifications de la préversion 0.3.14

[Mesures, conditions et captures](preuves/0314/README.md) · [Résultats de 59 contrôles](preuves/0314/verification.txt) · [Duel Internet sur deux machines Linux](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52679544109)

- En une rafale, Rika frappe A, B puis A, même si les deux adversaires restent à portée. Le test de simulation et deux duels locaux sur WebSocket et WebRTC confirment l’ordre. Le geste, les griffes et le cycle complet ont été vérifiés dans la scène de production.
- Sur la trace simulée avec gigue, l’âge médian de la position adverse affichée passe de 115,9 à 88,6 ms. En ligne, le duel de contrôle du protocole v10 est passé par Cloudflare avec 107 ms au KO. WebRTC direct n’a fonctionné que dans les tests locaux.
- Deux voix de synthèse déclenchent « Rika à moi » via le micro virtuel. À vérifier avec des voix humaines. Quelques tests accélérés signalent un objet encore en mémoire à la fermeture.
- Le PCK a été testé en OpenGL sur Linux. Le test de 460 images (tests/show_rika.gd) exige --fixed-fps 60. Un essai à 75 images par seconde s’arrêtait trop tôt. Relancé avec les bibliothèques Linux du projet et la cadence prévue, il a validé les 18 contacts, la disparition et le nettoyage. La version Windows exige toutes les DLL du ZIP, dont la nouvelle extension WebRTC. Aucun essai de partie complète sur deux PC Windows physiques.

# Vérifications de la préversion 0.3.13

[Protocole, enregistrements et méthode](preuves/0313/README.md) · [Détail des 47 exécutions](preuves/0313/verification.txt)

- Les 47 commandes locales ont rendu un code de sortie nul, dont une manche solo complète de six minutes avec 26 éliminations. Les cinq scénarios de déconnexion et d’admission ont réussi. Les tests accélérés signalent parfois des références encore présentes à la fermeture de Godot. Le contrôle final du délai de 20 secondes se termine proprement après libération des lecteurs audio.
- Deux duels locaux supplémentaires avec gigue et délai injectés atteignent les résultats puis reviennent au salon. Le client mesurait 184 ms sur Barrage et 192 ms sur Effacement suivi d’un poing. La position adverse affichée passe de 176,3 à 115,9 ms de retard médian sur la trace simulée. [Essai Internet distinct par Cloudflare](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52673991411).
- Hiraishin et Paume des mille mains ont réussi les 40 essais vocaux ciblés. Les huit commandes passées par le mixeur ont mis entre 272 et 488 ms après la fin du signal. Le jeu a consommé le kunai et la jauge une seule fois par mot sur micro virtuel Linux. Deux échecs en synthèse dans le lot général concernent Ricochet et Barrage.
- L’EXE Windows reprend le moteur Godot déjà compilé. Le PCK a été testé en OpenGL sous Linux et en mode sans fenêtre. Restent à valider un micro physique et une partie entre deux foyers sous Windows.

## Historique 0.3.12

## Connexion par invitation

- `tests/cloud_recovery.gd` ouvre la destination après le premier échec TCP. La deuxième tentative aboutit, le délai global ne change pas, un refus explicite est transmis et le bouton Annuler arrête les essais.
- `tests/cloud_route.gd` exerce le transport de secours sur un certificat local et vérifie deux paquets indépendants de 21 000 octets, un dans chaque sens. `tests/invite.gd` vérifie le collage de liens et le filtrage des adresses DNS.
- Le serveur Cloud de développement a reçu un refus TCP en joignant l’API de création des Quick Tunnels. Les contrôles Internet sont séparés des essais locaux. [Essai direct](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52665681380) et [essai du chemin de secours](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52666314112) sur deux machines virtuelles GitHub. Voir la conclusion de chaque exécution.

## Contrôles de l’aperçu

[Chronométrages et méthode](preuves/0312/README.md) · [Détail des contrôles](preuves/0312/verification.txt)

- Quarante scénarios de régression terminés avec un code de sortie nul, dont une manche solo complète de six minutes simulées avec 29 éliminations, des duels locaux et cinq scénarios de déconnexion. Les 37 vérifications des façades et du terrain, les 76 vérifications de murs et les 20 panneaux passent.
- Barrage a passé 25 contrôles de combat et 4 485 contrôles de pose. Après ajout du cri, nouveaux tests sur les cinq apparences, à 13 impacts par cible, 48 PV de dégâts sans pacte. Double à 140 %, lanceur à 100 %, son 3D pendant la rafale, projection et disparition validés. Deux captures réelles de Rei et Mika. Le cri provient de la vidéo de référence animée. Le double ne modifie pas la portée.
- Trois duels Barrage entre deux processus Godot avec WebSocket sur 127.0.0.1. L’hôte et l’invité voient le double, sa source audio en lecture, la prise et les treize impacts. Avec le pacte Sacrifice, l’invité élimine l’hôte réglé à 50 PV, suivi de la réapparition, du score et du retour au salon. Les premiers contrôles interrogeaient le son et la libération au moment d’une notification réseau. Le contrôle final examine le son au milieu de la rafale et la libération dans le premier état de mort. Lancer séparément avec `ICS_BARRAGE=1 bash tests/match.sh`.
- tinyASR a reconnu 11 commandes humaines sur 11 dans les enregistrements disponibles. Sur deux voix de synthèse, 34 sur 36 et aucun des 104 témoins déclenchés. Le banc complet reste en échec sur deux échantillons de la voix Tom, Ricochet transcrit « Retoché » et Barrage transcrit « Par âge ». Le filtre rejette ces résultats. Le test séparé du mixeur Godot réussit 18 sur 18, plus 6 à −24 dB. Délai médian de 392 ms et maximum de 603 ms de la fin de parole à l’événement. Le micro virtuel Linux déclenche Barrage et Répulsion et écarte la formule longue. Sous Wine le moteur Windows a décodé une prise de Barrage en 181 ms, hors détection du silence et capture.
- Le PCK Windows charge le jeu et Kasumi sous OpenGL sans Vulkan. Avec ce PCK, le test de Barrage a infligé les 48 PV attendus. L’EXE Windows démarre sans affichage sous Wine. Le moteur Godot Windows reste inchangé. Aucun test sur un Windows physique, un vrai microphone, une carte graphique matérielle ou deux réseaux Internet pour cette version.
- Quelques fermetures forcées ou accélérées signalent des références encore en mémoire et une passe de parkour accélérée a signalé une saturation de la file Jolt. Paume, Effacement et parkour repassés à 60 images par seconde maximum sans ces avertissements. La fermeture automatique de l’export sous OpenGL signale aussi des références résiduelles. Une session prolongée sur la machine cible reste à contrôler.
- Sur trois essais alternés par version, le chargement médian de la carte passe de 2,57 à 1,84 seconde. En simulation sans affichage, 8 puis 1 intervalles au-dessus de 33 ms sur 330. Sur la série avec rendu logiciel, les 330 intervalles dépassent 33 ms dans les deux versions. La cible de fluidité reste ouverte.

---

# Vérifications de l’aperçu 0.3.11

[Mesures, vidéos et journaux](preuves/0311/README.md) · [Tests réseau par étape](preuves/039/README.md)

- Les quatre GLB sont chargés en conservant les 56 os. Les contrôles de pose, d’appuis, des menus et des 41 mouvements passent. L’écran de choix, les quatre tenues et l’accès à Kasumi passent aussi en chargeant le PCK exporté sur le moteur Linux. L’EXE Windows démarre sous Wine. Le moteur Windows est inchangé.
- Deux duels locaux distincts ont validé Hiraishin et le corps à corps. Le premier lancement combinait deux scénarios incompatibles avec des PV et des sorts différents. Le script signale désormais ce mélange. Exécuter séparément `ICS_HIRAISHIN=1 bash tests/match.sh` et `CONO_DUEL=1 bash tests/match.sh`.
- Les cinq scénarios de perte de connexion passent avec `python3 tests/coupures.py` sous Linux avec Godot et Xvfb. La fermeture forcée ne concerne que les deux processus lancés par le test. Le pont local utilise 127.0.0.1 et 127.0.0.2.
- Les deux contrôles audio passent avec `godot --headless --max-fps 60 --script tests/sphere_audio.gd` et `godot --headless --max-fps 60 --script tests/kunai_visual.gd`. En simulation accélérée, le premier essai s’achevait avant la fin de la lecture audio en temps réel.
- Le rendu de contrôle est logiciel. Le test du lien Internet porte sur l’admission. Le nouveau modèle de personnage ne modifie aucun paquet. Les essais sur GPU, micro physique et manche entière entre deux PC privés restent à faire.

---

# Vérifications de l’aperçu 0.3.10

- [Vérification du ZIP Windows, comptage des triangles et des os, neuf contrôles de l’aspiration](preuves/0310/README.md). [Attraction à Kasumi avec son](preuves/0310/Aspiration.mp4).
- Les trois nouveaux échantillons proviennent des deux MP3 fournis. Le test Hiraishin vérifie que les deux sources sont aux bonnes positions et jouent une fois à vitesse normale. 45 contrôles, dont trois contacts audibles de la lame. [Journal](preuves/0310/kunai.txt) et [capture avec son du moteur](preuves/0310/Hiraishin.mp4).
- Le test de Sphère lance l’ultime sur le mannequin, contrôle que la source sonore unique se trouve au centre, que sa durée est de 1,728 s et qu’elle disparaît à la fin de la lecture. Il observe les 36 dégâts directs d’expulsion. [Journal](preuves/0310/sphere.txt) et [capture avec son](preuves/0310/Sphere.mp4).
- La manche locale de six minutes avec Polly, l’ancrage, la téléportation, le score, la réapparition et le retour au salon a abouti sur la 0.3.9. Le protocole est identique. Un nouveau duel court vérifie l’intégration des bruitages en 0.3.10. Ces tests automatisés ne mesurent pas la latence des enceintes ni celle d’un casque.
- [Connexion au salon par le lien public réussie](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52656315430) avec deux processus Godot sur un même serveur. Enregistrement de cloudflared à 3,8 s. Le jeu a attendu la publication DNS puis ouvert sa sonde WSS sans entrer dans le salon. Invitation disponible à 698,4 s, admission confirmée côté invité et côté hôte. Voir [les étapes réseau et les limites](preuves/039/README.md).

---

# Vérifications de l’aperçu 0.3.9

Godot 4.7.2, physique Jolt. [Captures, vidéos et journaux](preuves/039/README.md).

## Déplacements, sorts et carte

- 116 vérifications historiques de simulation, 76 de murs, 14 de parkour aérien, 17 de pouvoirs aériens et 42 de destruction. Les trois escaliers et les vingt panneaux passent. Un ancien essai d’escalier parcourait la rampe en marche arrière. Après la baisse de vitesse il ne finissait plus dans le temps imparti. Le test oriente désormais le regard dans le sens de la montée sur les trois rampes. La marche arrière est mesurée séparément.
- Les 20 vérifications de recul et de réception passent. En partant du sol, Répulsion a atteint 7,05 m au-dessus du point de départ. Le recul perd 20 % au sol et en l’air. Une propulsion personnelle ou un Effacement aérien protège la première réception, tout en laissant agir Gravité hostile, les impacts imposés par un adversaire et la limite basse de la carte.
- Effacement, attraction sur 9,95 m. Le front de la déchirure rejoint le centre d’arrivée avec un écart final nul. Le test vérifie les coordonnées après sérialisation réseau et l’absence de filtre plein écran. Pour Paume, 6 684 contrôles passent sur trois directions de frappe avec une vérification des attaches et du fondu.
- Hiraishin, 24 contrôles de simulation dont le vol, le saut avec une réserve vide, les obstacles, la voiture, le refus d’un point encombré, la recharge, le remplacement et le retrait de la marque. 42 contrôles de l’objet et de ses effets, avec trois contacts sonores mesurés dans la scène de test. La chute cosmétique est locale et peut varier légèrement selon les machines.
- Polly a été contrôlée en sélection et en partie, avec une animation de prise, des tests de mouvements, poing et gestes. La séquence vidéo de téléportation en vol utilise les touches X et 1. Les captures viennent du moteur sous Mesa llvmpipe. Elles ne mesurent pas la fluidité sur GPU physique.

## Voix

Kroko FR a reconnu les 34 commandes de synthèse du lot, 17 noms avec deux voix. Aucun déclenchement sur les 94 témoins synthétiques. 11 commandes humaines historiques reconnues et un témoin écarté. Deux essais de mixeur virtuel PulseAudio en conditions de jeu ont envoyé chacun une prise synthétique de « Hiraishin » après X. Une seule téléportation et consommation de la marque par essai. Les transcriptions complètes observées sont intégrées au filtre.

Une prise synthétique de Gravité a été transcrite « ravité » et refusée lors d’un essai supplémentaire par le mixeur. Le parcours de référence repasse avec ses enregistrements initiaux. Hiraishin n’a pas été validé par un locuteur humain ni sur un vrai micro Windows.

## Multijoueur et distribution

Le protocole v7 passe les contrôles d’admission, de messages et d’isolation des inventaires, avec refus des versions incompatibles et du neuvième participant. L’invité Polly a lancé son kunai, rejoint sa marque et terminé un duel en boucle locale. « Coller et rejoindre » a passé son test d’interface. Une sonde WSS sur certificat temporaire local a obtenu un identifiant sans ajouter de joueur au salon.

Le service Quick Tunnel a bien enregistré plusieurs connexions sur des machines GitHub. Les essais courts ont échoué sur la publication DNS. Les réponses NXDOMAIN ont été observées en UDP et HTTPS et confirmées avec dig jusqu’à 200 secondes après le démarrage. Sous Windows, le processus a enregistré le tunnel en 5,3 secondes, mais le salon n’a pas reçu d’invité dans le délai de cet essai. Voir le [détail des étapes](preuves/039/README.md). La suite des tests publics dépend d’une admission WSS confirmée.

---

# Essais de la 0.3.8 · 30 décembre 2026

## Réseau

1. **Partie locale complète effectuée** avec deux fenêtres Godot 4.7.2, hôte et invité sur 127.0.0.1:7777. La scène de production est pilotée par script. Graine identique, sélection privée, brèche synchronisée, élimination par Paralysie, réapparition, six minutes de simulation, résultat 1 à 0 et retour au salon. Les positions et les 7 PV initiaux de la cible ont été imposés pour ce test. Les deux fenêtres entraient en conflit pour la capture de souris X11. Une répétition courte sur deux écrans virtuels distincts et avec arrêt de la piste de musique avant fermeture a terminé sans erreur. [Captures et traces](preuves/038/README.md).
2. **Tunnel public bloqué** avant l’obtention d’un lien. Lors de deux essais, cloudflared a reçu un refus TCP sur api.trycloudflare.com:443. Voir [les deux erreurs](preuves/038/cloudflare.txt). Le test local de lecture du journal et du format des réponses DNS ne valide pas la propagation d’un vrai nom.
3. **Deux accès Internet distincts non testés.** L’étape précédente reste ouverte.
4. **Coupures en ligne non testées.** Restent à provoquer la perte de l’invité, celle de l’hôte et la coupure de la connexion pendant une manche réelle. Les contrôles isolés valident les liens mal formés, l’annulation et le délai d’admission de 20 secondes face à un serveur muet. Le bouton Coller et rejoindre a servi dans un test d’interface avec un faux destinataire, sans connexion publique.

Les essais locaux de protocole passent pour les six rôles du test d’admission et pour les huit places avec refus du neuvième. Avec la graine 1969387572, une IA placée à un mètre devant la cible s’est retrouvée sur la ligne de tir imposée au test, qui a raté l’élimination prévue. Le test place désormais les IA sur les toits. Trois répétitions courtes ont abouti avec les deux IA regroupées dans chaque envoi. Voir [les journaux du test](preuves/038/ia.txt). Un autre vérifie un tir manqué de Gravité, l’attraction d’Effacement puis le poing qui termine le duel. Ce sont des clients locaux automatisés. Les tests de capacité ne mesurent pas la fluidité d’un match à huit.

## Simulation, rendu et audio

- 116 vérifications dans sim/test_sim.gd. Combat, bots et parcours de la supérette dans sim/test_arena.gd. 76 contrôles des murs, 14 de déplacement aérien, 17 de pouvoirs aériens et 42 de brèches. Aucune erreur dans les contrôles de la ville, des 20 enseignes et du placement des voitures après correction.
- 41 mouvements, 1 770 poses parcourues et 28 états observés dans tests/motion.gd. Vérification des directions gauche/droite, du rebond, du double saut, des angles et des poses de Retour. Tests de charge et d’incantation réussis. Les deux séquences vidéo proviennent du rendu Godot sur un écran virtuel avec Mesa llvmpipe. Aucun débit d’images sur GPU de joueur ne peut être extrapolé. En entraînement, la frappe des paumes a fait passer le mannequin de 100 à 54 PV.
- Reconnaissance hors ligne avec le décodeur français existant. 32 commandes reconnues sur 32 avec les voix de synthèse Tom et SIWIS. Aucun déclenchement sur 72 phrases témoins synthétiques. 11 commandes humaines enregistrées sur six anciens noms, toutes reconnues, et un mot témoin écarté. La nouvelle formule n’a pas été testée avec un locuteur humain.
- Sur entrée virtuelle PulseAudio, le jeu a lancé Paume des mille mains une fois pour une prise de synthèse. Le mixeur a reconnu 16 commandes sur 16 et 6 à −24 dB sur 6. Médiane de 465 ms et maximum de 981 ms entre la fin de parole et l’événement. Mode manuel mesuré à 142 ms après relâchement. Lors de premiers essais en charge, « Pomme des mille vingt » a été rejeté et Ricochet a été tardif. Ces mesures ne garantissent pas la précision ni la latence avec un micro physique Windows ou plusieurs joueurs qui parlent.
- Export Windows avec le moteur 4.7.2. L’empreinte de l’exécutable est identique à la 0.3.7. Chargement de main.tscn sous Wine sans affichage. Un essai séparé du surveillant sous Wine a utilisé deux processus de test pour vérifier l’arrêt de l’enfant après la mort du parent. Pas de test de jeu sur Windows natif ni de crash réel avec tunnel actif.

Les procédures se trouvent dans [net/RESEAU.md](net/RESEAU.md), [voice/README.md](voice/README.md) et [sim/README.md](sim/README.md). Les sections qui suivent décrivent uniquement les versions antérieures.

---

# Essais de la 0.3.7

- Deux duels locaux avec Chromium et Godot natif. Ouverture directe du lien, salon à deux, équipement, lancement, capture de souris, déplacement et activation d’Effacement observée côté serveur. Un essai en HTTP et un autre en HTTPS/WSS avec certificat de test local. Reproduction après construction avec python3 tests/cloudflare.py ../builds/v037/windows/portal-linux, Playwright, Chromium et OpenSSL.
- Tests invite.gd et join_error.gd, puis tests/match.sh en UDP direct. Les scénarios passent. Deux ressources audio restent signalées à la fermeture du test de refus.
- Contrôle Windows sous Wine. Empreinte du binaire Godot identique à la 0.3.6, chargement de main.tscn avec le nouveau .pck, page servie par serveur-web.exe et module WASM reçu identique à l’export après décompression.
- Aucune validation sur deux accès Internet par un tunnel public. Le réseau de test refuse la connexion à api.trycloudflare.com. Le micro réel, le chat et la transcription dans Chrome, le chargement automatique du modèle sur Windows natif et la tenue à huit clients Web restent à tester.

# Essais de la 0.3.6

- Le bouton Coller et rejoindre a récupéré le salon et le code via le presse-papiers d’un écran virtuel. À la fermeture du test avec pilote audio muet, Godot a signalé deux ressources encore utilisées.
- ZIP valide. Wine ne démarre pas le lanceur NSIS 32 bits dans ce préfixe. Extraction indépendante avec 7-Zip, 35 fichiers identiques à la compilation et chargement de main.tscn dans le jeu 64 bits sous Wine. Premier démarrage automatique à valider sous Windows natif.
tests/invite.gd vérifie la récupération du salon et du code sensible à la casse. Les liens tronqués, les domaines inattendus et les données en trop sont rejetés. tests/cloudflare.py avec CONO_DUEL=1 et le client officiel Linux valide un duel via le relais TLS local après une première réponse 503. Le champ code est initialement vide. L’accès public entre deux PC reste à confirmer.

# Essais de la 0.3.5

- Export Windows sous Wine avec sortie muette. Contrôle visuel du formulaire et du message sur lien incomplet. Comme en 0.3.4, quatre ressources audio encore référencées sont signalées à la fermeture.
- Depuis la racine, lancer CONO_DUEL=1 python3 tests/cloudflare.py /chemin/vers/cloudflared-linux-amd64 (2026.12.2, websockets 16, OpenSSL). Deux processus Godot. Le client officiel cloudflared dialogue avec un relais WSS local de test qui refuse le premier essai en HTTP 503 puis relaie le flux vers l’hôte. Deux connexions observées et duel complet réussi, du salon au classement et au retour au salon. Même test avec audio de synthèse, Paralysie reconnue et 20 trames de voix reçues.
- tests/join_error.gd vérifie quatre connexions fermées par un serveur local, la conservation des trois champs, le message d’échec et l’annulation du nouvel essai. Les tests réseau ENet et le duel UDP direct passent également.
- La création d’un Quick Tunnel public depuis la machine de développement échoue à la connexion vers api.trycloudflare.com. Ce test local remplace le service distant et le connecteur hôte par un relais de test. L’origine exacte de l’échec sur les deux PC en 0.3.4 reste inconnue.

# Essais de la 0.3.4

- tests/restart_voice.gd sous Linux. Arrêt forcé avant le premier signal de disponibilité, reprise automatique, deuxième arrêt puis relance manuelle réussie.
- Contrôle visuel de la création de salon Windows sous Wine avec cloudflared déjà en cache. Échec de connexion géré avec Réessayer. Sortie audio WASAPI indisponible sur cet écran virtuel, bascule sur le pilote muet et ressources audio encore référencées à la sortie. Le test vocal du décodeur est indépendant du pilote de sortie.
- Deux instances Godot et un relais UDP local avec des adresses asymétriques (tests/relay.py avec l’IP locale de la machine). Avant correction, l’invité dépasse le délai de synchronisation. Après correction, le duel, le classement et le retour au salon passent.
- Tests ENet directs et capacité à huit réussis. Refus du mauvais code, de la version incompatible et du neuvième joueur.
- CONO_DUEL=1 python3 tests/tls.py depuis la racine. Duel complet avec certificat temporaire et proxy WSS local. Un duel WebSocket local avec fichier audio de synthèse a déclenché Paralysie et transmis 20 trames de chat.
- Le binaire Windows du décodeur sous Wine reconnaît deux enregistrements humains de Répulsion et ignore le silence. Le délai initial du banc de test de 8 s a été dépassé au lancement de Wine, puis le test a réussi avec un délai de 60 s. Pas de diagnostic définitif pour le PC de l’invité.
- Les deux binaires cloudflared officiels ont été vérifiés par SHA-256. La demande Quick Tunnel depuis la machine de test est refusée à la connexion vers api.trycloudflare.com. Le tunnel public, le téléchargement intégré sur Windows natif et la latence entre deux accès Internet restent à vérifier.

# Essais de la 0.3.3

Le test tests/gestures.gd vérifie les fichiers audio, la prise du tissu pour les deux variantes, son retour au repos et l’écart entre le bassin et le buste en sprint sur les quatre tenues jouables. Tests en pas fixe et vérification visuelle sur écran virtuel. Les appuis muraux utilisent un plan de contact estimé à partir de la normale et du rayon du personnage. Des écarts sont possibles sur les angles et les reliefs. Le mixage reste à évaluer avec plusieurs joueurs et des haut-parleurs réels.

Les essais de la 0.3.3 ont validé les gestes, les 119 vérifications de simulation, les 76 vérifications de déplacement mural, les coups chargés, le parcours et une manche complète à 29 éliminations avec les bots. Le duel à deux processus a validé lancement de projectile, échec du tir, attraction, poing et élimination en boucle locale. Le rendu de démonstration emploie des poses pilotées et une caméra dédiée. Aucun essai de cette version sur deux PC distants.

# Essais de la 0.3.2

Le scénario de contrôle audio sur l’export Windows sous Wine a reçu une piste de 24 s via un micro virtuel. Sur le passage avec capture WinMM directe, les huit noms ont été reconnus, répétitions comprises. La voie de secours Godot a reconnu sept noms sur huit lors de son essai. La reconnaissance d’un mot reste distincte du lancement du pouvoir, soumis aux recharges. Ces essais portent sur un seul enregistrement. Aucun essai sur un poste Windows natif avec un micro USB physique. Les fichiers audio personnels restent exclus du dépôt.

Contrôle visuel du cadrage de Mika. Test des quatre limites de Kasumi avec déplacement de la capsule et recherche de prise murale. Les tests de simulation, de course murale, des escaliers, des panneaux et du parcours sont repris dans cette version. Les résultats réseau détaillés ci-dessous concernent la version précédente.

# Il Cono del Sol · Essais de la 0.3.1

L’export Windows x64 a été produit avec Godot 4.7.2 stable et le rendu GL Compatibility. Tests de simulation sous Linux, exécutable Windows lancé sous Wine, micro virtuel alimenté par des enregistrements. Il reste à essayer un PC Windows natif, son micro, son GPU et deux connexions Internet distinctes.

## De la voix au combat

- **Voix humaines.** Sur 11 enregistrements de mots isolés couvrant six sorts, 11 commandes reconnues une fois chacune. Un témoin « amitié » a été rejeté. Les [sources des prononciations](voice/SOURCES-TESTS.md) sont indiquées à part. Ce petit échantillon ne mesure pas la fiabilité en conversation ou dans le bruit.
- **Écoute automatique en entraînement.** Deux enregistrements humains de « Répulsion » ont été rejoués via PulseAudio dans trois séries, sans action de sort au clavier. Une prise avec Répulsion absente du jeu de quatre pouvoirs, l’autre avec Répulsion équipée. Les six essais ont produit chacun une seule incantation. Après 0,48 s, le mannequin était repoussé de 6,78 à 7,01 m, avec 90,3 PV sur 100. Chaque série a aussi déclenché la nouvelle formule longue par synthèse.
- **Contrôle Windows.** Une copie de l’export avec une scène d’essai ouvre la scène principale et vérifie l’effet en simulation via WASAPI sous Wine. Le micro virtuel a transmis une voix humaine pour Répulsion et une voix de synthèse pour Sphère de l’espace infini. Le dernier passage a donné un seul lancement par formule, un recul du mannequin à z = −4,45 et 90,3 PV. Décodage de 258 ms et de 225 ms respectivement. Ces durées excluent la parole et l’attente de silence.
- **Délai.** En injectant 15 formules SIWIS dans le mixeur Godot, la médiane mesurée entre fin du signal et événement est de 301 ms, le maximum de 460 ms. Cinq essais à −24 dB ont réussi. Un essai manuel a donné 117 ms après relâchement de V. Sur les six essais PulseAudio de Répulsion, le délai depuis le lancement du lecteur varie de 2,16 à 2,66 s, fichier et tampons compris. Le décodage a atteint 1 011 ms sous charge.
- **Limite connue.** Le test en lot sur deux voix de synthèse a accepté 30 commandes sur 30. Il a aussi accepté **1 témoin sur 58**, « la gravité ». Le modèle ajoute parfois un article à un nom isolé, notamment « La répulsion ». Le filtre accepte cet article pour garder ces commandes. Le test strict retourne donc le code 1. Les enregistrements ont servi à ajuster le filtre et ne constituent pas une évaluation indépendante.

## Vérification du paquet

L’exécutable extrait du ZIP a ouvert le menu, la sélection puis Kasumi sous Wine. Dans le profil de test, Répulsion était hors sélection. Sa prononciation via le micro virtuel a fait apparaître l’onde, le recul et la perte de 9,7 PV. La préparation de la sphère a aussi été observée. Le pilote de l’écran virtuel signale que le niveau de blanc SDR est indisponible.

À partir de l’archive source décompressée dans un dossier vierge, le programme d’installation a vérifié puis installé les trois extensions depuis les archives GitHub mises en cache. Godot a importé le projet. Les tests de maçonnerie et de parcours en arène ont réussi.

## Combat, déplacements et décor

- Les 119 contrôles de simulation ont réussi. Le scénario de parcours vérifie Inversion puis Gravité, Effacement, deux directs, l’escalade de la supérette et Retour. Sur ce tir de Gravité, un seul impact de 36,16 PV et un plaquage de 0,34 s après réduction par la résistance.
- Les 74 contrôles d’appui mural et les 43 de maçonnerie ont réussi. Les rayons et le déplacement de la capsule rencontrent chacun des 20 panneaux. Les trois parcours d’escalier ont atteint 7,24 m, 4,23 m et 6,44 m de hauteur. Les contrôles des seize objets incluent la visée des différentes formes de collision.
- Les 27 mouvements fournis représentent 1 298 poses. Le test parcourt les 20 états jouables, la restitution pendant Retour et la fin de l’effet. Les cinq tenues ont passé le test de charge en vue subjective et à distance. La course murale adapte les animations de sprint et de montée. Les pieds peuvent glisser sur certaines prises.
- L’entraînement automatisé de six minutes avec bots a atteint le classement avec 26 éliminations. Le dernier essai à pas fixe sans affichage a duré 40,05 s avec 521 nœuds au maximum des relevés. Les tests de simulation ne mesurent pas la fluidité sur GPU.
- La vidéo de Kasumi montre le rendu du jeu avec des commandes pilotées et des changements de position pour passer entre les séquences. Elle comporte 237 images à 20 images/s en 1 152 × 648, sans son. La reconnaissance est testée séparément. Le rendu logiciel du banc de test sous Wine est lent et ne donne pas une mesure représentative du jeu sur Windows.

## Réseau

Le salon sur 127.0.0.1 a accepté huit places et refusé une neuvième. Un instantané de test contient huit joueurs, seize objets, huit doubles et les brèches dans 924 octets. Les essais incluent code erroné, version incompatible, arrivée après le départ, confidentialité des sélections entre invités, validation côté hôte, déconnexion, résultats et deuxième manche. L’hôte connaît les choix et le protocole ENet est en clair.

Les essais en deux instances ont vérifié le duel, le clavier, les incantations, les dégâts et l’ouverture de la cloison à distance. Vingt trames de chat ont été reçues. La qualité perçue et l’écho avec deux casques physiques restent à vérifier. La boucle locale suit une politique de livraison plus fiable que les échanges entre machines. Aucun essai de traversée de routeur ni de perte de paquets sur Internet.

## Reproduire les essais

Après installation des extensions et import du projet, depuis sa racine sous Linux, les commandes suivantes exécutent les scénarios sans rendu. Le dernier test prend une manche complète à pas fixe.

~~~sh
for scene in sim/test_sim sim/test_arena tests/props tests/signs tests/city tests/motion tests/wall tests/shutters tests/punch tests/parkour_preview tests/endurance
do
  godot --headless --fixed-fps 60 -s "res://$scene.gd" -- --require-voxel || exit 1
done
bash net/test_session.sh
bash net/test_session.sh capacity
CONO_DUEL=1 bash tests/match.sh
bash tests/match.sh
~~~

Pour la voix, voir voice/README.md et native/README.md. Les fichiers d’essai sont externes au jeu. Définir DICTUM_VOICE_DIR sur le dossier vocal de la plateforme, ICS_FIXTURES sur le répertoire contenant fixtures et humans, et DICTUM_VOICE_TEST_WAVS sur le répertoire contenant france. Le contrôle par lot est voice/verify_batch.gd. Le test du mixeur est voice/verify_godot.gd. Pour tests/repulsion.gd, définir en plus ICS_HUMAN_WAVS et VOICE_TEST_PAPLAY et configurer une sortie PulseAudio voice_test reliée à l’entrée virtuelle. La scène de test Windows utilise tests/windows_audio.gd comme script racine d’une copie du projet. Envoyer les prises à l’entrée sélectionnée lors des signaux AUDIO-2 et AUDIO-13 du journal.
