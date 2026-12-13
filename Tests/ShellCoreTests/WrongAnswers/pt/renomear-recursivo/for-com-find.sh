#!/bin/bash
for f in $(find "$1" -type f -name '*.jpeg'); do
  mv "$f" "${f%.jpeg}.jpg"
done
