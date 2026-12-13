#!/bin/bash
for f in "$1"/*.jpeg; do
  [ -e "$f" ] && mv "$f" "${f%.jpeg}.jpg"
done
exit 0
