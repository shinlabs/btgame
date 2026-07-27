# Pipeline locale Inkscape CLI → Godot 2D

## Objectif

Automatiser la production d’un personnage cut-out sans Blender :

1. conserver un SVG Inkscape éditable et vérifiable ;
2. exporter chaque groupe `CHR_*` avec Inkscape en ligne de commande ;
3. associer chaque pièce à un `Bone2D` et à un pivot via un manifeste JSON ;
4. importer les textures dans Godot ;
5. les attacher au `Skeleton2D` existant ;
6. vérifier une animation à vitesse ralentie ;
7. produire, sur demande, un GIF capturé depuis Godot.

Le SVG et le manifeste sont les sources. Les PNG et GIF sous
`assets/generated/characters/` sont des sorties déterministes.

## Configuration

Dans Git Bash, à la racine du dépôt :

```bash
bash scripts/pipeline/setup_local.sh
```

Configurer au minimum `INKSCAPE_BIN` et `GODOT_BIN` dans
`.btgame-tools.local`. `PYTHON_BIN` est optionnel : la pipeline essaie d’abord
la valeur configurée, puis le Python distribué avec Inkscape, `python3` et
`python`. Python doit fournir Pillow pour contrôler les PNG et construire le
GIF.

## Première validation : source Inkscape

```bash
bash scripts/pipeline/smoke_test.sh --export-only
```

Cette commande vérifie les IDs, exporte l’aperçu complet et les pièces, mais ne
lance pas encore Godot. Elle permet de présenter `source_preview.png` avant de
travailler sur l’animation.

## Validation du rig

```bash
bash scripts/pipeline/smoke_test.sh
```

Ces commandes utilisent par défaut le personnage de référence :

```text
assets/characters/stickman_v001/stickman_v001.character.json
```

Elle valide l’export CLI, l’import Godot, les quinze pièces, le rig natif et
l’animation `walk` à une vitesse de `0.1`.

## Validation avec GIF

```bash
bash scripts/pipeline/smoke_test.sh --capture-gif
```

Le GIF est écrit à l’emplacement `animation_preview` du manifeste :

```text
assets/generated/characters/stickman_v001/previews/walk.gif
```

La capture ouvre brièvement une fenêtre Godot, car le rendu graphique réel
n’est pas disponible avec le mode `--headless`.

## Tester un autre personnage

```bash
bash scripts/pipeline/smoke_test.sh \
  assets/characters/my_character_v001/my_character_v001.character.json \
  --capture-gif
```

Le manifeste doit fournir :

- le SVG source ;
- le dossier de sortie ;
- la taille de page ;
- pour chaque pièce : ID Inkscape, fichier PNG, chemin de `Bone2D`, pivot et
  ordre d’affichage.

Chaque groupe exporté occupe une page transparente complète. Le pivot donné en
coordonnées de page est placé sur l’origine de l’os. Cette convention rend
l’export déterministe et évite de recalculer des offsets à partir de bounding
boxes variables.

## Boucle de travail assistée

Pour une demande telle que :

> Fais-moi un stickman simple, en pose idle, avec une seule animation marche.

la boucle attendue est :

1. générer une nouvelle version du SVG et de son manifeste ;
2. exporter seulement la source Inkscape et présenter
   `source_preview.png` pour validation ;
3. après validation, lancer le rig isolé et présenter le GIF ;
4. après validation du mouvement, ouvrir
   `scenes/dev/inkscape_character_lab.tscn` dans Godot ;
5. ne remplacer le renderer du joueur ou des ennemis qu’après validation
   explicite.

Le renderer générique se trouve dans
`scripts/player/cutout_character_renderer.gd`. Il réutilise le rig et les poses
de `prototype_character_rig.gd`.

## Résultats et logs

```text
build/inkscape_character/pipeline_report.txt
build/inkscape_character/logs/
build/inkscape_character/export_report.json
```
