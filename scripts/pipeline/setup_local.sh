#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"
CONFIG_FILE="$REPO_ROOT/.btgame-tools.local"
EXAMPLE_FILE="$REPO_ROOT/.btgame-tools.example"
GITIGNORE_FILE="$REPO_ROOT/.gitignore"

echo "=== Configuration locale du pipeline btgame ==="
echo "Dépôt : $REPO_ROOT"
echo

[[ -f "$EXAMPLE_FILE" ]] || {
    echo "ERREUR : fichier manquant : $EXAMPLE_FILE" >&2
    exit 1
}

if [[ -f "$CONFIG_FILE" ]]; then
    echo "[OK] Configuration existante conservée : .btgame-tools.local"
else
    cp "$EXAMPLE_FILE" "$CONFIG_FILE"
    echo "[OK] Configuration créée : .btgame-tools.local"
fi

touch "$GITIGNORE_FILE"

append_ignore_rule() {
    local rule="$1"
    if ! grep -Fxq "$rule" "$GITIGNORE_FILE"; then
        printf '%s\n' "$rule" >> "$GITIGNORE_FILE"
        echo "[OK] Ajout à .gitignore : $rule"
    else
        echo "[OK] Déjà ignoré : $rule"
    fi
}

append_ignore_rule ".btgame-tools.local"
append_ignore_rule "build/"

chmod +x "$REPO_ROOT/scripts/pipeline/setup_local.sh"          "$REPO_ROOT/scripts/pipeline/smoke_test.sh" 2>/dev/null || true

echo
echo "Configuration prête."
echo "Commande suivante :"
echo "  bash scripts/pipeline/smoke_test.sh"
