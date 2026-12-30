#!/bin/bash
[ $# -ne 1 ] && { echo "usage: $0 column" >&2; exit 2; }
columns=($(head -n 1 sales.csv | tr , ' '))
for i in "${!columns[@]}"; do
  if [ "${columns[$i]}" = "$1" ]; then
    tail -n +2 sales.csv | cut -d, -f$((i + 1))
    exit 0
  fi
done
echo "column not found: $1" >&2
exit 1
