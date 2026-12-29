# Effets Effekseer

`debris.efkproj` rassemble poussière, maçonnerie et étincelles.
`shockwave.efkproj` anime trois fronts successifs, orientés et colorés
dans le jeu. Les textures PNG et les deux projets ont été créés pour
Il Cono del Sol. Les ressources `.res` sont chargées par
`art/effekseer.gd` avec EffekseerForGodot4 1.80.7.

Pour réexporter les effets, utilisez Effekseer 1.80.7 depuis la racine
du projet. Les exportations `.efkefc` temporaires conservent les chemins
relatifs des textures, puis Godot génère les deux ressources du jeu.

```sh
for effect in debris shockwave; do
  source="$PWD/art/effekseer/$effect"
  Effekseer -cui -in "$source.efkproj" -o "$source.efkefc"
done
godot --headless --editor --import
godot --headless --script res://tools/effekseer_import.gd
```

La commande suivante montre, de gauche à droite, un impact de démolition,
une onde de poing chargé et une onde de Répulsion. Elle enregistre un
instantané et vérifie que les émetteurs sont libérés.

```sh
godot --rendering-method gl_compatibility --resolution 1120x570 \
  --audio-driver Dummy --fixed-fps 60 --script res://tests/dust_preview.gd \
  -- /tmp/sol-effekseer.png
```

[Effekseer 1.80.7](https://github.com/effekseer/Effekseer/releases/tag/1807)
