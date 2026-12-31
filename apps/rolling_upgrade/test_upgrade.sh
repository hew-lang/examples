#!/usr/bin/env bash
# Upgrade the order service from version 1 to 2 while a version 1 shop orders.
# Usage: test_upgrade.sh DIRECTORY_WITH_BUILT_PROGRAMS
set -euo pipefail

source_dir="$(cd "$(dirname "$0")" && pwd)"
bin_dir="$(cd "$1" && pwd)"
hew="$(realpath "$(command -v "${HEW_BIN:-hew}")")"
orders=30

work_dir="$(mktemp -d)"
v1="" v2="" shop=""
cleanup() {
    for pid in $v1 $v2 $shop; do kill "$pid" 2>/dev/null || true; done
    rm -rf "$work_dir"
}
trap cleanup EXIT
cd "$work_dir"

fail() {
    echo "error: $1" >&2
    tail -n 99 ./*.log >&2
    exit 1
}

# Waits up to 20 seconds for a line in a log.
wait_for() {
    for _ in $(seq 200); do
        if grep -q "$1" "$2" 2>/dev/null; then return; fi
        sleep 0.1
    done
    fail "no '$1' in $2"
}

"$hew" wire check "$source_dir/orders_v2.hew" --against "$source_dir/orders_v1.hew"

"$hew" node authority --key authority.key >/dev/null
for member in v1 v2 shop; do
    "$hew" node admit --authority authority.key --key "$member.key" --output "$member.enrollment" >/dev/null
done

"$bin_dir/server_v1" >v1.log 2>&1 &
v1=$!
wait_for "orders v1 on" v1.log
"$bin_dir/shop" "$orders" >shop.log 2>&1 &
shop=$!
wait_for "^#5: out of stock" shop.log

"$bin_dir/server_v2" >v2.log 2>&1 &
v2=$!
wait_for "orders v2 on" v2.log
wait_for "^#10: " shop.log
kill "$v1"
wait "$v1" || fail "version 1 did not stop cleanly"
v1=""

wait "$shop" || fail "the shop did not finish"
shop=""
kill "$v2"
wait "$v2" || fail "version 2 did not stop cleanly"
v2=""

cat shop.log
answered="$(grep -Ec '^#[0-9]+: (accepted|out of stock|an answer from a newer server)' shop.log)"
[ "$answered" -eq "$orders" ] || fail "$answered of $orders orders were answered"
grep -q "^#$orders: an answer from a newer server" shop.log || fail "version 2 never answered"
echo "All $orders orders were answered across the upgrade."
