# Reconnaissance française et délai · 0.3.18

## À retenir

Relâcher V après la dernière syllabe évite d’attendre la détection de fin de parole. Sur le banc Linux, la médiane depuis la dernière trame forte est passée de **325,5 ms en automatique à 142,5 ms en relâchant immédiatement V**. Cela correspond à un facteur **2,28**. Un facteur six demanderait environ 54 ms pour le même ensemble. Le décodage, le transport local et la planification des trames prennent toujours du temps. Relâcher avant la fin d’un mot peut le couper.

Le moteur prépare un résultat à la première pause exploitable et l’abandonne si la parole reprend. Le relâchement ou la fin du silence confirme la formule. Barrage peut partir dès la première transcription complète acceptée. Les incantations dupliquées et les recharges restent filtrées. Le chat vocal est indépendant.

## Délai en millisecondes

Huit extraits, trois passages par mode sur chaque version, même banc Godot 4.7.2 sans rendu sous Linux, limite à 180 images/s, PCK Windows et auxiliaire vocal Linux. Le test [voix_appui.gd](../../tests/voix_appui.gd) injecte des trames PCM mono de 40 ms à 16 kHz dans la chaîne de détection. La référence est la fin de la dernière trame dont le niveau RMS atteint 9 % du maximum avec un seuil minimal de 0,001. Les colonnes « V » comptent depuis cette trame, avec une consigne de relâcher 80 ms plus tard. « Après V » compte uniquement depuis le relâchement effectif. « Immédiat » utilise la consigne à 0 ms.

| Formule | Auto 17 | V 17 | Après V 17 | Auto 18 | V 18 | Après V 18 | Immédiat 18 |
|---|---:|---:|---:|---:|---:|---:|---:|
| Gravité | 360 | 179 | 96 | 340 | 190 | 112 | 186 |
| Paume des mille mains | 357 | 216 | 133 | 324 | 179 | 97 | 124 |
| Effacement | 338 | 173 | 97 | 377 | 146 | 68 | 132 |
| Barrage | 435 | 262 | 179 | 325 | 132 | 49 | 186 |
| Rika aide-moi | 331 | 283 | 207 | 325 | 124 | 48 | 146 |
| Répulsion | 329 | 194 | 111 | 317 | 115 | 42 | 104 |
| Répulsion céleste | 334 | 222 | 146 | 352 | 227 | 152 | 284 |
| Shinra Tensei | 345 | 193 | 107 | 335 | 173 | 97 | 104 |
| **Médiane des 24 essais par mode** | **351** | **200** | **121,5** | **325,5** | **170** | **90,5** | **142,5** |

La première itération 0.3.18 donnait 359,5 ms en automatique et 208,5 ms avec V, dont 127 ms après relâchement. Le prédécodage a ensuite été avancé. Sur certaines formules et certains passages, attendre brièvement avant de relâcher a permis au prédécodage de finir. Ces mesures s’arrêtent au signal d’incantation sur le PC. Le délai réseau, celui du microphone et celui d’affichage s’ajoutent en partie. [Relevé de toutes les séries](chronos.tsv).

## Reconnaissance par formule

Sur 932 commandes historiques, **878 réussites contre 873**. Douze anciens témoins sont désormais des variantes demandées de Barrage. Sur le nouveau périmètre, **888/944** commandes et **1 250/1 250** autres témoins corrects. Le tableau compte les refus corrects pour la ligne témoin. Le corpus réutilisé contient des extraits humains et de nombreux extraits synthétiques. Le passage comparatif précède l’ajout de l’astre et les derniers ajustements phonétiques. Aucune promesse de taux sur un micro différent.

| Formule | 0.3.17 | 0.3.18 |
|---|---:|---:|
| témoin | 1250/1250 | 1250/1250 |
| Ancrage | 34/38 | 34/38 |
| Effacement | 44/44 | 44/44 |
| Paralysie | 38/44 | 38/44 |
| Permutation | 42/44 | 42/44 |
| Retour | 38/44 | 38/44 |
| Répulsion | 55/56 | 55/56 |
| Gravité | 56/62 | 56/62 |
| Ricochet | 38/44 | 38/44 |
| Inversion | 34/38 | 34/38 |
| Duplication | 37/38 | 37/38 |
| Silence | 53/56 | 53/56 |
| Compression | 67/68 | 67/68 |
| Barrage | 49/56 | 54/56 |
| Rupture spatiale | 32/32 | 32/32 |
| Sphère de l’espace infini | 32/32 | 32/32 |
| Boucle temporelle | 31/32 | 31/32 |
| Paume des mille mains | 31/32 | 31/32 |
| Hiraishin | 28/32 | 28/32 |
| Rika aide-moi | 32/32 | 32/32 |
| Téléportation | 32/32 | 32/32 |
| Frappe divine | 31/32 | 31/32 |
| Barrage (variantes) | 0/12 | 10/12 |
| Répulsion céleste | 20/20 | 20/20 |
| Shinra Tensei | 19/24 | 19/24 |

Les quatre prises humaines de Barrage passent. Les deux ratés du mot initial sont des synthèses Jessica et Gilles. « Parage », « Par âge », « La rage » et « À l’âge » sont acceptés comme formules complètes. Prononcées seules en conversation, elles peuvent déclencher Barrage si le sort est équipé. V réduit ce risque.

- Complément Barrage, deux voix de synthèse Tom et SIWIS à trois vitesses. Le mot et les quatre confusions passent de 25/30 à **30/30** avec **18/18** témoins refusés. Les transcriptions secondaires observées, dont « Arage » et « Par rage », sont incluses. [Détail des 2 194 cas et des 48 compléments](voix.tsv).
- Astre, mêmes voix et vitesses. Après réglage, **18/18** contre 8/18 au premier passage. « Naissance de l’astre divin », « Chibaku Tensei » et « Tchibakou tenseï » font chacun 6/6. Les 18 témoins sont rejetés. [Détail](astre.tsv). Les compléments et l’astre ont été rejoués après réglage sur les mêmes enregistrements.
- Dans le vrai jeu avec entrée PulseAudio virtuelle et touche V simulée, un enregistrement humain et quatre synthèses donnent chaque fois une seule activation et 13 coups. Les délais après relâchement sont de 61, 42, 74, 437 et 122 ms. Cet essai inclut la capture logicielle. La pièce, le micro physique et les pilotes de chaque joueur restent à vérifier.

[Journal](verification.txt) · [Banc de reconnaissance](../../tests/voix_banc.gd) · [Test en partie](../../tests/voix_barrage.gd)
