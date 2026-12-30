# Il Cono del Sol 0.3.15 · Essais de reconnaissance vocale

[Voir les changements en vidéo](https://raw.githubusercontent.com/lokmanaway-a11y/il-cono-del-sol/main/preuves/0315/Changements.mp4) · [Détail des 1 182 essais audio](voix.tsv) · [Micro virtuel](Micro.txt) · [Sources des voix humaines](../../voice/SOURCES-TESTS.md)

Le critère de réussite est **un seul lancement du bon sort** dans le signal de reconnaissance du jeu. Pour les témoins, aucun lancement ne doit partir. Un mot mal orthographié par le modèle peut déclencher le bon effet. Un silence du moteur est compté comme un échec sur un mot attendu. Le banc teste la reconnaissance avant la vérification des recharges et des cibles.

| Source audio | Bons déclenchements | Témoins sans déclenchement |
|---|---:|---:|
| Fichiers humains d’origine, 13 sorts | 34/34 | 1/1 |
| Trois transformations des mêmes fichiers | 102/102 | 3/3 |
| Synthèse, trois séries utilisées pour les réglages | 245/252 | 498/498 |
| Synthèse, dernier lot inédit après réglage | **79/84** | **186/186** |
| Formules proches supplémentaires | — | 22/22 |

Les 34 enregistrements humains sont des mots isolés publiés sur Wikimedia Commons. Plusieurs proviennent des mêmes personnes. Les transformations modifient le volume, introduisent un bruit de fond stable ou atténuent la prise. La synthèse repose sur les deux mêmes voix françaises Piper, Tom et SIWIS. Les nouveaux fichiers changent le débit, le niveau et le bruit, sans ajouter de locuteur.

## Mot par mot

La colonne « Nouveau » est le dernier lot inédit, deux débits par voix. Les tirets signalent l’absence de prise humaine. Les deux dernières lignes sont des raccourcis vocaux. Pour Hiraishin, le texte fourni à la synthèse est « Iraï chîne ».

| Formule | Humain | Variantes humaines | Synthèse de réglage | Nouveau | Synthèse totale |
|---|---:|---:|---:|---:|---:|
| Effacement | 2/2 | 6/6 | 12/12 | 4/4 | 16/16 |
| Paralysie | 2/2 | 6/6 | 11/12 | 4/4 | 15/16 |
| Répulsion | 2/2 | 6/6 | 11/12 | 4/4 | 15/16 |
| Permutation | 2/2 | 6/6 | 12/12 | 4/4 | 16/16 |
| Retour | 2/2 | 6/6 | 12/12 | 4/4 | 16/16 |
| Gravité | 5/5 | 15/15 | 12/12 | 4/4 | 16/16 |
| Inversion | 1/1 | 3/3 | 12/12 | 4/4 | 16/16 |
| Ancrage | 1/1 | 3/3 | 12/12 | 3/4 | 15/16 |
| Silence | 4/4 | 12/12 | 12/12 | 4/4 | 16/16 |
| Ricochet | 2/2 | 6/6 | 10/12 | 3/4 | 13/16 |
| Duplication | 1/1 | 3/3 | 12/12 | 4/4 | 16/16 |
| Compression | 6/6 | 18/18 | 12/12 | 4/4 | 16/16 |
| Rupture spatiale | — | — | 12/12 | 4/4 | 16/16 |
| Sphère de l’espace infini | — | — | 12/12 | 4/4 | 16/16 |
| Boucle temporelle | — | — | 12/12 | 4/4 | 16/16 |
| Paume des mille mains | — | — | 11/12 | 3/4 | 14/16 |
| Hiraishin | — | — | 12/12 | 4/4 | 16/16 |
| Barrage | 4/4 | 12/12 | 11/12 | 4/4 | 15/16 |
| Rika aide-moi | — | — | 11/12 | 2/4 | 13/16 |
| Téléportation | — | — | 12/12 | 4/4 | 16/16 |
| Frappe divine | — | — | 12/12 | 4/4 | 16/16 |

**Toutes séries synthétiques confondues**, 324/336 commandes réussies et 706/706 témoins rejetés, y compris les formules proches. Sur le seul lot inédit, le taux de réussite est de 94,0 %. Il ne s’agit pas d’une estimation du taux de réussite sur ton micro.

## Rika aide-moi

L’ancien appel « Rika à moi » et les fragments « Rika » ou « Aide-moi » ne suffisent plus. La série de réglage « inconnu » avait donné 0/4 pour cette ultime avant correction, puis 3/4 sur le même son après correction. Le jeu admet des graphies proches du prénom et relit certaines prises ambiguës une fois. Le dernier lot inédit a donné **2/4**. Les deux échecs concernent les prises rapides. « Rita, aide-moi » reste un nom ambigu.

En passant par un microphone virtuel PulseAudio et la simulation du jeu, **deux invocations sur quatre** ont fait apparaître Rika. SIWIS au débit normal et Tom au débit lent ont réussi. L’essai lent de SIWIS est devenu « Regardez-moi », celui de Tom à vitesse normale « Rétarde-moi ». L’ancien appel a été rejeté quatre fois. Ces essais de bout en bout sont séparés du tableau. La vidéo montre une prise SIWIS reconnue sur le flux PCM. Le déclenchement de Rika et les dégâts sont réels.

## Détail des ratés

| Série | Prise | Formule attendue | Dernier retour du jeu |
|---|---|---|---|
| audit | tom/2-comprime | Répulsion | Entendu « Par répulsion. » |
| holdout | tom/1-comprime | Paralysie | Entendu « Paralysique. » |
| holdout | tom/9-comprime | Ricochet | Sort non reconnu |
| holdout | tom/15-comprime | Paume des mille mains | Entendu « Comme des millements. » |
| inconnu | tom/9-medite | Ricochet | Sort non reconnu |
| inconnu | tom/17-comprime | Barrage | Entendu « Parage. » |
| inconnu | siwis/18-comprime | Rika aide-moi | Entendu « Regarde, aide-moi. » |
| temoin | tom/7-medite | Ancrage | Entendu « En crash. » |
| temoin | tom/9-comprime | Ricochet | Sort non reconnu |
| temoin | tom/15-medite | Paume des mille mains | Entendu « Pomme des mille masques. » |
| temoin | tom/18-comprime | Rika aide-moi | Entendu « Rita, aide-moi. » |
| temoin | siwis/18-comprime | Rika aide-moi | Entendu « Ricade, aide-moi. » |

## Comment le test est effectué

Le jeu Linux utilise son décodeur français tinyASR hors ligne avec le vocabulaire complet. Un fichier WAV PCM mono 16 kHz est lu par trames de 40 ms, sensibilité 0,65. Chaque essai repart avec le seuil de bruit initial et se termine par du silence. Le [script Godot](../../tests/voix_banc.gd) et le [mode d’emploi](../../voice/README.md) permettent de rejouer un corpus. Le relevé retient tous les événements et la dernière transcription affichée. Un second segment vide peut remplacer le texte après un succès.

- Sur les réussites des fichiers humains originaux, 155,5 ms de médiane et 365 ms au 95ᵉ percentile entre l’envoi au décodeur et sa réponse.
- Sur les réussites du dernier lot de synthèse, 142 ms de médiane et 576 ms au 95ᵉ percentile.
- Cette mesure inclut les éventuelles relectures. Elle exclut le temps de parole, l’attente de fin de mot, la capture matérielle et le réseau. La charge du processeur varie pendant les essais.
- Le lot final « temoin » utilise la graine 6281, des facteurs de durée de 1,145 et 0,91, des gains de 0,53 et 0,31 et un bruit gaussien d’écart-type 28 et 42 unités PCM. Les témoins comprennent des conversations, des noms proches et des incantations incomplètes.

Aucun microphone physique Windows, aucune voix humaine pour les six autres noms, aucune conversation d’amis en conditions de partie. Les résultats ne garantissent pas 100 % de reconnaissance ou une absence de faux départs.
