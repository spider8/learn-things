#!/bin/bash
# Copia o arquivo do primeiro argumento para o segundo.
# Sem o segundo, o destino é o nome do original com .bak no fim.
source=$1
target=${2:-$source.bak}
cp "$source" "$target" && echo "copiado: $source -> $target"
