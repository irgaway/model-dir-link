#!/usr/bin/env bash
set -u

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
assert_link() {
  [ -L "$1" ] || fail "not a symlink: $1"
  [ "$(readlink "$1")" = "$2" ] || fail "wrong target: $1"
}

mkdir -p "$TMP/models/bert" "$TMP/models/tiny" "$TMP/cache"
cat >"$TMP/models.json" <<'JSON'
{
  "cache_root": "CACHE_PLACEHOLDER",
  "models": [
    {"name": "bert", "source": "MODEL_PLACEHOLDER/bert", "target": "bert"},
    {"name": "tiny", "source": "MODEL_PLACEHOLDER/tiny", "target": "tiny"}
  ]
}
JSON
sed -i "s#CACHE_PLACEHOLDER#$TMP/cache#; s#MODEL_PLACEHOLDER#$TMP/models#g" "$TMP/models.json"

"$ROOT/bin/model-link" --config "$TMP/models.json" >/dev/null
assert_link "$TMP/cache/bert" "$TMP/models/bert"

"$ROOT/bin/model-link" --config "$TMP/models.json" >/dev/null
assert_link "$TMP/cache/bert" "$TMP/models/bert"

"$ROOT/bin/model-link" --config "$TMP/models.json" --check >/dev/null

rm "$TMP/cache/tiny"
"$ROOT/bin/model-link" --config "$TMP/models.json" --dry-run >/dev/null
[ ! -e "$TMP/cache/tiny" ] || fail "dry run created tiny link"

ln -s "$TMP/models/bert" "$TMP/cache/tiny"
if "$ROOT/bin/model-link" --config "$TMP/models.json" >/dev/null 2>&1; then
  fail "stale link was replaced without force"
fi
"$ROOT/bin/model-link" --config "$TMP/models.json" --force >/dev/null
assert_link "$TMP/cache/tiny" "$TMP/models/tiny"

out="$("$ROOT/bin/model-link" --config "$TMP/models.json" --list)"
printf '%s\n' "$out" | grep -q '^bert' || fail "list missing bert"

printf 'all tests passed\n'
