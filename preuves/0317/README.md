# Il Cono del Sol · 0.3.17

[Vidéo en jeu](Incantations.mp4) · [Résultats par mot](Voix.md) · [2 194 essais](voix.tsv) · [Traces](verification.txt)

![Fiche de Répulsion céleste dans la sélection des incantations](Selection.png)

## Ce que change cette version

La carte s’appelle **Répulsion céleste**. Sa fiche indique « Répulsion céleste » ou « Shinra Tensei ». Les deux formules renvoient le même nom et partagent une recharge de 13 s. On peut les utiliser même si Répulsion simple est aussi équipée. La sélection retrouve la bonne fiche en revenant sur le premier emplacement.

Le décodeur local commence à travailler pendant les 320 ms de silence de fin. Si une nouvelle syllabe arrive, le jeu ignore la réponse provisoire et conserve la suite. Cette protection permet de distinguer « Répulsion » de « Répulsion céleste » quand la deuxième partie commence doucement. Le gain tient mieux compte des entrées faibles. Pour les mots incertains, le moteur peut relire le même extrait en privilégiant les noms des sorts. Il doit toujours confirmer une formule complète.

## Délai de reconnaissance en millisecondes

| Version | Série 1 | Série 2 | Série 3 | Médiane des 24 essais |
|---|---:|---:|---:|---:|
| 0.3.16 | 504 | 485 | 479 | 493 |
| 0.3.17 | 359,5 | 374 | 338,5 | 353 |

Le script `tests/voix_delai.gd` rejoue les mêmes huit fichiers à cadence réelle trois fois par version sur la même machine Linux, dans le même ordre. Les 24 commandes par version ont été reconnues. Le délai va de la dernière trame de parole selon le détecteur au signal envoyé au jeu. Il comprend l’attente du silence, la transcription et l’éventuelle relecture. Le délai du pilote micro, le rendu et le réseau ne sont pas inclus. Chaque exécution charge le PCK exporté et son moteur natif Linux, Godot 4.7.2 sans rendu. Le son est injecté par trames de 40 ms après la capture.

## Contrôles en partie

- Avec PulseAudio, la sortie du jeu et l’entrée du micro virtuel sont séparées. Les deux incantations de Répulsion céleste produisent chacune un seul lancement du sort 19. La cible passe de 100 à 46 PV après l’impact contre le mur, avec un plaquage. La recharge du sort 2 reste disponible.
- Deux enregistrements humains de « Répulsion » déclenchent le cône et projettent le mannequin de 7,01 m. La Sphère s’active. La première vérification de Hiraishin sur l’export final a échoué. Les trois nouveaux essais isolés ont réussi 3 fois sur 3. Ces lectures ne reproduisent pas un micro physique Windows.
- Les contrôles de simulation couvrent la propagation vers trois cibles, le plaquage mural pendant 1 s, Rika, Barrage et deux pairs WebRTC en local. La scène principale et Kasumi démarrent en mode de compatibilité OpenGL sur Mesa llvmpipe. Pas de nouveau test Internet ni de mesure des performances GPU.
- La vidéo montre la sélection et deux combats enregistrés avec le mode film de Godot. Des fichiers WAV générés avec Piper, voix [SIWIS](https://huggingface.co/rhasspy/piper-voices/blob/main/fr/fr_FR/siwis/medium/MODEL_CARD), alimentent le moteur de reconnaissance, dont le signal déclenche le sort. L’audio des incantations et les légendes sont ajoutés au montage. Le rendu à cadence fixe ne sert pas à mesurer le délai.

Le mode de vérification syntaxique seule de Godot (`--check-only`) a signalé à la fermeture une déconnexion du signal `frame_pre_draw` dans Effekseer. Le lancement du jeu, le rendu des deux clips et les tests en partie n’ont pas reproduit cette erreur.
