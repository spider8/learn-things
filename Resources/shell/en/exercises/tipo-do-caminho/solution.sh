#!/bin/bash
# Says what the given path is: a folder, a file, an empty file or nothing.
path=$1
if [ -d "$path" ]; then
  echo "folder"
elif [ -s "$path" ]; then
  echo "file"
elif [ -f "$path" ]; then
  echo "empty file"
else
  echo "does not exist" >&2
  exit 1
fi
