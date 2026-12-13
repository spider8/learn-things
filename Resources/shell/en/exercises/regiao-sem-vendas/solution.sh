#!/bin/bash
set -euo pipefail
# For each region in the arguments, shows how many sales it had in sales.csv.
for region in "$@"; do
  n=$(grep -c ",$region," sales.csv || true)
  echo "$region: $n"
done
