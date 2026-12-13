#!/bin/bash
if [ $# -ne 2 ]; then
  echo "usage: $0 from to" >&2
  exit 2
fi
from=$1
to=$2
found=0
for file in *."$from"; do
  [ -e "$file" ] || continue
  new="${file/$from/$to}"
  mv "$file" "$new"
  echo "$file -> $new"
  found=1
done
if [ "$found" -eq 0 ]; then
  echo "no .$from files" >&2
  exit 1
fi
