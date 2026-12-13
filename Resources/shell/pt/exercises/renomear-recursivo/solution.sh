#!/bin/bash
# Renomeia todo .jpeg da pasta dada (e das subpastas) para .jpg.
find "$1" -type f -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  mv "$f" "${f%.jpeg}.jpg"
done
