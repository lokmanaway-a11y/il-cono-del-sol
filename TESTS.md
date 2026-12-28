# Il Cono del Sol · Essais de la v0.2

Godot 4.7.2 stable, GDScript et rendu OpenGL en mode compatibilité. Tests sur Linux, Windows x64 sous Wine et réseau en boucle locale. Ces essais n’établissent ni le taux de réussite avec des voix humaines, ni les performances sur un PC Windows physique, ni la qualité d’une connexion entre deux foyers.

## Micro et incantations

- La v0.1 ouvrait un profil avec reconnaissance coupée. La v0.2 démarre avec la voix en mode automatique et le chat désactivé. Le test vérifie ce profil vierge, le blocage des touches de sort en mode vocal et la fermeture du micro au retour au titre.
- Une coupure a été reproduite deux fois en revenant des réglages et en entrant dans Kasumi au cours de la même image. La fermeture différée permet de conserver le flux dans ce cas. Le test de régression passe sans délai artificiel entre les écrans.
- Sur une entrée système PulseAudio virtuelle séparée de la sortie du jeu, le jeu a reconnu « Silence » dans les réglages, puis « Effacement » en entraînement. Le mannequin a été attiré, étourdi et frappé. « Gravité » a produit un projectile en plein ciel, suivi d’un tir manqué et d’une recharge. Aucune touche ni aucun clic n’a lancé ces sorts. Le test utilise AudioStreamMicrophone. Le son émis sur l’entrée virtuelle provient d’eSpeak NG.
- L’exécutable Windows lancé sous Wine, avec le pilote WASAPI raccordé à cette entrée virtuelle, a affiché le titre, la sélection, la partie et les réglages. Effacement a attiré le mannequin sur commande vocale, le coup suivant a retiré 18,5 PV et laissé 81,5 PV affichés. Le test du micro dans les réglages a reconnu Paralysie. Sortie par le menu.
- Des essais séparés avec des WAV passant par le mixeur de Godot puis le moteur Vosk local ont mesuré les délais suivants sur les quinze noms synthétisés en français de France. La latence va de la fin de la parole estimée à l’événement reconnu. Elle exclut la durée du mot, la capture matérielle et le temps réseau.

| Banc audio | Noms reconnus | Médiane | Maximum | Essais à −24 dB |
| --- | --- | --- | --- | --- |
| Linux, Godot et auxiliaire natif | 15/15 | 299 ms | 325 ms | 5/5 |
| Export Windows du banc, lancé sous Wine | 15/15 | 292 ms | 301 ms | 5/5 |

Le premier passage Windows avait manqué Paralysie à −24 dB. Un deuxième a manqué Inversion à volume normal. Après réglage du seuil et limitation de la saturation, le dernier passage ci-dessus n’a signalé aucun échec. La validation manuelle de Paralysie a pris 19 ms depuis le relâchement de V sous Wine. Le banc couvre aussi les répétitions, le calibrage, le rejet hors sélection et le chat. Les profils eSpeak belge et suisse ont obtenu 14 à 15 reconnaissances sur 15 selon l’essai, avec des rejets intermittents de Paralysie. Une entrée limitée au canal droit et une paire en opposition de phase ont également été essayées sous Linux.

## Simulation et lisibilité

- 104 vérifications de simulation réussies. Les 12 sorts ordinaires, les 3 ultimes, les pactes, les contres, le tir libre, les recharges et les collisions avec le décor et les objets sont couverts. Un projectile peut rater une cible qui se décale ou heurter une caisse traversant son trajet entre deux pas.
- La carte a passé les contrôles des points de départ et de trois escaliers. Dans la scène complète, Effacement ramène le mannequin à 1,55 m, deux directs le touchent avant la fin de l’étourdissement, puis Paralysie retire 6 PV. Les bots réagissent après activation.
- Une manche de six minutes simulées avec les bots est allée au classement avec 21 morts, 236 nœuds au maximum des relevés et aucune position non finie détectée. Un avertissement de ressources audio à la sortie accélérée a disparu après ajout d’un délai de vidange du mixeur dans le test.
- Contrôles visuels du titre, des cartes, des mains, de l’attraction, des dégâts, du projectile, des menus et du micro. En mode Éco à 960 × 540, mesure courte de 21,9 images/s sur 25 images et 105 appels de dessin avec le rendu logiciel Mesa llvmpipe. Les pilotes virtuels ont averti de l’absence de synchronisation verticale ou de niveau blanc SDR. Un GPU physique reste à tester.

## Multijoueur

- Trois duels avec deux processus Godot. Le premier utilise le raccourci de Paralysie en mode clavier. Le second lance Gravité dans le vide, attire l’hôte et le termine avec un clic très bref. Le troisième injecte le WAV de Paralysie dans le mixeur du client et transmet le chat. Les PV initiaux de la cible et la durée sont réduits pour ces duels.
- Événements de combat concordants entre les deux joueurs, attribution de l’élimination, réapparition, classement et retour au salon validés. Le dernier duel vocal a reçu 20 trames de voix. Les tests de salon ont vérifié le code, la confidentialité des sélections côté invité, les déconnexions, la capacité à huit et le refus du joueur en trop.
- Des essais simultanés pendant le développement ont perdu des paquets non fiables. Les suites relancées en séquence ont réussi. L’audio reste sensible aux pertes. Aucune validation sur Internet public ni écoute humaine à plusieurs.

## Reproduire les essais

Depuis le dossier du projet après import, avec Godot dans le PATH et Bash pour les suites réseau.

~~~sh
godot --headless --fixed-fps 60 -s res://sim/test_sim.gd
godot --headless --fixed-fps 60 -s res://sim/test_arena.gd
godot --headless --fixed-fps 60 -s res://tests/city.gd
godot --headless --fixed-fps 60 -s res://tests/endurance.gd
bash tests/match.sh
CONO_DUEL=1 bash tests/match.sh
bash net/test_session.sh
bash net/test_session.sh capacity
~~~

Pour le banc vocal, préparer les WAV comme indiqué dans voice/README.md et définir DICTUM_VOICE_DIR et DICTUM_VOICE_TEST_WAVS. Lancer ensuite le script voice/verify_godot.gd en mode headless, puis tests/match.sh avec ces mêmes variables. Pour tests/incantations.gd, utiliser un profil vierge, une sortie PulseAudio virtuelle nommée voice_test dont le moniteur sert d’entrée au jeu, une sortie distincte pour le jeu et VOICE_TEST_PAPLAY pointant vers paplay. Lancer avec les options --display-driver headless --audio-driver PulseAudio. Ce test n’est pas destiné à un micro physique.
