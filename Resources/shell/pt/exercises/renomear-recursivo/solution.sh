#!/bin/bash
# Renomeia todo .jpeg da pasta dada (e das subpastas) para .jpg.
failed=0
while IFS= read -r -d '' f; do
  new="${f%.jpeg}.jpg"
  if [ -e "$new" ]; then
    echo "$new já existe" >&2
    failed=1
  elif ! mv -- "$f" "$new"; then
    failed=1
  fi
done < <(find "$1" -type f -name '*.jpeg' -print0)
exit "$failed"
