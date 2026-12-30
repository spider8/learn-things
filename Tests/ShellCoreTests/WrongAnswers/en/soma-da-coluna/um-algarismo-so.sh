#!/bin/bash
[ $# -ne 2 ] && { echo "usage: ${0##*/} file.csv column" >&2; exit 2; }
number='^[1-9]$'
[[ $2 =~ $number ]] || { echo "${0##*/}: invalid column: $2" >&2; exit 2; }
[ -r "$1" ] || { echo "${0##*/}: cannot read $1" >&2; exit 1; }
awk -F, -v c="$2" 'NR > 1 { sum += $c } END { printf "%.2f\n", sum }' "$1"
