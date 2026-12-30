# Partie locale du 30 décembre 2026

Deux processus Godot 4.7.2, deux fenêtres X11 dans le même écran virtuel, WebSocket sur 127.0.0.1:7777. L’hôte a l’identifiant 1. Les deux pairs ont utilisé la graine 181466989. Le script de test a placé les combattants et abaissé la vie de l’hôte à 7 PV pour obtenir une élimination reproductible. Il a commandé le tir de Paralysie, puis laissé s’écouler les six minutes de simulation. Le rendu logiciel peut allonger le temps réel.

| Hôte | Invité |
|---|---|
| ![Salon](host-lobby.png) | ![Salon](client-lobby.png) |
| ![Élimination](host-kill.png) | ![Élimination](client-kill.png) |
| ![Mi-temps](host-middle.png) | ![Mi-temps](client-middle.png) |
| ![Résultats](host-results.png) | ![Résultats](client-results.png) |
| ![Retour](host-return.png) | ![Retour](client-return.png) |

Les [traces de l’hôte](host.txt) et [de l’invité](client.txt) montrent une mort, une réapparition à 100 PV, les points de contrôle de l’horloge et le retour des deux joueurs en attente. L’invité a signalé `NO GRAB` à la capture de la souris, déjà détenue par la première fenêtre. Les assertions des deux processus passent, mais le lanceur classe le journal comme erroné. Une modification ultérieure limite la capture à la fenêtre active. Ces images précèdent les dernières modifications visuelles. Ce test local ne valide ni une connexion Internet, ni une configuration à deux souris.

## Nouvel essai local court

Deux affichages X11 indépendants permettent maintenant aux deux processus de capturer la souris. L’arrêt du lecteur de musique avant fermeture donne au mixeur le temps de libérer la piste en boucle. Les [traces hôte](host-final.txt) et [invité](client-final.txt) montrent le même classement et le retour des deux joueurs au salon. Seul l’avertissement du pilote virtuel sur la synchronisation verticale subsiste. Les [essais d’admission](admissions.txt) incluent sept invités et le refus d’une neuvième personne.

| Invité en partie | Classement de l’hôte |
|---|---|
| ![Duel](duel-final.png) | ![Fin](resultat-final.png) |

## Étape 2 bloquée

Les deux lancements de cloudflared ont échoué pendant la demande d’un nouveau lien public, avant le démarrage du tunnel. Voir [les refus de connexion](cloudflare.txt). Les étapes suivantes sur des réseaux distincts restent ouvertes.

## Rendus du jeu

[Paume des mille mains en vidéo](Paume.mp4) montre le lancer en jeu à vitesse réelle, puis les prises au ralenti, de face et de profil. Le mannequin passe de 100 à 54 PV. Les effets visuels s’étendent au-delà du rayon de dégâts de 2,15 m.

| Apparition | Contact |
|---|---|
| ![Gardien](gardien.jpg) | ![Paumes](paumes.jpg) |
| ![Vue du joueur](palm-player.png) | ![Impact](impact.png) |

[Course murale, rebond et double saut en vidéo](Appuis.mp4) sur une piste de contrôle, avec ralentissement × 2. La simulation pilote deux passages dans des directions opposées. [Liste des clips joués](appuis.txt). Les deux vidéos sont muettes.

![Tenues](tenues.png)
![Masques](masques.png)
![Dos](tenues-dos.png)
![Sélection](cards.png)
![Visée](shoulder.png)
![Effacement](erase.png)
![Kasumi](rooftop.png)
