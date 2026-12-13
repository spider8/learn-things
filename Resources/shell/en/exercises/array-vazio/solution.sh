#!/bin/bash
set -euo pipefail
# Shows the lines of poem.txt that contain the word in the first argument, with
# the line number. With -i as the second argument, ignores upper and lower case.
if [ $# -lt 1 ]; then
  echo "usage: $0 word [-i]" >&2
  exit 2
fi
options=()
if [ "${2:-}" = -i ]; then
  options+=(-i)
fi
grep -n ${options[@]+"${options[@]}"} "$1" poem.txt
