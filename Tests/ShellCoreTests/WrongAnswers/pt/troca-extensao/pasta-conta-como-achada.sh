#!/bin/bash
[ $# -ne 2 ] && { echo "uso: $0 de para" >&2; exit 2; }
found=0
failed=0
for f in *."$1"; do
  [ -e "$f" ] && found=1
  [ -f "$f" ] || continue
  new="${f%.*}.$2"
  if [ -e "$new" ]; then
    echo "$new já existe" >&2
    failed=1
  elif mv -- "$f" "$new"; then
    echo "$f -> $new"
  else
    failed=1
  fi
done
[ $found -eq 0 ] && { echo "nenhum arquivo .$1" >&2; exit 1; }
exit $failed
