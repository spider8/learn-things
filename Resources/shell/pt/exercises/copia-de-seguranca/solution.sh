#!/bin/bash
# Copia o arquivo do primeiro argumento para o segundo.
# Sem o segundo, o destino é o nome do original com .bak no fim.
origem=$1
destino=${2:-$origem.bak}
cp "$origem" "$destino" && echo "copiado: $origem -> $destino"
