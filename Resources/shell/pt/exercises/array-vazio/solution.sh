#!/bin/bash
set -euo pipefail
# Mostra as linhas de poem.txt que têm a palavra do primeiro argumento, com o
# número da linha. Com -i como segundo argumento, ignora maiúsculas e minúsculas.
if [ $# -lt 1 ]; then
  echo "uso: $0 palavra [-i]" >&2
  exit 2
fi
options=()
if [ "${2:-}" = -i ]; then
  options+=(-i)
fi
grep -n ${options[@]+"${options[@]}"} "$1" poem.txt
