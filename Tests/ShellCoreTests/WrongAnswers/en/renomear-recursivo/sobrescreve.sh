#!/bin/bash
find "$1" -type f -name '*.jpeg' -print0 | while IFS= read -r -d '' f; do
  mv "$f" "${f%.jpeg}.jpg"
done
