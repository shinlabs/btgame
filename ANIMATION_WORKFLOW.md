# Workflow canonique d’animation 2D

Ce document est la référence obligatoire pour toute création ou modification
d’animation de personnage dans BTGame.

Exemple de demande concernée :

> Je veux faire de l’idéation sur une nouvelle animation : la glissade.

Le workflow validé avec `idle_combat` est la référence. Une nouvelle
conversation doit reprendre les fichiers approuvés existants ; elle ne doit ni
redessiner le personnage, ni recommencer le rig, ni passer directement dans
Godot par défaut.

## Voie de réutilisation d’un artefact déjà validé

Le workflow complet reste obligatoire pour toute nouvelle silhouette, nouvelle
pose déterminante ou nouveau mouvement qui doit être évalué visuellement.
Cependant, l’utilisateur peut demander explicitement de commencer directement
à une phase ultérieure lorsqu’il sait que le travail peut réutiliser un
artefact déjà validé et versionné sur `master`.

Avant de sauter une phase, l’agent doit :

1. synchroniser le worktree avec le `master` demandé par l’utilisateur ;
2. identifier le commit et les chemins exacts des sources réutilisées ;
3. confirmer que le nouveau travail ne modifie pas ce que les phases sautées
   avaient pour objet de valider ;
4. consigner dans son compte rendu l’autorisation explicite, la provenance et
   les validations antérieures réutilisées.

Une validation réutilisée n’a pas à être recréée artificiellement. Les phases
restantes conservent leurs validations normales. Si le travail introduit ensuite
une silhouette, une pose ou un mouvement non couvert par la source validée,
reprendre à la première phase concernée. Un agent ne peut jamais s’autoriser
lui-même cette voie à partir de la seule présence d’un fichier sur `master`.

## Sources de référence

- silhouette et pose idle approuvées :
  `assets/characters/stickman_v001/source/poses/stickman_v001_idle_combat.svg`
- rig de prévisualisation et pivots :
  `assets/characters/stickman_v001/stickman_v001.preview_rig.json`
- format de keyframes de référence :
  `assets/characters/stickman_v001/animations/idle_combat.animation.json`
- manifeste des pièces Godot :
  `assets/characters/stickman_v001/stickman_v001.combat.character.json`
- rig Godot de production :
  `scenes/player/character_visual.tscn`
- rig ennemi indépendant :
  `scenes/enemies/enemy_visual.tscn`
- laboratoire Godot :
  `scenes/dev/stickman_animation_lab.tscn`

`Near` désigne toujours le côté proche du joueur et `Far` le côté éloigné.
Dans le rig Godot historique, `Near` se mappe vers `*Front*` et `Far` vers
`*Back*`.

## Phase 1 — Idéation visuelle dans Inkscape uniquement

Objectif : valider la silhouette et les poses clés avant de penser à
l’animation technique.

1. repartir du SVG idle approuvé ;
2. créer un SVG de travail séparé pour l’animation demandée ;
3. conserver les groupes de membres et les pivots Near/Far ;
4. modifier uniquement le SVG ;
5. exporter une image PNG avec Inkscape CLI ;
6. montrer cette image à l’utilisateur et itérer.

Pour une animation possédant plusieurs poses déterminantes, présenter
séparément les poses utiles : anticipation, contact, passage, extension,
récupération, etc.

Pendant cette phase, il est interdit de :

- lancer Godot ;
- modifier un fichier `.gd` ou `.tscn` ;
- intégrer le personnage dans une scène ;
- utiliser le rendu Godot comme outil de dessin ;
- écraser le SVG idle approuvé.

### Validation obligatoire 1

Ne passer à la phase 2 qu’après une validation explicite de l’utilisateur sur
la ou les poses Inkscape. Une absence de remarque n’est pas une validation.

## Phase 2 — Animation vectorielle rapide

Objectif : valider le mouvement sans lancer Godot.

1. créer ou modifier
   `assets/characters/stickman_v001/animations/<animation>.animation.json` ;
2. réutiliser `stickman_v001.preview_rig.json` et ses pivots ;
3. traduire les poses approuvées en rotations et translations hiérarchiques ;
4. générer le GIF avec :

```bash
bash scripts/pipeline/preview_animation.sh \
  assets/characters/stickman_v001/animations/<animation>.animation.json
```

