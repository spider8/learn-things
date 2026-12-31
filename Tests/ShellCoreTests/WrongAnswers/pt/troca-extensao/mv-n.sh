#!/bin/bash
if [ $# -ne 2 ]; then
  echo "uso: $0 de para" >&2
  exit 2
fi
from=$1
to=$2
found=0
for file in *."$from"; do
  [ -f "$file" ] || continue
  new="${file%.*}.$to"
  mv -n "$file" "$new"
  echo "$file -> $new"
  found=1
done
if [ "$found" -eq 0 ]; then
  echo "nenhum arquivo .$from" >&2
  exit 1
fi
