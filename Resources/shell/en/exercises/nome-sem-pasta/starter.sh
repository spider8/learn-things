#!/bin/bash
# Prints the name in each path, without the folder and without the last extension.
for path in "$@"; do
  name=$(basename "$path")
  echo "$name" | sed 's/\.[^.]*$//'
done
