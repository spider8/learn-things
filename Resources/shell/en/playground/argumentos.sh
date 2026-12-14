#!/bin/bash
if [ $# -eq 0 ]; then
  echo "usage: $0 file..." >&2
  exit 2
fi
for f in "$@"; do
  if [ -f "$f" ]; then
    echo "$f: $(wc -l < "$f" | tr -d ' ') lines"
  else
    echo "$f: no such file" >&2
  fi
done
