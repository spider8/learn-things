#!/bin/bash
if [ $# -ne 1 ]; then
  echo "uso: $0 coluna" >&2
  exit 2
fi
IFS=, read -r -a columns < sales.csv
for i in "${!columns[@]}"; do
  if [ "${columns[$i]}" = "$1" ]; then
    tail -n +2 sales.csv | cut -d, -f$i
    exit 0
  fi
done
echo "coluna não encontrada: $1" >&2
exit 1
