#!/bin/bash
set -euo pipefail
n=0
# For each region in the arguments, shows how many sales it had in sales.csv.
for region in "$@"; do
  if grep -q ",$region," sales.csv; then
    n=$(grep -c ",$region," sales.csv)
  fi
  echo "$region: $n"
done
