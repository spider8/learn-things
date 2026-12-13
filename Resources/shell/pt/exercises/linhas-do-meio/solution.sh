#!/bin/bash
# Imprime as linhas de $1 a $2 do arquivo $3.
inicio=$1
fim=$2
arquivo=$3
tail -n +"$inicio" "$arquivo" | head -n $((fim - inicio + 1))
