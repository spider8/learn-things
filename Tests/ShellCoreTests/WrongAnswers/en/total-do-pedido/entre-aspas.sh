#!/bin/bash
read -r quantity cents
total="$quantity * $cents"
echo "Total: $total cents"
printf 'In dollars: $%d.%02d\n' $((total / 100)) $((total % 100))
