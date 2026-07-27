# Pipeline locale Inkscape CLI → Godot 2D

## Objectif

Automatiser la production d’un personnage cut-out sans Blender :

1. conserver un SVG Inkscape éditable et vérifiable ;
2. prévisualiser les animations avec des transformations hiérarchiques
   compatibles `Bone2D`, sans lancer Godot ;
3. exporter chaque groupe `CHR_*` avec Inkscape en ligne de commande ;
4. associer chaque pièce à un `Bone2D` et à un pivot via un manifeste JSON ;
5. importer les textures dans Godot ;
6. les attacher au `Skeleton2D` existant ;
7. vérifier une animation à vitesse ralentie ;
8. produire, sur demande, un GIF de fidélité capturé depuis Godot.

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

## Itération rapide de l’animation

Une fois la pose Inkscape validée, générer le GIF vectoriel sans lancer Godot :

```bash
bash scripts/pipeline/preview_animation.sh \
  assets/characters/stickman_v001/animations/idle_combat.animation.json
```

Le prévisualiseur :

- lit le SVG validé et son fichier `.preview_rig.json` ;
- applique des rotations et translations hiérarchiques autour des mêmes pivots
  que les futurs `Bone2D` ;
- place toutes les images dans un sprite sheet SVG temporaire ;
- appelle Inkscape une seule fois ;
- découpe le PNG obtenu et assemble le GIF avec Pillow.

Les fichiers temporaires sont écrits sous :

```text
build/inkscape_character/animation_preview/<animation>/
```

Le GIF de revue versionnable est écrit à l’emplacement `output_gif` du fichier
d’animation. Pour le stickman :

```text
assets/generated/characters/stickman_v001/previews/idle_combat.gif
```

Les noms `Near` et `Far` décrivent uniquement la profondeur par rapport au
joueur : `Near` est au premier plan et correspond aux chaînes `*Front*` du rig
Godot actuel ; `Far` est derrière le corps et correspond aux chaînes `*Back*`.

Ce GIF est très proche du futur résultat Godot pour la pose, les pivots,
l’interpolation et les transformations squelettiques. Il ne valide toutefois
pas encore l’import des textures, le filtrage, le renderer ni l’exécution réelle
dans Godot. La capture Godot reste donc la validation de fidélité finale.

Pour l’idle de combat validé, le laboratoire de fidélité se trouve dans :

```text
scenes/dev/stickman_combat_idle_lab.tscn
```

Son rig lit directement le même fichier `idle_combat.animation.json` que le
prévisualiseur SVG. La validation headless attend le marqueur :

```text
BTGAME_GODOT_COMBAT_IDLE_OK
```

Le GIF capturé par Godot est conservé sous :

```text
assets/generated/characters/stickman_v001/combat/previews/idle_combat_godot.gif
```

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
2. produire et présenter la pose Inkscape pour validation ;
3. après validation de la pose, créer le `.preview_rig.json` et le fichier
   `.animation.json` ;
4. lancer `preview_animation.sh`, présenter le GIF vectoriel et itérer sans
   Godot jusqu’à validation du mouvement ;
5. après validation du mouvement, lancer le rig Godot isolé et produire le GIF
   de fidélité ;
6. après validation de fidélité, ouvrir
   `scenes/dev/inkscape_character_lab.tscn` dans Godot ;
7. ne remplacer le renderer du joueur ou des ennemis qu’après validation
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
