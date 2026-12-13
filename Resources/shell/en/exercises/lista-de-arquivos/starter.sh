#!/bin/bash
# Shows how many .txt files in the folder mention the word in the argument, and which ones.
found=""
for file in *.txt; do
  if grep -q "$1" "$file"; then
    found="$found $file"
  fi
done
n=0
for file in $found; do
  n=$((n + 1))
done
echo "matches: $n"
for file in $found; do
  echo "  $file"
done
