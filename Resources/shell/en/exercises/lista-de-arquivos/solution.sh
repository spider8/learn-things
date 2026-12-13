#!/bin/bash
# Shows how many .txt files in the folder mention the word in the argument, and which ones.
found=()
for file in *.txt; do
  if grep -q "$1" "$file"; then
    found+=("$file")
  fi
done
echo "matches: ${#found[@]}"
for file in "${found[@]}"; do
  echo "  $file"
done
