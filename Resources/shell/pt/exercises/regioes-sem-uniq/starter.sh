#!/bin/bash
# Lista as regiões do CSV do argumento (ou de sales.csv), em ordem e sem repetir.
file=${1:-sales.csv}
tail -n +2 "$file" | cut -d, -f2 | sort | uniq
