#!/bin/bash
if [ $# -eq 0 ]; then
  echo "uso: $0 arquivo..." >&2
  exit 2
fi
for f in "$@"; do
  if [ -f "$f" ]; then
    echo "$f: $(wc -l < "$f" | tr -d ' ') linhas"
  else
    echo "$f: não existe" >&2
  fi
done
