#!/usr/bin/env bash
# Codegen-check every selected tracked Hew program with the chosen compiler.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

HEW_BIN="$(command -v "${HEW_BIN:-hew}" || true)"

if [ -z "$HEW_BIN" ]; then
    echo "error: no Hew compiler found; put hew on PATH or set HEW_BIN." >&2
    exit 2
fi

# This variable selects bootstrap's source checkout, never compiler imports.
unset HEW_ECOSYSTEM_DIR
if [[ ! -d "$REPO_ROOT/applications/.hew/packages" ]]; then
    echo "error: application workspace is missing; run make packages first." >&2
    exit 2
fi
# Optional tracked pathspecs make focused checks use the ordinary check flow.
if [ "$#" -eq 0 ]; then
    set -- '*.hew'
fi

n_pass=0
n_sources=0
declare -a failures=()
work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

while IFS= read -r -d '' source; do
    n_sources=$((n_sources + 1))
    rel="${source#"$REPO_ROOT/"}"
    # Tests have no entry point, and neither do files that only others import.
    if [[ "$rel" == tests/* ]] || ! grep -Eq '^(fn main\(|#\[export\()' "$source"; then
        "$HEW_BIN" check "$source" || failures+=("$rel: check failed")
        continue
    fi
    diag="$(
        cd "$work_dir"
        "$HEW_BIN" build "$source" --emit-obj -o "$work_dir/program.o" 2>&1
    )" && status=0 || status=$?

    if [ "$status" -eq 0 ]; then
        printf 'pass                %s\n' "$rel"
        n_pass=$((n_pass + 1))
    else
        failures+=("$rel: exit $status")
        printf 'failure             %s\n%s\n' "$rel" "$diag" >&2
    fi
done < <(git -C "$REPO_ROOT" ls-files -z -- "$@" | while IFS= read -r -d '' rel; do if [[ "$rel" == *.hew ]]; then printf '%s\0' "$REPO_ROOT/$rel"; fi; done)

if [ "$n_sources" -eq 0 ]; then
    echo "error: no tracked Hew sources matched the selected paths." >&2
    exit 2
fi
echo
echo "pass: $n_pass"

if [ "${#failures[@]}" -gt 0 ]; then
    printf 'failure: %s\n' "${failures[@]}" >&2
    exit 1
fi

echo "RESULT: PASS — every selected tracked Hew source compiles."
