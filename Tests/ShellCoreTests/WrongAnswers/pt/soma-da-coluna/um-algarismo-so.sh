#!/bin/bash
[ $# -ne 2 ] && { echo "uso: ${0##*/} file.csv coluna" >&2; exit 2; }
number='^[1-9]$'
[[ $2 =~ $number ]] || { echo "${0##*/}: coluna inválida: $2" >&2; exit 2; }
[ -r "$1" ] || { echo "${0##*/}: não consigo ler $1" >&2; exit 1; }
awk -F, -v c="$2" 'NR > 1 { sum += $c } END { printf "%.2f\n", sum }' "$1"
