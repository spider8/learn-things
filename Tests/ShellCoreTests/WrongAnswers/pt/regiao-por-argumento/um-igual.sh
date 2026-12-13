#!/bin/bash
awk -F, -v r="$1" '$2 = r { print $3, $4 }' vendas.csv
