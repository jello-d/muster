#!/bin/sh
# test/scope.t - a path-scoped place, merge-back or capture answers about
# its paths (tackup M3, 2026-12-16): the closing read and the exit cover
# the scope only, a file under the paths that the verb will not act on is
# NAMED, `--dry-run` included, and a path under no root is an error.
#
# Prints `ok   scope (N checks)` or `FAIL scope:` and every failure.
set -u

H_NAME=scope
# shellcheck source=SCRIPTDIR/harness_lib
. "$(dirname -- "$0")/harness_lib"

export MUSTER_STATE_DIR="$_T/state"
cli() {
  OUT=$("$MUSTER" "$@" 2>"$_T/err" </dev/null)
  RC=$?
  ERR=$(cat "$_T/err")
}
TK=$_T/tk
SRC=$TK/conf
DST=$HOME/.config/s
mkdir -p "$SRC/a" "$SRC/b" "$SRC/cap" "$SRC/in/x"
echo 'a' > "$SRC/a/a.conf"
echo 'b' > "$SRC/b/b.conf"
echo 'c' > "$SRC/cap/c.conf"
echo 'shadow' > "$SRC/in/x/shadow.conf"
INNER=$_T/inner
mkdir -p "$INNER"
echo 'inner' > "$INNER/i.conf"
git init -q "$TK"; g "$TK" add -A; g "$TK" commit -m seed
printf '%s\n' 'place-grace 0m' "place $SRC $DST user-editable" \
  "place $INNER $DST/in user-editable" "capture $DST/cap" | h_cfg "$_T/cfg"
export MUSTER_CONFIG="$_T/cfg"
cli place
assert "placed (the shadowed file is a fault, elsewhere)" \
  test -f "$DST/a/a.conf"

# === the exit describes the SCOPE ==========================================
echo 'live edit' > "$DST/b/b.conf"          # a merge-back, outside a/
cli place
expect_rc 1 "unscoped: the merge-back in b/ is something left"
cli place "$DST/a"
expect_rc 0 "scoped to a/: in sync there, whatever b/ holds (was 1)"
assert "and no decline is invented for a/" lacks "$OUT" declined
cli placed --porcelain "$DST/a"
assert "placed <path>: only that path's records" \
  test "$(printf '%s\n' "$OUT" | grep -c .)" = 1
assert "and not the shadowed one elsewhere" lacks "$OUT" shadow.conf

# === a declined file under the paths is named ===============================
cli place "$DST/b"
expect_rc 1 "scoped to b/: its merge-back is left"
assert "place names what it declines" \
  has "$OUT" "declined   $DST/b/b.conf: merge-back, which place does not"
echo 'live' > "$DST/cap/c.conf"; echo 'src' > "$SRC/cap/c.conf"
g "$TK" commit -qam src
cli placed --porcelain "$DST/cap"
assert "a conflict in the capture dir" has "$OUT" "verdict=conflict"
cli capture --dry-run "$DST/cap"
expect_rc 1 "capture --dry-run over it: something left"
assert "capture names the conflict it declines, dry run included" \
  has "$OUT" "declined   $DST/cap/c.conf: conflict, which capture does not"
cli capture "$DST/cap"
assert "and for real" has "$OUT" "declined   $DST/cap/c.conf: conflict"
cli merge-back "$DST/cap"
assert "merge-back names it too" \
  has "$OUT" "declined   $DST/cap/c.conf: conflict, which merge-back"
cli place
assert "UNSCOPED runs name nothing extra (check lists everything)" \
  lacks "$OUT" declined

# === paths that are mistakes, and paths that hold nothing ===================
cli place "$HOME/nowhere"
expect_rc 2 "a path under no place root: an error, never a quiet success"
assert "and says so" has "$ERR" "is under no place root"
mkdir -p "$DST/empty"
cli capture "$DST/empty"
expect_rc 0 "a path under a root, nothing managed there"
assert "and says so" has "$OUT" "nothing    $DST/empty: no managed file"

# === a broken source root is reported only where the scope reaches ==========
mv "$INNER" "$_T/inner.away"
cli placed --porcelain "$DST/a"
assert "no-source for another root stays out of a/'s answer" \
  lacks "$OUT" no-source
cli placed --porcelain "$DST/in"
assert "and is in the answer for its own root" has "$OUT" "verdict=no-source"
mv "$_T/inner.away" "$INNER"

h_verdict
