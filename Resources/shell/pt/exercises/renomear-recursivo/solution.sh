#!/bin/bash
# Renomeia todo .jpeg da pasta dada (e das subpastas) para .jpg.
falhou=0
while IFS= read -r -d '' f; do
  novo="${f%.jpeg}.jpg"
  if [ -e "$novo" ]; then
    echo "$novo já existe" >&2
    falhou=1
  elif ! mv -- "$f" "$novo"; then
    falhou=1
  fi
done < <(find "$1" -type f -name '*.jpeg' -print0)
exit "$falhou"
