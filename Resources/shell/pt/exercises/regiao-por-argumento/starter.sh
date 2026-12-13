#!/bin/bash
# Produto e quantidade das vendas da região dada como argumento.
awk -F, '$2 == "$1" { print $3, $4 }' vendas.csv
