#!/usr/bin/env bash
# check-glibc.sh <executable>: fails when the executable needs a newer glibc or
# libstdc++ than Ubuntu 22.04 ships (glibc 2.35; libstdc++6 from GCC 12,
# GLIBCXX_3.4.30). Adapted from upstream .github/release/check-glibc-floor.sh.
set -euo pipefail

readonly GLIBC_FLOOR=2.35
readonly GLIBCXX_FLOOR=3.4.30
readonly GLIBC_PREFIX=GLIBC_
readonly GLIBCXX_PREFIX=GLIBCXX_

die() { echo "error: $*" >&2; exit 1; }

[ $# -eq 1 ] || die "Usage: check-glibc.sh <executable>"
[ -f "$1" ] || die "$1 does not exist."
symbols=$(objdump -T "$1") || die "objdump could not read $1."

# highest <prefix>: the newest version of a symbol family the executable needs.
highest() { { grep -o "$1[0-9.]*[0-9]" <<< "$symbols" || true; } | sed "s/^$1//" | sort -uV | tail -1; }
# needing <symbol version>: up to five symbols that need it.
needing() { awk -v v="($1)" 'index($0, v) { print $NF }' <<< "$symbols" | head -5 | tr '\n' ' '; }
# newer <version> <floor>: true when version is past floor.
newer() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" != "$2" ]; }

glibc=$(highest "$GLIBC_PREFIX")
glibcxx=$(highest "$GLIBCXX_PREFIX")
[ -n "$glibc" ] || die "$1 has no GLIBC symbol versions; is it a dynamically linked glibc executable?"
if newer "$glibc" "$GLIBC_FLOOR"; then
  die "$(basename "$1") needs $GLIBC_PREFIX$glibc, newer than $GLIBC_PREFIX$GLIBC_FLOOR: $(needing "$GLIBC_PREFIX$glibc")"
fi
if [ -n "$glibcxx" ] && newer "$glibcxx" "$GLIBCXX_FLOOR"; then
  die "$(basename "$1") needs $GLIBCXX_PREFIX$glibcxx, newer than $GLIBCXX_PREFIX$GLIBCXX_FLOOR: $(needing "$GLIBCXX_PREFIX$glibcxx")"
fi
echo "$(basename "$1") needs $GLIBC_PREFIX$glibc${glibcxx:+ and $GLIBCXX_PREFIX$glibcxx} (Ubuntu 22.04 floor: $GLIBC_PREFIX$GLIBC_FLOOR, $GLIBCXX_PREFIX$GLIBCXX_FLOOR)."
