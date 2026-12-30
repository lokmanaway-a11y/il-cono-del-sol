# Incantations · Il Cono del Sol 0.3.17

[2 194 essais par fichier](voix.tsv) · [Capture de la sélection](Selection.png) · [Délai et essais en partie](README.md) · [Sources humaines](../../voice/SOURCES-TESTS.md)

Le jeu doit émettre une seule fois le bon identifiant ou rester silencieux pour un témoin. Les colonnes de droite comptent les rejets corrects. Les deux versions reçoivent les mêmes enregistrements mono 16 kHz dans leur détection de parole, puis font tourner leur propre moteur tinyASR. Les WAV sont traités sans attendre entre les trames. Les délais réels sont mesurés séparément. Le diagnostic peut décrire un bruit postérieur à la commande. C’est le signal émis qui détermine le résultat.

| Extraits | 0.3.16 | 0.3.17 | Témoins 0.3.16 | Témoins 0.3.17 |
|---|---:|---:|---:|---:|
| Mots isolés, enregistrements humains | 34/34 | 34/34 | 1/1 | 1/1 |
| Trois variantes des mêmes enregistrements | 102/102 | 102/102 | 3/3 | 3/3 |
| Tom et SIWIS, séries historiques | 414/420 | 419/420 | 892/892 | 892/892 |
| Les deux Répulsions, Tom et SIWIS | 25/28 | 28/28 | 40/40 | 40/40 |
| Faible volume ou écho et bruit | 144/164 | 162/164 | 149/150 | 150/150 |
| Jessica et Gilles, premier lot | 58/92 | 68/92 | 88/88 | 88/88 |
| Jessica et Gilles, extraits réservés | 58/92 | 60/92 | 88/88 | 88/88 |
| **Total** | 835/932 | 873/932 | 1261/1262 | 1262/1262 |

## Par incantation

Les trois autres formulations sont comptées séparément. Elles partagent la recharge du sort correspondant. Les deux dernières colonnes isolent les extraits réservés après les réglages. Elles sont trop petites pour en déduire une probabilité pour un joueur.

| Formule | Tous 0.3.16 | Tous 0.3.17 | Réservés 0.3.16 | Réservés 0.3.17 |
|---|---:|---:|---:|---:|
| Effacement | 42/44 | 44/44 | 4/4 | 4/4 |
| Paralysie | 37/44 | 38/44 | 0/4 | 1/4 |
| Répulsion | 52/56 | 55/56 | 3/4 | 3/4 |
| Permutation | 41/44 | 42/44 | 3/4 | 3/4 |
| Retour | 38/44 | 38/44 | 1/4 | 1/4 |
| Gravité | 54/62 | 56/62 | 1/4 | 1/4 |
| Inversion | 34/38 | 34/38 | 2/4 | 2/4 |
| Ancrage | 32/38 | 34/38 | 2/4 | 2/4 |
| Silence | 53/56 | 53/56 | 3/4 | 3/4 |
| Ricochet | 35/44 | 38/44 | 1/4 | 1/4 |
| Duplication | 35/38 | 37/38 | 3/4 | 3/4 |
| Compression | 66/68 | 67/68 | 4/4 | 4/4 |
| Rupture spatiale | 31/32 | 32/32 | 4/4 | 4/4 |
| Sphère de l’espace infini | 32/32 | 32/32 | 4/4 | 4/4 |
| Boucle temporelle | 30/32 | 31/32 | 3/4 | 3/4 |
| Paume des mille mains | 27/32 | 31/32 | 3/4 | 3/4 |
| Hiraishin | 27/32 | 28/32 | 1/4 | 1/4 |
| Barrage | 47/56 | 49/56 | 1/4 | 1/4 |
| Rika aide-moi | 28/32 | 32/32 | 3/4 | 4/4 |
| Répulsion céleste | 19/20 | 20/20 | 4/4 | 4/4 |
| Téléportation | 32/32 | 32/32 | 4/4 | 4/4 |
| Frappe divine | 29/32 | 31/32 | 3/4 | 3/4 |
| Shinra Tensei | 14/24 | 19/24 | 1/4 | 1/4 |

## Interprétation et limites

- Le premier lot Jessica et Gilles a servi à diagnostiquer la reprise des syllabes faibles après une pause. Le dernier lot contient de nouveaux rendus sur ces deux mêmes voix. Il a été évalué après fixation des paramètres. Les autres lots sont des régressions et des tests de réglage. Le score global ne prédit pas celui d’une personne inconnue.
- Les 34 enregistrements humains couvrent treize noms courts. Les longues formules et « Shinra Tensei » sont des essais de synthèse. Le modèle reçoit le signal audio, jamais le texte attendu. Les versions prononcées « Chinra Tenseï » et « Chinra Tèn-seï » sont classées sous « Shinra Tensei ». « Iraï chîne » sert à synthétiser Hiraishin.
- Le lot supplémentaire de 314 essais réutilise des extraits humains et synthétiques. Le profil faible vise une crête à 1 % avec un bruit d’écart type 0,013 %. Le profil salon ajoute un écho de 55 ms et du bruit. Les deux profils Jessica et Gilles font varier le débit, le gain, le bruit et la bande passante.
- Sources de synthèse de test avec Piper, [Tom et SIWIS](../../voice/SOURCES-TESTS.md), [Jessica UPMC](https://huggingface.co/rhasspy/piper-voices/blob/main/fr/fr_FR/upmc/medium/MODEL_CARD) et [Gilles](https://huggingface.co/rhasspy/piper-voices/blob/main/fr/fr_FR/gilles/medium/MODEL_CARD). Les modèles de synthèse ne sont pas inclus dans le jeu.
- Pour rejouer des échantillons, définir DICTUM_VOICE_DIR sur le dossier voice_runtime de la plateforme puis ICS_VOICE_CASES sur un manifeste JSON contenant des triplets [chemin WAV, identifiant ou -1, description]. Lancer `godot --headless --script tests/voix_banc.gd`. Les enregistrements et modèles de test sont externes. Le jeu Windows contient son propre décodeur français.
