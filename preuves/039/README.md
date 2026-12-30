# Il Cono del Sol 0.3.9

## En jeu

- [La sélection de Polly](Polly.png), [la téléportation en vol](Saut.png) et [la séquence avec son](Hiraishin.mp4). Le test appuie sur X puis sur 1 en mode clavier. Images du moteur à pas fixe, avec une reprise latérale et un recadrage au ralenti sur le kunai. Le lancer a parcouru 12,26 m avant l’échange. Les deux tests vocaux séparés utilisent le mixeur virtuel.
- [Effacement en jeu puis de profil et au ralenti](Effacement.mp4). La simulation applique immédiatement le déplacement. Le rendu de la faille rejoint le centre final du mannequin à 9,95 m de son centre initial. Vidéo sans son.
- Paume des mille mains, à [0,58 s](palms-058.png), [0,84 s](palms-084.png) et [0,98 s](palms-098.png). Le torse, les bras et les mains partagent le même fondu. Le script mesure les raccords aux épaules, aux coudes et aux poignets sur trois trajectoires.

Les [contrôles de simulation et du rendu](simulation.txt) et les [tests de reconnaissance](voix.txt) détaillent les résultats. Les WAV humains historiques ne comprennent pas Hiraishin. La validation de ce nouveau mot repose sur des voix de synthèse.

## Réseau

1. [Manche locale de six minutes](manche-complete.txt) avec [kunai planté](client-ancre.png), [mi-temps](client-middle.png), [classement invité](client-results.png), [classement hôte](host-results.png) et [retour au salon](client-return.png). [Duel local court avec Polly](duel-local.txt), [admission et capacité](admissions.txt), [sonde WSS locale](wss-local.txt). Le test TLS emploie une paire de clés éphémère locale. Il n’établit aucun accès public.
2. Le [premier essai public](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52654620679) enregistre le tunnel à 5,4 s, puis échoue à la publication du nom. [Nouvelle vérification par UDP et HTTPS](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52655433107). Deux serveurs DNS Cloudflare ont également répondu NXDOMAIN de 25 à 200 s [avec dig](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52655697302). [Sous Windows avec HTTP2](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52656095817), enregistrement à 5,3 s mais aucune admission avant le délai de cet essai. [Essai avec attente prolongée réussi](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52656315430). Après un enregistrement à 3,8 s, le lien était prêt à 698,4 s. Les deux processus Godot sur un même serveur Linux ont confirmé leur admission par WSS. Il s’agit du vrai service Quick Tunnel.

## Paquet Windows 0.3.9

[Le test Windows du ZIP](https://github.com/lokmanaway-a11y/il-cono-del-sol/actions/runs/52657586021) a extrait le paquet, démarré le jeu sans rendu et observé le chargement de la scène, le surveillant et cloudflared. Aucun processus auxiliaire restant après la fermeture normale. Le ZIP publié a été téléchargé et comparé fichier par fichier aux 39 fichiers locaux. Le lancement Wine a aussi été répété après libération du port de test.
