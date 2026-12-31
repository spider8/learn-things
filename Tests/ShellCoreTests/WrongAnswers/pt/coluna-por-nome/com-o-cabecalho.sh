#!/bin/bash
if [ $# -ne 1 ]; then
  echo "uso: $0 coluna" >&2
  exit 2
fi
IFS=, read -r -a columns < sales.csv
for i in "${!columns[@]}"; do
  if [ "${columns[$i]}" = "$1" ]; then
    cut -d, -f$((i + 1)) sales.csv
    exit 0
  fi
done
echo "coluna não encontrada: $1" >&2
exit 1
