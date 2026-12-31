#!/bin/bash
# Imprime as linhas de $1 a $2 do arquivo $3.
start=$1
end=$2
file=$3
tail -n +"$start" "$file" | head -n $((end - start + 1))
