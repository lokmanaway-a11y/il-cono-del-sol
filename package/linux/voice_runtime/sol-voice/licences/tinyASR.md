# tinyASR et Silero VAD

Le moteur et les poids quantifiés `fr-de.tzf` proviennent de tinyASR à la révision `c2e03f26442ab2e4b9e14c3919a85eede2f86d84`, sous licence Apache 2.0. Les auteurs décrivent un entraînement principalement sur YODAS v3, dont la fiche recense les attributions audio. [Code et modèle](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84) · [Fiche YODAS v3](https://huggingface.co/datasets/espnet/yodas3)

Le détecteur vocal `silero_vad.onnx` distribué avec tinyASR est issu de Silero VAD. Copyright 2020-présent Silero Team, licence MIT. [Projet Silero VAD](https://github.com/snakers4/silero-vad)

Il Cono del Sol ajoute à la bibliothèque une entrée de décodage pour les énoncés déjà segmentés par le jeu, utilisée quand la détection de parole interne ne produit aucun mot.
