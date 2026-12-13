#!/bin/bash
if [ $# -ne 1 ]; then
  echo "usage: $0 column" >&2
  exit 2
fi
IFS=, read -r -a columns < sales.csv
for i in "${!columns[@]}"; do
  if [ "${columns[$i]}" = "$1" ]; then
    cut -d, -f$((i + 1)) sales.csv
    exit 0
  fi
done
echo "column not found: $1" >&2
exit 1
