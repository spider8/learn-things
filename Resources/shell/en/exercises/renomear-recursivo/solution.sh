#!/bin/bash
# Rename every .jpeg in the given folder (and its subfolders) to .jpg.
failed=0
while IFS= read -r -d '' f; do
  new="${f%.jpeg}.jpg"
  if [ -e "$new" ]; then
    echo "$new already exists" >&2
    failed=1
  elif ! mv -- "$f" "$new"; then
    failed=1
  fi
done < <(find "$1" -type f -name '*.jpeg' -print0)
exit "$failed"
