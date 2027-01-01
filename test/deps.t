#!/bin/sh
# test/deps.t - `setup.sh deps` and the deps half of `check` (shared-notes
# _install-placement.md "setup.sh deps"). A provisioner reads exit 2 from an
# unknown verb as "not adopted" and any other failure as a broken package;
# setup.t pins the usage exit, this pins the rest.
set -u

H_NAME=deps
. "$(dirname -- "$0")/harness_lib"

SETUP=$HERE/../setup.sh
TREE=$(CDPATH='' cd -- "$HERE/.." && pwd -P)
. "$TREE/lib/deps_lib"
export PREFIX="$_T/prefix"
B=$PREFIX/bin
unset XDG_BIN_HOME XDG_DATA_HOME
export NO_COLOR=1
# the scratch bin first, so check finds this copy and not the box's
st() {
  OUT=$(env PATH="$B:$PATH" sh "$SETUP" "$@" 2>"$_T/err" </dev/null)
  RC=$?
  ERR=$(cat "$_T/err")
}
L=$_T/list

# --- deps: the validated list, no option ------------------------------------
st deps
expect_rc 0 "deps"
assert "deps prints the validated share/deps" \
  test "$OUT" = "$(deps_lines < "$TREE/share/deps")"
assert "deps prints something" test -n "$OUT"
st deps --system
expect_rc 1 "deps with an option"

# --- check: runtime missing FAILs, test missing WARNs, optional unprobed ----
printf 'runtime cmd sh dash\nruntime cmd no-such-r pkg-r\n' > "$L"
printf 'test cmd no-such-t pkg-t\noptional cmd no-such-o pkg-o\n' >> "$L"
MUSTER_DEPS_LIST=$L st check
assert "a missing runtime dep is a FAIL naming its package" has "$OUT" \
  "[FAIL] missing runtime dep: cmd no-such-r (install pkg-r)"
assert "a missing test dep is a WARN naming its package" has "$OUT" \
  "[WARN] missing test dep: cmd no-such-t (install pkg-t)"
assert "an optional dep is not probed" lacks "$OUT" no-such-o
printf 'runtime deb x y\n' > "$L"
MUSTER_DEPS_LIST=$L st check
assert "a malformed list is named" has "$OUT$ERR" "[FAIL] list is malformed"

# --- the VERDICT, against a clean install ----------------------------------
# A clean scratch install passes its check, and a runtime miss alone must
# turn it red: an exit asserted on a broken install says nothing.
st install
expect_rc 0 "scratch install"
printf 'runtime cmd sh dash\ntest cmd no-such-t pkg-t\n' > "$L"
MUSTER_DEPS_LIST=$L st check
expect_rc 0 "a clean install with its deps present"
assert "a good list is counted" has "$OUT" \
  "[OK]   1 runtime and test deps present; 0 optional"
printf 'runtime cmd no-such-r pkg-r\n' > "$L"
MUSTER_DEPS_LIST=$L st check
expect_rc 1 "a runtime miss on an otherwise clean install"

h_verdict
