#!/usr/bin/env bash
# Materialize ecosystem sources as members of the examples' virtual workspace.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
HEW_BIN="$(command -v "${HEW_BIN:-hew}" || true)"
# Keep application sources at the revision used by the locked packages.
ECOSYSTEM_REV="ab1096e36eac08324608eadf8fcd78d93018025c"

if [ -z "$HEW_BIN" ] || [ ! -x "$HEW_BIN" ]; then
    echo "error: no Hew compiler found; put hew on PATH or set HEW_BIN." >&2
    exit 2
fi
if ! command -v rsync >/dev/null; then
    echo "error: rsync is required to prepare the ecosystem workspace." >&2
    exit 2
fi

# These managed destinations must not redirect refreshes into another checkout.
for managed in "$REPO_ROOT/.hew" "$REPO_ROOT/.hew/ecosystem" "$REPO_ROOT/.hew/ecosystem-source"; do
    if [ -L "$managed" ]; then
        echo "error: refusing a symlink at managed workspace path $managed" >&2
        exit 2
    fi
done

ecosystem_dir="${HEW_ECOSYSTEM_DIR:-$REPO_ROOT/.hew/ecosystem-source}"
if [ -z "${HEW_ECOSYSTEM_DIR:-}" ]; then
    if [ ! -e "$ecosystem_dir" ]; then
        mkdir -p "$(dirname "$ecosystem_dir")"
        git clone https://github.com/hew-lang/ecosystem.git "$ecosystem_dir"
    fi
    if [ "$(git -C "$ecosystem_dir" rev-parse HEAD)" != "$ECOSYSTEM_REV" ]; then
        if [ -n "$(git -C "$ecosystem_dir" status --porcelain)" ]; then
            echo "error: refusing to replace modified ecosystem sources at $ecosystem_dir" >&2
            exit 2
        fi
        git -C "$ecosystem_dir" fetch --quiet origin "$ECOSYSTEM_REV"
        git -C "$ecosystem_dir" checkout --detach "$ECOSYSTEM_REV"
    fi
fi

if [ ! -f "$ecosystem_dir/db/sqlite/hew.toml" ]; then
    echo "error: HEW_ECOSYSTEM_DIR does not contain the expected ecosystem packages." >&2
    exit 2
fi
ecosystem_dir="$(cd "$ecosystem_dir" && pwd -P)"
workspace_dir="$REPO_ROOT/.hew/ecosystem"
if [ "$ecosystem_dir" != "$workspace_dir" ]; then
    case "$ecosystem_dir/" in
        "$workspace_dir/"*)
            echo "error: ecosystem source must not be inside the managed snapshot" >&2
            exit 2 ;;
    esac
    case "$workspace_dir/" in
        "$ecosystem_dir/"*)
            echo "error: ecosystem source must not contain the managed snapshot" >&2
            exit 2 ;;
    esac
fi
mkdir -p "$workspace_dir"
# Workspace members must resolve below their root. Copy the working tree,
# including useful untracked source, without changing the supplied checkout.
# Checksums avoid rewriting unchanged files and native build inputs.
if [ "$ecosystem_dir" != "$(cd "$workspace_dir" && pwd -P)" ]; then
    rsync --archive --checksum --delete \
        --exclude=.git --exclude=target --exclude=build --exclude=.hew \
        "$ecosystem_dir/" "$workspace_dir/"
fi

(
    cd "$REPO_ROOT/applications"
    # Only bootstrap reads HEW_ECOSYSTEM_DIR. Compiler operations resolve the
    # checked workspace paths instead of a second package search override.
    env -u HEW_ECOSYSTEM_DIR "$HEW_BIN" pkg install --locked
)
