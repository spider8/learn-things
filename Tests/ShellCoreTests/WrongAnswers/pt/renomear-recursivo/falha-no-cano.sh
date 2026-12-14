#!/bin/bash
falhou=0
find "$1" -type f -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  novo="${f%.jpeg}.jpg"
  if [ -e "$novo" ]; then
    echo "$novo já existe" >&2
    falhou=1
  elif ! mv -- "$f" "$novo"; then
    falhou=1
  fi
done
exit "$falhou"
