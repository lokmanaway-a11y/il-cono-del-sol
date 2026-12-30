# Incantations · 0.3.16

[1 520 essais détaillés](voix.tsv) · [Prises au micro virtuel](Micro.txt) · [Sources humaines](../../voice/SOURCES-TESTS.md) · [Vidéo](Repulsion.mp4)

Le bon résultat est une seule émission du bon identifiant de sort. Un témoin doit rester sans effet. Le banc lit les WAV mono à 16 kHz dans la chaîne de détection du jeu et interroge le moteur local tinyASR. Il vérifie la reconnaissance avant l’application des recharges et des effets. Les essais au micro virtuel, plus bas, vérifient aussi le lancement en partie.

| Échantillon | 0.3.15 | 0.3.16 | Témoins rejetés en 0.3.16 |
|---|---:|---:|---:|
| Voix humaines, mots isolés | 34/34 | 34/34 | 1/1 |
| Trois variantes des mêmes fichiers | 102/102 | 102/102 | 3/3 |
| Synthèse déjà étudiée | 324/336 | 334/336 | 706/706 |
| Synthèse inédite réservée à la comparaison | 79/84 | 80/84 | 186/186 |
| Essais dédiés aux Répulsions, variantes phonétiques comprises | — | 25/28 | 40/40 |

Sur les 34 mots humains publics, les variantes changent le niveau et ajoutent parfois un souffle stable. Plusieurs prises proviennent des mêmes personnes. La synthèse emploie deux voix françaises Piper, Tom et SIWIS. Pour le lot inédit, deux débits avec bruit ont été réservés avant le réglage. Ce lot change le signal, les deux voix restent les mêmes. Les scores ne prédisent donc pas la réussite sur un micro physique dans une pièce bruyante.

## Mot par mot

| Formule | Humain 0.3.16 | Variantes 0.3.16 | Synthèse 0.3.15 → 0.3.16 | Inédit 0.3.15 → 0.3.16 |
|---|---:|---:|---:|---:|
| Effacement | 2/2 | 6/6 | 16/16 → 16/16 | 4/4 → 4/4 |
| Paralysie | 2/2 | 6/6 | 15/16 → 16/16 | 4/4 → 4/4 |
| Répulsion | 2/2 | 6/6 | 15/16 → 16/16 | 4/4 → 4/4 |
| Permutation | 2/2 | 6/6 | 16/16 → 16/16 | 3/4 → 3/4 |
| Retour | 2/2 | 6/6 | 16/16 → 16/16 | 4/4 → 4/4 |
| Gravité | 5/5 | 15/15 | 16/16 → 16/16 | 4/4 → 4/4 |
| Inversion | 1/1 | 3/3 | 16/16 → 16/16 | 4/4 → 4/4 |
| Ancrage | 1/1 | 3/3 | 15/16 → 16/16 | 4/4 → 4/4 |
| Silence | 4/4 | 12/12 | 16/16 → 16/16 | 4/4 → 4/4 |
| Ricochet | 2/2 | 6/6 | 13/16 → 16/16 | 3/4 → 3/4 |
| Duplication | 1/1 | 3/3 | 16/16 → 16/16 | 4/4 → 4/4 |
| Compression | 6/6 | 18/18 | 16/16 → 16/16 | 4/4 → 4/4 |
| Rupture spatiale | — | — | 16/16 → 16/16 | 4/4 → 4/4 |
| Sphère de l’espace infini | — | — | 16/16 → 16/16 | 4/4 → 4/4 |
| Boucle temporelle | — | — | 16/16 → 16/16 | 4/4 → 4/4 |
| Paume des mille mains | — | — | 14/16 → 16/16 | 3/4 → 4/4 |
| Hiraishin | — | — | 16/16 → 16/16 | 4/4 → 4/4 |
| Barrage | 4/4 | 12/12 | 15/16 → 15/16 | 3/4 → 3/4 |
| Rika aide-moi | — | — | 13/16 → 15/16 | 3/4 → 3/4 |
| Téléportation | — | — | 16/16 → 16/16 | 4/4 → 4/4 |
| Frappe divine | — | — | 16/16 → 16/16 | 4/4 → 4/4 |

Téléportation et Frappe divine sont les autres appellations de Hiraishin et Paume des mille mains. La synthèse de Hiraishin utilise « Iraï chîne ». Un tiret indique l’absence de prise.

## Répulsion et Répulsion céleste

Avec les deux sorts équipés, la première formule déclenche le cône, les deux suivantes l’onde à 360°. Chaque formule littérale a été lue au débit normal, plus vite, plus lentement et à faible volume avec les deux voix. Le banc supplémentaire d’orthographes phonétiques utilise « Chinra Tenseï » et « Chinra Tèn-seï ».

| Commande | Bon sort |
|---|---:|
| Répulsion | 8/8 |
| Répulsion céleste | 8/8 |
| Shinra Tensei | 8/8 |
| Variantes phonétiques | 1/4 |

## Tous les ratés de la version actuelle

| Lot | Prise | Retour du moteur |
|---|---|---|
| inconnu | tom/17-comprime Barrage | Entendu « Parage. » |
| temoin | tom/18-comprime Rika aide-moi | Entendu « Rita, aide-moi. » |
| blind | tom/9-medite Ricochet | Sort non reconnu |
| blind | tom/17-medite Barrage | Entendu « Parage. » |
| blind | tom/18-comprime Rika aide-moi | Entendu « Prita, aide-moi. » |
| blind | siwis/3-comprime Permutation | Entendu « Par mutation. » |
| celeste | tom/shinra-phon Chinra Tenseï | Entendu « Charat enseigne. » |
| celeste | tom/shinra-jap Chinra Tèn-seï | Entendu « Chara tels. » |
| celeste | siwis/shinra-phon Chinra Tenseï | Entendu « Charat enseigne. » |

Les 936 témoins sont restés sans déclenchement dans ces lots. Des conversations libres plus longues et des accents plus variés restent à tester.

## Essais en partie

Sous Linux, PulseAudio fournit une entrée virtuelle alimentée par des fichiers, séparée du son du jeu. Les essais ne font appel à aucun micro physique. Les deux enregistrements humains de « Répulsion » déclenchent un seul cône chacun et projettent le mannequin. Les deux formules « Répulsion céleste » et « Shinra Tensei » de SIWIS ont chacune lancé le sort 19 avec les deux sorts équipés. La cible contre le mur garde 46 PV. Le lancer du kunai suivi de Hiraishin, puis la Sphère sur un essai séparé, passent aussi.

Lors du contrôle ciblé sur Rika, trois prises synthétiques sur quatre ont produit une invocation et une apparition. Tom au débit normal reste variable et a donné « Récale ». L’ancien appel a été rejeté quatre fois sur quatre. Les mesures de la colonne traitement du TSV correspondent au travail du moteur en millisecondes, hors durée du mot, attente de fin de phrase et réseau. Plusieurs bancs ont tourné en parallèle, ce qui affecte ces durées.
