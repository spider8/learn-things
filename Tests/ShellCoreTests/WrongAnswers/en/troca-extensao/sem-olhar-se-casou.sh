#!/bin/bash
if [ $# -ne 2 ]; then
  echo "usage: $0 from to" >&2
  exit 2
fi
from=$1
to=$2
found=0
for file in *."$from"; do
  new="${file%.*}.$to"
  mv "$file" "$new"
  echo "$file -> $new"
  found=1
done
