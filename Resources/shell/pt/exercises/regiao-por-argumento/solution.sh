#!/bin/bash
# Produto e quantidade das vendas da região dada como argumento.
awk -F, -v region="$1" '$2 == region { print $3, $4 }' sales.csv
