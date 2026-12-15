#!/usr/bin/env bash
# test_blog_cms.sh - integration tests for blog_cms.hew
#
# Usage:
#   ./test_blog_cms.sh           (starts server, tests, kills server)
#   SERVER_RUNNING=1 ./test_blog_cms.sh   (test against already-running server)
#
# Requires: the Hew SDK and workspace prerequisites. Bootstrap prepares the
# locked ecosystem source members before the server starts.

set -euo pipefail

ADDR="http://localhost:9832"
PASS=0
FAIL=0

# ── helpers ──────────────────────────────────────────────────────────────────

pass() { echo "  PASS  $1"; PASS=$((PASS+1)); }
fail() { echo "  FAIL  $1"; echo "        got: $2"; FAIL=$((FAIL+1)); }

check_contains() {
    local label="$1" body="$2" needle="$3"
    if echo "$body" | grep -qF "$needle"; then
        pass "$label"
    else
        fail "$label" "$body"
    fi
}

check_not_contains() {
    local label="$1" body="$2" needle="$3"
    if ! echo "$body" | grep -qF "$needle"; then
        pass "$label"
    else
        fail "$label (unexpectedly contained '$needle')" "$body"
    fi
}

check_status() {
    local label="$1" url="$2" method="${3:-GET}" data="${4:-}"
    local status
    if [ "$method" = "POST" ]; then
        status=$(curl -s -o /dev/null -w "%{http_code}" -X POST -d "$data" "$url")
    else
        status=$(curl -s -o /dev/null -w "%{http_code}" "$url")
    fi
    if [ "$status" = "$5" ]; then
        pass "$label (HTTP $status)"
    else
        fail "$label" "expected HTTP $5, got $status"
    fi
}

# ── server lifecycle ──────────────────────────────────────────────────────────

SERVER_PID=""

start_server() {
    local script_dir
    script_dir="$(cd "$(dirname "$0")" && pwd)"
    rm -f "$script_dir/blog.db"
    HEW_BIN="${HEW_BIN:-hew}" "$script_dir/../scripts/bootstrap-packages.sh"
    (cd "$script_dir" && env -u HEW_ECOSYSTEM_DIR "${HEW_BIN:-hew}" run blog_cms.hew) >/dev/null 2>&1 &
    SERVER_PID=$!
    # Wait until port is open
    for _ in $(seq 1 20); do
        if curl -s -o /dev/null "$ADDR/" 2>/dev/null; then break; fi
        sleep 0.5
    done
}

stop_server() {
    if [ -n "$SERVER_PID" ]; then
        kill "$SERVER_PID" 2>/dev/null || true
    fi
}

# ── tests ─────────────────────────────────────────────────────────────────────

run_tests() {
    echo "=== blog_cms integration tests ==="

    # Empty state
    body=$(curl -s "$ADDR/")
    check_contains  "GET /: empty state shows 'No posts'" "$body" "No posts yet"
    check_not_contains "GET /: empty state has no post links" "$body" "/posts/"

    # 404
    check_status "GET /nonexistent: 404" "$ADDR/nonexistent" GET "" "404"

    # Create first post
    curl -s -X POST "$ADDR/admin/new" -d "title=Hello+World&body=First+post.&author=Alice" > /dev/null
    body=$(curl -s "$ADDR/")
    check_contains "GET /: post appears in list" "$body" "Hello World"
    check_contains "GET /: author shown" "$body" "Alice"
    check_not_contains "GET /: 'No posts' gone" "$body" "No posts yet"

    # View post
    body=$(curl -s "$ADDR/posts/1")
    check_contains "GET /posts/1: title shown" "$body" "Hello World"
    check_contains "GET /posts/1: body shown" "$body" "First post."
    check_contains "GET /posts/1: author shown" "$body" "Alice"
    # Date should look like YYYY-MM-DD (datetime('now') from SQLite)
    if echo "$body" | grep -qE "[0-9]{4}-[0-9]{2}-[0-9]{2}"; then
        pass "GET /posts/1: date is a real date (not hardcoded 2026-01-01)"
        date_val=$(echo "$body" | grep -oE "[0-9]{4}-[0-9]{2}-[0-9]{2}" | head -1)
        if [ "$date_val" = "2026-01-01" ]; then
            fail "GET /posts/1: date is still hardcoded 2026-01-01" "$date_val"
        else
            pass "GET /posts/1: date is not hardcoded ($date_val)"
        fi
    else
        fail "GET /posts/1: no date-shaped string found" "$body"
    fi

    # Post not found
    body=$(curl -s "$ADDR/posts/9999")
    check_contains "GET /posts/9999: not-found page" "$body" "Post not found"

    # Create a second post
    curl -s -X POST "$ADDR/admin/new" -d "title=Second+Post&body=Another+entry.&author=Bob" > /dev/null
    body=$(curl -s "$ADDR/")
    check_contains "GET /: second post appears" "$body" "Second Post"
    check_contains "GET /: first post still there" "$body" "Hello World"

    # Admin panel lists posts
    body=$(curl -s "$ADDR/admin")
    check_contains "GET /admin: first post listed" "$body" "Hello World"
    check_contains "GET /admin: second post listed" "$body" "Second Post"
    check_contains "GET /admin: new post form present" "$body" "action=\"/admin/new\""

    # Delete first post
    curl -s -X POST "$ADDR/admin/1/delete" > /dev/null
    body=$(curl -s "$ADDR/")
    check_not_contains "GET /: deleted post gone" "$body" "Hello World"
    check_contains "GET /: second post remains" "$body" "Second Post"

    # Delete second post
    curl -s -X POST "$ADDR/admin/2/delete" > /dev/null
    body=$(curl -s "$ADDR/")
    check_contains "GET /: back to empty state" "$body" "No posts yet"

    # Summary
    echo ""
    echo "  $PASS passed, $FAIL failed"
    [ "$FAIL" -eq 0 ]
}

# ── main ──────────────────────────────────────────────────────────────────────

if [ "${SERVER_RUNNING:-}" != "1" ]; then
    trap stop_server EXIT
    start_server
fi

run_tests
