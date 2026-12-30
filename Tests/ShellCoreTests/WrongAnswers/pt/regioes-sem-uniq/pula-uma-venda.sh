#!/bin/bash
# Lista as regiões do CSV do argumento (ou de vendas.csv), em ordem e sem repetir.
arquivo=${1:-vendas.csv}
tail -n +3 "$arquivo" | cut -d, -f2 | sort -u
