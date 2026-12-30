#!/bin/bash
[ $# -ne 2 ] && { echo "uso: ${0##*/} arquivo.csv coluna" >&2; exit 2; }
numero='^[1-9]$'
[[ $2 =~ $numero ]] || { echo "${0##*/}: coluna inválida: $2" >&2; exit 2; }
[ -r "$1" ] || { echo "${0##*/}: não consigo ler $1" >&2; exit 1; }
awk -F, -v c="$2" 'NR > 1 { soma += $c } END { printf "%.2f\n", soma }' "$1"
