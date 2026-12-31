#!/bin/bash
source=$1
target=${2:-$source.bak}
if [ ! -f "$source" ]; then
  echo "$source não existe" >&2
  exit 1
fi
cp "$source" "$target"
echo "copiado: $source -> $target"
