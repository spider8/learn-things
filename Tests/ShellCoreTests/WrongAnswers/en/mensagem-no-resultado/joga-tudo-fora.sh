#!/bin/bash
# Shows how many items were sold in the region given as the argument.
region_total() {
  echo "adding up the sales for $1..." >/dev/null
  local region quantity total=0
  while IFS=, read -r _ region _ quantity _; do
    if [ "$region" = "$1" ]; then
      total=$((total + quantity))
    fi
  done < sales.csv
  echo "$total"
}

total=$(region_total "$1" 2>/dev/null)
echo "$1: $total items"
