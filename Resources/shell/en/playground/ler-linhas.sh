#!/bin/bash
# Each line typed in Input arrives here, one per turn of the loop.
n=0
while IFS= read -r line; do
  n=$((n + 1))
  printf '%2d: %s\n' "$n" "$line"
done
echo "$n lines"
