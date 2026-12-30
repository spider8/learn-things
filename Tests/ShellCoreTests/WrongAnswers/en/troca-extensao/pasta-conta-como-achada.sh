#!/bin/bash
[ $# -ne 2 ] && { echo "usage: $0 from to" >&2; exit 2; }
found=0
failed=0
for f in *."$1"; do
  [ -e "$f" ] && found=1
  [ -f "$f" ] || continue
  new="${f%.*}.$2"
  if [ -e "$new" ]; then
    echo "$new already exists" >&2
    failed=1
  elif mv -- "$f" "$new"; then
    echo "$f -> $new"
  else
    failed=1
  fi
done
[ $found -eq 0 ] && { echo "no .$1 files" >&2; exit 1; }
exit $failed
