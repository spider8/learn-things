#!/bin/bash
# Rename every .jpeg in the given folder (and its subfolders) to .jpg.
find "$1" -type f -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  mv "$f" "${f%.jpeg}.jpg"
done
