#!/usr/bin/env bash
# Check source checkout preservation and the compiler environment boundary.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
project="$work/project with spaces"
source="$work/user checkout"
mkdir -p "$project/scripts" "$project/applications" "$source/db/sqlite"
cp "$root/scripts/bootstrap-packages.sh" "$project/scripts/"
printf '[package]\nname="hew.db.sqlite"\nversion="0.4.0"\n' > "$source/db/sqlite/hew.toml"
printf 'user native source\n' > "$source/untracked.c"
for cache in .git target build .hew; do
    mkdir -p "$source/$cache"
    touch "$source/$cache/do-not-copy"
done
compiler="$work/hew"
cat > "$compiler" <<'COMPILER'
#!/usr/bin/env bash
set -euo pipefail
[ "${HEW_ECOSYSTEM_DIR+x}" != x ]
[ "$*" = 'pkg install --locked' ]
COMPILER
chmod +x "$compiler"
bootstrap() {
    HEW_BIN="$compiler" HEW_ECOSYSTEM_DIR="$source" "$project/scripts/bootstrap-packages.sh"
}
bootstrap
cmp "$source/untracked.c" "$project/.hew/ecosystem/untracked.c"
for cache in .git target build .hew; do
    test ! -e "$project/.hew/ecosystem/$cache/do-not-copy"
done
mkdir -p "$project/.hew/ecosystem/target"
touch "$project/.hew/ecosystem/target/keep-native-cache"
printf 'updated user native source\n' > "$source/untracked.c"
bootstrap
cmp "$source/untracked.c" "$project/.hew/ecosystem/untracked.c"
test -f "$project/.hew/ecosystem/target/keep-native-cache"
HEW_BIN="$compiler" HEW_ECOSYSTEM_DIR="$project/.hew/ecosystem" "$project/scripts/bootstrap-packages.sh"
nested="$project/.hew/ecosystem/nested checkout"
mkdir -p "$nested/db/sqlite"
cp "$source/db/sqlite/hew.toml" "$nested/db/sqlite/hew.toml"
if HEW_BIN="$compiler" HEW_ECOSYSTEM_DIR="$nested" "$project/scripts/bootstrap-packages.sh" >"$work/nested-refusal.log" 2>&1; then
    echo 'error: bootstrap accepted a source inside its managed snapshot' >&2
    exit 1
fi
test -f "$nested/db/sqlite/hew.toml"
mkdir -p "$project/db/sqlite"
cp "$source/db/sqlite/hew.toml" "$project/db/sqlite/hew.toml"
if HEW_BIN="$compiler" HEW_ECOSYSTEM_DIR="$project" "$project/scripts/bootstrap-packages.sh" >"$work/ancestor-refusal.log" 2>&1; then
    echo 'error: bootstrap accepted a source containing its managed snapshot' >&2
    exit 1
fi
test -f "$project/db/sqlite/hew.toml"
mv "$project/.hew/ecosystem" "$work/previous-snapshot"
ln -s "$source" "$project/.hew/ecosystem"
if bootstrap >"$work/refusal.log" 2>&1; then
    echo 'error: bootstrap accepted a managed destination symlink' >&2
    exit 1
fi
test -f "$source/target/do-not-copy"
printf 'updated user native source\n' | cmp - "$source/untracked.c"
echo 'PASS bootstrap: source refresh, cache reuse, clean compiler environment and symlink refusal'
