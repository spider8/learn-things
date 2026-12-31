#!/bin/bash
if [ $# -ne 2 ]; then
  echo "uso: $0 de para" >&2
  exit 2
fi
from=$1
to=$2
found=0
failed=0
for file in *."$from"; do
  [ -f "$file" ] || continue
  found=1
  new="${file%.*}.$to"
  if [ -e "$new" ]; then
    echo "$new já existe" >&2
    failed=1
  elif mv -- "$file" "$new"; then
    printf "$file -> $new""\n"
  else
    failed=1
  fi
done
if [ "$found" -eq 0 ]; then
  echo "nenhum arquivo .$from" >&2
  exit 1
fi
exit "$failed"
