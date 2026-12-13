#!/bin/bash
# Produto e quantidade das vendas da região dada como argumento.
awk -F, -v regiao="$1" '$2 == regiao { print $3, $4 }' vendas.csv
