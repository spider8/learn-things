#!/bin/bash
set -euo pipefail
# For each region in the arguments, shows how many sales it had in sales.csv.
for region in "$@"; do
  n=$(grep -i -c ",$region," sales.csv) || [ $? -eq 1 ]
  echo "$region: $n"
done
