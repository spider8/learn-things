#!/bin/bash
source=$1
target=${2:-$source.bak}
if [ ! -f "$source" ]; then
  echo "$source does not exist" >&2
  exit 1
fi
cp "$source" "$target"
echo "copied: $source -> $target"