Le générateur place toutes les images dans un sprite sheet SVG, appelle
Inkscape une seule fois, puis assemble le GIF. C’est la boucle normale
d’itération sur le timing, les arcs, les appuis et les poses intermédiaires.

Pendant cette phase, il est interdit de lancer Godot. Une modification du GIF
se fait dans le SVG, le rig de prévisualisation ou le fichier de keyframes, pas
dans une scène Godot.

### Validation obligatoire 2

Ne passer à la phase 3 qu’après validation explicite du GIF vectoriel par
l’utilisateur.

## Phase 3 — Fidélité dans le laboratoire Godot

Objectif : confirmer l’import, les pivots, les couches et l’interpolation dans
le moteur réel.

Le rig Godot doit lire le même fichier `.animation.json` que le GIF vectoriel.
Il ne faut pas réécrire l’animation une seconde fois en GDScript.

Commande générique :

```bash
bash scripts/pipeline/godot_animation_fidelity.sh \
  assets/characters/stickman_v001/animations/<animation>.animation.json
```

Cette étape peut :

- importer les textures dans Godot ;
- valider le `Skeleton2D`/`Bone2D` en headless ;
- ouvrir brièvement le laboratoire graphique ;
- capturer et assembler le GIF Godot.

Elle reste confinée aux scènes `scenes/dev/`. Elle ne remplace pas le
personnage du joueur ou des ennemis.

### Validation obligatoire 3

Le GIF Godot et, si nécessaire, le laboratoire interactif doivent être validés
explicitement par l’utilisateur avant toute intégration dans les scènes de jeu.

## Phase 4 — Intégration de production

Cette phase n’est autorisée que si l’utilisateur demande explicitement de
brancher l’animation ou le nouveau renderer dans le jeu.

Les `.animation.json` approuvés restent les sources d’autorité, mais la
production ne les lit pas directement. Le `skeleton-asset-integrator` doit les
convertir en `AnimationLibrary` native avec :

```bash
godot --headless --path . \
  --script res://scripts/pipeline/build_godot_animation_library.gd
```

Le résultat versionné est
`assets/generated/characters/stickman_v001/combat/stickman_v001.animation_library.tres`.
`scenes/player/character_visual.tscn` le lit avec `AnimationPlayer`. Le lecteur
`keyframed_cutout_rig.gd` reste réservé au laboratoire isolé afin de comparer
directement le JSON approuvé avant conversion.

Une animation supplémentaire ne doit être ajoutée au manifeste ou à la
bibliothèque native qu’après les validations applicables : soit les trois
validations du workflow complet, soit les validations restantes d’une voie de
réutilisation explicitement autorisée et documentée.

Le joueur et l’ennemi possèdent des scènes visuelles et des profils de
collision indépendants. Une intégration de production doit cibler explicitement
le joueur, l’ennemi ou les deux ; elle ne doit jamais supposer qu’une
modification du joueur se propage automatiquement aux ennemis.

Préserver l’interface de `scripts/player/character_visual.gd`, les pièces
d’attachement et la compatibilité bullet time. Vérifier au minimum :

- présence de l’animation dans l’`AnimationLibrary` générée ;
- lecture effective par `AnimationPlayer`, jamais par le lecteur JSON du
  laboratoire ;
- pause et reprise ;
- interpolation à vitesse normale ;
- lisibilité d’une pose intermédiaire ;
- lecture à vitesse `0.1` ;
- absence de glissement ou de rupture aux articulations.

## Règles de reprise dans une nouvelle conversation

Lorsqu’une conversation commence par « idéation sur une nouvelle animation » :

1. lire ce document et `PROJECT_VISION.md` ;
2. vérifier `git status --short --branch` ;
3. identifier la dernière pose et le dernier rig approuvés ;
4. commencer en phase 1 avec Inkscape uniquement ;
5. annoncer clairement la phase active et la prochaine validation humaine ;
6. ne jamais franchir automatiquement une validation.

Si l’utilisateur demande explicitement de réutiliser une base validée sur
`master` et de commencer plus tard dans le workflow, appliquer la voie de
réutilisation ci-dessus au lieu de forcer artificiellement une reprise en
phase 1.

Le workflow ne change que sur demande explicite de l’utilisateur.
