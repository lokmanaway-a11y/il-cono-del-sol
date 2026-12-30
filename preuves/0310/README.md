# Il Cono del Sol 0.3.10

[Télécharger le ZIP Windows x64](https://github.com/lokmanaway-a11y/il-cono-del-sol/releases/download/v0.3.10/Il-Cono-del-Sol-0310.zip) · [Test de démarrage Windows](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52658780078) · [Essais du lien Cloudflare](../039/README.md)

## Sphère de l’espace infini

[Caméra de côté avec son](Aspiration.mp4) · [Vue du joueur avec son](Sphere.mp4) · [Trajectoires mesurées](aspiration.txt) · [Journal du son](sphere.txt)

La Sphère attire pendant 1,22 s dans un rayon de 6,5 m, puis elle repousse et inflige 36 dégâts directs aux adversaires. Les collisions peuvent ajouter des dégâts. Le lanceur est exempt de l’attraction. Ancrage empêche le déplacement. Un mur bloque le champ.

Dans la vidéo de Kasumi, le mannequin et la caisse sont placés de part et d’autre du carrefour. L’ultime est déclenchée avec F. Le moteur calcule les trajectoires et joue le bruitage fourni. Les captures sont enregistrées au pas fixe de 60 images par seconde sur un moteur de rendu logiciel. Cela ne mesure pas les performances sur un PC de jeu.

Le [test physique séparé](../../tests/sphere_attraction.gd) place un joueur et une caisse à 5 m de chaque côté, sur terrain plat. Après 0,80 s, leurs centres se trouvent à 0,83 m et 0,27 m du point visé. Dans un second essai, la voiture s’est déplacée de 2,92 m en 0,63 s et le joueur sous Ancrage est resté en place. Les neuf vérifications couvrent aussi l’expulsion, les dégâts et les limites du champ.

## Hiraishin

[Vidéo en jeu et reprise latérale](Hiraishin.mp4) · [Test du kunai](kunai.txt) · [Duel local court](duel.txt)

Les deux passages du MP3 fourni sont spatialisés au départ et à l’arrivée. Le test vérifie les sources sonores, l’ancrage, la téléportation et les rebonds du kunai. Le clip emploie la commande clavier. Les [essais vocaux](../039/voix.txt) pour ce mot utilisent deux voix de synthèse.

## Modèles en jeu

[Mesures Godot](modeles.txt) sur les surfaces visibles au repos, vêtements et accessoires permanents compris. Les effets, le kunai et les copies temporaires sont exclus.

| Personnage | Triangles | Surfaces | Matériaux | Articulations |
|---|---:|---:|---:|---|
| Rei | 7 960 | 15 | 2 | 12 pivots et 2 rubans |
| Sora | 8 242 | 15 | 2 | 12 pivots et 2 rubans |
| Kai | 8 774 | 15 | 2 | 12 pivots et 2 rubans |
| Mika | 8 646 | 15 | 2 | 12 pivots et 2 rubans |
| Polly | 8 910 | 10 | 6 | 18 os dont 6 pour les doigts |

Les quatre tenues d’origine sont des pièces rigides animées par des nœuds. Polly utilise un Skeleton3D piloté par les mêmes douze pivots. Le GLB de noisychain fourni comportait 118 articulations et 8 910 triangles. La version adaptée conserve les triangles. Voir [la licence de Polly](../../art/Polly.txt).

### Huit personnages en mouvement

![Les huit avatars pendant un sprint](huit.png)

Les [compteurs du rendu](huit.txt) ont été relevés après 16 images de sprint dans une scène isolée à 1 280 × 720, sans carte, interface, ombres ou effets. Le script retire les valeurs de la scène vide. Le rendu logiciel Mesa llvmpipe affiche les huit avatars face à la caméra.

| Composition | Triangles | Appels de rendu |
|---|---:|---:|
| 8 Mika | 69 168 | 120 |
| 8 Polly | 71 280 | 80 |
| 2 Rei, 2 Sora, Kai, Mika et 2 Polly | 67 644 | 110 |

Mika a moins de triangles que Polly et demande davantage d’appels, car ses vêtements et ses membres sont répartis sur quinze surfaces. Regrouper les surfaces sur un squelette commun semble prioritaire. Cette mesure ne suffit pas à prévoir le débit d’images en combat.

Pour les prochains modèles, on peut viser 12 000 triangles, 40 os de déformation, 2 ou 3 surfaces avec autant de matériaux et jusqu’à 4 influences par sommet. Par exemple, 6 os pour le bassin, le tronc, le cou et la tête, 8 pour les bras et les mains, 8 pour les jambes et les pieds, 12 pour les doigts et 6 pour les vêtements et les cheveux. Les animations actuelles devront être adaptées pour piloter un tel squelette. C’est une cible artistique pour une vue à la troisième personne, à valider sur une machine modeste avec huit avatars visibles.

## Reproduire les mesures

Depuis la racine du projet importé dans Godot 4.7.2, exécuter les commandes suivantes.

```sh
godot --headless --script tests/modeles.gd
godot --fixed-fps 60 --script tests/rendu_huit.gd
godot --headless --fixed-fps 60 --script tests/sphere_attraction.gd
godot --headless --script tests/sphere_audio.gd
godot --headless --script tests/kunai_visual.gd
godot --write-movie /tmp/aspiration.avi --fixed-fps 60 --script tests/show_sphere.gd
```

## Vérification du ZIP public

Le test sur Windows a téléchargé le ZIP, contrôlé l’empreinte, extrait les fichiers, lancé le véritable EXE sans rendu, observé la scène principale, cloudflared et le surveillant, puis vérifié leur fermeture. Code de sortie 0. Le téléchargement public a été contrôlé par SHA-256 et décompression. Les 39 fichiers sont identiques aux fichiers testés localement. Le contrôle ne couvre pas le GPU ou le microphone d’un PC Windows physique.

`96efa681f24d982fafbaa8f5a1ad8b0da39e607ed8c3eb47b3a8e45badb00da4  Il-Cono-del-Sol-0310.zip`
