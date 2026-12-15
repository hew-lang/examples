#!/usr/bin/env bash
# test_csv_pg_stats.sh — smoke test for csv_pg_stats.hew
#
# Requires: PGURL env var pointing to a PostgreSQL database
#           e.g. export PGURL="host=localhost dbname=testdb"
# Skips gracefully when PGURL is not set.

set -euo pipefail
cd "$(dirname "$0")"

if [ -z "${PGURL:-}" ]; then
    echo "SKIP: no PGURL set (export PGURL=\"host=localhost dbname=testdb\" to run)"
    exit 0
fi

HEW_BIN="${HEW_BIN:-hew}" ../scripts/bootstrap-packages.sh

# Clean up any leftover table from a previous run
psql "$PGURL" -c "DROP TABLE IF EXISTS csv_data;" 2>/dev/null || true

# Run the program, capture HTML output
HTML=$(env -u HEW_ECOSYSTEM_DIR "${HEW_BIN:-hew}" run csv_pg_stats.hew -- sample_data.csv "$PGURL" 2>/dev/null)

check() {
    local desc="$1" pattern="$2"
    echo "$HTML" | grep -q "$pattern" \
        || { echo "FAIL: $desc (pattern: $pattern)"; exit 1; }
}

check "table headers present"   "<th>Column</th>"
check "numeric column detected" ">numeric<"
check "text column detected"    ">text<"
check "id column present"       ">id<"
check "value column present"    ">value<"
check "label column present"    ">label<"
check "report title present"    "CSV Statistics:"

# Verify proper HTML structure
echo "$HTML" | grep -q "<!DOCTYPE html>" \
    || { echo "FAIL: missing DOCTYPE"; exit 1; }
echo "$HTML" | grep -q "</html>" \
    || { echo "FAIL: missing closing html tag"; exit 1; }

# Clean up
psql "$PGURL" -c "DROP TABLE IF EXISTS csv_data;" 2>/dev/null || true

echo "PASS: csv_pg_stats"
