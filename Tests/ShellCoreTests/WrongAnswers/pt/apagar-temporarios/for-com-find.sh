#!/bin/bash
for f in $(find "$1" -type f -name '*.tmp'); do
  rm -f "$f"
done
