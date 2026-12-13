#!/bin/bash
set -euo pipefail
if [ $# -ne 2 ]; then
  echo "uso: ${0##*/} arquivo.csv coluna" >&2
  exit 2
fi
numero='^[1-9][0-9]*$'
if [[ ! $2 =~ $numero ]]; then
  echo "${0##*/}: coluna inválida: $2" >&2
  exit 2
fi
if [ ! -r "$1" ]; then
  echo "${0##*/}: não consigo ler $1" >&2
  exit 1
fi
awk -F, -v c="$2" 'NR > 1 { soma += $c } END { printf "%.2f\n", soma }' "$1"
