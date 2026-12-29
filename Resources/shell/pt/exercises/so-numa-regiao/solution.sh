#!/bin/bash
# Os produtos vendidos na região $1 e não vendidos na região $2, segundo vendas.csv.
produtos() { grep ",$1," vendas.csv | cut -d, -f3 | sort -u; }
comm -23 <(produtos "$1") <(produtos "$2")
