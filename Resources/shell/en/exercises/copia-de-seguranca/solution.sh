#!/bin/bash
# Copies the file in the first argument to the name in the second.
# Without the second, the copy gets the original name with .bak at the end.
source=$1
target=${2:-$source.bak}
cp "$source" "$target" && echo "copied: $source -> $target"
