#!/bin/bash
set -euo pipefail
if [ $# -ne 2 ]; then
  echo "usage: ${0##*/} file.csv column" >&2
  exit 1
fi
number='^[1-9][0-9]*$'
if [[ ! $2 =~ $number ]]; then
  echo "${0##*/}: invalid column: $2" >&2
  exit 2
fi
if [ ! -r "$1" ]; then
  echo "${0##*/}: cannot read $1" >&2
  exit 1
fi
awk -F, -v c="$2" 'NR > 1 { sum += $c } END { printf "%.2f\n", sum }' "$1"
