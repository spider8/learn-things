#!/bin/bash
# Os produtos vendidos na região $1 e não vendidos na região $2, segundo sales.csv.
products() { grep ",$1," sales.csv | cut -d, -f3 | sort -u; }
comm -23 <(products "$1") <(products "$2")
