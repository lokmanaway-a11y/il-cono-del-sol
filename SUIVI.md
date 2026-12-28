# Il Cono del Sol · Alpha 0.2

Deuxième version d’essai après retour sur la v0.1. Conserver la priorité à la voix et au combat avant d’élargir le contenu. Windows x64 est la cible de livraison. La version Mac a été retirée à sa demande. Linux sert au développement et aux tests.

## Réponse aux essais de la v0.1

- Nouveau nom et nouveau profil. L’écoute automatique démarre dans les réglages et en partie. Le chat reste facultatif. En mode vocal, aucune touche de sort ne lance une incantation.
- Jauge, diagnostics, essai des quinze noms, réglage des seuils et du gain, reprise du flux audio entre écrans. Prochain relevé prioritaire sur les micros des joueurs.
- Sorts lancés dans le vide, recharges même en cas d’échec, trois projectiles interceptables, distinction entre dégâts, effets de contrôle et impacts.
- Effacement attire la cible à 1,55 m, étourdissement de base de 0,8 s, coups de 18 à 36 PV. Le mannequin réagit aux pouvoirs. Les bots démarrent passifs.
- Publier les sources sur main et le ZIP Windows sur la branche de distribution de la version, avec un lien dans la préversion GitHub. Garder la branche windows-alpha-0.1 pour l’archive précédente.

## Direction à conserver

FPS 3D original en français, mêlée physique à 2–8, incantations au micro local, secrets et bluff par chat de proximité. Kasumi, ville japonaise déserte au couchant, esthétique console du début des années 2000. Priorité aux déplacements, à la lisibilité et aux interactions des pouvoirs avant une extension du catalogue vers 30 à 40 sorts. Maintenir les choix privés, éviter les blocages infinis, garder les alternatives clavier. Aucune API payante obligatoire.

## Organisation

- main.gd orchestre les menus, les préférences, les commandes, les manches et le lien entre modules. ui/interface.gd dessine les écrans et le HUD.
- world/kasumi.gd crée le décor, ses collisions et ses points de départ. world/arena.gd gère l’affichage du combat, la vue et le lissage. art/ contient les personnages, les effets, l’illustration et les sons procéduraux.
- sim/ contient la simulation de l’hôte, les bots, les objets, 12 sorts et 3 ultimes. Les pactes Sacrifice, Dernier souffle et Immobile sont optionnels. Voir sim/README.md.
- net/ contient le salon, le protocole ENet v3 et les tests. Les kits et pactes sont connus du processus hôte et absents des instantanés publics. Voir net/RESEAU.md.
- voice/ gère capture, reconnaissance et chat spatial. native/ contient le petit exécutable C utilisé dans le paquet Windows avec Vosk 0.3.45 et le modèle français 0.22. Les contrats actuels sont décrits dans INTERFACES.md.

## À vérifier après retour du joueur

Prioriser ses remarques. Relever Windows, carte graphique, FPS, sensibilité de la souris, micro, mode de reconnaissance et mots mal compris. Tester des voix humaines variées, l’écho, le chat avec casque et plusieurs connexions Internet. Pas de relais, migration d’hôte ni prédiction complète des déplacements clients. Mesurer la fluidité sur GPU physiques. Les personnages, animations, bruitages, effets, bots, collisions des petits détails, carte et équilibrage restent ceux d’une alpha. Les bots peuvent buter sur certains chemins. La configuration du clavier propose deux dispositions. La réaffectation libre des touches et les statistiques détaillées restent à faire.
