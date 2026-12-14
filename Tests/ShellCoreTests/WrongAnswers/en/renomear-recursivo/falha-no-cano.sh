#!/bin/bash
failed=0
find "$1" -type f -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  new="${f%.jpeg}.jpg"
  if [ -e "$new" ]; then
    echo "$new already exists" >&2
    failed=1
  elif ! mv -- "$f" "$new"; then
    failed=1
  fi
done
exit "$failed"
