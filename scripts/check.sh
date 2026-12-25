#!/usr/bin/env bash
# Every check CI runs, for running locally too: from anywhere in the checkout,
#
#   scripts/check.sh
#
# Needs python3 and luajit or lua5.4; with luac5.4 (or luac) the syntax check
# uses it. Exits non-zero if any check fails. The EXPLAINER.md link check
# only reports for now: the links are known to have drifted.
set -u
cd "$(dirname "$0")/.."

failed=()
step() {
  local name=$1; shift
  echo "== $name"
  if "$@"; then echo; else echo "FAILED: $name"; echo; failed+=("$name"); fi
}

step "throughline.lua matches Throughline.md" python3 scripts/extract-lua.py --check
step "tl.version matches the Version line" python3 scripts/check-version.py
step "the pages of a release" python3 scripts/check-files.py

luac=$(command -v luac5.4 || command -v luac || true)
if [ -n "$luac" ]; then
  step "Lua syntax ($(basename "$luac") -p)" "$luac" -p throughline.lua
elif command -v luajit >/dev/null; then
  step "Lua syntax (luajit loadfile)" luajit -e 'assert(loadfile("throughline.lua"))'
else
  echo "== Lua syntax: no luac5.4, luac or luajit"; failed+=("Lua syntax")
fi

ran=
for lua in luajit lua5.4; do
  if command -v "$lua" >/dev/null; then
    step "unit tests ($lua)" "$lua" tests/run.lua
    ran=1
  fi
done
[ -n "$ran" ] || { echo "== unit tests: no luajit or lua5.4"; failed+=("unit tests"); }

echo "== EXPLAINER.md line links (reported, not enforced yet)"
python3 scripts/check-explainer-links.py | tail -n 1
echo

if [ ${#failed[@]} -gt 0 ]; then
  printf 'failed: %s\n' "${failed[@]}"
  exit 1
fi
echo "all checks passed"
