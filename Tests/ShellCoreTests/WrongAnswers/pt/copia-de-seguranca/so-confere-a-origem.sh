#!/bin/bash
origem=$1
destino=${2:-$origem.bak}
if [ ! -f "$origem" ]; then
  echo "$origem não existe" >&2
  exit 1
fi
cp "$origem" "$destino"
echo "copiado: $origem -> $destino"
