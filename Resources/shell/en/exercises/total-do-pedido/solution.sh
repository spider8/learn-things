#!/bin/bash
# Reads the quantity and the unit price in cents, separated by a space,
# and shows the total in cents and in dollars.
read -r quantity cents
total=$((quantity * cents))
echo "Total: $total cents"
printf 'In dollars: $%d.%02d\n' $((total / 100)) $((total % 100))
