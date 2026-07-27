# Smoke test du pipeline local

## Objectif

Valider sans toucher aux assets du jeu :

1. SVG lu par Inkscape ;
2. export PNG ;
3. Blender lancé sans interface ;
4. génération d'un `.blend` ;
5. rendu PNG ;
6. export GLB ;
7. import Godot headless ;
8. instanciation du GLB.

## Installation

Dans Git Bash, à la racine du dépôt :

```bash
bash scripts/pipeline/setup_local.sh
```

## Exécution

```bash
bash scripts/pipeline/smoke_test.sh
```

## Résultat attendu

```text
STATUT : SUCCÈS
SMOKE TEST PASSED
```

Rapport :

```text
build/pipeline_smoke/pipeline_smoke_report.txt
```

Logs :

```text
build/pipeline_smoke/logs/
```
