#!/usr/bin/env bash
set -Eeuo pipefail

print_section() {
    printf '\n=== %s ===\n' "$1"
}

fail() {
    printf 'ERREUR : %s\n' "$1" >&2
    exit "${2:-1}"
}

require_file() {
    local path="$1"
    [[ -f "$path" ]] || fail "Fichier manquant : $path"
}

require_nonempty_file() {
    local path="$1"
    [[ -s "$path" ]] || fail "Fichier absent ou vide : $path"
}

resolve_executable() {
    local value="$1"

    if [[ "$value" == */* || "$value" == *\\* ]]; then
        [[ -f "$value" ]] || return 1
        printf '%s\n' "$value"
        return 0
    fi

    command -v "$value"
}

require_executable() {
    local variable_name="$1"
    local value="${!variable_name:-}"

    [[ -n "$value" ]] || fail "Variable non définie : $variable_name"

    local resolved
    if ! resolved="$(resolve_executable "$value")"; then
        fail "Exécutable introuvable pour $variable_name : $value"
    fi

    printf '%s\n' "$resolved"
}

run_logged() {
    local label="$1"
    local log_file="$2"
    shift 2

    printf '[RUN] %s\n' "$label"

    if "$@" >"$log_file" 2>&1; then
        printf '[OK]  %s\n' "$label"
    else
        local code=$?
        printf '[FAIL] %s — code %s\n' "$label" "$code" >&2
        printf '%s\n' "----- Dernières lignes du log -----" >&2
        tail -n 40 "$log_file" >&2 || true
        return "$code"
    fi
}
