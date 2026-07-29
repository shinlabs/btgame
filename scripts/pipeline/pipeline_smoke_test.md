# Pipeline locale Inkscape CLI → Godot 2D

Le déroulé humain obligatoire est défini dans
[`ANIMATION_WORKFLOW.md`](../../ANIMATION_WORKFLOW.md). Les commandes ci-dessous
ne remplacent jamais ses trois validations explicites.

## Objectif

Automatiser la production d’un personnage cut-out sans Blender :

1. conserver un SVG Inkscape éditable et vérifiable ;
2. prévisualiser les animations avec des transformations hiérarchiques
   compatibles `Bone2D`, sans lancer Godot ;
3. exporter chaque groupe `POSE_*` avec Inkscape en ligne de commande ;
4. associer chaque pièce à un `Bone2D` et à un pivot via un manifeste JSON ;
5. importer les textures dans Godot ;
6. les attacher au `Skeleton2D` existant ;
7. vérifier l’idle dans le personnage de production ;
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

## Phase 1 : idéation Inkscape uniquement

Pour commencer une animation à partir de la pose idle approuvée :

```bash
bash scripts/pipeline/start_animation_ideation.sh slide
```

Cette commande crée un SVG de travail séparé et son PNG de revue sous
`build/inkscape_character/ideation/slide/`. Il faut ensuite modifier uniquement
ce SVG et régénérer son aperçu avec Inkscape CLI. Ne lancez pas Godot avant
validation explicite de la ou des poses puis du GIF vectoriel.

Pour vérifier l’export complet de la source :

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

Après validation explicite du GIF vectoriel, le laboratoire générique de
fidélité se trouve dans :

```text
scenes/dev/stickman_animation_lab.tscn
```

Son rig lit directement le même fichier `.animation.json` que le prévisualiseur
SVG. Le parcours complet de fidélité se lance avec :

```bash
bash scripts/pipeline/godot_animation_fidelity.sh \
  assets/characters/stickman_v001/animations/<animation>.animation.json
```

La validation attend les marqueurs
`BTGAME_GODOT_KEYFRAMED_ANIMATION_OK`,
`BTGAME_GODOT_ANIMATION_CAPTURE_OK`, puis `BTGAME_GIF_OK`.

Le GIF capturé par Godot est conservé sous :

```text
assets/generated/characters/stickman_v001/combat/previews/<animation>_godot.gif
```

L’ancien chemin `scenes/dev/stickman_combat_idle_lab.tscn` est conservé comme
alias de compatibilité pour l’idle déjà validé.

## Validation du rig

```bash
bash scripts/pipeline/smoke_test.sh
```

Cette commande utilise le personnage idle approuvé :

```text
assets/characters/stickman_v001/stickman_v001.combat.character.json
```

Elle valide l’export CLI, l’import Godot, le nombre de pièces déclaré par le
manifeste, la conversion des JSON approuvés en `AnimationLibrary`, le rig natif,
les attaches déclaratives, la lecture par `AnimationPlayer` et l’intégration dans
`scenes/player/character_visual.tscn`, les déplacements gauche/droite et le
saut. Elle vérifie aussi que le joueur et l’ennemi possèdent des profils de
collision et des scènes visuelles distincts. Le visuel doit rester en `idle`
sans entrée et jouer `run_level1` pendant les déplacements au sol. Un saut
déclenché sans déplacement horizontal doit activer `jump_idle`, puis revenir
en `idle` dès l’atterrissage. Un saut avec une direction maintenue doit activer
`jump_run`, puis revenir vers `idle` ou `run_level1` selon l’entrée de
déplacement à la réception.

## Validation avec GIF

```bash
bash scripts/pipeline/smoke_test.sh --capture-gif
```

Le GIF idle Godot est écrit à l’emplacement :

```text
assets/generated/characters/stickman_v001/combat/previews/idle_combat_godot.gif
```

La capture ouvre brièvement une fenêtre Godot, car le rendu graphique réel
n’est pas disponible avec le mode `--headless`.

## Contrat du manifeste

Le manifeste idle doit fournir :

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

> Je veux faire de l’idéation sur une nouvelle animation : la glissade.

la boucle attendue est :

1. réutiliser le SVG idle, les groupes Near/Far et les pivots approuvés ;
2. créer un brouillon avec `start_animation_ideation.sh`, produire et présenter
   les poses Inkscape, sans lancer Godot ;
3. attendre la validation explicite des poses ;
4. créer le `.animation.json`, lancer `preview_animation.sh`, présenter le GIF
   vectoriel et itérer sans Godot ;
5. attendre la validation explicite du GIF vectoriel ;
6. lancer `godot_animation_fidelity.sh` et présenter le GIF Godot isolé ;
7. attendre la validation explicite du résultat Godot ;
8. sur demande explicite d’intégration, générer l’`AnimationLibrary` native avec
   `build_godot_animation_library.gd`, puis valider la scène de production ;
9. ne remplacer le renderer du joueur ou des ennemis que si l’intégration
   concerne aussi un nouvel asset visuel approuvé.

Le renderer générique se trouve dans
`scripts/player/cutout_character_renderer.gd`. Le laboratoire isolé utilise
`scripts/player/keyframed_cutout_rig.gd`; la production utilise
`scripts/player/native_cutout_rig.gd` et un `AnimationPlayer`.

## Résultats et logs

```text
build/inkscape_character/pipeline_report.txt
build/inkscape_character/logs/
build/inkscape_character/export_report.json
```
