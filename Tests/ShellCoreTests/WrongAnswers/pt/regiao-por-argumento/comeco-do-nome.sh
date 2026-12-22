#!/bin/bash
awk -F, -v r="$1" 'index($2, r) == 1 { print $3, $4 }' vendas.csv
