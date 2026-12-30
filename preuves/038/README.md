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
